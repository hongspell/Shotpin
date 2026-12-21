import AppKit

/// The secondary bar under the toolbar: six preset colors and three thickness levels.
final class StyleBarView: NSView {
    var onChange: ((AnnotationStyle) -> Void)?
    var style = AnnotationStyle() {
        didSet { if style != oldValue { needsDisplay = true } }
    }

    private static let cell: CGFloat = 24
    private static let padding: CGFloat = 6
    private static let gap: CGFloat = 10

    init() {
        let count = CGFloat(RGBAColor.presets.count + AnnotationStyle.levels.count)
        super.init(frame: CGRect(x: 0, y: 0, width: Self.padding * 2 + count * Self.cell + Self.gap,
                                 height: Self.cell + Self.padding * 2))
        wantsLayer = true
        layer?.backgroundColor = CGColor(gray: 0.13, alpha: 0.95)
        layer?.cornerRadius = 8
        layer?.borderColor = CGColor(gray: 1, alpha: 0.15)
        layer?.borderWidth = 1
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func colorCell(_ index: Int) -> CGRect {
        CGRect(x: Self.padding + CGFloat(index) * Self.cell, y: Self.padding, width: Self.cell, height: Self.cell)
    }

    private func levelCell(_ level: Int) -> CGRect {
        let x = Self.padding + CGFloat(RGBAColor.presets.count) * Self.cell + Self.gap
            + CGFloat(level - 1) * Self.cell
        return CGRect(x: x, y: Self.padding, width: Self.cell, height: Self.cell)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        for (index, color) in RGBAColor.presets.enumerated() {
            let cell = colorCell(index)
            if color == style.color {
                context.setFillColor(CGColor(gray: 1, alpha: 0.25))
                context.addPath(CGPath(roundedRect: cell.insetBy(dx: 1, dy: 1), cornerWidth: 5, cornerHeight: 5,
                                       transform: nil))
                context.fillPath()
            }
            let swatch = cell.insetBy(dx: 5, dy: 5)
            context.setFillColor(color.cgColor)
            context.fillEllipse(in: swatch)
            context.setStrokeColor(CGColor(gray: 1, alpha: 0.5))
            context.setLineWidth(1)
            context.strokeEllipse(in: swatch)
        }
        for level in AnnotationStyle.levels {
            let cell = levelCell(level)
            if level == style.level {
                context.setFillColor(CGColor(srgbRed: 0, green: 0.48, blue: 1, alpha: 0.9))
                context.addPath(CGPath(roundedRect: cell.insetBy(dx: 1, dy: 1), cornerWidth: 5, cornerHeight: 5,
                                       transform: nil))
                context.fillPath()
            }
            let diameter = CGFloat(level) * 3 + 2
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fillEllipse(in: CGRect(x: cell.midX - diameter / 2, y: cell.midY - diameter / 2,
                                           width: diameter, height: diameter))
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        var updated = style
        if let index = RGBAColor.presets.indices.first(where: { colorCell($0).contains(point) }) {
            updated.color = RGBAColor.presets[index]
        } else if let level = AnnotationStyle.levels.first(where: { levelCell($0).contains(point) }) {
            updated.level = level
        } else {
            return
        }
        style = updated
        onChange?(updated)
    }
}
