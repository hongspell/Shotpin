import CoreGraphics
import Testing
@testable import Shotpin

@Suite struct GeometryTests {
    @Test func distanceToSegment() {
        let a = CGPoint(x: 0, y: 0)
        let b = CGPoint(x: 10, y: 0)
        #expect(Geometry.distance(from: CGPoint(x: 5, y: 3), toSegment: a, b) == 3)
        #expect(Geometry.distance(from: CGPoint(x: -4, y: 3), toSegment: a, b) == 5)   // past the start
        #expect(Geometry.distance(from: CGPoint(x: 13, y: 4), toSegment: a, b) == 5)   // past the end
        #expect(Geometry.distance(from: CGPoint(x: 3, y: 4), toSegment: a, a) == 5)    // degenerate
    }

    @Test func distanceToPolyline() {
        let line = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 10)]
        #expect(Geometry.distance(from: CGPoint(x: 12, y: 5), toPolyline: line) == 2)
        #expect(Geometry.distance(from: CGPoint(x: 3, y: 4), toPolyline: [.zero]) == 5)
        #expect(Geometry.distance(from: .zero, toPolyline: []) == .infinity)
    }

    @Test func snapTo45Degrees() {
        let start = CGPoint(x: 0, y: 0)
        let horizontal = Geometry.snapTo45Degrees(start: start, end: CGPoint(x: 10, y: 1))
        #expect(abs(horizontal.y) < 0.0001)
        #expect(abs(horizontal.x - hypot(10, 1)) < 0.0001)
        let diagonal = Geometry.snapTo45Degrees(start: start, end: CGPoint(x: 10, y: 8))
        #expect(abs(diagonal.x - diagonal.y) < 0.0001)
        let up = Geometry.snapTo45Degrees(start: start, end: CGPoint(x: 1, y: -10))
        #expect(abs(up.x) < 0.0001)
        #expect(up.y < 0)
        #expect(Geometry.snapTo45Degrees(start: start, end: start) == start)
    }

    @Test func rectFromCorners() {
        #expect(Geometry.rect(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 4, y: 30)) == CGRect(x: 4, y: 10, width: 6, height: 20))
        #expect(Geometry.rect(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 4, y: 30), square: true)
            == CGRect(x: -10, y: 10, width: 20, height: 20))
    }
}
