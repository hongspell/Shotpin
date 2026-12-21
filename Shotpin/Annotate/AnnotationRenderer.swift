import CoreGraphics
import CoreText
import Foundation

/// The frozen frame that mosaics pixelate. `image` covers the whole display.
struct MosaicSource {
    let image: CGImage
    /// Pixels per point.
    let scale: CGFloat
}

/// Draws annotations with Core Graphics only. The context must use a top-left origin with y
/// growing downwards, in display-local points — true for both the overlay view and
/// `ImageCropper`'s overlay context (after translating by the selection origin).
enum AnnotationRenderer {
    static func draw(_ annotations: [any Annotation], in context: CGContext, mosaic: MosaicSource?) {
        for annotation in annotations {
            context.saveGState()
            draw(annotation, in: context, mosaic: mosaic)
            context.restoreGState()
        }
    }

    private static func draw(_ annotation: any Annotation, in context: CGContext, mosaic: MosaicSource?) {
        let style = annotation.style
        context.setStrokeColor(style.color.cgColor)
        context.setFillColor(style.color.cgColor)
        context.setLineWidth(style.lineWidth)
        context.setLineJoin(.round)
        context.setLineCap(.round)

        switch annotation {
        case let shape as RectAnnotation:
            context.setLineJoin(.miter)
            context.stroke(shape.rect)
        case let shape as EllipseAnnotation:
            context.strokeEllipse(in: shape.rect)
        case let arrow as ArrowAnnotation:
            drawArrow(arrow, in: context)
        case let pen as PenAnnotation:
            drawPen(pen, in: context)
        case let text as TextAnnotation:
            drawText(text.text, at: text.origin, fontSize: style.fontSize, color: style.color, in: context)
        case let area as MosaicAnnotation:
            if let mosaic { drawMosaic(area, source: mosaic, in: context) }
        case let counter as CounterAnnotation:
            drawCounter(counter, in: context)
        default:
            break
        }
    }

    /// Dashed outline around the selected annotation (screen only, never exported).
    static func drawSelectionOutline(around bounds: CGRect, in context: CGContext) {
        context.saveGState()
        let outline = bounds.insetBy(dx: -4, dy: -4)
        context.setLineWidth(1)
        context.setStrokeColor(CGColor(gray: 0, alpha: 0.6))
        context.stroke(outline)
        context.setStrokeColor(CGColor(gray: 1, alpha: 1))
        context.setLineDash(phase: 0, lengths: [4, 4])
        context.stroke(outline)
        context.restoreGState()
    }

    // MARK: Shapes

    private static func drawArrow(_ arrow: ArrowAnnotation, in context: CGContext) {
        let length = Geometry.distance(arrow.start, arrow.end)
        guard length > 0 else { return }
        let head = min(arrow.headLength, length)
        let ux = (arrow.end.x - arrow.start.x) / length
        let uy = (arrow.end.y - arrow.start.y) / length
        let base = CGPoint(x: arrow.end.x - ux * head, y: arrow.end.y - uy * head)
        let halfWidth = head * 0.45

        context.move(to: arrow.start)
        context.addLine(to: base)
        context.strokePath()

        context.move(to: arrow.end)
        context.addLine(to: CGPoint(x: base.x - uy * halfWidth, y: base.y + ux * halfWidth))
        context.addLine(to: CGPoint(x: base.x + uy * halfWidth, y: base.y - ux * halfWidth))
        context.closePath()
        context.fillPath()
    }

    private static func drawPen(_ pen: PenAnnotation, in context: CGContext) {
        guard let first = pen.points.first else { return }
        if pen.points.count == 1 {
            let radius = pen.style.lineWidth / 2
            context.fillEllipse(in: CGRect(x: first.x - radius, y: first.y - radius,
                                           width: radius * 2, height: radius * 2))
            return
        }
        context.move(to: first)
        for point in pen.points.dropFirst() {
            context.addLine(to: point)
        }
        context.strokePath()
    }

