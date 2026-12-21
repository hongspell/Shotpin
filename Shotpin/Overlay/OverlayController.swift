import AppKit

/// What the user asked for from inside the overlay.
enum OverlayAction: Equatable {
    /// Enter, ⌘C, double-click: copy (screenshot) or start recording.
    case primary
    case save(chooseLocation: Bool)
    case pin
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

/// Owns the overlay windows of one capture flow (one per display) and the toolbar.
/// Lives exactly as long as the flow; dropping it releases the frozen frames.
@MainActor
final class OverlayController: OverlayViewDelegate {
    weak var delegate: OverlayControllerDelegate?
    let mode: CaptureMode
    private(set) var phase: OverlayPhase = .selecting

    private var windows: [OverlayWindow] = []
    private weak var activeView: OverlayView?
    private var toolbar: ToolbarView?

    init(mode: CaptureMode, snapshots: [DisplaySnapshot]) {
        self.mode = mode
        windows = snapshots.map { snapshot in
            let window = OverlayWindow(snapshot: snapshot)
            window.overlayView.delegate = self
            return window
        }
    }

    // MARK: Lifecycle

    func show() {
        let mouse = NSEvent.mouseLocation
        let keyWindow = windows.first { $0.frame.contains(mouse) } ?? windows.first
        NSApp.activate(ignoringOtherApps: true)
        for window in windows where window !== keyWindow {
            window.orderFrontRegardless()
        }
        keyWindow?.makeKeyAndOrderFront(nil)
        keyWindow?.makeFirstResponder(keyWindow?.overlayView)
        NSCursor.crosshair.set()
    }

    func close() {
        toolbar?.removeFromSuperview()
        toolbar = nil
        for window in windows {
            window.overlayView.delegate = nil
            window.orderOut(nil)
            window.contentView = nil
            window.close()
        }
        windows.removeAll()
        NSCursor.arrow.set()
    }

    func setPhase(_ newPhase: OverlayPhase) {
        phase = newPhase
        windows.forEach { $0.overlayView.needsDisplay = true }
        updateToolbar()
    }

    /// Crops the current selection out of the frozen frame.
    func capture() -> OverlayCapture? {
        guard let view = activeView, let rect = view.selection.rect else { return nil }
        let display = view.snapshot.display
        let pixelRect = ScreenGeometry.pixelRect(rect, scale: display.scale)
        guard let image = ImageCropper.crop(view.snapshot.image, pixelRect: pixelRect, scale: display.scale) else {
            Log.overlay.error("Cropping the selection failed")
            return nil
        }
        return OverlayCapture(image: CapturedImage(image: image, scale: display.scale),
                              screenRect: ScreenGeometry.toAppKitGlobal(rect, displayFrame: display.frame))
    }

    // MARK: Toolbar

    private func toolbarItems() -> [ToolbarItem] {
        [
            ToolbarItem(id: "save", symbol: "square.and.arrow.down", tooltip: L("toolbar.save")),
            ToolbarItem(id: "copy", symbol: "checkmark", tooltip: L("toolbar.copy"),
                        tint: NSColor.systemGreen),
            ToolbarItem(id: "cancel", symbol: "xmark", tooltip: L("toolbar.cancel")),
        ]
    }

    private func handleToolbar(_ id: String, option: Bool) {
        switch id {
        case "save": delegate?.overlay(self, didRequest: .save(chooseLocation: option))
        case "copy": delegate?.overlay(self, didRequest: .primary)
        case "cancel": delegate?.overlay(self, didRequest: .cancel)
        default: break
        }
    }

    private func updateToolbar() {
        guard phase != .selecting, let view = activeView, let rect = view.selection.rect,
              !view.isDraggingSelection else {
            toolbar?.isHidden = true
            return
        }
        let bar: ToolbarView
        if let toolbar {
            bar = toolbar
        } else {
            bar = ToolbarView(items: toolbarItems())
            bar.onSelect = { [weak self] id, option in self?.handleToolbar(id, option: option) }
            toolbar = bar
        }
        if bar.superview !== view {
            bar.removeFromSuperview()
            view.addSubview(bar)
        }
        bar.setFrameOrigin(SelectionLayout.toolbarOrigin(selection: rect, toolbarSize: bar.frame.size,
                                                         bounds: view.bounds))
        bar.isHidden = false
    }

    /// The view that currently holds the selection.
    var selectionView: OverlayView? { activeView }

    /// The view in the key window (where the pointer was when the flow started).
    var keyView: OverlayView? {
        (windows.first { $0.isKeyWindow } ?? windows.first)?.overlayView
    }

    /// Call after changing the selection outside of a mouse drag.
    func selectionDidSettle() {
        updateToolbar()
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
        updateToolbar()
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
