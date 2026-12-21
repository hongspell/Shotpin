import AppKit

/// Placement of the magnifier next to the pointer.
enum MagnifierLayout {
    /// Below-right of the pointer; flips to the other side near the display's edges.
    static func origin(cursor: CGPoint, size: CGSize, bounds: CGRect, offset: CGFloat = 18) -> CGPoint {
        var x = cursor.x + offset
        var y = cursor.y + offset
        if x + size.width > bounds.maxX { x = cursor.x - offset - size.width }
        if y + size.height > bounds.maxY { y = cursor.y - offset - size.height }
        return CGPoint(x: max(x, bounds.minX), y: max(y, bounds.minY))
    }
}

/// 8× loupe with a center crosshair, the pixel coordinate and its HEX color.
final class MagnifierView: NSView {
    static let sampleCount = 15
    static let zoom: CGFloat = 8
    private static let loupeSide = CGFloat(sampleCount) * zoom
    private static let infoHeight: CGFloat = 38
    static let viewSize = CGSize(width: loupeSide, height: loupeSide + infoHeight)

    private let image: CGImage
    private var pixel = (x: 0, y: 0)
    private(set) var color: PixelColor?

    init(image: CGImage) {
        self.image = image
        super.init(frame: CGRect(origin: .zero, size: Self.viewSize))
        wantsLayer = true
        layer?.cornerRadius = 4
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = CGColor(gray: 1, alpha: 0.8)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Centers the loupe on the pixel at (`x`, `y`) of the frozen frame (top-left origin).
    func show(pixelX x: Int, pixelY y: Int) {
        pixel = (x, y)
        color = PixelSampler.color(in: image, x: x, y: y)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let side = Self.loupeSide
        context.setFillColor(CGColor(gray: 0.1, alpha: 1))
        context.fill(bounds)

        // The sampled block, clipped to the image; areas outside the display stay dark.
        let half = Self.sampleCount / 2
        let wanted = CGRect(x: pixel.x - half, y: pixel.y - half, width: Self.sampleCount, height: Self.sampleCount)
        let available = wanted.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        if !available.isNull, let block = image.cropping(to: available) {
            let target = CGRect(x: (available.minX - wanted.minX) * Self.zoom,
                                y: (available.minY - wanted.minY) * Self.zoom,
                                width: available.width * Self.zoom, height: available.height * Self.zoom)
            context.saveGState()
            context.interpolationQuality = .none
            // Images draw bottom-up; flip around the target rect in this top-down view.
            context.translateBy(x: 0, y: target.minY + target.maxY)
            context.scaleBy(x: 1, y: -1)
            context.draw(block, in: target)
            context.restoreGState()
        }

        // Crosshair through the center pixel, with the pixel itself outlined.
        let center = CGFloat(half) * Self.zoom
        context.setFillColor(CGColor(srgbRed: 0, green: 0.48, blue: 1, alpha: 0.45))
        context.fill(CGRect(x: center, y: 0, width: Self.zoom, height: center))
        context.fill(CGRect(x: center, y: center + Self.zoom, width: Self.zoom, height: side - center - Self.zoom))
        context.fill(CGRect(x: 0, y: center, width: center, height: Self.zoom))
        context.fill(CGRect(x: center + Self.zoom, y: center, width: side - center - Self.zoom, height: Self.zoom))
        context.setStrokeColor(CGColor(gray: 1, alpha: 1))
        context.setLineWidth(1)
        context.stroke(CGRect(x: center, y: center, width: Self.zoom, height: Self.zoom).insetBy(dx: 0.5, dy: 0.5))

        drawInfo(in: context, top: side)
    }

    private func drawInfo(in context: CGContext, top: CGFloat) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: NSColor.white,
        ]
        ("(\(pixel.x), \(pixel.y))" as NSString).draw(at: CGPoint(x: 6, y: top + 4), withAttributes: attributes)
        guard let color else { return }
        let swatch = CGRect(x: 6, y: top + 21, width: 11, height: 11)
        context.setFillColor(CGColor(srgbRed: CGFloat(color.red) / 255, green: CGFloat(color.green) / 255,
                                     blue: CGFloat(color.blue) / 255, alpha: 1))
        context.fill(swatch)
        context.setStrokeColor(CGColor(gray: 1, alpha: 0.6))
        context.stroke(swatch)
        ("\(color.hex)  [C]" as NSString).draw(at: CGPoint(x: 23, y: top + 20), withAttributes: attributes)
    }
}
