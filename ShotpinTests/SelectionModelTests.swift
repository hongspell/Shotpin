import CoreGraphics
import Testing
@testable import Shotpin

@Suite struct SelectionModelTests {
    private func model(scale: CGFloat = 2) -> SelectionModel {
        SelectionModel(bounds: CGRect(x: 0, y: 0, width: 1000, height: 800), scale: scale)
    }

    @Test func dragCreatesNormalizedRect() {
        var selection = model()
        selection.setFromDrag(start: CGPoint(x: 300, y: 400), current: CGPoint(x: 100, y: 150), square: false)
        #expect(selection.rect == CGRect(x: 100, y: 150, width: 200, height: 250))
        #expect(selection.pixelSize == CGSize(width: 400, height: 500))
    }

    @Test func dragIsClampedToDisplay() {
        var selection = model()
        selection.setFromDrag(start: CGPoint(x: 900, y: 700), current: CGPoint(x: 1500, y: 2000), square: false)
        #expect(selection.rect == CGRect(x: 900, y: 700, width: 100, height: 100))
    }

    @Test func shiftLocksSquare() {
        var selection = model()
        selection.setFromDrag(start: CGPoint(x: 100, y: 100), current: CGPoint(x: 400, y: 150), square: true)
        #expect(selection.rect == CGRect(x: 100, y: 100, width: 300, height: 300))
        // Dragging up-left, limited by the top edge.
        selection.setFromDrag(start: CGPoint(x: 500, y: 100), current: CGPoint(x: 200, y: 90), square: true)
        #expect(selection.rect == CGRect(x: 400, y: 0, width: 100, height: 100))
    }

    @Test func emptyDragClearsSelection() {
        var selection = model()
        selection.setFromDrag(start: CGPoint(x: 10, y: 10), current: CGPoint(x: 10, y: 10), square: false)
        #expect(selection.rect == nil)
        #expect(selection.pixelSize == .zero)
    }

    @Test func selectionSnapsToPixelGrid() {
        var selection = model(scale: 2)
        selection.set(CGRect(x: 10.2, y: 10.3, width: 50.4, height: 20.1))
        #expect(selection.rect == CGRect(x: 10, y: 10.5, width: 50.5, height: 20))
    }

    @Test func moveKeepsSizeAndStaysInside() {
        var selection = model()
        let original = CGRect(x: 100, y: 100, width: 200, height: 100)
        selection.move(original, by: CGPoint(x: 5000, y: -5000))
        #expect(selection.rect == CGRect(x: 800, y: 0, width: 200, height: 100))
    }

    @Test func nudgeMovesOnePixel() {
        var selection = model(scale: 2)
        selection.set(CGRect(x: 100, y: 100, width: 200, height: 100))
        selection.move(by: CGPoint(x: selection.pixel, y: 0))
        #expect(selection.rect == CGRect(x: 100.5, y: 100, width: 200, height: 100))
    }

    @Test func resizeFromCornerAndFlip() {
        var selection = model()
        let original = CGRect(x: 100, y: 100, width: 200, height: 100)
        selection.resize(original, handle: .bottomRight, to: CGPoint(x: 400, y: 300))
        #expect(selection.rect == CGRect(x: 100, y: 100, width: 300, height: 200))
        // Dragging the right edge past the left edge flips the rect.
        selection.resize(original, handle: .right, to: CGPoint(x: 40, y: 0))
        #expect(selection.rect == CGRect(x: 40, y: 100, width: 60, height: 100))
        // Edge handles only change one axis.
        selection.resize(original, handle: .top, to: CGPoint(x: 999, y: 50))
        #expect(selection.rect == CGRect(x: 100, y: 50, width: 200, height: 150))
    }

    @Test func adjustEdgesExpandAndShrink() {
        var selection = model(scale: 1)
        selection.set(CGRect(x: 100, y: 100, width: 200, height: 100))
        selection.adjust(edge: .right, by: 1)
        selection.adjust(edge: .top, by: 1)
        #expect(selection.rect == CGRect(x: 100, y: 99, width: 201, height: 101))
        selection.adjust(edge: .left, by: -1)
        selection.adjust(edge: .bottom, by: -1)
        #expect(selection.rect == CGRect(x: 101, y: 99, width: 200, height: 100))
    }

    @Test func adjustStopsAtDisplayEdgeAndMinimumSize() {
        var selection = model(scale: 1)
        selection.set(CGRect(x: 0, y: 0, width: 2, height: 2))
        selection.adjust(edge: .left, by: 1)
        #expect(selection.rect == CGRect(x: 0, y: 0, width: 2, height: 2))
        selection.adjust(edge: .right, by: -5)
        #expect(selection.rect == CGRect(x: 0, y: 0, width: 1, height: 2))
    }

    @Test func hitTesting() {
        var selection = model()
        #expect(selection.hitTest(CGPoint(x: 5, y: 5)) == .outside)
        selection.set(CGRect(x: 100, y: 100, width: 200, height: 100))
        #expect(selection.hitTest(CGPoint(x: 101, y: 99)) == .handle(.topLeft))
        #expect(selection.hitTest(CGPoint(x: 200, y: 200)) == .handle(.bottom))
        #expect(selection.hitTest(CGPoint(x: 300, y: 150)) == .handle(.right))
        #expect(selection.hitTest(CGPoint(x: 150, y: 150)) == .inside)
        #expect(selection.hitTest(CGPoint(x: 400, y: 400)) == .outside)
    }
}

@Suite struct SelectionLayoutTests {
    private let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private let toolbar = CGSize(width: 300, height: 40)

    @Test func toolbarGoesBelowWhenThereIsRoom() {
        let origin = SelectionLayout.toolbarOrigin(selection: CGRect(x: 200, y: 100, width: 400, height: 300),
                                                   toolbarSize: toolbar, bounds: bounds)
        #expect(origin == CGPoint(x: 300, y: 408))
    }

    @Test func toolbarGoesAboveNearTheBottom() {
        let origin = SelectionLayout.toolbarOrigin(selection: CGRect(x: 200, y: 400, width: 400, height: 390),
                                                   toolbarSize: toolbar, bounds: bounds)
        #expect(origin == CGPoint(x: 300, y: 352))
    }

    @Test func toolbarGoesInsideForFullScreenSelection() {
        let origin = SelectionLayout.toolbarOrigin(selection: bounds, toolbarSize: toolbar, bounds: bounds)
        #expect(origin == CGPoint(x: 692, y: 752))
    }

    @Test func toolbarStaysOnScreenForNarrowSelectionAtLeftEdge() {
        let origin = SelectionLayout.toolbarOrigin(selection: CGRect(x: 0, y: 100, width: 50, height: 50),
                                                   toolbarSize: toolbar, bounds: bounds)
        #expect(origin == CGPoint(x: 8, y: 158))
    }

    @Test func labelAboveOrInside() {
        let size = CGSize(width: 80, height: 20)
        #expect(SelectionLayout.labelOrigin(selection: CGRect(x: 100, y: 100, width: 50, height: 50),
                                            labelSize: size, bounds: bounds) == CGPoint(x: 100, y: 76))
        #expect(SelectionLayout.labelOrigin(selection: CGRect(x: 100, y: 10, width: 50, height: 50),
                                            labelSize: size, bounds: bounds) == CGPoint(x: 104, y: 14))
    }
}
