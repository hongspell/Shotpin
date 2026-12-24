import AppKit
import SwiftUI

/// Hosts `SettingsView` in a regular window (the app has no main window of its own).
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let loginItem = LoginItem()
    private let tabs = SettingsTabs()

    /// Shows the window, on the given tab if there is one.
    func show(tab: SettingsTabs.Tab? = nil) {
        if let tab { tabs.selected = tab }
        if window == nil {
            let hosting = NSHostingController(
                rootView: SettingsView(settings: .shared, loginItem: loginItem, tabs: tabs))
            let window = NSWindow(contentViewController: hosting)
            window.title = L("settings.windowTitle")
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        HotkeyStatus.shared.refresh()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
    }
}
