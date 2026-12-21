import AppKit

/// The small floating window shown while a GIF is being transcoded.
final class GifProgressWindow: NSPanel {
    var onCancel: (() -> Void)?
    private let indicator = NSProgressIndicator()

    init() {
        super.init(contentRect: CGRect(x: 0, y: 0, width: 300, height: 92),
                   styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
        title = "Shotpin"
        level = .floating
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let label = NSTextField(labelWithString: L("gif.encoding"))
        indicator.isIndeterminate = false
        indicator.minValue = 0
        indicator.maxValue = 1
        indicator.controlSize = .small
        let cancel = NSButton(title: L("gif.cancel"), target: self, action: #selector(cancelClicked))
        cancel.controlSize = .small

        let row = NSStackView(views: [indicator, cancel])
        row.orientation = .horizontal
        row.spacing = 10
        let stack = NSStackView(views: [label, row])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            row.widthAnchor.constraint(equalToConstant: 268),
        ])
        contentView = content
    }

    var progress: Double {
        get { indicator.doubleValue }
        set { indicator.doubleValue = newValue }
    }

    func show() {
        center()
        orderFrontRegardless()
    }

    @objc private func cancelClicked() {
        onCancel?()
    }
}
