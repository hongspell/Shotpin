/// Snapshot-based undo history. Callers record the state *before* each change.
struct UndoStack<State> {
    private var past: [State] = []
    private var future: [State] = []
    let limit: Int

    init(limit: Int = 200) {
        self.limit = max(limit, 1)
    }

    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }

    /// Call with the state as it was before a new change. Clears the redo history.
    mutating func record(_ previous: State) {
        past.append(previous)
        if past.count > limit {
            past.removeFirst(past.count - limit)
        }
        future.removeAll()
    }

    /// Returns the state to restore, given the `current` one, or `nil` if there is nothing to undo.
    mutating func undo(current: State) -> State? {
        guard let previous = past.popLast() else { return nil }
        future.append(current)
        return previous
    }

    mutating func redo(current: State) -> State? {
        guard let next = future.popLast() else { return nil }
        past.append(current)
        return next
    }

    mutating func clear() {
        past.removeAll()
        future.removeAll()
    }
}
