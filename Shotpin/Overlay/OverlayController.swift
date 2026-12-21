import AppKit

/// What the user asked for from inside the overlay.
enum OverlayAction: Equatable {
    /// Enter, ⌘C, double-click: copy (screenshot) or start recording.
    case primary
    case save(chooseLocation: Bool)
    case pin
    /// An annotation tool was picked in the toolbar.
    case selectTool(AnnotationTool)
    /// `C` while selecting: copy the HEX color under the pointer and leave.
    case copyColor(String)
    case toggleSystemAudio
    case toggleMicrophone
    case cancel
}

@MainActor
protocol OverlayControllerDelegate: AnyObject {
    func overlayDidMakeSelection(_ overlay: OverlayController)
    func overlay(_ overlay: OverlayController, didRequest action: OverlayAction)
}

/// The cropped result of a capture flow.
struct OverlayCapture {
    let image: CapturedImage
    /// Where the selection is on screen, in AppKit global points.
    let screenRect: CGRect
}

/// Owns the overlay windows of one capture flow (one per display), the toolbar and the
/// annotation state. Lives exactly as long as the flow; dropping it releases the frozen frames.
@MainActor
final class OverlayController: OverlayViewDelegate {
    weak var delegate: OverlayControllerDelegate?
    let mode: CaptureMode
    private(set) var phase: OverlayPhase = .selecting

    private var windows: [OverlayWindow] = []
    private weak var activeView: OverlayView?
    /// The app that was frontmost before the overlay took over; gets focus back on close.
    private var previousApplication: NSRunningApplication?
    let annotator = AnnotationController()
    private(set) var recordingOptions: RecordingOptions
    var toolbar: ToolbarView?
    var styleBar: StyleBarView?

    /// - Parameter selectableWindows: on-screen windows for hover highlighting, front to back.
    init(mode: CaptureMode, snapshots: [DisplaySnapshot], selectableWindows: [WindowInfo],
         recordingOptions: RecordingOptions) {
        self.mode = mode
        self.recordingOptions = recordingOptions
        windows = snapshots.map { snapshot in
            let window = OverlayWindow(snapshot: snapshot)
            window.overlayView.delegate = self
            window.overlayView.windows = selectableWindows
            return window
        }
        annotator.onChange = { [weak self] in
            self?.activeView?.refreshAnnotations()
            self?.refreshToolbarState()
        }
    }

    // MARK: Lifecycle

    func show() {
        let mouse = NSEvent.mouseLocation
        let keyWindow = windows.first { $0.frame.contains(mouse) } ?? windows.first
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApplication = frontmost
        }
        NSApp.activate(ignoringOtherApps: true)
        for window in windows where window !== keyWindow {
            window.orderFrontRegardless()
        }
        keyWindow?.makeKeyAndOrderFront(nil)
        keyWindow?.makeFirstResponder(keyWindow?.overlayView)
        NSCursor.crosshair.set()
        if let view = keyWindow?.overlayView, let window = keyWindow {
            view.pointerMoved(to: view.convert(window.mouseLocationOutsideOfEventStream, from: nil))
        }
    }

    func close() {
        toolbar?.removeFromSuperview()
        styleBar?.removeFromSuperview()
        toolbar = nil
        styleBar = nil
        annotator.onChange = nil
        for window in windows {
            window.overlayView.delegate = nil
            window.overlayView.annotator = nil
            window.orderOut(nil)
            window.contentView = nil
            window.close()
        }
        windows.removeAll()
        NSCursor.arrow.set()
        previousApplication?.activate()
        previousApplication = nil
    }

    func setPhase(_ newPhase: OverlayPhase) {
        phase = newPhase
        for window in windows {
            if newPhase != .selecting { window.overlayView.pointerLeft() }
            window.overlayView.needsDisplay = true
        }
        layoutToolbar()
    }

    /// Enters (or stays in) the annotating phase with `tool` active.
    func beginAnnotating(with tool: AnnotationTool) {
        guard let view = activeView, let rect = view.selection.rect else { return }
        view.commitTextEditor()
        view.annotator = annotator
        annotator.canvas = rect
        annotator.selectTool(tool)
        if phase != .annotating {
            setPhase(.annotating)
        } else {
            layoutToolbar()
        }
    }

    /// Esc while annotating: drops the annotation selection, if any.
    func deselectAnnotation() -> Bool {
        annotator.deselect()
    }

    /// Crops the current selection (with annotations) out of the frozen frame.
    func capture() -> OverlayCapture? {
        guard let view = activeView, let rect = view.selection.rect else { return nil }
        view.commitTextEditor()
        let display = view.snapshot.display
        let pixelRect = ScreenGeometry.pixelRect(rect, scale: display.scale)
        let annotations = annotator.annotations
        let mosaic = MosaicSource(image: view.snapshot.image, scale: display.scale)
        let overlay: ((CGContext) -> Void)? = annotations.isEmpty ? nil : { context in
            // Annotations are in display coordinates; the crop starts at the selection origin.
            context.translateBy(x: -pixelRect.minX / display.scale, y: -pixelRect.minY / display.scale)
            AnnotationRenderer.draw(annotations, in: context, mosaic: mosaic)
        }
        guard let image = ImageCropper.crop(view.snapshot.image, pixelRect: pixelRect, scale: display.scale,
                                            overlay: overlay) else {
            Log.overlay.error("Cropping the selection failed")
            return nil
        }
        return OverlayCapture(image: CapturedImage(image: image, scale: display.scale),
                              screenRect: ScreenGeometry.toAppKitGlobal(rect, displayFrame: display.frame))
    }

    /// The selection as a recording target (recording modes).
    func recordingTarget() -> RecordingTarget? {
        guard let view = activeView, let rect = view.selection.rect else { return nil }
        let display = view.snapshot.display
        return RecordingTarget(display: display, localRect: rect,
                               screenRect: ScreenGeometry.toAppKitGlobal(rect, displayFrame: display.frame))
    }

    func setRecordingOptions(_ options: RecordingOptions) {
        recordingOptions = options
        refreshToolbarState()
    }

    // MARK: Views

    /// The view that currently holds the selection.
    var selectionView: OverlayView? { activeView }

    /// The view on the display the pointer is on.
    var pointerView: OverlayView? {
        let mouse = NSEvent.mouseLocation
        return (windows.first { $0.frame.contains(mouse) } ?? windows.first { $0.isKeyWindow })?.overlayView
    }

    /// Call after changing the selection outside of a mouse drag.
    func selectionDidSettle() {
        layoutToolbar()
    }

    // MARK: OverlayViewDelegate

    func overlayViewWillBeginSelection(_ view: OverlayView) {
        for window in windows where window.overlayView !== view {
            window.overlayView.clearSelection()
        }
        activeView = view
        if view.window?.isKeyWindow == false {
            view.window?.makeKey()
        }
    }

    func overlayView(_ view: OverlayView, selectionChanged isDragging: Bool) {
        layoutToolbar()
    }

    func overlayViewDidMakeSelection(_ view: OverlayView) {
        activeView = view
        delegate?.overlayDidMakeSelection(self)
    }

    func overlayViewDidDoubleClickSelection(_ view: OverlayView) {
        delegate?.overlay(self, didRequest: .primary)
    }

    func overlayView(_ view: OverlayView, handleKey event: NSEvent) -> Bool {
        handleKey(event)
    }
}
