import AppKit
@preconcurrency import KeyboardShortcuts

/// The menu bar icon and its menu. Turns into a stop button while recording.
@MainActor
final class StatusBarController: NSObject {
    private let statusItem: NSStatusItem
    let menu = NSMenu()
    unowned let coordinator: CaptureCoordinator

    init(coordinator: CaptureCoordinator) {
        self.coordinator = coordinator
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        buildMenu()
        update(for: .idle)
    }

    func update(for state: CaptureState) {
        guard let button = statusItem.button else { return }
        if case .recording = state {
            let image = NSImage(systemSymbolName: "stop.circle.fill", accessibilityDescription: L("menu.stopRecording"))
            image?.isTemplate = false
            button.image = image?.withSymbolConfiguration(.init(paletteColors: [.systemRed]))
            button.toolTip = L("menu.stopRecording")
            statusItem.menu = nil
            button.target = self
            button.action = #selector(stopRecording)
        } else {
            let image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "Shotpin")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Shotpin"
            button.action = nil
            statusItem.menu = menu
        }
    }

    private func buildMenu() {
        addItem("menu.screenshot", #selector(captureScreenshot), shortcut: .captureScreenshot)
        addItem("menu.pin", #selector(pinClipboard), shortcut: .pinClipboard)
        addItem("menu.recordGIF", #selector(recordGIF), shortcut: .recordGIF)
        addItem("menu.recordVideo", #selector(recordVideo), shortcut: .recordVideo)
        menu.addItem(.separator())
        menu.addItem(makeHistoryItem())
        addItem("menu.openSaveFolder", #selector(openSaveFolder))
        addItem("menu.openRecordingFolder", #selector(openRecordingFolder))
        addItem("menu.closeAllPins", #selector(closeAllPins))
        menu.addItem(.separator())
        addItem("menu.settings", #selector(openSettings), key: ",")
        addItem("menu.quit", #selector(quit), key: "q")
    }

    private func addItem(_ titleKey: String, _ action: Selector, key: String = "",
                         shortcut: KeyboardShortcuts.Name? = nil) {
        let item = NSMenuItem(title: L(titleKey), action: action, keyEquivalent: key)
        item.target = self
        if let shortcut {
            item.setShortcut(for: shortcut)
        }
        menu.addItem(item)
    }

    @objc private func captureScreenshot() { coordinator.perform(.screenshot) }
    @objc private func pinClipboard() { coordinator.perform(.pinClipboard) }
    @objc private func recordGIF() { coordinator.perform(.recordGIF) }
    @objc private func recordVideo() { coordinator.perform(.recordVideo) }
    @objc private func stopRecording() { coordinator.stopRecording() }
    @objc private func openSaveFolder() { coordinator.openSaveFolder(recordings: false) }
    @objc private func openRecordingFolder() { coordinator.openSaveFolder(recordings: true) }
    @objc private func closeAllPins() { coordinator.closeAllPins() }
    @objc private func openSettings() { coordinator.openSettings() }
    @objc private func quit() { NSApp.terminate(nil) }
}
