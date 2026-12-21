import CoreGraphics
import Testing
@testable import Shotpin

@Suite struct PinGeometryTests {
    @Test func scaleAndOpacityAreClamped() {
        #expect(PinGeometry.clampScale(0.01) == 0.1)
        #expect(PinGeometry.clampScale(9) == 5)
        #expect(PinGeometry.clampOpacity(0) == 0.2)
        #expect(PinGeometry.clampOpacity(3) == 1)
        #expect(PinGeometry.scale(4.99, scrolledBy: 100) == 5)
        #expect(PinGeometry.scale(0.11, scrolledBy: -100) == 0.1)
        #expect(PinGeometry.scale(1, scrolledBy: 1) > 1)
        #expect(PinGeometry.scale(1, scrolledBy: -1) < 1)
    }

    @Test func zoomKeepsThePointUnderTheCursor() {
        let frame = CGRect(x: 100, y: 100, width: 200, height: 100)
        let base = CGSize(width: 200, height: 100)
        // Anchor at one quarter from the left, half way up.
        let anchor = CGPoint(x: 150, y: 150)
        let zoomed = PinGeometry.zoomedFrame(frame, baseSize: base, scale: 2, anchor: anchor)
        #expect(zoomed == CGRect(x: 50, y: 50, width: 400, height: 200))
        #expect((anchor.x - zoomed.minX) / zoomed.width == 0.25)
        #expect((anchor.y - zoomed.minY) / zoomed.height == 0.5)
    }

    @Test func zoomBackToFullSizeFromTheCenter() {
        let frame = CGRect(x: 0, y: 0, width: 50, height: 25)
        let zoomed = PinGeometry.zoomedFrame(frame, baseSize: CGSize(width: 200, height: 100), scale: 1,
                                             anchor: CGPoint(x: 25, y: 12.5))
        #expect(zoomed == CGRect(x: -75, y: -37.5, width: 200, height: 100))
    }

    @Test func fittingScaleNeverEnlarges() {
        let screen = CGSize(width: 1000, height: 800)
        #expect(PinGeometry.fittingScale(for: CGSize(width: 100, height: 100), in: screen) == 1)
        #expect(PinGeometry.fittingScale(for: CGSize(width: 1800, height: 400), in: screen) == 0.5)
        #expect(PinGeometry.fittingScale(for: CGSize(width: 900, height: 1440), in: screen) == 0.5)
        #expect(PinGeometry.fittingScale(for: .zero, in: screen) == 1)
    }
}
