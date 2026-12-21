import Testing
@testable import Shotpin

@Suite struct UndoStackTests {
    @Test func undoAndRedoWalkTheHistory() {
        var stack = UndoStack<Int>()
        var state = 0
        for next in 1...3 {
            stack.record(state)
            state = next
        }
        #expect(stack.canUndo)
        #expect(!stack.canRedo)

        state = stack.undo(current: state) ?? -1
        #expect(state == 2)
        state = stack.undo(current: state) ?? -1
        #expect(state == 1)
        state = stack.redo(current: state) ?? -1
        #expect(state == 2)
        state = stack.undo(current: state) ?? -1
        state = stack.undo(current: state) ?? -1
        #expect(state == 0)
        #expect(!stack.canUndo)
        #expect(stack.undo(current: state) == nil)
    }

    @Test func newChangeClearsRedo() {
        var stack = UndoStack<String>()
        stack.record("a")
        _ = stack.undo(current: "b")
        #expect(stack.canRedo)
        stack.record("a")
        #expect(!stack.canRedo)
        #expect(stack.redo(current: "c") == nil)
    }

    @Test func historyIsCapped() {
        var stack = UndoStack<Int>(limit: 3)
        for value in 0..<10 {
            stack.record(value)
        }
        var restored: [Int] = []
        var current = 10
        while let previous = stack.undo(current: current) {
            restored.append(previous)
            current = previous
        }
        #expect(restored == [9, 8, 7])
    }

    @Test func clearEmptiesBothDirections() {
        var stack = UndoStack<Int>()
        stack.record(1)
        _ = stack.undo(current: 2)
        stack.record(3)
        stack.clear()
        #expect(!stack.canUndo)
        #expect(!stack.canRedo)
    }
}
