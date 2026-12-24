import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let coordinator = CaptureCoordinator()
    private var statusBar: StatusBarController?
    private let hotkeys = HotkeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        Notifier.shared.activate()
        let statusBar = StatusBarController(coordinator: coordinator)
        self.statusBar = statusBar
        coordinator.onStateChange = { [weak statusBar] state in
            statusBar?.update(for: state)
        }
        hotkeys.register { [weak self] action in
            self?.coordinator.perform(action)
        }

        HotkeyStatus.shared.refresh()
        if !HotkeyStatus.shared.taken.isEmpty {
            Log.app.info("Shortcuts held by another app: \(HotkeyStatus.shared.takenDescriptions.joined(separator: " "), privacy: .public)")
        }

        Log.app.info("Launched; screen recording access: \(PermissionManager.hasScreenAccess)")
        if PermissionManager.hasScreenAccess {
            // The first shareable-content query is slow; pay for it now, not on the first hotkey.
            Task.detached(priority: .utility) { await ScreenCapturer.prewarm() }
        } else {
            PermissionManager.requestScreenAccess()
            coordinator.showPermissionGuide()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
