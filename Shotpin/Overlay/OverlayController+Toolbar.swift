import AppKit

/// Building, placing and reacting to the toolbar and the style bar.
extension OverlayController {
    private static let toolSymbols: [(AnnotationTool, String, String)] = [
        (.rectangle, "rectangle", "tool.rectangle"),
        (.ellipse, "circle", "tool.ellipse"),
        (.arrow, "arrow.up.right", "tool.arrow"),
        (.pen, "pencil.tip", "tool.pen"),
        (.text, "textformat", "tool.text"),
        (.mosaic, "checkerboard.rectangle", "tool.mosaic"),
        (.counter, "1.circle", "tool.counter"),
    ]

    private func screenshotItems() -> [ToolbarItem] {
        var items = Self.toolSymbols.map { tool, symbol, key in
            ToolbarItem(id: "tool." + tool.rawValue, symbol: symbol, tooltip: L(key))
        }
        items += [
            .separator(),
            ToolbarItem(id: "undo", symbol: "arrow.uturn.backward", tooltip: L("toolbar.undo"), isEnabled: false),
            ToolbarItem(id: "redo", symbol: "arrow.uturn.forward", tooltip: L("toolbar.redo"), isEnabled: false),
            .separator(),
            ToolbarItem(id: "pin", symbol: "pin", tooltip: L("toolbar.pin")),
            ToolbarItem(id: "save", symbol: "square.and.arrow.down", tooltip: L("toolbar.save")),
            ToolbarItem(id: "copy", symbol: "checkmark", tooltip: L("toolbar.copy"), tint: .systemGreen),
            ToolbarItem(id: "cancel", symbol: "xmark", tooltip: L("toolbar.cancel")),
        ]
        return items
    }

    private func recordingItems() -> [ToolbarItem] {
        var items: [ToolbarItem] = []
        if mode == .video {
            items += [
                ToolbarItem(id: "systemAudio", symbol: "speaker.wave.2", tooltip: L("record.systemAudio"),
                            isOn: recordingOptions.systemAudio),
                ToolbarItem(id: "microphone", symbol: "mic",
                            tooltip: L(recordingOptions.microphoneAvailable
                                ? "record.microphone" : "record.microphoneUnavailable"),
                            isOn: recordingOptions.microphone, isEnabled: recordingOptions.microphoneAvailable),
            ]
        }
        items += [
            ToolbarItem(id: "fps", kind: .label, title: "\(recordingOptions.fps) fps"),
            .separator(),
            ToolbarItem(id: "start", symbol: "record.circle", title: L("record.start"),
                        tooltip: L("record.startTooltip"), tint: .systemRed),
            ToolbarItem(id: "cancel", symbol: "xmark", tooltip: L("toolbar.cancel")),
        ]
        return items
    }

    private func handleToolbar(_ id: String, option: Bool) {
        if id.hasPrefix("tool."), let tool = AnnotationTool(rawValue: String(id.dropFirst(5))) {
            delegate?.overlay(self, didRequest: .selectTool(tool))
            return
        }
        switch id {
        case "undo": annotator.undo()
        case "redo": annotator.redo()
        case "pin": delegate?.overlay(self, didRequest: .pin)
        case "save": delegate?.overlay(self, didRequest: .save(chooseLocation: option))
        case "copy": delegate?.overlay(self, didRequest: .primary)
        case "start": delegate?.overlay(self, didRequest: .primary)
        case "systemAudio": delegate?.overlay(self, didRequest: .toggleSystemAudio)
        case "microphone": delegate?.overlay(self, didRequest: .toggleMicrophone)
        case "cancel": delegate?.overlay(self, didRequest: .cancel)
        default: break
        }
    }

    /// Shows the toolbar (and style bar) next to the selection, or hides them while dragging.
    func layoutToolbar() {
        guard phase != .selecting, let view = selectionView, let rect = view.selection.rect,
              !view.isDraggingSelection else {
            toolbar?.isHidden = true
            styleBar?.isHidden = true
            return
        }
        let bar = toolbar ?? makeToolbar()
        if bar.superview !== view {
            bar.removeFromSuperview()
            view.addSubview(bar)
        }
        let showsStyle = phase == .annotating
        let style = showsStyle ? (styleBar ?? makeStyleBar()) : styleBar
        if let style, showsStyle, style.superview !== view {
            style.removeFromSuperview()
            view.addSubview(style)
        }
        let gap: CGFloat = 4
        var size = bar.frame.size
        if showsStyle, let style {
            size = CGSize(width: max(size.width, style.frame.width), height: size.height + gap + style.frame.height)
        }
        let origin = SelectionLayout.toolbarOrigin(selection: rect, toolbarSize: size, bounds: view.bounds)
        bar.setFrameOrigin(CGPoint(x: origin.x + size.width - bar.frame.width, y: origin.y))
        bar.isHidden = false
        if let style {
            style.setFrameOrigin(CGPoint(x: origin.x + size.width - style.frame.width,
                                         y: origin.y + bar.frame.height + gap))
            style.isHidden = !showsStyle
        }
        refreshToolbarState()
    }

    /// Syncs button highlights, undo/redo availability and the style bar with the annotator.
    func refreshToolbarState() {
        guard let toolbar else { return }
        guard mode == .screenshot else {
            toolbar.update("systemAudio", isOn: recordingOptions.systemAudio)
            toolbar.update("microphone", isOn: recordingOptions.microphone)
            return
        }
        for tool in AnnotationTool.allCases {
            toolbar.update("tool." + tool.rawValue, isOn: annotator.tool == tool)
        }
        toolbar.update("undo", isEnabled: annotator.canUndo)
        toolbar.update("redo", isEnabled: annotator.canRedo)
        styleBar?.style = annotator.style
    }

    private func makeToolbar() -> ToolbarView {
        let bar = ToolbarView(items: mode == .screenshot ? screenshotItems() : recordingItems())
        bar.onSelect = { [weak self] id, option in self?.handleToolbar(id, option: option) }
        toolbar = bar
        return bar
    }

    private func makeStyleBar() -> StyleBarView {
        let bar = StyleBarView()
        bar.style = annotator.style
        bar.onChange = { [weak self] style in self?.annotator.setStyle(style) }
        styleBar = bar
        return bar
    }
}
