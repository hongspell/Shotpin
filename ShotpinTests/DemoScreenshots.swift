import AppKit
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Shotpin

/// Renders the README screenshots from the real overlay views over a synthetic desktop,
/// so they never contain anyone's actual screen. Skipped unless a directory is given:
///
///     SHOTPIN_DEMO_DIR=docs/images scripts/test.sh
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["SHOTPIN_DEMO_DIR"] != nil))
struct DemoScreenshots {
    static let size = CGSize(width: 1440, height: 900)
    static let scale: CGFloat = 2
    static let notes = CGRect(x: 150, y: 120, width: 640, height: 520)
    /// `SHOTPIN_DEMO_LANG=zh-Hans` renders localized button titles in Chinese.
    static let language = ProcessInfo.processInfo.environment["SHOTPIN_DEMO_LANG"] ?? "en"
    static let chart = CGRect(x: 850, y: 330, width: 540, height: 420)

    final class Host: OverlayControllerDelegate {
        func overlayDidMakeSelection(_ overlay: OverlayController) { overlay.setPhase(.adjusting) }
        func overlay(_ overlay: OverlayController, didRequest action: OverlayAction) {}
    }

    @Test func renderAll() throws {
        let directory = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHOTPIN_DEMO_DIR"] ?? "",
                            isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        _ = NSApplication.shared
        let bounds = CGRect(origin: .zero, size: Self.size)
        let display = DisplayInfo(displayID: 1, frame: bounds, cgBounds: bounds, scale: Self.scale)
        let snapshot = DisplaySnapshot(display: display, image: try #require(Self.desktop()))
        let windows = [WindowInfo(frame: Self.chart, layer: 0, ownerPID: 2),
                       WindowInfo(frame: Self.notes, layer: 0, ownerPID: 1)]
        let options = RecordingOptions(systemAudio: true, microphone: false, microphoneAvailable: true, fps: 30)
        let host = Host()

        // 1. Hovering a window: highlight and magnifier.
        var (controller, view) = try Self.overlay(.screenshot, snapshot, windows, options, host)
        view.pointerMoved(to: CGPoint(x: Self.notes.minX + 374, y: Self.notes.minY + 364))
        try Self.save(view, to: directory.appendingPathComponent("select.png"))
        controller.close()

        // 2. Annotating a selection.
        (controller, view) = try Self.overlay(.screenshot, snapshot, windows, options, host)
        Self.select(Self.notes.insetBy(dx: -24, dy: -24), in: view, controller)
        controller.beginAnnotating(with: .rectangle)
        Self.annotate(controller.annotator)
        controller.beginAnnotating(with: .arrow)
        try Self.save(view, to: directory.appendingPathComponent("annotate.png"))
        try Self.save(view, to: directory.appendingPathComponent("toolbar.png"),
                      crop: Self.bars(of: controller))
        let capture = try #require(controller.capture())
        try Self.write(capture.image.image, to: directory.appendingPathComponent("result.png"))
        controller.close()

        // 3. Recording toolbar.
        (controller, view) = try Self.overlay(.video, snapshot, windows, options, host)
        Self.select(Self.chart, in: view, controller)
        try Self.localize(view)
        try Self.save(view, to: directory.appendingPathComponent("record.png"))
        try Self.save(view, to: directory.appendingPathComponent("record-toolbar.png"),
                      crop: Self.bars(of: controller))
        controller.close()

        // 4. A pinned screenshot and a recording in progress (composited from the real views).
        try Self.savePinned(capture.image, over: snapshot.image, to: directory.appendingPathComponent("pin.png"))
        try Self.saveRecording(over: snapshot.image, to: directory.appendingPathComponent("recording.png"))
    }

    // MARK: Driving the overlay

    static func overlay(_ mode: CaptureMode, _ snapshot: DisplaySnapshot, _ windows: [WindowInfo],
                                _ options: RecordingOptions,
                                _ host: Host) throws -> (OverlayController, OverlayView) {
        let before = Set(NSApplication.shared.windows.map(ObjectIdentifier.init))
        let controller = OverlayController(mode: mode, snapshots: [snapshot], selectableWindows: windows,
                                           recordingOptions: options)
        controller.delegate = host
        let window = NSApplication.shared.windows
            .first { !before.contains(ObjectIdentifier($0)) && $0 is OverlayWindow } as? OverlayWindow
        return (controller, try #require(window).overlayView)
    }

    static func select(_ rect: CGRect, in view: OverlayView, _ controller: OverlayController) {
        controller.overlayViewWillBeginSelection(view)
        view.updateSelection { $0.set(rect) }
        controller.overlayViewDidMakeSelection(view)
    }

    static func annotate(_ annotator: AnnotationController) {
        let origin = notes.origin
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x, y: origin.y + y) }
        func drag(_ tool: AnnotationTool, color: Int, from start: CGPoint, via: [CGPoint] = [], to end: CGPoint) {
            annotator.selectTool(tool)
            annotator.setStyle(AnnotationStyle(color: RGBAColor.presets[color], level: 2))
            _ = annotator.mouseDown(at: start)
            for step in via { annotator.mouseDragged(to: step, constrained: false) }
            annotator.mouseDragged(to: end, constrained: false)
            annotator.mouseUp()
            _ = annotator.deselect()
        }
        drag(.rectangle, color: 0, from: point(28, 96), to: point(330, 150))
        drag(.arrow, color: 0, from: point(470, 70), to: point(340, 118))
        drag(.mosaic, color: 0, from: point(96, 238), to: point(330, 262))
        drag(.ellipse, color: 2, from: point(420, 330), to: point(600, 420))
        let wave = stride(from: CGFloat(0), through: 200, by: 8).map { point(40 + $0, 470 + sin($0 / 14) * 7) }
        drag(.pen, color: 3, from: wave[0], via: Array(wave.dropFirst().dropLast()), to: wave[wave.count - 1])
        annotator.selectTool(.counter)
        annotator.setStyle(AnnotationStyle(color: RGBAColor.presets[0], level: 2))
        for y in [CGFloat(180), 214] {
            _ = annotator.mouseDown(at: point(12, y))
            annotator.mouseUp()
            _ = annotator.deselect()
        }
        annotator.selectTool(.text)
        annotator.addText("Ship it!", at: point(480, 44))
        _ = annotator.deselect()
    }

