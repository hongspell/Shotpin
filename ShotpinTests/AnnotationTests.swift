import CoreGraphics
import Foundation
import Testing
@testable import Shotpin

@Suite struct AnnotationHitTests {
    private let style = AnnotationStyle()

    @Test func rectangleOnlyHitsItsOutline() {
        let shape = RectAnnotation(id: UUID(), style: style, rect: CGRect(x: 100, y: 100, width: 200, height: 100))
        #expect(shape.hitTest(CGPoint(x: 100, y: 150), tolerance: 5))
        #expect(shape.hitTest(CGPoint(x: 200, y: 203), tolerance: 5))
        #expect(!shape.hitTest(CGPoint(x: 200, y: 150), tolerance: 5))
        #expect(!shape.hitTest(CGPoint(x: 80, y: 150), tolerance: 5))
    }

    @Test func ellipseOnlyHitsItsOutline() {
        let shape = EllipseAnnotation(id: UUID(), style: style, rect: CGRect(x: 0, y: 0, width: 200, height: 100))
        #expect(shape.hitTest(CGPoint(x: 0, y: 50), tolerance: 5))
        #expect(shape.hitTest(CGPoint(x: 100, y: 0), tolerance: 5))
        #expect(!shape.hitTest(CGPoint(x: 100, y: 50), tolerance: 5))
        #expect(!shape.hitTest(CGPoint(x: 2, y: 2), tolerance: 5))   // bounding-box corner
    }

    @Test func arrowPenCounterAndMosaic() {
        let arrow = ArrowAnnotation(id: UUID(), style: style, start: .zero, end: CGPoint(x: 100, y: 100))
        #expect(arrow.hitTest(CGPoint(x: 52, y: 48), tolerance: 5))
        #expect(!arrow.hitTest(CGPoint(x: 80, y: 20), tolerance: 5))

        let pen = PenAnnotation(id: UUID(), style: style, points: [.zero, CGPoint(x: 50, y: 0), CGPoint(x: 50, y: 50)])
        #expect(pen.hitTest(CGPoint(x: 53, y: 25), tolerance: 5))
        #expect(!pen.hitTest(CGPoint(x: 20, y: 30), tolerance: 5))
        #expect(pen.bounds == CGRect(x: -2, y: -2, width: 54, height: 54))

        let counter = CounterAnnotation(id: UUID(), style: style, center: CGPoint(x: 50, y: 50), number: 1)
        #expect(counter.hitTest(CGPoint(x: 60, y: 50), tolerance: 0))
        #expect(!counter.hitTest(CGPoint(x: 80, y: 50), tolerance: 5))

        let mosaic = MosaicAnnotation(id: UUID(), style: style, rect: CGRect(x: 0, y: 0, width: 40, height: 40))
        #expect(mosaic.hitTest(CGPoint(x: 20, y: 20), tolerance: 0))
    }

    @Test func styleLevels() {
        var style = AnnotationStyle()
        style.level = 9
        #expect(style.level == 3)
        #expect(style.mosaicBlock == 18)
        style.level = 0
        #expect(style.level == 1)
        #expect(style.lineWidth == 2)
        #expect(style.mosaicBlock == 6)
    }

    @Test func textBoundsGrowWithContent() {
        let short = TextAnnotation(id: UUID(), style: style, origin: CGPoint(x: 10, y: 10), text: "Hi")
        let long = TextAnnotation(id: UUID(), style: style, origin: CGPoint(x: 10, y: 10), text: "Hello, Shotpin")
        let twoLines = TextAnnotation(id: UUID(), style: style, origin: CGPoint(x: 10, y: 10), text: "Hi\nthere")
        #expect(short.bounds.origin == CGPoint(x: 10, y: 10))
        #expect(long.bounds.width > short.bounds.width)
        #expect(twoLines.bounds.height > short.bounds.height * 1.5)
    }
}

@Suite struct AnnotationControllerTests {
    private func controller() -> AnnotationController {
        let controller = AnnotationController()
        controller.canvas = CGRect(x: 100, y: 100, width: 400, height: 300)
        return controller
    }

    private func drag(_ controller: AnnotationController, from start: CGPoint, to end: CGPoint, shift: Bool = false) {
        _ = controller.mouseDown(at: start)
        controller.mouseDragged(to: end, constrained: shift)
        controller.mouseUp()
    }

