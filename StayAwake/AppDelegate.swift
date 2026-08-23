import AppKit
import OSLog
import ServiceManagement
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let logger = Logger(
        subsystem: "com.local.StayAwake",
        category: "app-lifecycle"
    )

    private let assertionManager = SleepAssertionManager()
    private lazy var appState = AppState(assertionManager: assertionManager)
    private let loginItemManager = LoginItemManager()
    private let globalHotKeyManager = GlobalHotKeyManager()

    private var statusItem: NSStatusItem?
    private var aboutWindow: NSWindow?
    private var modeMenuItems: [AwakeMode: NSMenuItem] = [:]
    private var durationMenuItems: [AwakeDuration: NSMenuItem] = [:]

    private let statusMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let toggleMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "a")
    private let modeMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let durationMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let loginMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        configureStatusItem()
        globalHotKeyManager.register { [weak self] in
            self?.toggleStayAwake()
        }
        refreshInterface()
        Self.logger.notice("StayAwake 1.1 launched in the off state")
    }

    func applicationWillTerminate(_ notification: Notification) {
        globalHotKeyManager.unregister()
        appState.disable()
        Self.logger.notice("StayAwake is terminating")
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshInterface()
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        let titleItem = NSMenuItem(title: "StayAwake", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)

        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)
        menu.addItem(.separator())

        toggleMenuItem.target = self
        toggleMenuItem.action = #selector(toggleStayAwake)
        toggleMenuItem.keyEquivalentModifierMask = [.command, .option]
        toggleMenuItem.isEnabled = true
        menu.addItem(toggleMenuItem)

        configureModeMenu()
        menu.addItem(modeMenuItem)

        configureDurationMenu()
        menu.addItem(durationMenuItem)
        menu.addItem(.separator())

        loginMenuItem.target = self
        loginMenuItem.action = #selector(toggleLaunchAtLogin)
        loginMenuItem.isEnabled = true
        menu.addItem(loginMenuItem)
        menu.addItem(.separator())

        let aboutItem = NSMenuItem(
            title: L10n.text("menu.about"),
            action: #selector(showAbout),
            keyEquivalent: ""
        )
        aboutItem.target = self
        aboutItem.isEnabled = true
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(
            title: L10n.text("menu.quit"),
            action: #selector(quitApplication),
            keyEquivalent: "q"
        )
        quitItem.target = self
        quitItem.isEnabled = true
        menu.addItem(quitItem)

        item.menu = menu
    }

    private func configureModeMenu() {
        modeMenuItem.title = L10n.text("menu.mode")
        modeMenuItem.isEnabled = true

        let submenu = NSMenu(title: L10n.text("menu.mode"))
        for mode in AwakeMode.allCases {
            let item = NSMenuItem(
                title: title(for: mode),
                action: #selector(selectMode(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = mode.rawValue
            item.isEnabled = true
            submenu.addItem(item)
            modeMenuItems[mode] = item
        }
        modeMenuItem.submenu = submenu
    }

    private func configureDurationMenu() {
        durationMenuItem.title = L10n.text("menu.duration")
        durationMenuItem.isEnabled = true

        let submenu = NSMenu(title: L10n.text("menu.duration"))
        for duration in AwakeDuration.allCases {
            let item = NSMenuItem(
                title: title(for: duration),
                action: #selector(selectDuration(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = duration.rawValue
            item.isEnabled = true
            submenu.addItem(item)
            durationMenuItems[duration] = item
        }
        durationMenuItem.submenu = submenu
    }

    private func refreshInterface() {
        refreshStatusItem()

        statusMenuItem.title = statusTitle()
        toggleMenuItem.title = appState.isEnabled
            ? L10n.text("action.allowSleep")
            : L10n.text("action.keepAwake")
        toggleMenuItem.state = appState.isEnabled ? .on : .off

        for (mode, item) in modeMenuItems {
            item.state = mode == appState.mode ? .on : .off
        }

        for (duration, item) in durationMenuItems {
            item.state = duration == appState.duration ? .on : .off
        }

        loginMenuItem.title = L10n.text("menu.launchAtLogin")
        switch loginItemManager.status {
        case .enabled:
            loginMenuItem.state = .on
            loginMenuItem.toolTip = L10n.text("tooltip.login.enabled")
        case .requiresApproval:
            loginMenuItem.state = .mixed
            loginMenuItem.toolTip = L10n.text("tooltip.login.approval")
        case .notRegistered, .notFound:
            loginMenuItem.state = .off
            loginMenuItem.toolTip = L10n.text("tooltip.login.disabled")
        @unknown default:
            loginMenuItem.state = .off
            loginMenuItem.toolTip = nil
        }
    }

    private func statusTitle() -> String {
        guard appState.isEnabled else {
            return L10n.text("status.off")
        }

        guard let remainingTime = appState.remainingTime() else {
            return L10n.text("status.active.indefinite")
        }

        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        formatter.zeroFormattingBehavior = .dropAll

        let displayInterval = max(60, remainingTime)
        let remaining = formatter.string(from: displayInterval)
            ?? L10n.text("time.lessThanMinute")
        return L10n.format("status.active.remaining", remaining)
    }

    private func refreshStatusItem() {
        guard let button = statusItem?.button else { return }

        let symbolName = appState.isEnabled ? "cup.and.saucer.fill" : "cup.and.saucer"
        let configuration = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        image?.isTemplate = true

        button.image = image
        button.imagePosition = .imageOnly

        if appState.isEnabled {
            button.toolTip = appState.mode == .display
                ? L10n.text("tooltip.active.display")
                : L10n.text("tooltip.active.system")
            button.setAccessibilityLabel(L10n.text("accessibility.active"))
        } else {
            button.toolTip = L10n.text("tooltip.inactive")
            button.setAccessibilityLabel(L10n.text("accessibility.inactive"))
        }
    }

    private func title(for mode: AwakeMode) -> String {
        switch mode {
        case .display:
            return L10n.text("mode.display")
        case .system:
            return L10n.text("mode.system")
        }
    }

    private func title(for duration: AwakeDuration) -> String {
        switch duration {
        case .indefinite:
            return L10n.text("duration.indefinite")
        case .thirtyMinutes:
            return L10n.text("duration.thirtyMinutes")
        case .oneHour:
            return L10n.text("duration.oneHour")
        case .twoHours:
            return L10n.text("duration.twoHours")
        case .untilEndOfDay:
            return L10n.text("duration.untilEndOfDay")
        }
    }

    @objc
    private func toggleStayAwake() {
        appState.toggle()
        refreshInterface()
        presentAppStateErrorIfNeeded()
    }

    @objc
    private func selectMode(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let mode = AwakeMode(rawValue: rawValue) else { return }

        appState.selectMode(mode)
        refreshInterface()
        presentAppStateErrorIfNeeded()
    }

    @objc
    private func selectDuration(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let duration = AwakeDuration(rawValue: rawValue) else { return }

        appState.selectDuration(duration)
        refreshInterface()
    }

    @objc
    private func toggleLaunchAtLogin() {
        let shouldEnable = !loginItemManager.isRegistered

        do {
            try loginItemManager.setEnabled(shouldEnable)
        } catch {
            presentAlert(
                title: L10n.text("alert.login.title"),
                message: error.localizedDescription
            )
        }

        refreshInterface()
    }

    @objc
    private func showAbout() {
        if aboutWindow == nil {
            let hostingController = NSHostingController(rootView: AboutView())
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 380, height: 300),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = L10n.text("about.windowTitle")
            window.contentViewController = hostingController
            window.isReleasedWhenClosed = false
            window.center()
            aboutWindow = window
        }

        NSApp.activate(ignoringOtherApps: true)
        aboutWindow?.makeKeyAndOrderFront(nil)
    }

    @objc
    private func quitApplication() {
        globalHotKeyManager.unregister()
        appState.disable()
        NSApp.terminate(nil)
    }

    private func presentAppStateErrorIfNeeded() {
        if let message = appState.consumeErrorMessage() {
            presentAlert(
                title: L10n.text("alert.assertion.title"),
                message: message
            )
        }
    }

    private func presentAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: L10n.text("action.ok"))

        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
