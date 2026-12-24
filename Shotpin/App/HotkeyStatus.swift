import AppKit
import Carbon.HIToolbox
@preconcurrency import KeyboardShortcuts

/// Pure rules about how a shortcut has to be pressed on a Mac keyboard.
enum HotkeyHint {
    static let functionKeyCodes: Set<Int> = [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
    ]

    /// The top row sends brightness, volume and so on unless the user switched it to standard
    /// function keys, so an F key shortcut is really "fn + F key" on most Macs.
    static func needsFn(keyCode: Int, standardFunctionKeys: Bool) -> Bool {
        functionKeyCodes.contains(keyCode) && !standardFunctionKeys
    }

    /// What to tell the user to press, e.g. "fn + F1" or "⌥G".
    static func keysToPress(_ description: String, needsFn: Bool) -> String {
        needsFn ? "fn + \(description)" : description
    }
}

/// What stands between the user and each global shortcut: another app that holds it, or an
/// extra fn key. Published so the settings window and the menu can say so.
@MainActor
final class HotkeyStatus: ObservableObject {
    static let shared = HotkeyStatus()

    static let names: [KeyboardShortcuts.Name] = [.captureScreenshot, .pinClipboard, .recordGIF, .recordVideo]

    /// Raw names of the shortcuts another app has claimed for itself.
    @Published private(set) var taken: Set<String> = []
    /// Raw name → the keys to press, for shortcuts that need fn on this Mac.
    @Published private(set) var fnHints: [String: String] = [:]

    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: Notification.Name("KeyboardShortcuts_shortcutByNameDidChange"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    /// Descriptions ("F1") of the taken shortcuts, in menu order.
    var takenDescriptions: [String] {
        Self.names.filter { taken.contains($0.rawValue) }
            .compactMap { KeyboardShortcuts.getShortcut(for: $0)?.description }
    }

    func refresh() {
        var taken: Set<String> = []
        var fnHints: [String: String] = [:]
        let standard = Self.usesStandardFunctionKeys
        for name in Self.names {
            guard let shortcut = KeyboardShortcuts.getShortcut(for: name) else { continue }
            if Self.isTakenByAnotherApp(shortcut, name: name) {
                taken.insert(name.rawValue)
            }
            if HotkeyHint.needsFn(keyCode: shortcut.carbonKeyCode, standardFunctionKeys: standard) {
                fnHints[name.rawValue] = HotkeyHint.keysToPress(shortcut.description, needsFn: true)
            }
        }
        if taken != self.taken { self.taken = taken }
        if fnHints != self.fnHints { self.fnHints = fnHints }
    }

    /// System Settings › Keyboard › "Use F1, F2, etc. keys as standard function keys".
    static var usesStandardFunctionKeys: Bool {
        CFPreferencesCopyValue("com.apple.keyboard.fnState" as CFString, kCFPreferencesAnyApplication,
                               kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? Bool ?? false
    }

    /// Asks for the shortcut exclusively, which fails when another app already claimed it that
    /// way (Snipaste does for F1 and F3). Our own registration succeeds regardless, but the key
    /// press then goes to the other app and never arrives here. Apps that register the ordinary
    /// way cannot be detected.
    private static func isTakenByAnotherApp(_ shortcut: KeyboardShortcuts.Shortcut,
                                            name: KeyboardShortcuts.Name) -> Bool {
        KeyboardShortcuts.disable(name)
        defer { KeyboardShortcuts.enable(name) }
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(shortcut.carbonKeyCode), UInt32(shortcut.carbonModifiers),
            EventHotKeyID(signature: 0x5348_5450, id: UInt32(shortcut.carbonKeyCode)),
            GetEventDispatcherTarget(), OptionBits(kEventHotKeyExclusive), &reference)
        if let reference { UnregisterEventHotKey(reference) }
        return status == OSStatus(eventHotKeyExistsErr)
    }
}
