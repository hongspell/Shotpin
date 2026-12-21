import AppKit

extension OverlayView {
    static let maskColor = CGColor(gray: 0, alpha: 0.4)
    static let accentColor = CGColor(srgbRed: 0.0, green: 0.48, blue: 1.0, alpha: 1)

    private static let labelAttributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
        .foregroundColor: NSColor.white,
    ]

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.clear(dirtyRect)
        context.setFillColor(Self.maskColor)
        context.fill(dirtyRect)

        guard let rect = clearRect else { return }
        context.clear(rect)
        drawAnnotations(in: context, clippedTo: rect)

        context.setStrokeColor(Self.accentColor)
        if selection.rect == nil {
            // Hover highlight: 2px border inside the highlighted area.
            context.setLineWidth(2)
            context.stroke(rect.insetBy(dx: 1, dy: 1))
            return
        }
        context.setLineWidth(1)
        context.stroke(rect.insetBy(dx: -0.5, dy: -0.5))
        if delegate?.phase == .adjusting {
            drawHandles(for: rect, in: context)
        }
        drawSizeLabel(for: rect, in: context)
    }

    private func drawHandles(for rect: CGRect, in context: CGContext) {
        let size = SelectionModel.handleSize
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.setLineWidth(1)
        for handle in SelectionHandle.allCases {
            let center = SelectionModel.handleCenter(handle, in: rect)
            let frame = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
            context.fillEllipse(in: frame)
            context.strokeEllipse(in: frame)
        }
    }

    private func sizeLabelText() -> String {
        let size = selection.pixelSize
        return "\(Int(size.width)) × \(Int(size.height))"
    }

    func sizeLabelFrame(for rect: CGRect) -> CGRect {
        guard selection.rect != nil else { return .zero }
        let textSize = (sizeLabelText() as NSString).size(withAttributes: Self.labelAttributes)
        let size = CGSize(width: ceil(textSize.width) + 12, height: ceil(textSize.height) + 6)
        let origin = SelectionLayout.labelOrigin(selection: rect, labelSize: size, bounds: bounds, gap: 6)
        return CGRect(origin: origin, size: size)
    }

    private func drawSizeLabel(for rect: CGRect, in context: CGContext) {
        let frame = sizeLabelFrame(for: rect)
        context.setFillColor(CGColor(gray: 0, alpha: 0.75))
        context.addPath(CGPath(roundedRect: frame, cornerWidth: 4, cornerHeight: 4, transform: nil))
        context.fillPath()
        (sizeLabelText() as NSString).draw(at: CGPoint(x: frame.minX + 6, y: frame.minY + 3),
                                           withAttributes: Self.labelAttributes)
    }
}
