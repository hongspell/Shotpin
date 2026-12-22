import AppKit

/// Fixed in-overlay keys (design §3.8).
extension OverlayController {
    private enum KeyCode {
        static let returnKey: UInt16 = 36
        static let keypadEnter: UInt16 = 76
        static let escape: UInt16 = 53
        static let left: UInt16 = 123
        static let right: UInt16 = 124
        static let down: UInt16 = 125
        static let up: UInt16 = 126
        static let delete: UInt16 = 51
        static let forwardDelete: UInt16 = 117
    }

    func handleKey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        switch event.keyCode {
        case KeyCode.escape:
            delegate?.overlay(self, didRequest: .cancel)
            return true
        case KeyCode.returnKey, KeyCode.keypadEnter:
            if phase != .selecting { delegate?.overlay(self, didRequest: .primary) }
            return true
        case KeyCode.delete, KeyCode.forwardDelete:
            if phase == .annotating { annotator.deleteSelected() }
            return true
        case KeyCode.left: return handleArrow(dx: -1, dy: 0, flags: flags)
        case KeyCode.right: return handleArrow(dx: 1, dy: 0, flags: flags)
        case KeyCode.up: return handleArrow(dx: 0, dy: -1, flags: flags)
        case KeyCode.down: return handleArrow(dx: 0, dy: 1, flags: flags)
        default:
            break
        }
        let key = event.charactersIgnoringModifiers?.lowercased()
        if phase == .selecting, flags.isEmpty, key == "c" {
            if let color = pointerView?.pointerColor {
                delegate?.overlay(self, didRequest: .copyColor(color.hex))
            }
            return true
        }
        guard flags.contains(.command), phase != .selecting, let key else { return false }
        guard mode == .screenshot else {
            // Recording modes only know ⌘C as an alias of Enter.
            if key == "c" { delegate?.overlay(self, didRequest: .primary) }
            return key == "c"
        }
        switch key {
        case "s": delegate?.overlay(self, didRequest: .save(chooseLocation: false))
        case "t": delegate?.overlay(self, didRequest: .pin)
        case "c": delegate?.overlay(self, didRequest: .primary)
        case "z":
            if flags.contains(.shift) { annotator.redo() } else { annotator.undo() }
        case "y": annotator.redo()
        default: return false
        }
        return true
    }

    private func handleArrow(dx: CGFloat, dy: CGFloat, flags: NSEvent.ModifierFlags) -> Bool {
        switch phase {
        case .selecting:
            nudgeCursor(dx: dx, dy: dy)
        case .adjusting:
            nudgeSelection(dx: dx, dy: dy, flags: flags)
        case .annotating:
            break
        }
        return true
    }

    /// Moves the mouse pointer by one physical pixel.
    private func nudgeCursor(dx: CGFloat, dy: CGFloat) {
        guard let location = CGEvent(source: nil)?.location, let view = pointerView else { return }
        let display = view.snapshot.display
        let target = CGPoint(x: location.x + dx / display.scale, y: location.y + dy / display.scale)
        CGWarpMouseCursorPosition(target)
        // Warping does not post a mouse-moved event and briefly decouples mouse and cursor.
        CGAssociateMouseAndMouseCursorPosition(1)
        view.pointerMoved(to: CGPoint(x: target.x - display.cgBounds.minX, y: target.y - display.cgBounds.minY))
    }

    private func nudgeSelection(dx: CGFloat, dy: CGFloat, flags: NSEvent.ModifierFlags) {
        guard let view = selectionView else { return }
        let pixel = view.selection.pixel
        let edge: SelectionEdge = dx < 0 ? .left : (dx > 0 ? .right : (dy < 0 ? .top : .bottom))
        view.updateSelection { selection in
            if flags.contains(.shift) {
                selection.adjust(edge: edge, by: pixel)
            } else if flags.contains(.option) {
                selection.adjust(edge: edge, by: -pixel)
            } else {
                selection.move(by: CGPoint(x: dx * pixel, y: dy * pixel))
            }
        }
        selectionDidSettle()
    }
}