    /// The test bundle has no string tables, so button titles show their keys; fill in the English text.
    static func localize(_ view: NSView) throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Shotpin/Resources/Localizable.xcstrings")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let strings = json?["strings"] as? [String: [String: Any]] ?? [:]
        func english(_ key: String) -> String? {
            let localizations = strings[key]?["localizations"] as? [String: [String: Any]]
            return (localizations?[language]?["stringUnit"] as? [String: Any])?["value"] as? String
        }
        func visit(_ view: NSView) {
            if let button = view as? NSButton, let text = english(button.title), button.title.count > 0 {
                let attributes = button.attributedTitle.attributes(at: 0, effectiveRange: nil)
                button.attributedTitle = NSAttributedString(string: text, attributes: attributes)
            }
            view.subviews.forEach(visit)
        }
        visit(view)
    }

    // MARK: Rendering

    /// - Parameter crop: a region in points; rendered at full resolution instead of the whole desktop at 1x.
    static func save(_ view: OverlayView, to url: URL, crop: CGRect? = nil) throws {
        view.layoutSubtreeIfNeeded()
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        rep.size = size
        view.cacheDisplay(in: view.bounds, to: rep)
        let context = try #require(bitmap(scale: crop == nil ? 1 : scale))
        context.interpolationQuality = .high
        let full = CGRect(x: 0, y: 0, width: context.width, height: context.height)
        context.draw(view.snapshot.image, in: full)
        context.draw(try #require(rep.cgImage), in: full)
        var image = try #require(context.makeImage())
        if let crop {
            image = try #require(image.cropping(to: CGRect(
                x: crop.minX * scale, y: crop.minY * scale, width: crop.width * scale, height: crop.height * scale)))
        }
        try write(image, to: url)
    }

    static func write(_ image: CGImage, to url: URL) throws {
        let destination = try #require(CGImageDestinationCreateWithURL(
            url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
    }

    static func bitmap(scale: CGFloat = scale) -> CGContext? {
        CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                  bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)
                    ?? CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    // MARK: Synthetic desktop

    static func desktop() -> CGImage? {
        guard let context = bitmap() else { return nil }
        context.translateBy(x: 0, y: CGFloat(context.height))
        context.scaleBy(x: scale, y: -scale)
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        defer { NSGraphicsContext.current = previous }

        let bounds = CGRect(origin: .zero, size: size)
        NSGradient(colors: [NSColor(srgbRed: 0.16, green: 0.22, blue: 0.48, alpha: 1),
                            NSColor(srgbRed: 0.55, green: 0.30, blue: 0.62, alpha: 1),
                            NSColor(srgbRed: 0.98, green: 0.62, blue: 0.42, alpha: 1)])?
            .draw(in: bounds, angle: 60)
        fill(CGRect(x: 0, y: 0, width: size.width, height: 26), NSColor(white: 1, alpha: 0.82))
        text("Notes    File    Edit    View    Window    Help", at: CGPoint(x: 44, y: 5), size: 13, weight: .medium)
        text("Mon 9:41", at: CGPoint(x: size.width - 80, y: 5), size: 13, weight: .medium)

        drawNotes()
        drawChart()

        let dock = CGRect(x: size.width / 2 - 230, y: size.height - 78, width: 460, height: 66)
        fill(dock, NSColor(white: 1, alpha: 0.35), radius: 18)
        let icons: [NSColor] = [.systemBlue, .systemGreen, .systemOrange, .systemPink, .systemPurple, .systemTeal,
                                .systemYellow]
        for (index, color) in icons.enumerated() {
            fill(CGRect(x: dock.minX + 18 + CGFloat(index) * 62, y: dock.minY + 9, width: 48, height: 48),
                 color, radius: 11)
        }
        return context.makeImage()
    }

    static func drawWindow(_ frame: CGRect, title: String, background: NSColor) {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor(white: 0, alpha: 0.45)
        shadow.shadowBlurRadius = 30
        shadow.shadowOffset = CGSize(width: 0, height: -12)
        NSGraphicsContext.saveGraphicsState()
        shadow.set()
        fill(frame, background, radius: 10)
        NSGraphicsContext.restoreGraphicsState()
        for (index, color) in [NSColor.systemRed, .systemYellow, .systemGreen].enumerated() {
            color.setFill()
            NSBezierPath(ovalIn: CGRect(x: frame.minX + 14 + CGFloat(index) * 20, y: frame.minY + 13,
                                        width: 12, height: 12)).fill()
        }
        text(title, at: CGPoint(x: frame.midX - 50, y: frame.minY + 10), size: 13, weight: .semibold,
             color: NSColor(white: 0.5, alpha: 1))
        fill(CGRect(x: frame.minX, y: frame.minY + 38, width: frame.width, height: 1), NSColor(white: 0, alpha: 0.1))
    }

    static func drawNotes() {
        let frame = notes
        drawWindow(frame, title: "Release notes", background: NSColor(white: 0.99, alpha: 1))
        let x = frame.minX + 36
        text("Shotpin 0.1", at: CGPoint(x: x, y: frame.minY + 56), size: 26, weight: .bold)
        text("Freeze, select, annotate, pin.", at: CGPoint(x: x, y: frame.minY + 110), size: 20, weight: .medium)
        let lines = ["Window detection while hovering", "Pixel magnifier with color readout",
                     "Token: sk-demo-4f8a-21c9-not-real", "Seven annotation tools, undo and redo",
                     "Video and GIF recording"]
        for (index, line) in lines.enumerated() {
            text(line, at: CGPoint(x: x, y: frame.minY + 172 + CGFloat(index) * 34), size: 16,
                 color: NSColor(white: 0.25, alpha: 1))
        }
        for row in 0..<3 {
            fill(CGRect(x: x, y: frame.minY + 356 + CGFloat(row) * 26, width: 340 - CGFloat(row) * 60, height: 12),
                 NSColor(white: 0.88, alpha: 1), radius: 6)
        }
        fill(CGRect(x: frame.minX + 440, y: frame.minY + 346, width: 140, height: 60),
             NSColor.systemBlue, radius: 12)
        text("Download", at: CGPoint(x: frame.minX + 468, y: frame.minY + 364), size: 17, weight: .semibold,
             color: .white)
    }

    static func drawChart() {
        let frame = chart
        drawWindow(frame, title: "Weekly activity", background: NSColor(srgbRed: 0.11, green: 0.12, blue: 0.16, alpha: 1))
        let values: [CGFloat] = [0.35, 0.55, 0.42, 0.8, 0.66, 0.92, 0.5]
        let colors: [NSColor] = [.systemTeal, .systemBlue, .systemIndigo, .systemPurple, .systemPink, .systemOrange,
                                 .systemYellow]
        let base = frame.maxY - 56
        for (index, value) in values.enumerated() {
            let height = value * 260
            fill(CGRect(x: frame.minX + 48 + CGFloat(index) * 68, y: base - height, width: 44, height: height),
                 colors[index], radius: 6)
            text(["M", "T", "W", "T", "F", "S", "S"][index],
                 at: CGPoint(x: frame.minX + 64 + CGFloat(index) * 68, y: base + 12), size: 13,
                 color: NSColor(white: 0.7, alpha: 1))
        }
    }

    static func fill(_ rect: CGRect, _ color: NSColor, radius: CGFloat = 0) {
        color.setFill()
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
    }

    static func text(_ string: String, at point: CGPoint, size: CGFloat, weight: NSFont.Weight = .regular,
                             color: NSColor = .black) {
        NSAttributedString(string: string, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color,
        ]).draw(at: point)
    }
}
