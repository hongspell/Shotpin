import CoreGraphics

/// One of the eight resize handles of a selection.
enum SelectionHandle: CaseIterable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left

    var movesLeft: Bool { self == .topLeft || self == .left || self == .bottomLeft }
    var movesRight: Bool { self == .topRight || self == .right || self == .bottomRight }
    var movesTop: Bool { self == .topLeft || self == .top || self == .topRight }
    var movesBottom: Bool { self == .bottomLeft || self == .bottom || self == .bottomRight }
}

enum SelectionEdge {
    case left, right, top, bottom
}

enum SelectionHit: Equatable {
    case handle(SelectionHandle)
    case inside
    case outside
}

/// Selection geometry in display-local points (origin top-left, y down).
/// Pure value type: no AppKit, fully unit-testable.
struct SelectionModel: Equatable {
    /// The display the selection is confined to, as `0,0,width,height`.
    let bounds: CGRect
    /// Backing scale of the display; the selection is kept on its pixel grid.
    let scale: CGFloat
    private(set) var rect: CGRect?

    static let handleSize: CGFloat = 8
    static let handleHitSlop: CGFloat = 6

    init(bounds: CGRect, scale: CGFloat) {
        self.bounds = bounds
        self.scale = scale
    }

    /// One physical pixel, in points.
    var pixel: CGFloat { 1 / scale }

    /// Output size in pixels.
    var pixelSize: CGSize {
        guard let rect else { return .zero }
        return ScreenGeometry.pixelRect(rect, scale: scale).size
    }

    mutating func clear() {
        rect = nil
    }

    /// Sets the selection, clamped to the display and snapped to pixels.
    mutating func set(_ newRect: CGRect) {
        let clamped = newRect.standardized.intersection(bounds)
        guard !clamped.isNull, clamped.width >= pixel, clamped.height >= pixel else {
            rect = nil
            return
        }
        rect = ScreenGeometry.snapToPixels(clamped, scale: scale)
    }

    /// Free-form selection from a drag. `square` locks the aspect ratio to 1:1.
    mutating func setFromDrag(start: CGPoint, current: CGPoint, square: Bool) {
        let from = clamp(start)
        var to = clamp(current)
        if square {
            let dx = to.x - from.x
            let dy = to.y - from.y
            // Largest square that still fits inside the display in the drag direction.
            let maxX = dx >= 0 ? bounds.maxX - from.x : from.x - bounds.minX
            let maxY = dy >= 0 ? bounds.maxY - from.y : from.y - bounds.minY
            let side = min(max(abs(dx), abs(dy)), maxX, maxY)
            to = CGPoint(x: from.x + (dx >= 0 ? side : -side), y: from.y + (dy >= 0 ? side : -side))
        }
        set(CGRect(x: min(from.x, to.x), y: min(from.y, to.y),
                   width: abs(to.x - from.x), height: abs(to.y - from.y)))
    }

    /// Moves the whole selection, keeping its size and staying inside the display.
    mutating func move(by delta: CGPoint) {
        guard let rect else { return }
        self.rect = Self.moved(rect, by: delta, in: bounds, scale: scale)
    }

    /// Moves `original` (the rect at drag start) by `delta`.
    mutating func move(_ original: CGRect, by delta: CGPoint) {
        rect = Self.moved(original, by: delta, in: bounds, scale: scale)
    }

    /// Drags `handle` of `original` (the rect at drag start) to `point`.
    /// Dragging past the opposite edge flips the selection.
    mutating func resize(_ original: CGRect, handle: SelectionHandle, to point: CGPoint) {
        let target = clamp(point)
        var minX = original.minX, maxX = original.maxX
        var minY = original.minY, maxY = original.maxY
        if handle.movesLeft { minX = target.x }
        if handle.movesRight { maxX = target.x }
        if handle.movesTop { minY = target.y }
        if handle.movesBottom { maxY = target.y }
        let resized = CGRect(x: min(minX, maxX), y: min(minY, maxY),
                             width: max(abs(maxX - minX), pixel), height: max(abs(maxY - minY), pixel))
        set(resized)
    }