    private static func drawCounter(_ counter: CounterAnnotation, in context: CGContext) {
        let radius = counter.style.counterRadius
        context.fillEllipse(in: counter.bounds)
        let label = String(counter.number)
        let fontSize = radius * (label.count > 2 ? 0.85 : 1.1)
        let size = textSize(label, fontSize: fontSize, bold: true)
        drawText(label, at: CGPoint(x: counter.center.x - size.width / 2, y: counter.center.y - size.height / 2),
                 fontSize: fontSize, color: counter.style.color.contrastingColor, bold: true, in: context)
    }

    // MARK: Mosaic

    private static func drawMosaic(_ area: MosaicAnnotation, source: MosaicSource, in context: CGContext) {
        let imageBounds = CGRect(x: 0, y: 0, width: source.image.width, height: source.image.height)
        let pixelRect = ScreenGeometry.pixelRect(area.rect, scale: source.scale).intersection(imageBounds)
        guard !pixelRect.isNull, pixelRect.width >= 1, pixelRect.height >= 1,
              let region = source.image.cropping(to: pixelRect) else { return }
        let block = CGFloat(area.style.mosaicBlock)
        let columns = max(Int((pixelRect.width / block).rounded(.up)), 1)
        let rows = max(Int((pixelRect.height / block).rounded(.up)), 1)
        guard let small = CGContext(data: nil, width: columns, height: rows, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                                        | CGBitmapInfo.byteOrder32Little.rawValue) else { return }
        // Averaging down to one pixel per block, then scaling back up without smoothing.
        small.interpolationQuality = .medium
        small.draw(region, in: CGRect(x: 0, y: 0, width: columns, height: rows))
        guard let pixelated = small.makeImage() else { return }

        let target = CGRect(x: pixelRect.minX / source.scale, y: pixelRect.minY / source.scale,
                            width: CGFloat(columns) * block / source.scale,
                            height: CGFloat(rows) * block / source.scale)
        context.clip(to: CGRect(x: pixelRect.minX / source.scale, y: pixelRect.minY / source.scale,
                                width: pixelRect.width / source.scale, height: pixelRect.height / source.scale))
        context.interpolationQuality = .none
        // Images draw bottom-up; flip around the target rect in this top-down context.
        // The partial last row of blocks sits at the bottom, so anchor the image to the top.
        context.translateBy(x: 0, y: target.minY + target.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(pixelated, in: target)
    }

    // MARK: Text

    private static func attributedString(_ text: String, fontSize: CGFloat, color: RGBAColor,
                                         bold: Bool) -> CFAttributedString {
        let base = CTFontCreateUIFontForLanguage(bold ? .emphasizedSystem : .system, fontSize, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, fontSize, nil)
        let attributes: [CFString: Any] = [
            kCTFontAttributeName: base,
            kCTForegroundColorAttributeName: color.cgColor,
        ]
        return CFAttributedStringCreate(nil, text as CFString, attributes as CFDictionary)
    }

    /// The size of `text` laid out without wrapping (explicit newlines only).
    static func textSize(_ text: String, fontSize: CGFloat, bold: Bool = false) -> CGSize {
        let string = attributedString(text.isEmpty ? " " : text, fontSize: fontSize,
                                      color: RGBAColor(red: 0, green: 0, blue: 0), bold: bold)
        let framesetter = CTFramesetterCreateWithAttributedString(string)
        let size = CTFramesetterSuggestFrameSizeWithConstraints(
            framesetter, CFRange(location: 0, length: 0), nil,
            CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude), nil)
        return CGSize(width: ceil(size.width), height: ceil(size.height))
    }

    private static func drawText(_ text: String, at origin: CGPoint, fontSize: CGFloat, color: RGBAColor,
                                 bold: Bool = false, in context: CGContext) {
        guard !text.isEmpty else { return }
        let size = textSize(text, fontSize: fontSize, bold: bold)
        let string = attributedString(text, fontSize: fontSize, color: color, bold: bold)
        let framesetter = CTFramesetterCreateWithAttributedString(string)
        let path = CGPath(rect: CGRect(origin: .zero, size: size), transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), path, nil)
        context.saveGState()
        // Core Text lays out bottom-up; flip locally inside the text box.
        context.translateBy(x: origin.x, y: origin.y + size.height)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        CTFrameDraw(frame, context)
        context.restoreGState()
    }
}
