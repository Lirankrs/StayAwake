import Foundation
import IOKit.pwr_mgt
import OSLog

protocol SleepAssertionManaging: AnyObject {
    var isActive: Bool { get }
    var activeMode: AwakeMode? { get }
    func acquire(mode: AwakeMode) throws
    func release() throws
}

enum SleepAssertionError: LocalizedError, Equatable {
    case creationFailed(IOReturn)
    case releaseFailed(IOReturn)
    case inconsistentState
    case assertionAlreadyActive

    var errorDescription: String? {
        switch self {
        case .creationFailed(let result):
            return L10n.format("error.assertion.create", Self.hex(result))
        case .releaseFailed(let result):
            return L10n.format("error.assertion.release", Self.hex(result))
        case .inconsistentState:
            return L10n.text("error.assertion.inconsistent")
        case .assertionAlreadyActive:
            return L10n.text("error.assertion.alreadyActive")
        }
    }

    private static func hex(_ result: IOReturn) -> String {
        String(format: "0x%08X", UInt32(bitPattern: result))
    }
}

final class SleepAssertionManager: SleepAssertionManaging {
    private static let logger = Logger(
        subsystem: "com.local.StayAwake",
        category: "sleep-assertion"
    )

    private(set) var assertionID = IOPMAssertionID(kIOPMNullAssertionID)
    private(set) var activeMode: AwakeMode?

    var isActive: Bool {
        assertionID != IOPMAssertionID(kIOPMNullAssertionID)
    }

    func acquire(mode: AwakeMode) throws {
        guard !isActive else {
            if activeMode == mode {
                Self.logger.debug("Ignored duplicate request for a power assertion")
                return
            }
            throw SleepAssertionError.assertionAlreadyActive
        }

        var newAssertionID = IOPMAssertionID(kIOPMNullAssertionID)
        let assertionType: CFString
        let assertionName: CFString

        switch mode {
        case .display:
            assertionType = kIOPMAssertionTypeNoDisplaySleep as CFString
            assertionName = "StayAwake is keeping the display awake" as CFString
        case .system:
            assertionType = kIOPMAssertionTypePreventUserIdleSystemSleep as CFString
            assertionName = "StayAwake is keeping the Mac awake" as CFString
        }

        let result = IOPMAssertionCreateWithName(
            assertionType,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            assertionName,
            &newAssertionID
        )

        guard result == kIOReturnSuccess else {
            Self.logger.error(
                "Failed to create display-sleep assertion: \(SleepAssertionError.creationFailed(result).localizedDescription, privacy: .public)"
            )
            throw SleepAssertionError.creationFailed(result)
        }

        assertionID = newAssertionID
        activeMode = mode
        Self.logger.notice("Created power assertion \(newAssertionID, privacy: .public) for mode \(mode.rawValue, privacy: .public)")
    }

    func release() throws {
        guard isActive else { return }

        let activeAssertionID = assertionID
        let result = IOPMAssertionRelease(activeAssertionID)

        guard result == kIOReturnSuccess else {
            Self.logger.error(
                "Failed to release display-sleep assertion \(activeAssertionID, privacy: .public): \(SleepAssertionError.releaseFailed(result).localizedDescription, privacy: .public)"
            )
            throw SleepAssertionError.releaseFailed(result)
        }

        assertionID = IOPMAssertionID(kIOPMNullAssertionID)
        activeMode = nil
        Self.logger.notice("Released power assertion \(activeAssertionID, privacy: .public)")
    }

    deinit {
        guard isActive else { return }

        let activeAssertionID = assertionID
        let result = IOPMAssertionRelease(activeAssertionID)
        if result == kIOReturnSuccess {
            Self.logger.notice("Released display-sleep assertion during defensive cleanup")
        } else {
            Self.logger.error("Defensive display-sleep assertion cleanup failed")
        }
    }
}
