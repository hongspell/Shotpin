import AppKit

/// Mouse handling and the inline text field while annotating.
extension OverlayView {
    var isEditingText: Bool { textEditor != nil }

    func annotatingMouseDown(with event: NSEvent, at point: CGPoint) {
        guard let annotator else { return }
        if isEditingText {
            // Clicking anywhere else commits the text.
            commitTextEditor()
            return
        }
        if event.clickCount == 2, annotator.selectedID == nil,
           annotator.tool != .text, annotator.tool != .counter, selection.hitTest(point) == .inside {
            delegate?.overlayViewDidDoubleClickSelection(self)
            return
        }
        if case .beginText(let origin) = annotator.mouseDown(at: point) {
            showTextEditor(at: origin, style: annotator.style)
        }
    }

    /// Repaints the selection area after annotations changed.
    func refreshAnnotations() {
        guard let rect = selection.rect else { return }
        setNeedsDisplay(rect.insetBy(dx: -8, dy: -8))
    }

    func drawAnnotations(in context: CGContext, clippedTo rect: CGRect) {
        guard let annotator, !annotator.displayed.isEmpty else { return }
        context.saveGState()
        context.clip(to: rect)
        AnnotationRenderer.draw(annotator.displayed, in: context,
                                mosaic: MosaicSource(image: snapshot.image, scale: snapshot.display.scale))
        if let selected = annotator.selected {
            AnnotationRenderer.drawSelectionOutline(around: selected.bounds, in: context)
        }
        context.restoreGState()
    }

    // MARK: Text field

    private func showTextEditor(at origin: CGPoint, style: AnnotationStyle) {
        guard let rect = selection.rect else { return }
        let available = CGSize(width: rect.maxX - origin.x, height: rect.maxY - origin.y)
        let editor = TextEditorView.make(at: origin, style: style, maxSize: available)
        editor.onCommit = { [weak self] in self?.commitTextEditor() }
        editor.onCancel = { [weak self] in self?.removeTextEditor() }
        addSubview(editor)
        textEditor = editor
        window?.makeFirstResponder(editor)
    }

    /// Turns the text being typed into an annotation. Safe to call when nothing is being edited.
    func commitTextEditor() {
        guard let editor = textEditor else { return }
        let text = editor.string
        let origin = editor.frame.origin
        removeTextEditor()
        annotator?.addText(text, at: origin)
    }

    private func removeTextEditor() {
        textEditor?.removeFromSuperview()
        textEditor = nil
        window?.makeFirstResponder(self)
    }
}
