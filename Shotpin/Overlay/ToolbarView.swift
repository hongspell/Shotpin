import AppKit

/// One entry of a toolbar. `separator` entries draw a thin divider.
struct ToolbarItem {
    enum Kind {
        case button
        case separator
        /// Non-interactive text (e.g. the frame rate).
        case label
    }

    let id: String
    var kind: Kind = .button
    var symbol: String = ""
    var title: String = ""
    var tooltip: String = ""
    var isOn = false
    var isEnabled = true
    var tint: NSColor?

    static func separator() -> ToolbarItem {
        ToolbarItem(id: "separator", kind: .separator)
    }
}

/// A dark rounded strip of icon buttons shown next to the selection.
final class ToolbarView: NSView {
    /// Called with the item id and whether ⌥ was held.
    var onSelect: ((String, Bool) -> Void)?

    private var items: [ToolbarItem] = []
    private var buttons: [String: NSButton] = [:]
    private static let buttonSize: CGFloat = 28
    private static let padding: CGFloat = 6
    private static let spacing: CGFloat = 2

    init(items: [ToolbarItem]) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = CGColor(gray: 0.13, alpha: 0.95)
        layer?.cornerRadius = 8
        layer?.borderColor = CGColor(gray: 1, alpha: 0.15)
        layer?.borderWidth = 1
        setItems(items)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Clicks on the strip itself must not fall through to the overlay.
    override func mouseDown(with event: NSEvent) {}

    func setItems(_ newItems: [ToolbarItem]) {
        items = newItems
        subviews.forEach { $0.removeFromSuperview() }
        buttons.removeAll()
        var x = Self.padding
        for item in items {
            switch item.kind {
            case .separator:
                let line = NSView(frame: CGRect(x: x + 3, y: Self.padding + 5, width: 1, height: Self.buttonSize - 10))
                line.wantsLayer = true
                line.layer?.backgroundColor = CGColor(gray: 1, alpha: 0.2)
                addSubview(line)
                x += 7 + Self.spacing
            case .label:
                let label = NSTextField(labelWithString: item.title)
                label.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
                label.textColor = NSColor(white: 1, alpha: 0.7)
                label.sizeToFit()
                label.frame.origin = CGPoint(x: x + 4, y: Self.padding + (Self.buttonSize - label.frame.height) / 2)
                addSubview(label)
                x += label.frame.width + 8 + Self.spacing
            case .button:
                let button = makeButton(item)
                button.frame.origin = CGPoint(x: x, y: Self.padding)
                addSubview(button)
                buttons[item.id] = button
                x += button.frame.width + Self.spacing
            }
        }
        setFrameSize(CGSize(width: x - Self.spacing + Self.padding, height: Self.buttonSize + Self.padding * 2))
    }

    /// Updates the toggle / enabled state of one button without rebuilding the strip.
    func update(_ id: String, isOn: Bool? = nil, isEnabled: Bool? = nil) {
        guard let index = items.firstIndex(where: { $0.id == id }), let button = buttons[id] else { return }
        if let isOn { items[index].isOn = isOn }
        if let isEnabled { items[index].isEnabled = isEnabled }
        style(button, with: items[index])
    }

    private func makeButton(_ item: ToolbarItem) -> NSButton {
        let button = NSButton(frame: CGRect(x: 0, y: 0, width: Self.buttonSize, height: Self.buttonSize))
        button.isBordered = false
        button.bezelStyle = .regularSquare
        button.identifier = NSUserInterfaceItemIdentifier(item.id)
        button.target = self
        button.action = #selector(buttonClicked(_:))
        button.toolTip = item.tooltip
        button.wantsLayer = true
        button.layer?.cornerRadius = 5
        button.setAccessibilityLabel(item.tooltip)
        if !item.symbol.isEmpty {
            let configuration = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            button.image = NSImage(systemSymbolName: item.symbol, accessibilityDescription: item.tooltip)?
                .withSymbolConfiguration(configuration)
            button.imagePosition = item.title.isEmpty ? .imageOnly : .imageLeading
        }
        if !item.title.isEmpty {
            button.attributedTitle = NSAttributedString(string: item.title, attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: NSColor.white,
            ])
            button.sizeToFit()
            button.frame.size = CGSize(width: button.frame.width + 12, height: Self.buttonSize)
        }
        style(button, with: item)
        return button
    }

    private func style(_ button: NSButton, with item: ToolbarItem) {
        button.isEnabled = item.isEnabled
        button.contentTintColor = item.tint ?? .white
        button.layer?.backgroundColor = item.isOn
            ? CGColor(srgbRed: 0, green: 0.48, blue: 1, alpha: 0.9)
            : CGColor(gray: 0, alpha: 0)
        button.alphaValue = item.isEnabled ? 1 : 0.35
    }

    @objc private func buttonClicked(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue else { return }
        let option = NSApp.currentEvent?.modifierFlags.contains(.option) ?? false
        onSelect?(id, option)
    }
}