    @Test func drawingAddsAnnotationsAndUndoRemovesThemAll() {
        let controller = controller()
        controller.selectTool(.rectangle)
        drag(controller, from: CGPoint(x: 120, y: 120), to: CGPoint(x: 220, y: 180))
        controller.selectTool(.arrow)
        drag(controller, from: CGPoint(x: 150, y: 150), to: CGPoint(x: 300, y: 300))
        controller.selectTool(.ellipse)
        drag(controller, from: CGPoint(x: 300, y: 150), to: CGPoint(x: 400, y: 250))
        #expect(controller.annotations.count == 3)
        #expect((controller.annotations[0] as? RectAnnotation)?.rect == CGRect(x: 120, y: 120, width: 100, height: 60))

        controller.undo()
        controller.undo()
        controller.undo()
        #expect(controller.annotations.isEmpty)
        #expect(!controller.canUndo)
        controller.redo()
        controller.redo()
        controller.redo()
        #expect(controller.annotations.count == 3)
        #expect(!controller.canRedo)
    }

    @Test func tinyDragsAreIgnored() {
        let controller = controller()
        controller.selectTool(.rectangle)
        drag(controller, from: CGPoint(x: 120, y: 120), to: CGPoint(x: 121, y: 121))
        #expect(controller.annotations.isEmpty)
        #expect(!controller.canUndo)
    }

    @Test func pointsAreClampedToTheCanvas() {
        let controller = controller()
        controller.selectTool(.rectangle)
        drag(controller, from: CGPoint(x: 450, y: 350), to: CGPoint(x: 900, y: 900))
        #expect((controller.annotations.first as? RectAnnotation)?.rect == CGRect(x: 450, y: 350, width: 50, height: 50))
    }

    @Test func shiftConstrainsShapesAndArrows() {
        let controller = controller()
        controller.selectTool(.ellipse)
        drag(controller, from: CGPoint(x: 150, y: 150), to: CGPoint(x: 250, y: 180), shift: true)
        #expect((controller.annotations[0] as? EllipseAnnotation)?.rect.size == CGSize(width: 100, height: 100))
        controller.selectTool(.arrow)
        drag(controller, from: CGPoint(x: 150, y: 150), to: CGPoint(x: 250, y: 155), shift: true)
        let arrow = controller.annotations[1] as? ArrowAnnotation
        #expect(abs((arrow?.end.y ?? 0) - 150) < 0.0001)
    }

    @Test func countersIncrement() {
        let controller = controller()
        controller.selectTool(.counter)
        _ = controller.mouseDown(at: CGPoint(x: 150, y: 150))
        controller.mouseUp()
        _ = controller.mouseDown(at: CGPoint(x: 250, y: 150))
        controller.mouseUp()
        _ = controller.mouseDown(at: CGPoint(x: 350, y: 150))
        controller.mouseUp()
        #expect(controller.annotations.compactMap { ($0 as? CounterAnnotation)?.number } == [1, 2, 3])
        controller.undo()
        _ = controller.mouseDown(at: CGPoint(x: 350, y: 250))
        controller.mouseUp()
        #expect(controller.annotations.compactMap { ($0 as? CounterAnnotation)?.number } == [1, 2, 3])
    }

    @Test func textToolAsksForATextField() {
        let controller = controller()
        controller.selectTool(.text)
        #expect(controller.mouseDown(at: CGPoint(x: 150, y: 150)) == .beginText(at: CGPoint(x: 150, y: 150)))
        controller.mouseUp()
        controller.addText("   ", at: CGPoint(x: 150, y: 150))
        #expect(controller.annotations.isEmpty)
        controller.addText("Note", at: CGPoint(x: 150, y: 150))
        #expect((controller.annotations.first as? TextAnnotation)?.text == "Note")
        controller.undo()
        #expect(controller.annotations.isEmpty)
    }

    @Test func selectMoveDeleteAreUndoable() {
        let controller = controller()
        controller.selectTool(.mosaic)
        drag(controller, from: CGPoint(x: 120, y: 120), to: CGPoint(x: 220, y: 220))
        let original = CGRect(x: 120, y: 120, width: 100, height: 100)

        // Click inside the mosaic selects it; dragging moves it.
        drag(controller, from: CGPoint(x: 150, y: 150), to: CGPoint(x: 180, y: 160))
        #expect(controller.selectedID == controller.annotations[0].id)
        #expect((controller.annotations[0] as? MosaicAnnotation)?.rect == original.offsetBy(dx: 30, dy: 10))

        #expect(controller.deleteSelected())
        #expect(controller.annotations.isEmpty)
        #expect(!controller.deleteSelected())

        controller.undo()   // delete
        #expect((controller.annotations[0] as? MosaicAnnotation)?.rect == original.offsetBy(dx: 30, dy: 10))
        controller.undo()   // move
        #expect((controller.annotations[0] as? MosaicAnnotation)?.rect == original)
        controller.undo()   // create
        #expect(controller.annotations.isEmpty)
    }

