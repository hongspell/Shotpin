import CoreGraphics

/// Small geometry helpers shared by selection and annotation code.
enum Geometry {
    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }

    /// Shortest distance from `point` to the segment `a`–`b`.
    static func distance(from point: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else { return distance(point, a) }
        let t = min(max(((point.x - a.x) * dx + (point.y - a.y) * dy) / lengthSquared, 0), 1)
        return distance(point, CGPoint(x: a.x + t * dx, y: a.y + t * dy))
    }

    /// Shortest distance from `point` to a polyline.
    static func distance(from point: CGPoint, toPolyline points: [CGPoint]) -> CGFloat {
        guard let first = points.first else { return .infinity }
        guard points.count > 1 else { return distance(point, first) }
        var best = CGFloat.infinity
        for index in 1..<points.count {
            best = min(best, distance(from: point, toSegment: points[index - 1], points[index]))
        }
        return best
    }

    /// Moves `end` so that the line from `start` runs at a multiple of 45°, keeping its length.
    static func snapTo45Degrees(start: CGPoint, end: CGPoint) -> CGPoint {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = hypot(dx, dy)
        guard length > 0 else { return end }
        let step = CGFloat.pi / 4
        let angle = (atan2(dy, dx) / step).rounded() * step
        return CGPoint(x: start.x + cos(angle) * length, y: start.y + sin(angle) * length)
    }

    /// The rectangle spanned by two corners; `square` forces equal sides anchored at `start`.
    static func rect(from start: CGPoint, to end: CGPoint, square: Bool = false) -> CGRect {
        var target = end
        if square {
            let side = max(abs(end.x - start.x), abs(end.y - start.y))
            target = CGPoint(x: start.x + (end.x >= start.x ? side : -side),
                             y: start.y + (end.y >= start.y ? side : -side))
        }
        return CGRect(x: min(start.x, target.x), y: min(start.y, target.y),
                      width: abs(target.x - start.x), height: abs(target.y - start.y))
    }

    static func clamp(_ point: CGPoint, to rect: CGRect) -> CGPoint {
        CGPoint(x: min(max(point.x, rect.minX), rect.maxX), y: min(max(point.y, rect.minY), rect.maxY))
    }
}
