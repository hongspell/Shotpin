import AppKit

/// Borderless full-screen window showing one display's frozen frame.
final class OverlayWindow: NSWindow {
    let overlayView: OverlayView

    init(snapshot: DisplaySnapshot) {
        overlayView = OverlayView(snapshot: snapshot)
        super.init(contentRect: snapshot.display.frame, styleMask: .borderless, backing: .buffered, defer: false)
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isOpaque = true
        hasShadow = false
        backgroundColor = .black
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
        animationBehavior = .none

        // The frozen frame is the container's layer contents (composited by the GPU);
        // the overlay view on top only draws the mask, selection and annotations.
        let container = FrozenImageView(image: snapshot.image,
                                        frame: CGRect(origin: .zero, size: snapshot.display.frame.size))
        overlayView.frame = container.bounds
        overlayView.autoresizingMask = [.width, .height]
        container.addSubview(overlayView)
        contentView = container
        setFrame(snapshot.display.frame, display: false)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Shows a `CGImage` as its layer contents, without ever drawing it on the CPU.
private final class FrozenImageView: NSView {
    private let image: CGImage

    init(image: CGImage, frame: CGRect) {
        self.image = image
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.contents = image
        layer?.contentsGravity = .resize
        layer?.magnificationFilter = .nearest
    }
}
