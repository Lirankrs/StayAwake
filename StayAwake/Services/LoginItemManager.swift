import Foundation
import OSLog
import ServiceManagement

enum LoginItemError: LocalizedError {
    case approvalRequired
    case registrationFailed(String)
    case unregistrationFailed(String)

    var errorDescription: String? {
        switch self {
        case .approvalRequired:
            return L10n.text("error.login.approval")
        case .registrationFailed(let reason):
            return L10n.format("error.login.enable", reason)
        case .unregistrationFailed(let reason):
            return L10n.format("error.login.disable", reason)
        }
    }
}

@MainActor
final class LoginItemManager {
    private static let logger = Logger(
        subsystem: "com.local.StayAwake",
        category: "login-item"
    )

    var status: SMAppService.Status {
        SMAppService.mainApp.status
    }

    var isEnabled: Bool {
        status == .enabled
    }

    var isRegistered: Bool {
        status == .enabled || status == .requiresApproval
    }

    func setEnabled(_ shouldEnable: Bool) throws {
        if shouldEnable {
            try enable()
        } else {
            try disable()
        }
    }

    private func enable() throws {
        switch status {
        case .enabled:
            return
        case .requiresApproval:
            throw LoginItemError.approvalRequired
        case .notRegistered, .notFound:
            break
        @unknown default:
            break
        }

        do {
            try SMAppService.mainApp.register()
            Self.logger.notice("Registered Launch at Login")
        } catch {
            Self.logger.error("Launch at Login registration failed: \(error.localizedDescription, privacy: .public)")
            throw LoginItemError.registrationFailed(error.localizedDescription)
        }

        if status == .requiresApproval {
            Self.logger.notice("Launch at Login requires user approval")
            throw LoginItemError.approvalRequired
        }
    }

    private func disable() throws {
        guard isRegistered else { return }

        do {
            try SMAppService.mainApp.unregister()
            Self.logger.notice("Unregistered Launch at Login")
        } catch {
            Self.logger.error("Launch at Login unregistration failed: \(error.localizedDescription, privacy: .public)")
            throw LoginItemError.unregistrationFailed(error.localizedDescription)
        }
    }
}
