import AppKit
@preconcurrency import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    // Two-key defaults that need no fn and stay clear of Snipaste, which claims F1 and F3.
    static let captureScreenshot = Self("captureScreenshot", default: .init(.a, modifiers: [.option]))
    static let pinClipboard = Self("pinClipboard", default: .init(.s, modifiers: [.option]))
    static let recordGIF = Self("recordGIF", default: .init(.g, modifiers: [.option]))
    static let recordVideo = Self("recordVideo", default: .init(.v, modifiers: [.option]))
}

/// The four user-configurable global actions.
enum HotkeyAction: Sendable {
    case screenshot, pinClipboard, recordGIF, recordVideo
}

/// Registers the global hotkeys and forwards them as `HotkeyAction`s.
@MainActor
final class HotkeyManager {
    func register(_ handler: @escaping @MainActor (HotkeyAction) -> Void) {
        let bindings: [(KeyboardShortcuts.Name, HotkeyAction)] = [
            (.captureScreenshot, .screenshot),
            (.pinClipboard, .pinClipboard),
            (.recordGIF, .recordGIF),
            (.recordVideo, .recordVideo),
        ]
        for (name, action) in bindings {
            KeyboardShortcuts.onKeyDown(for: name) {
                // Carbon hotkey events are delivered on the main thread.
                MainActor.assumeIsolated { handler(action) }
            }
        }
    }
}
