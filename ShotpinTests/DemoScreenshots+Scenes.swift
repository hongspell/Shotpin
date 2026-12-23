import AppKit
import Testing
@testable import Shotpin

/// Scenes that are not the overlay itself: a pin and a recording in progress.
extension DemoScreenshots {
    /// The toolbar (and style bar) frame with some of the desktop around it, in points.
    static func bars(of controller: OverlayController) throws -> CGRect {
        var frame = try #require(controller.toolbar).frame
        if let style = controller.styleBar, !style.isHidden { frame = frame.union(style.frame) }
        return frame.insetBy(dx: -14, dy: -12).intersection(CGRect(origin: .zero, size: size))
    }

    /// A y-down, point-sized context over a copy of the desktop at 1x.
    static func canvas(over desktop: CGImage) throws -> CGContext {
        let context = try #require(bitmap(scale: 1))
        context.interpolationQuality = .high
        context.draw(desktop, in: CGRect(x: 0, y: 0, width: context.width, height: context.height))
        context.translateBy(x: 0, y: CGFloat(context.height))
        context.scaleBy(x: 1, y: -1)
        return context
    }

    /// Draws `image` upright into a y-down context.
    static func draw(_ image: CGImage, in rect: CGRect, of context: CGContext) {
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
        context.restoreGState()
    }

    static func render(_ view: NSView) throws -> CGImage {
        view.layoutSubtreeIfNeeded()
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width * scale),
            pixelsHigh: Int(view.bounds.height * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        rep.size = view.bounds.size
        view.cacheDisplay(in: view.bounds, to: rep)
        return try #require(rep.cgImage)
    }

    /// A pin is the captured image with a hairline border and the window shadow.
    static func savePinned(_ captured: CapturedImage, over desktop: CGImage, to url: URL) throws {
        let context = try canvas(over: desktop)
        let size = CGSize(width: captured.pointSize.width * 0.75, height: captured.pointSize.height * 0.75)
        let rect = CGRect(x: 760, y: 150, width: size.width, height: size.height)
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: CGColor(gray: 0, alpha: 0.5))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(rect)
        context.restoreGState()
        draw(captured.image, in: rect, of: context)
        context.setStrokeColor(CGColor(gray: 1, alpha: 0.6))
        context.setLineWidth(1)
        context.stroke(rect.insetBy(dx: 0.5, dy: 0.5))
        try write(try #require(context.makeImage()), to: url)
    }

    /// The dashed frame and the HUD, taken from their real windows' content views.
    static func saveRecording(over desktop: CGImage, to url: URL) throws {
        let context = try canvas(over: desktop)
        let bounds = CGRect(origin: .zero, size: size)
        // Windows use AppKit coordinates (y up); the canvas is y down.
        func flipped(_ frame: CGRect) -> CGRect {
            CGRect(x: frame.minX, y: size.height - frame.maxY, width: frame.width, height: frame.height)
        }
        let screenRect = flipped(chart)
        let frame = RecordFrameWindow(around: screenRect)
        let hud = RecordHUD(below: screenRect, on: bounds)
        defer {
            frame.close()
            hud.close()
        }
        if let content = frame.contentView {
            draw(try render(content), in: flipped(frame.frame), of: context)
        }
        if let content = hud.contentView {
            let rect = flipped(hud.frame)
            // The HUD's rounded background is a layer property, which offscreen caching skips.
            context.setFillColor(CGColor(gray: 0.13, alpha: 0.95))
            context.addPath(CGPath(roundedRect: rect, cornerWidth: 8, cornerHeight: 8, transform: nil))
            context.fillPath()
            context.setFillColor(CGColor(srgbRed: 1, green: 0.23, blue: 0.19, alpha: 1))
            context.fillEllipse(in: CGRect(x: rect.minX + 12, y: rect.minY + 10, width: 10, height: 10))
            draw(try render(content), in: rect, of: context)
        }
        try write(try #require(context.makeImage()), to: url)
    }
}
