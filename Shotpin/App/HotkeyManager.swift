import AppKit
@preconcurrency import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let captureScreenshot = Self("captureScreenshot", default: .init(.f1))
    static let pinClipboard = Self("pinClipboard", default: .init(.f3))
    static let recordGIF = Self("recordGIF", default: .init(.g, modifiers: [.option, .shift]))
    static let recordVideo = Self("recordVideo", default: .init(.v, modifiers: [.option, .shift]))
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
