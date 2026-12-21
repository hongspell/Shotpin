import AppKit

enum OverlayPhase {
    case selecting, adjusting, annotating
}

@MainActor
protocol OverlayViewDelegate: AnyObject {
    var phase: OverlayPhase { get }
    /// A free-form drag is starting on `view`; selections on other displays must go away.
    func overlayViewWillBeginSelection(_ view: OverlayView)
    /// The selection is being dragged (`isDragging`) or has settled.
    func overlayView(_ view: OverlayView, selectionChanged isDragging: Bool)
    /// A click or drag in the selecting phase produced a selection.
    func overlayViewDidMakeSelection(_ view: OverlayView)
    func overlayViewDidDoubleClickSelection(_ view: OverlayView)
    func overlayView(_ view: OverlayView, handleKey event: NSEvent) -> Bool
}

/// Draws the mask, selection and handles over one display's frozen frame and turns mouse
/// input into selection changes. Coordinates are display-local points (flipped, y down).
final class OverlayView: NSView {
    let snapshot: DisplaySnapshot
    weak var delegate: OverlayViewDelegate?

    private(set) var selection: SelectionModel
    /// The area a click would select while in the selecting phase.
    var hoverRect: CGRect? {
        didSet { if hoverRect != oldValue { refreshChrome() } }
    }

    private enum Drag {
        case none
        /// Mouse is down; becomes `.new` after moving more than the threshold.
        case pending(start: CGPoint)
        case new(start: CGPoint)
        case move(original: CGRect, start: CGPoint)
        case resize(original: CGRect, handle: SelectionHandle)
    }

    /// Windows that can be highlighted, front to back, in CG global points.
    var windows: [WindowInfo] = []
    private let magnifier: MagnifierView
    /// Set by the controller when annotating starts on this display.
    var annotator: AnnotationController?
    var textEditor: TextEditorView?

    private var drag: Drag = .none
    private var lastChromeRect: CGRect = .zero
    static let dragThreshold: CGFloat = 3

