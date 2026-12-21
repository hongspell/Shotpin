import AppKit

/// The window that explains the Screen Recording permission and how to grant it.
@MainActor
final class PermissionGuideController: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    func show() {
        if window == nil {
            window = makeWindow()
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 460, height: 300),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = L("permission.windowTitle")
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.level = .floating

        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: "rectangle.dashed.badge.record", accessibilityDescription: nil)
        icon.symbolConfiguration = .init(pointSize: 36, weight: .regular)
        icon.contentTintColor = .controlAccentColor

        let title = NSTextField(labelWithString: L("permission.title"))
        title.font = .systemFont(ofSize: 17, weight: .semibold)

        let body = NSTextField(wrappingLabelWithString: L("permission.body"))
        let steps = NSTextField(wrappingLabelWithString: L("permission.relaunchHint"))
        let note = NSTextField(wrappingLabelWithString: L("permission.hotkeyNote"))
        note.textColor = .secondaryLabelColor
        note.font = .systemFont(ofSize: 11)

        let openButton = NSButton(title: L("permission.openSettings"), target: self,
                                  action: #selector(openSettings))
        openButton.keyEquivalent = "\r"
        let relaunchButton = NSButton(title: L("permission.relaunch"), target: self,
                                      action: #selector(relaunch))
        let buttons = NSStackView(views: [relaunchButton, openButton])
        buttons.orientation = .horizontal

        let stack = NSStackView(views: [icon, title, body, steps, note, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 20, right: 24)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setHuggingPriority(.defaultLow, for: .horizontal)

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            content.widthAnchor.constraint(equalToConstant: 460),
            buttons.trailingAnchor.constraint(equalTo: stack.trailingAnchor, constant: -24),
        ])
        window.contentView = content
        return window
    }

    @objc private func openSettings() {
        PermissionManager.openScreenRecordingSettings()
    }

    @objc private func relaunch() {
        PermissionManager.relaunch()
    }
}
