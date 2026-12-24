#if DEBUG
import AppKit
import ScreenCaptureKit
import SwiftUI

/// Debug-only: captures the app's own windows and menus for the user guide. Only Shotpin's
/// windows are captured (never the desktop), with untouched default settings and a fake history.
///
///     open -n build/Shotpin.app --args --demo-windows <output dir> <dir with result.png> \
///         -AppleLanguages "(zh-Hans)"
@MainActor
enum DemoWindows {
    static var arguments: (output: URL, assets: URL)? {
        let all = CommandLine.arguments
        guard let index = all.firstIndex(of: "--demo-windows"), index + 2 < all.count else { return nil }
        return (URL(fileURLWithPath: all[index + 1], isDirectory: true),
                URL(fileURLWithPath: all[index + 2], isDirectory: true))
    }

    static func run(output: URL, assets: URL) async {
        var report: [String] = []
        defer {
            try? report.joined(separator: "\n").write(to: output.appendingPathComponent("report.txt"),
                                                      atomically: true, encoding: .utf8)
            NSApp.terminate(nil)
        }
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        guard PermissionManager.hasScreenAccess else {
            report.append("no screen access")
            return
        }
        // A locked screen has nothing to capture, and every capture would fail one by one.
        guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true),
              !content.displays.isEmpty else {
            report.append("no display to capture (is the screen locked?)")
            return
        }
        NSApp.activate(ignoringOtherApps: true)

        // Settings with pristine defaults, so no personal paths or choices show up.
        let suite = "io.github.hongspell.shotpin.demo"
        UserDefaults().removePersistentDomain(forName: suite)
        let settings = Settings(defaults: UserDefaults(suiteName: suite) ?? .standard)
        let tabs = SettingsTabs()
        let hosting = NSHostingController(
            rootView: SettingsView(settings: settings, loginItem: LoginItem(), tabs: tabs))
        let settingsWindow = NSWindow(contentViewController: hosting)
        settingsWindow.title = L("settings.windowTitle")
        settingsWindow.styleMask = [.titled, .closable]
        settingsWindow.isReleasedWhenClosed = false
        settingsWindow.center()
        settingsWindow.makeKeyAndOrderFront(nil)
        HotkeyStatus.shared.refresh()
        for (tab, file) in [(SettingsTabs.Tab.general, "settings.png"), (.shortcuts, "settings-shortcuts.png")] {
            tabs.selected = tab
            try? await Task.sleep(for: .milliseconds(900))
            let saved = await capture(windowID: CGWindowID(settingsWindow.windowNumber),
                                      to: output.appendingPathComponent(file))
            report.append("\(file)=\(saved)")
        }
        settingsWindow.close()

        // The permission guide.
        let guide = PermissionGuideController()
        guide.show()
        try? await Task.sleep(for: .milliseconds(900))
        if let window = NSApp.windows.first(where: { $0.isVisible && $0.title == L("permission.windowTitle") }) {
            report.append("permission=\(await capture(windowID: CGWindowID(window.windowNumber), to: output.appendingPathComponent("permission.png")))")
            window.close()
        }

        // The menu bar menu and its History submenu, with a throwaway history.
        let store = HistoryStore(directory: output.appendingPathComponent("history", isDirectory: true))
        store.clear()
        let coordinator = CaptureCoordinator(history: store)
        let statusBar = StatusBarController(coordinator: coordinator)
        for name in ["recording.mp4", "recording.gif"] {
            let url = output.appendingPathComponent(name)
            try? Data().write(to: url)
            coordinator.rememberRecording(url, kind: name.hasSuffix("gif") ? .gif : .video)
        }
        for name in ["select.png", "result.png"] {
            if let source = CGImageSourceCreateWithURL(assets.appendingPathComponent(name) as CFURL, nil),
               let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                await store.addScreenshot(CapturedImage(image: image, scale: 2), limit: 50)
            }
        }
        statusBar.showsConflictWarning = false
        report.append("menu=\(popUpAndCapture(statusBar.menu, to: output.appendingPathComponent("menu.png")))")
        statusBar.showsConflictWarning = true
        if !HotkeyStatus.shared.taken.isEmpty {
            let saved = popUpAndCapture(statusBar.menu, to: output.appendingPathComponent("menu-conflict.png"))
            report.append("menu-conflict=\(saved)")
        }
        if let history = statusBar.menu.items.compactMap(\.submenu).first {
            report.append("history=\(popUpAndCapture(history, to: output.appendingPathComponent("menu-history.png")))")
        }
        store.clear()
        try? FileManager.default.removeItem(at: store.directory)
        for name in ["recording.mp4", "recording.gif"] {
            try? FileManager.default.removeItem(at: output.appendingPathComponent(name))
        }
        report.append("done")
    }

    // MARK: Capturing

    private static var trackedMenu: NSMenu?

    /// Menu tracking blocks the main thread, so the capture runs elsewhere and a timer that
    /// keeps firing during tracking closes the menu once the capture is done.
    private static func popUpAndCapture(_ menu: NSMenu, to url: URL) -> Bool {
        let saved = Flag()
        let finished = Flag()
        let pid = ProcessInfo.processInfo.processIdentifier
        trackedMenu = menu
        let start = Timer(timeInterval: 1.0, repeats: false) { _ in
            Task.detached {
                saved.set(await captureFrontMenu(pid: pid, to: url))
                finished.set(true)
            }
        }
        let poll = Timer(timeInterval: 0.1, repeats: true) { timer in
            guard finished.value else { return }
            timer.invalidate()
            MainActor.assumeIsolated { trackedMenu?.cancelTrackingWithoutAnimation() }
        }
        RunLoop.main.add(start, forMode: .common)
        RunLoop.main.add(poll, forMode: .common)
        let screen = NSScreen.main?.frame ?? .zero
        menu.popUp(positioning: nil, at: CGPoint(x: screen.midX - 150, y: screen.midY + 220), in: nil)
        trackedMenu = nil
        return saved.value
    }

    private nonisolated static func captureFrontMenu(pid: pid_t, to url: URL) async -> Bool {
        // The menu window can take a moment to show up in the shareable content.
        for _ in 0..<20 {
            if let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true),
               let window = content.windows
                .filter({ $0.owningApplication?.processID == pid && $0.windowLayer > 0 && $0.frame.height > 60 })
                .max(by: { $0.windowLayer < $1.windowLayer }),
               await capture(window, to: url) {
                return true
            }
            try? await Task.sleep(for: .milliseconds(300))
        }
        return false
    }

    private nonisolated static func capture(windowID: CGWindowID, to url: URL) async -> Bool {
        guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true),
              let window = content.windows.first(where: { $0.windowID == windowID }) else { return false }
        return await capture(window, to: url)
    }

    private nonisolated static func capture(_ window: SCWindow, to url: URL) async -> Bool {
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let configuration = SCStreamConfiguration()
        let scale = CGFloat(filter.pointPixelScale)
        configuration.width = Int(filter.contentRect.width * scale)
        configuration.height = Int(filter.contentRect.height * scale)
        configuration.showsCursor = false
        configuration.backgroundColor = .clear
        do {
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter,
                                                                   configuration: configuration)
            try FileSaver.savePNG(CapturedImage(image: image, scale: scale), to: url)
            return true
        } catch {
            Log.app.error("Demo capture failed: \(String(describing: error), privacy: .public)")
            return false
        }
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var stored = false
    var value: Bool { lock.withLock { stored } }
    func set(_ newValue: Bool) { lock.withLock { stored = newValue } }
}
#endif
