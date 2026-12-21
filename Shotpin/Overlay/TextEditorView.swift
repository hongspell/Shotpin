import AppKit

/// The inline text field of the text tool. Enter inserts a newline; ⌘Enter commits; Esc cancels.
final class TextEditorView: NSTextView {
    var onCommit: (() -> Void)?
    var onCancel: (() -> Void)?

    static func make(at origin: CGPoint, style: AnnotationStyle, maxSize: CGSize) -> TextEditorView {
        let font = NSFont.systemFont(ofSize: style.fontSize)
        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        let editor = TextEditorView(frame: CGRect(x: origin.x, y: origin.y, width: 40, height: lineHeight))
        editor.font = font
        editor.textColor = NSColor(cgColor: style.color.cgColor) ?? .red
        editor.insertionPointColor = editor.textColor ?? .red
        editor.drawsBackground = false
        editor.isRichText = false
        editor.allowsUndo = true
        editor.textContainerInset = .zero
        editor.textContainer?.lineFragmentPadding = 0
        editor.textContainer?.widthTracksTextView = false
        editor.textContainer?.containerSize = CGSize(width: max(maxSize.width, 40),
                                                     height: CGFloat.greatestFiniteMagnitude)
        editor.isHorizontallyResizable = true
        editor.isVerticallyResizable = true
        editor.minSize = CGSize(width: 40, height: lineHeight)
        editor.maxSize = CGSize(width: max(maxSize.width, 40), height: max(maxSize.height, lineHeight))
        editor.wantsLayer = true
        editor.layer?.borderWidth = 1
        editor.layer?.borderColor = CGColor(srgbRed: 0, green: 0.48, blue: 1, alpha: 0.9)
        return editor
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onCancel?()
        } else if isCommit(event) {
            onCommit?()
        } else {
            super.keyDown(with: event)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if isCommit(event) {
            onCommit?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    private func isCommit(_ event: NSEvent) -> Bool {
        (event.keyCode == 36 || event.keyCode == 76) && event.modifierFlags.contains(.command)
    }
}