    /// Pushes one edge outwards (`amount > 0`) or pulls it inwards (`amount < 0`).
    mutating func adjust(edge: SelectionEdge, by amount: CGFloat) {
        guard let rect else { return }
        var minX = rect.minX, maxX = rect.maxX, minY = rect.minY, maxY = rect.maxY
        switch edge {
        case .left: minX = min(max(minX - amount, bounds.minX), maxX - pixel)
        case .right: maxX = max(min(maxX + amount, bounds.maxX), minX + pixel)
        case .top: minY = min(max(minY - amount, bounds.minY), maxY - pixel)
        case .bottom: maxY = max(min(maxY + amount, bounds.maxY), minY + pixel)
        }
        set(CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY))
    }

    func hitTest(_ point: CGPoint) -> SelectionHit {
        guard let rect else { return .outside }
        let slop = Self.handleSize / 2 + Self.handleHitSlop
        for handle in SelectionHandle.allCases {
            let center = Self.handleCenter(handle, in: rect)
            if abs(point.x - center.x) <= slop, abs(point.y - center.y) <= slop {
                return .handle(handle)
            }
        }
        return rect.contains(point) ? .inside : .outside
    }

    static func handleCenter(_ handle: SelectionHandle, in rect: CGRect) -> CGPoint {
        let x: CGFloat = handle.movesLeft ? rect.minX : (handle.movesRight ? rect.maxX : rect.midX)
        let y: CGFloat = handle.movesTop ? rect.minY : (handle.movesBottom ? rect.maxY : rect.midY)
        return CGPoint(x: x, y: y)
    }

    private static func moved(_ rect: CGRect, by delta: CGPoint, in bounds: CGRect, scale: CGFloat) -> CGRect {
        var result = rect.offsetBy(dx: delta.x, dy: delta.y)
        result.origin.x = min(max(result.minX, bounds.minX), bounds.maxX - result.width)
        result.origin.y = min(max(result.minY, bounds.minY), bounds.maxY - result.height)
        return ScreenGeometry.snapToPixels(result, scale: scale)
    }

    private func clamp(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, bounds.minX), bounds.maxX),
                y: min(max(point.y, bounds.minY), bounds.maxY))
    }
}

/// Where floating chrome (toolbar, size label) goes relative to the selection.
enum SelectionLayout {
    /// Toolbar origin: below the selection, else above it, else inside its bottom edge.
    /// Right-aligned to the selection and kept inside the display.
    static func toolbarOrigin(selection: CGRect, toolbarSize: CGSize, bounds: CGRect,
                              gap: CGFloat = 8) -> CGPoint {
        let x = min(max(selection.maxX - toolbarSize.width, bounds.minX + gap),
                    max(bounds.maxX - toolbarSize.width - gap, bounds.minX))
        let below = selection.maxY + gap
        if below + toolbarSize.height <= bounds.maxY {
            return CGPoint(x: x, y: below)
        }
        let above = selection.minY - gap - toolbarSize.height
        if above >= bounds.minY {
            return CGPoint(x: x, y: above)
        }
        return CGPoint(x: x, y: max(selection.maxY - gap - toolbarSize.height, bounds.minY))
    }

    /// Size label origin: above the selection's top-left corner, else inside it.
    static func labelOrigin(selection: CGRect, labelSize: CGSize, bounds: CGRect,
                            gap: CGFloat = 4) -> CGPoint {
        let x = min(max(selection.minX, bounds.minX), max(bounds.maxX - labelSize.width, bounds.minX))
        let above = selection.minY - gap - labelSize.height
        if above >= bounds.minY {
            return CGPoint(x: x, y: above)
        }
        return CGPoint(x: x + gap, y: selection.minY + gap)
    }
}
