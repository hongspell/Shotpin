import CoreGraphics
import Foundation

/// One drawn mark. All coordinates are display-local points (origin top-left, y down).
protocol Annotation: Sendable {
    var id: UUID { get }
    var style: AnnotationStyle { get set }
    /// Bounding box, used for the selection outline and repainting.
    var bounds: CGRect { get }
    /// Whether a click at `point` picks this annotation.
    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool
    mutating func translate(by delta: CGPoint)
}

struct RectAnnotation: Annotation, Equatable {
    let id: UUID
    var style: AnnotationStyle
    var rect: CGRect

    var bounds: CGRect { rect.insetBy(dx: -style.lineWidth / 2, dy: -style.lineWidth / 2) }

    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        // Only the outline is clickable so that content inside stays reachable.
        let reach = style.lineWidth / 2 + tolerance
        return rect.insetBy(dx: -reach, dy: -reach).contains(point)
            && !rect.insetBy(dx: reach, dy: reach).contains(point)
    }

    mutating func translate(by delta: CGPoint) {
        rect = rect.offsetBy(dx: delta.x, dy: delta.y)
    }
}

struct EllipseAnnotation: Annotation, Equatable {
    let id: UUID
    var style: AnnotationStyle
    var rect: CGRect

    var bounds: CGRect { rect.insetBy(dx: -style.lineWidth / 2, dy: -style.lineWidth / 2) }

    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        let reach = style.lineWidth / 2 + tolerance
        return Self.contains(point, in: rect.insetBy(dx: -reach, dy: -reach))
            && !Self.contains(point, in: rect.insetBy(dx: reach, dy: reach))
    }

    private static func contains(_ point: CGPoint, in rect: CGRect) -> Bool {
        guard rect.width > 0, rect.height > 0 else { return false }
        let x = (point.x - rect.midX) / (rect.width / 2)
        let y = (point.y - rect.midY) / (rect.height / 2)
        return x * x + y * y <= 1
    }

    mutating func translate(by delta: CGPoint) {
        rect = rect.offsetBy(dx: delta.x, dy: delta.y)
    }
}

struct ArrowAnnotation: Annotation, Equatable {
    let id: UUID
    var style: AnnotationStyle
    var start: CGPoint
    var end: CGPoint

    /// Length of the arrow head along the shaft.
    var headLength: CGFloat { style.lineWidth * 4 + 4 }

    var bounds: CGRect {
        let reach = headLength
        return Geometry.rect(from: start, to: end).insetBy(dx: -reach, dy: -reach)
    }

    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        Geometry.distance(from: point, toSegment: start, end) <= style.lineWidth / 2 + tolerance
    }

    mutating func translate(by delta: CGPoint) {
        start = CGPoint(x: start.x + delta.x, y: start.y + delta.y)
        end = CGPoint(x: end.x + delta.x, y: end.y + delta.y)
    }
}

struct PenAnnotation: Annotation, Equatable {
    let id: UUID
    var style: AnnotationStyle
    var points: [CGPoint]

    var bounds: CGRect {
        guard let first = points.first else { return .zero }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for point in points.dropFirst() {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
            .insetBy(dx: -style.lineWidth / 2, dy: -style.lineWidth / 2)
    }

    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        Geometry.distance(from: point, toPolyline: points) <= style.lineWidth / 2 + tolerance
    }

    mutating func translate(by delta: CGPoint) {
        points = points.map { CGPoint(x: $0.x + delta.x, y: $0.y + delta.y) }
    }
}

struct TextAnnotation: Annotation, Equatable {
    let id: UUID
    var style: AnnotationStyle
    /// Top-left corner of the text block.
    var origin: CGPoint
    var text: String

    var bounds: CGRect {
        CGRect(origin: origin, size: AnnotationRenderer.textSize(text, fontSize: style.fontSize))
    }

    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(point)
    }

    mutating func translate(by delta: CGPoint) {
        origin = CGPoint(x: origin.x + delta.x, y: origin.y + delta.y)
    }
}

struct MosaicAnnotation: Annotation, Equatable {
    let id: UUID
    var style: AnnotationStyle
    var rect: CGRect

    var bounds: CGRect { rect }

    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        rect.contains(point)
    }

    mutating func translate(by delta: CGPoint) {
        rect = rect.offsetBy(dx: delta.x, dy: delta.y)
    }
}

struct CounterAnnotation: Annotation, Equatable {
    let id: UUID
    var style: AnnotationStyle
    var center: CGPoint
    var number: Int

    var bounds: CGRect {
        let radius = style.counterRadius
        return CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        Geometry.distance(point, center) <= style.counterRadius + tolerance
    }

    mutating func translate(by delta: CGPoint) {
        center = CGPoint(x: center.x + delta.x, y: center.y + delta.y)
    }
}