    @Test func clickWithoutMovingDoesNotRecordUndo() {
        let controller = controller()
        controller.selectTool(.mosaic)
        drag(controller, from: CGPoint(x: 120, y: 120), to: CGPoint(x: 220, y: 220))
        _ = controller.mouseDown(at: CGPoint(x: 150, y: 150))
        controller.mouseUp()
        controller.undo()
        #expect(controller.annotations.isEmpty)
    }

    @Test func restylingTheSelectionIsUndoable() {
        let controller = controller()
        controller.selectTool(.mosaic)
        drag(controller, from: CGPoint(x: 120, y: 120), to: CGPoint(x: 220, y: 220))
        _ = controller.mouseDown(at: CGPoint(x: 150, y: 150))
        controller.mouseUp()

        var style = controller.style
        style.color = RGBAColor.presets[3]
        style.level = 3
        controller.setStyle(style)
        #expect(controller.annotations[0].style == style)
        controller.undo()
        #expect(controller.annotations[0].style == AnnotationStyle())
    }

    @Test func deselectReportsWhetherSomethingWasSelected() {
        let controller = controller()
        controller.selectTool(.mosaic)
        drag(controller, from: CGPoint(x: 120, y: 120), to: CGPoint(x: 220, y: 220))
        #expect(!controller.deselect())
        _ = controller.mouseDown(at: CGPoint(x: 150, y: 150))
        controller.mouseUp()
        #expect(controller.deselect())
        #expect(controller.selectedID == nil)
    }
}

@Suite struct AnnotationRendererTests {
    private func checkerboard(size: Int) throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        for row in 0..<size {
            for column in 0..<size {
                let white = (row + column) % 2 == 0
                context.setFillColor(CGColor(gray: white ? 1 : 0, alpha: 1))
                context.fill(CGRect(x: column, y: row, width: 1, height: 1))
            }
        }
        return try #require(context.makeImage())
    }

    private func pixels(_ image: CGImage) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try #require(CGContext(
            data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return bytes
    }

    @Test func mosaicAveragesBlocks() throws {
        let source = try checkerboard(size: 24)
        var style = AnnotationStyle()
        style.level = 1   // 6px blocks
        let mosaic = MosaicAnnotation(id: UUID(), style: style, rect: CGRect(x: 0, y: 0, width: 12, height: 12))
        let output = try #require(ImageCropper.crop(source, pixelRect: CGRect(x: 0, y: 0, width: 24, height: 24), scale: 1) { context in
            AnnotationRenderer.draw([mosaic], in: context, mosaic: MosaicSource(image: source, scale: 1))
        })
        let bytes = try pixels(output)
        func gray(_ x: Int, _ y: Int) -> Int { Int(bytes[(y * 24 + x) * 4]) }
        // Inside the mosaic the 1px checkerboard collapses to mid gray…
        #expect((90...165).contains(gray(3, 3)))
        #expect((90...165).contains(gray(8, 8)))
        #expect(gray(2, 2) == gray(3, 3))
        // …outside it stays black and white.
        #expect([0, 255].contains(gray(20, 20)))
        #expect(gray(20, 20) != gray(21, 20))
    }

    @Test func shapesDrawInTheirColor() throws {
        let source = try checkerboard(size: 40)
        var style = AnnotationStyle()
        style.color = RGBAColor(red: 1, green: 0, blue: 0)
        style.level = 3
        let rect = RectAnnotation(id: UUID(), style: style, rect: CGRect(x: 10, y: 10, width: 20, height: 20))
        let output = try #require(ImageCropper.crop(source, pixelRect: CGRect(x: 0, y: 0, width: 40, height: 40), scale: 1) { context in
            AnnotationRenderer.draw([rect], in: context, mosaic: nil)
        })
        let bytes = try pixels(output)
        let onStroke = (10 * 40 + 20) * 4   // top edge, middle
        #expect(bytes[onStroke] > 200)
        #expect(bytes[onStroke + 1] < 60)
        let center = (20 * 40 + 20) * 4     // untouched interior
        #expect(bytes[center] == bytes[center + 1])
    }
}
