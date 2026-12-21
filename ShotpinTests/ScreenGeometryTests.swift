import CoreGraphics
import Testing
@testable import Shotpin

@Suite struct ScreenGeometryTests {
    @Test func flipGlobalIsItsOwnInverse() {
        let rect = CGRect(x: 100, y: 50, width: 300, height: 200)
        let flipped = ScreenGeometry.flipGlobal(rect, primaryHeight: 1080)
        #expect(flipped == CGRect(x: 100, y: 830, width: 300, height: 200))
        #expect(ScreenGeometry.flipGlobal(flipped, primaryHeight: 1080) == rect)
    }

    @Test func flipGlobalHandlesDisplaysAbovePrimary() {
        // A display stacked above the primary one has negative CG y.
        let rect = CGRect(x: 0, y: -900, width: 1440, height: 900)
        #expect(ScreenGeometry.flipGlobal(rect, primaryHeight: 1080) == CGRect(x: 0, y: 1080, width: 1440, height: 900))
    }

    @Test func displayLocalRoundTrip() {
        // Secondary display to the right of and higher than the primary.
        let displayFrame = CGRect(x: 1920, y: 200, width: 1440, height: 900)
        let local = CGRect(x: 10, y: 20, width: 100, height: 50)
        let global = ScreenGeometry.toAppKitGlobal(local, displayFrame: displayFrame)
        #expect(global == CGRect(x: 1930, y: 1030, width: 100, height: 50))
        #expect(ScreenGeometry.toDisplayLocal(global, displayFrame: displayFrame) == local)
    }

    @Test func cgGlobalPoint() {
        let bounds = CGRect(x: -1440, y: 180, width: 1440, height: 900)
        #expect(ScreenGeometry.toCGGlobal(CGPoint(x: 5, y: 7), displayBounds: bounds) == CGPoint(x: -1435, y: 187))
    }

    @Test func pixelRectRoundsEdges() {
        let rect = CGRect(x: 10.2, y: 20.6, width: 100.3, height: 50.1)
        #expect(ScreenGeometry.pixelRect(rect, scale: 2) == CGRect(x: 20, y: 41, width: 201, height: 100))
        #expect(ScreenGeometry.pixelRect(rect, scale: 1) == CGRect(x: 10, y: 21, width: 101, height: 50))
    }

    @Test func snapToPixelsLandsOnTheGrid() {
        let snapped = ScreenGeometry.snapToPixels(CGRect(x: 10.2, y: 20.6, width: 100.3, height: 50.1), scale: 2)
        #expect(snapped == CGRect(x: 10, y: 20.5, width: 100.5, height: 50))
    }
}
