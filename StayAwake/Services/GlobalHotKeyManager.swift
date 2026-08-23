import Carbon.HIToolbox
import OSLog

private let stayAwakeHotKeyHandler: EventHandlerUPP = { _, _, userData in
    guard let userData else { return OSStatus(eventNotHandledErr) }

    let manager = Unmanaged<GlobalHotKeyManager>
        .fromOpaque(userData)
        .takeUnretainedValue()

    DispatchQueue.main.async {
        manager.performAction()
    }

    return noErr
}

@MainActor
final class GlobalHotKeyManager {
    private static let logger = Logger(
        subsystem: "com.local.StayAwake",
        category: "global-hot-key"
    )

    private var eventHandler: EventHandlerRef?
    private var hotKey: EventHotKeyRef?
    private var action: (() -> Void)?

    func register(action: @escaping () -> Void) {
        unregister()
        self.action = action

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let handlerResult = InstallEventHandler(
            GetApplicationEventTarget(),
            stayAwakeHotKeyHandler,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )

        guard handlerResult == noErr else {
            Self.logger.error("Failed to install global hot-key handler: \(handlerResult, privacy: .public)")
            return
        }

        let identifier = EventHotKeyID(
            signature: OSType(0x53544157), // STAW
            id: 1
        )
        let modifiers = UInt32(cmdKey | optionKey)
        let registrationResult = RegisterEventHotKey(
            UInt32(kVK_ANSI_A),
            modifiers,
            identifier,
            GetApplicationEventTarget(),
            OptionBits(0),
            &hotKey
        )

        if registrationResult == noErr {
            Self.logger.notice("Registered global shortcut Option-Command-A")
        } else {
            Self.logger.error("Failed to register global shortcut: \(registrationResult, privacy: .public)")
            unregister()
        }
    }

    func unregister() {
        if let hotKey {
            UnregisterEventHotKey(hotKey)
            self.hotKey = nil
        }

        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }

        action = nil
    }

    fileprivate func performAction() {
        action?()
    }
}
