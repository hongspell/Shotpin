import AppKit

/// Creates pin windows and keeps them alive until they are closed.
@MainActor
final class PinManager: PinWindowDelegate {
    /// Output is done by the coordinator; Pin does not know about clipboard or files.
    var onCopy: ((CapturedImage) -> Void)?
    var onSave: ((CapturedImage) -> Void)?

    private var windows: [PinWindow] = []

    /// Pins `captured` exactly over `screenRect` (AppKit global points).
    func pin(_ captured: CapturedImage, at screenRect: CGRect) {
        let window = PinWindow(captured: captured, frame: screenRect)
        window.pinDelegate = self
        windows.append(window)
        window.orderFrontRegardless()
    }

    /// Pins `captured` centered on the screen under the pointer, shrunk to fit if needed.
    func pinCentered(_ captured: CapturedImage) {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else {
            return
        }
        let visible = screen.visibleFrame
        let scale = PinGeometry.fittingScale(for: captured.pointSize, in: visible.size)
        let size = CGSize(width: (captured.pointSize.width * scale).rounded(),
                          height: (captured.pointSize.height * scale).rounded())
        pin(captured, at: CGRect(x: (visible.midX - size.width / 2).rounded(),
                                 y: (visible.midY - size.height / 2).rounded(),
                                 width: size.width, height: size.height))
    }

    func closeAll() {
        // `close()` calls back into `pinWindowDidClose`, which mutates `windows`.
        for window in windows {
            window.close()
        }
    }

    // MARK: PinWindowDelegate

    func pinWindowDidRequestCopy(_ window: PinWindow) {
        onCopy?(window.captured)
    }

    func pinWindowDidRequestSave(_ window: PinWindow) {
        onSave?(window.captured)
    }

    func pinWindowDidRequestCloseAll(_ window: PinWindow) {
        closeAll()
    }

    func pinWindowDidClose(_ window: PinWindow) {
        windows.removeAll { $0 === window }
    }
}
