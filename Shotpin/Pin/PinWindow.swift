import AppKit

@MainActor
protocol PinWindowDelegate: AnyObject {
    func pinWindowDidRequestCopy(_ window: PinWindow)
    func pinWindowDidRequestSave(_ window: PinWindow)
    func pinWindowDidRequestCloseAll(_ window: PinWindow)
    func pinWindowDidClose(_ window: PinWindow)
}

/// An always-on-top borderless panel showing one image.
final class PinWindow: NSPanel {
    let captured: CapturedImage
    weak var pinDelegate: PinWindowDelegate?
    private var zoomScale: CGFloat = 1

    init(captured: CapturedImage, frame: CGRect) {
        self.captured = captured
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .none
        if captured.pointSize.width > 0 {
            zoomScale = frame.width / captured.pointSize.width
        }

        let content = PinContentView(frame: CGRect(origin: .zero, size: frame.size))
        content.wantsLayer = true
        content.layer?.contents = captured.image
        content.layer?.contentsGravity = .resize
        content.layer?.borderWidth = 1
        content.layer?.borderColor = CGColor(gray: 1, alpha: 0.6)
        content.autoresizingMask = [.width, .height]
        contentView = content
    }

    override var canBecomeKey: Bool { true }

    // MARK: Zoom and opacity

    override func scrollWheel(with event: NSEvent) {
        let delta = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY / 4 : event.scrollingDeltaY
        guard delta != 0 else { return }
        if event.modifierFlags.contains(.command) {
            alphaValue = PinGeometry.clampOpacity(alphaValue + delta * 0.02)
        } else {
            zoom(to: PinGeometry.scale(zoomScale, scrolledBy: delta), anchor: NSEvent.mouseLocation)
        }
    }

    private func zoom(to scale: CGFloat, anchor: CGPoint) {
        zoomScale = PinGeometry.clampScale(scale)
        // Only the window frame changes; the layer scales the original image.
        setFrame(PinGeometry.zoomedFrame(frame, baseSize: captured.pointSize, scale: zoomScale, anchor: anchor),
                 display: true)
    }

    // MARK: Mouse and keyboard

    override func mouseDown(with event: NSEvent) {
        makeKey()
        if event.clickCount == 2 {
            close()
        } else {
            performDrag(with: event)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let contentView else { return }
        NSMenu.popUpContextMenu(makeMenu(), with: event, for: contentView)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            close()
        } else {
            super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }

    override func close() {
        super.close()
        pinDelegate?.pinWindowDidClose(self)
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let entries: [(String, Selector)] = [
            ("pin.copy", #selector(copyImage)),
            ("pin.save", #selector(saveImage)),
            ("pin.resetZoom", #selector(resetZoom)),
        ]
        for (key, action) in entries {
            menu.addItem(withTitle: L(key), action: action, keyEquivalent: "").target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: L("pin.close"), action: #selector(closePin), keyEquivalent: "").target = self
        menu.addItem(withTitle: L("menu.closeAllPins"), action: #selector(closeAll), keyEquivalent: "").target = self
        return menu
    }

    @objc private func copyImage() { pinDelegate?.pinWindowDidRequestCopy(self) }
    @objc private func saveImage() { pinDelegate?.pinWindowDidRequestSave(self) }
    @objc private func resetZoom() { zoom(to: 1, anchor: CGPoint(x: frame.midX, y: frame.midY)) }
    @objc private func closePin() { close() }
    @objc private func closeAll() { pinDelegate?.pinWindowDidRequestCloseAll(self) }
}

/// Content view that lets the first click on an inactive pin act immediately.
private final class PinContentView: NSView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}
