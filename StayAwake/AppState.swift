import Foundation

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var isEnabled = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var mode: AwakeMode
    @Published private(set) var duration: AwakeDuration
    @Published private(set) var expirationDate: Date?

    private let assertionManager: SleepAssertionManaging
    private let now: () -> Date
    private var expirationTimer: Timer?

    init(
        assertionManager: SleepAssertionManaging,
        mode: AwakeMode = .display,
        duration: AwakeDuration = .indefinite,
        now: @escaping () -> Date = Date.init
    ) {
        self.assertionManager = assertionManager
        self.mode = assertionManager.activeMode ?? mode
        self.duration = duration
        self.now = now
        self.isEnabled = assertionManager.isActive
    }

    func toggle() {
        isEnabled ? disable() : enable()
    }

    func enable() {
        guard !isEnabled else { return }

        do {
            try assertionManager.acquire(mode: mode)
            guard assertionManager.isActive else {
                throw SleepAssertionError.inconsistentState
            }

            isEnabled = true
            errorMessage = nil
            scheduleExpiration()
        } catch {
            isEnabled = assertionManager.isActive
            errorMessage = error.localizedDescription
        }
    }

    func disable() {
        guard isEnabled || assertionManager.isActive else { return }

        do {
            try assertionManager.release()
            isEnabled = assertionManager.isActive
            errorMessage = nil
            cancelExpiration()
        } catch {
            isEnabled = assertionManager.isActive
            errorMessage = error.localizedDescription
        }
    }

    func selectMode(_ newMode: AwakeMode) {
        guard newMode != mode else { return }

        guard isEnabled else {
            mode = newMode
            return
        }

        let previousMode = mode
        do {
            try assertionManager.release()
            try assertionManager.acquire(mode: newMode)
            guard assertionManager.activeMode == newMode else {
                throw SleepAssertionError.inconsistentState
            }

            mode = newMode
            isEnabled = true
            errorMessage = nil
        } catch {
            isEnabled = assertionManager.isActive
            mode = assertionManager.activeMode ?? previousMode
            errorMessage = error.localizedDescription

            if !isEnabled {
                cancelExpiration()
            }
        }
    }

    func selectDuration(_ newDuration: AwakeDuration) {
        duration = newDuration

        if isEnabled {
            scheduleExpiration()
        }
    }

    func remainingTime(at date: Date = Date()) -> TimeInterval? {
        expirationDate.map { max(0, $0.timeIntervalSince(date)) }
    }

    func consumeErrorMessage() -> String? {
        defer { errorMessage = nil }
        return errorMessage
    }

    private func scheduleExpiration() {
        expirationTimer?.invalidate()
        expirationTimer = nil

        guard isEnabled,
              let date = duration.expirationDate(from: now()) else {
            expirationDate = nil
            return
        }

        expirationDate = date
        let interval = max(0, date.timeIntervalSince(now()))
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.expirationTimer = nil
                self?.disable()
            }
        }
        timer.tolerance = min(5, max(0.1, interval * 0.01))
        RunLoop.main.add(timer, forMode: .common)
        expirationTimer = timer
    }

    private func cancelExpiration() {
        expirationTimer?.invalidate()
        expirationTimer = nil
        expirationDate = nil
    }

    deinit {
        expirationTimer?.invalidate()
    }
}
