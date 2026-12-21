import CoreGraphics
import Foundation

/// Tool state, hit-testing and editing of annotations for one capture flow.
/// Knows nothing about views: it is fed points and reports changes through `onChange`.
final class AnnotationController {
    enum MouseDownResult: Equatable {
        case handled
        /// The text tool was clicked on empty canvas; the caller should show a text field there.
        case beginText(at: CGPoint)
    }

    private enum Gesture {
        case none
        case drawing(start: CGPoint)
        case moving(index: Int, start: CGPoint, before: [any Annotation], moved: Bool)
    }

    static let hitTolerance: CGFloat = 5
    /// Shapes smaller than this (in points) are treated as accidental clicks.
    static let minimumSize: CGFloat = 3

    private(set) var annotations: [any Annotation] = []
    private(set) var selectedID: UUID?
    private(set) var tool: AnnotationTool?
    private(set) var style = AnnotationStyle()
    /// The selection rectangle; input points are clamped to it.
    var canvas: CGRect = .zero
    var onChange: (() -> Void)?

    private var undoStack = UndoStack<[any Annotation]>()
    private var draft: (any Annotation)?
    private var gesture: Gesture = .none

    var canUndo: Bool { undoStack.canUndo }
    var canRedo: Bool { undoStack.canRedo }

    /// Committed annotations plus the one being drawn.
    var displayed: [any Annotation] {
        if let draft { return annotations + [draft] }
        return annotations
    }

    var selected: (any Annotation)? {
        annotations.first { $0.id == selectedID }
    }

    // MARK: Tool and style

    func selectTool(_ newTool: AnnotationTool) {
        tool = newTool
        selectedID = nil
        onChange?()
    }

    /// Sets the style for new annotations; also restyles the selected annotation (undoable).
    func setStyle(_ newStyle: AnnotationStyle) {
        style = newStyle
        if let index = annotations.firstIndex(where: { $0.id == selectedID }),
           annotations[index].style != newStyle {
            undoStack.record(annotations)
            annotations[index].style = newStyle
        }
        onChange?()
    }

    // MARK: Mouse

    func mouseDown(at rawPoint: CGPoint) -> MouseDownResult {
        let point = Geometry.clamp(rawPoint, to: canvas)
        // Topmost annotation first.
        if let index = annotations.lastIndex(where: { $0.hitTest(point, tolerance: Self.hitTolerance) }) {
            selectedID = annotations[index].id
            style = annotations[index].style
            gesture = .moving(index: index, start: point, before: annotations, moved: false)
            onChange?()
            return .handled
        }
        selectedID = nil
        defer { onChange?() }
        guard let tool else { return .handled }
        switch tool {
        case .text:
            return .beginText(at: point)
        case .counter:
            undoStack.record(annotations)
            annotations.append(CounterAnnotation(id: UUID(), style: style, center: point, number: nextCounterNumber))
        case .pen:
            draft = PenAnnotation(id: UUID(), style: style, points: [point])
            gesture = .drawing(start: point)
        case .rectangle, .ellipse, .arrow, .mosaic:
            gesture = .drawing(start: point)
        }
        return .handled
    }

    /// - Parameter constrained: ⇧ is held (square shapes, 45° arrows).
    func mouseDragged(to rawPoint: CGPoint, constrained: Bool) {
        let point = Geometry.clamp(rawPoint, to: canvas)
        switch gesture {
        case .none:
            return
        case .drawing(let start):
            updateDraft(from: start, to: point, constrained: constrained)
        case .moving(let index, let start, let before, _):
            var moved = before
            moved[index].translate(by: CGPoint(x: point.x - start.x, y: point.y - start.y))
            annotations = moved
            gesture = .moving(index: index, start: start, before: before, moved: true)
        }
        onChange?()
    }

    func mouseUp() {
        switch gesture {
        case .none:
            return
        case .drawing:
            if let draft, isLargeEnough(draft) {
                undoStack.record(annotations)
                annotations.append(draft)
            }
            draft = nil
        case .moving(_, _, let before, let moved):
            if moved { undoStack.record(before) }
        }
        gesture = .none
        onChange?()
    }

    private func updateDraft(from start: CGPoint, to point: CGPoint, constrained: Bool) {
        guard let tool else { return }
        let id = draft?.id ?? UUID()
        switch tool {
        case .rectangle:
            draft = RectAnnotation(id: id, style: style, rect: Geometry.rect(from: start, to: point, square: constrained))
        case .ellipse:
            draft = EllipseAnnotation(id: id, style: style, rect: Geometry.rect(from: start, to: point, square: constrained))
        case .mosaic:
            draft = MosaicAnnotation(id: id, style: style, rect: Geometry.rect(from: start, to: point))
        case .arrow:
            let end = constrained ? Geometry.snapTo45Degrees(start: start, end: point) : point
            draft = ArrowAnnotation(id: id, style: style, start: start, end: end)
        case .pen:
            if var pen = draft as? PenAnnotation {
                pen.points.append(point)
                draft = pen
            }
        case .text, .counter:
            break
        }
    }

    private func isLargeEnough(_ annotation: any Annotation) -> Bool {
        switch annotation {
        case let shape as RectAnnotation:
            return max(shape.rect.width, shape.rect.height) >= Self.minimumSize
        case let shape as EllipseAnnotation:
            return max(shape.rect.width, shape.rect.height) >= Self.minimumSize
        case let area as MosaicAnnotation:
            return min(area.rect.width, area.rect.height) >= Self.minimumSize
        case let arrow as ArrowAnnotation:
            return Geometry.distance(arrow.start, arrow.end) >= Self.minimumSize
        default:
            return true
        }
    }

    // MARK: Edits

    /// Adds committed text from the text field. Blank text is ignored.
    func addText(_ text: String, at origin: CGPoint) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        undoStack.record(annotations)
        annotations.append(TextAnnotation(id: UUID(), style: style, origin: origin, text: text))
        onChange?()
    }

    @discardableResult
    func deleteSelected() -> Bool {
        guard let index = annotations.firstIndex(where: { $0.id == selectedID }) else { return false }
        undoStack.record(annotations)
        annotations.remove(at: index)
        selectedID = nil
        onChange?()
        return true
    }

    /// Returns whether something was selected.
    @discardableResult
    func deselect() -> Bool {
        guard selectedID != nil else { return false }
        selectedID = nil
        onChange?()
        return true
    }

    func undo() {
        guard let previous = undoStack.undo(current: annotations) else { return }
        restore(previous)
    }

    func redo() {
        guard let next = undoStack.redo(current: annotations) else { return }
        restore(next)
    }

    private func restore(_ state: [any Annotation]) {
        annotations = state
        selectedID = nil
        draft = nil
        gesture = .none
        onChange?()
    }

    private var nextCounterNumber: Int {
        (annotations.compactMap { ($0 as? CounterAnnotation)?.number }.max() ?? 0) + 1
    }
}
