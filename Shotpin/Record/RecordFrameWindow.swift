import AppKit

/// Click-through window that draws a dashed red border just outside the recorded area.
final class RecordFrameWindow: NSWindow {
    static let margin: CGFloat = 4

    /// - Parameter screenRect: the recorded area in AppKit global points.
    init(around screenRect: CGRect) {
        let frame = screenRect.insetBy(dx: -Self.margin, dy: -Self.margin)
        super.init(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        contentView = RecordFrameView(frame: CGRect(origin: .zero, size: frame.size))
    }

    override var canBecomeKey: Bool { false }
}

private final class RecordFrameView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        // A 2pt line whose inner edge touches the recorded area.
        let inset = RecordFrameWindow.margin - 1
        context.setStrokeColor(CGColor(srgbRed: 1, green: 0.23, blue: 0.19, alpha: 1))
        context.setLineWidth(2)
        context.setLineDash(phase: 0, lengths: [6, 4])
        context.stroke(bounds.insetBy(dx: inset, dy: inset))
    }
}
