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
        let container = NSView(frame: CGRect(origin: .zero, size: snapshot.display.frame.size))
        container.wantsLayer = true
        container.layer?.contents = snapshot.image
        container.layer?.contentsGravity = .resize
        container.layer?.magnificationFilter = .nearest
        overlayView.frame = container.bounds
        overlayView.autoresizingMask = [.width, .height]
        container.addSubview(overlayView)
        contentView = container
        setFrame(snapshot.display.frame, display: false)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
