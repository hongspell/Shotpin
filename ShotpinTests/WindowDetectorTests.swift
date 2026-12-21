import CoreGraphics
import Testing
@testable import Shotpin

@Suite struct WindowDetectorTests {
    private let display = CGRect(x: 0, y: 0, width: 1440, height: 900)

    @Test func filtersLayerOwnProcessAndTinyWindows() {
        let windows = [
            WindowInfo(frame: CGRect(x: 0, y: 0, width: 1440, height: 24), layer: 24, ownerPID: 1),   // menu bar
            WindowInfo(frame: CGRect(x: 10, y: 10, width: 500, height: 400), layer: 0, ownerPID: 99), // ours
            WindowInfo(frame: CGRect(x: 10, y: 10, width: 39, height: 400), layer: 0, ownerPID: 2),   // too narrow
            WindowInfo(frame: CGRect(x: 10, y: 10, width: 400, height: 39), layer: 0, ownerPID: 2),   // too short
            WindowInfo(frame: CGRect(x: 100, y: 100, width: 40, height: 40), layer: 0, ownerPID: 2),
            WindowInfo(frame: CGRect(x: 200, y: 200, width: 600, height: 400), layer: 0, ownerPID: 3),
        ]
        let result = WindowDetector.selectable(windows, excludingPID: 99)
        #expect(result == [windows[4], windows[5]])
    }

    @Test func hitTestRespectsZOrder() {
        let front = WindowInfo(frame: CGRect(x: 100, y: 100, width: 300, height: 300), layer: 0, ownerPID: 1)
        let back = WindowInfo(frame: CGRect(x: 0, y: 0, width: 800, height: 600), layer: 0, ownerPID: 2)
        let windows = [front, back]
        #expect(WindowDetector.hitTest(CGPoint(x: 150, y: 150), windows: windows, displayBounds: display) == front.frame)
        #expect(WindowDetector.hitTest(CGPoint(x: 50, y: 50), windows: windows, displayBounds: display) == back.frame)
    }

    @Test func noWindowUnderPointSelectsTheDisplay() {
        let window = WindowInfo(frame: CGRect(x: 100, y: 100, width: 300, height: 300), layer: 0, ownerPID: 1)
        #expect(WindowDetector.hitTest(CGPoint(x: 1000, y: 800), windows: [window], displayBounds: display) == display)
        #expect(WindowDetector.hitTest(CGPoint(x: 10, y: 10), windows: [], displayBounds: display) == display)
    }

    @Test func windowIsClippedToItsDisplay() {
        // A window hanging off the right edge onto a second display.
        let window = WindowInfo(frame: CGRect(x: 1200, y: 100, width: 600, height: 300), layer: 0, ownerPID: 1)
        let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        #expect(WindowDetector.hitTest(CGPoint(x: 1300, y: 200), windows: [window], displayBounds: display)
            == CGRect(x: 1200, y: 100, width: 240, height: 300))
        #expect(WindowDetector.hitTest(CGPoint(x: 1500, y: 200), windows: [window], displayBounds: second)
            == CGRect(x: 1440, y: 100, width: 360, height: 300))
    }
}

@Suite struct PixelSamplerTests {
    @Test func hexFormatting() {
        #expect(PixelColor(red: 0, green: 0, blue: 0).hex == "#000000")
        #expect(PixelColor(red: 255, green: 128, blue: 10).hex == "#FF800A")
    }

    @Test func samplesFromTheTopLeft() throws {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        // CG contexts are bottom-up: y = 3 is the top row.
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 3, width: 1, height: 1))
        let image = try #require(context.makeImage())
        #expect(PixelSampler.color(in: image, x: 0, y: 0)?.hex == "#FF0000")
        #expect(PixelSampler.color(in: image, x: 1, y: 0)?.hex == "#FFFFFF")
        #expect(PixelSampler.color(in: image, x: 0, y: 3)?.hex == "#FFFFFF")
        #expect(PixelSampler.color(in: image, x: 4, y: 0) == nil)
        #expect(PixelSampler.color(in: image, x: -1, y: 0) == nil)
    }
}

@Suite struct MagnifierLayoutTests {
    private let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private let size = CGSize(width: 120, height: 158)

    @Test func defaultsToBelowRight() {
        #expect(MagnifierLayout.origin(cursor: CGPoint(x: 100, y: 100), size: size, bounds: bounds) == CGPoint(x: 118, y: 118))
    }

    @Test func flipsNearRightAndBottomEdges() {
        #expect(MagnifierLayout.origin(cursor: CGPoint(x: 950, y: 100), size: size, bounds: bounds) == CGPoint(x: 812, y: 118))
        #expect(MagnifierLayout.origin(cursor: CGPoint(x: 100, y: 750), size: size, bounds: bounds) == CGPoint(x: 118, y: 574))
        #expect(MagnifierLayout.origin(cursor: CGPoint(x: 999, y: 799), size: size, bounds: bounds) == CGPoint(x: 861, y: 623))
    }
}