    init(snapshot: DisplaySnapshot) {
        self.snapshot = snapshot
        let bounds = CGRect(origin: .zero, size: snapshot.display.frame.size)
        selection = SelectionModel(bounds: bounds, scale: snapshot.display.scale)
        magnifier = MagnifierView(image: snapshot.image)
        super.init(frame: bounds)
        magnifier.isHidden = true
        addSubview(magnifier)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    var phase: OverlayPhase { delegate?.phase ?? .selecting }

    /// The un-dimmed rectangle: the selection, or the hover highlight while selecting.
    var clearRect: CGRect? {
        if let rect = selection.rect { return rect }
        return phase == .selecting ? hoverRect : nil
    }

    var isDraggingSelection: Bool {
        if case .none = drag { return false }
        return true
    }

    // MARK: Selection mutation (also used by the controller for keyboard nudges)

    func updateSelection(_ change: (inout SelectionModel) -> Void) {
        change(&selection)
        refreshChrome()
    }

    func clearSelection() {
        drag = .none
        updateSelection { $0.clear() }
    }

    /// Repaints only what changed: the old and new selection outlines and labels.
    func refreshChrome() {
        let current = chromeRect()
        setNeedsDisplay(lastChromeRect.union(current))
        lastChromeRect = current
    }

    private func chromeRect() -> CGRect {
        guard let rect = clearRect else { return .zero }
        return rect.insetBy(dx: -16, dy: -16).union(sizeLabelFrame(for: rect).insetBy(dx: -2, dy: -2))
    }

    // MARK: Pointer tracking (hover highlight and magnifier)

    /// The color under the pointer while selecting.
    var pointerColor: PixelColor? {
        magnifier.isHidden ? nil : magnifier.color
    }

    /// Updates the hover highlight and the magnifier for a pointer at `point` (view coordinates).
    func pointerMoved(to point: CGPoint) {
        guard phase == .selecting, bounds.contains(point) else {
            pointerLeft()
            return
        }
        let display = snapshot.display
        if case .none = drag {
            let global = ScreenGeometry.toCGGlobal(point, displayBounds: display.cgBounds)
            let hit = WindowDetector.hitTest(global, windows: windows, displayBounds: display.cgBounds)
            hoverRect = hit.offsetBy(dx: -display.cgBounds.minX, dy: -display.cgBounds.minY)
        }
        let pixelX = min(max(Int(point.x * display.scale), 0), snapshot.image.width - 1)
        let pixelY = min(max(Int(point.y * display.scale), 0), snapshot.image.height - 1)
        magnifier.show(pixelX: pixelX, pixelY: pixelY)
        magnifier.setFrameOrigin(MagnifierLayout.origin(cursor: point, size: MagnifierView.viewSize, bounds: bounds))
        magnifier.isHidden = false
    }

    /// The pointer went to another display, or the selecting phase ended.
    func pointerLeft() {
        magnifier.isHidden = true
        if case .none = drag {
            hoverRect = nil
        }
    }

    // MARK: Mouse

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect, .cursorUpdate],
            owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        updateCursor(at: point)
        pointerMoved(to: point)
    }

    override func mouseExited(with event: NSEvent) {
        pointerLeft()
    }

    override func cursorUpdate(with event: NSEvent) {
        updateCursor(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        window?.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        switch phase {
        case .selecting:
            pointerMoved(to: point)
            drag = .pending(start: point)
        case .adjusting:
            switch selection.hitTest(point) {
            case .handle(let handle):
                if let rect = selection.rect { drag = .resize(original: rect, handle: handle) }
            case .inside:
                if event.clickCount == 2 {
                    delegate?.overlayViewDidDoubleClickSelection(self)
                } else if let rect = selection.rect {
                    drag = .move(original: rect, start: point)
                }
            case .outside:
                drag = .pending(start: point)
            }
        case .annotating:
            annotatingMouseDown(with: event, at: point)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let square = event.modifierFlags.contains(.shift)
        if phase == .selecting {
            pointerMoved(to: point)
        } else if phase == .annotating {
            annotator?.mouseDragged(to: point, constrained: square)
            return
        }
        switch drag {
        case .none:
            return
        case .pending(let start):
            guard hypot(point.x - start.x, point.y - start.y) > Self.dragThreshold else { return }
            delegate?.overlayViewWillBeginSelection(self)
            drag = .new(start: start)
            updateSelection { $0.setFromDrag(start: start, current: point, square: square) }
        case .new(let start):
            updateSelection { $0.setFromDrag(start: start, current: point, square: square) }
        case .move(let original, let start):
            updateSelection { $0.move(original, by: CGPoint(x: point.x - start.x, y: point.y - start.y)) }
        case .resize(let original, let handle):
            updateSelection { $0.resize(original, handle: handle, to: point) }
        }
        delegate?.overlayView(self, selectionChanged: true)
    }

    override func mouseUp(with event: NSEvent) {
        if phase == .annotating {
            annotator?.mouseUp()
            return
        }
        let finished = drag
        drag = .none
        switch finished {
        case .none:
            return
        case .pending:
            // A plain click: take the highlighted area while selecting; ignore it otherwise.
            guard phase == .selecting, let hoverRect else { return }
            delegate?.overlayViewWillBeginSelection(self)
            updateSelection { $0.set(hoverRect) }
            if selection.rect != nil { delegate?.overlayViewDidMakeSelection(self) }
        case .new:
            if selection.rect == nil {
                delegate?.overlayView(self, selectionChanged: false)
            } else if phase == .selecting {
                delegate?.overlayViewDidMakeSelection(self)
            } else {
                delegate?.overlayView(self, selectionChanged: false)
            }
        case .move, .resize:
            delegate?.overlayView(self, selectionChanged: false)
        }
        updateCursor(at: convert(event.locationInWindow, from: nil))
    }

    private func updateCursor(at point: CGPoint) {
        // Over the toolbar or style bar the pointer is a plain arrow.
        if subviews.contains(where: { $0 !== magnifier && !$0.isHidden && $0.frame.contains(point) }) {
            NSCursor.arrow.set()
            return
        }
        guard phase == .adjusting else {
            (phase == .selecting ? NSCursor.crosshair : NSCursor.arrow).set()
            return
        }
        switch selection.hitTest(point) {
        case .handle(let handle): Self.cursor(for: handle).set()
        case .inside: NSCursor.openHand.set()
        case .outside: NSCursor.crosshair.set()
        }
    }

    private static func cursor(for handle: SelectionHandle) -> NSCursor {
        switch handle {
        case .left, .right: return .resizeLeftRight
        case .top, .bottom: return .resizeUpDown
        case .topLeft, .topRight, .bottomLeft, .bottomRight: return .crosshair
        }
    }

    // MARK: Keyboard

    override func keyDown(with event: NSEvent) {
        if delegate?.overlayView(self, handleKey: event) != true {
            // Swallow everything else so the system does not beep.
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // While typing, ⌘-keys belong to the text field (⌘Enter, ⌘Z, ⌘V…).
        if isEditingText { return super.performKeyEquivalent(with: event) }
        guard window?.isKeyWindow == true else { return false }
        return delegate?.overlayView(self, handleKey: event) ?? false
    }
}
