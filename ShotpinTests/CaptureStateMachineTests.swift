import Testing
@testable import Shotpin

@Suite struct CaptureStateMachineTests {
    private func run(_ events: [CaptureEvent], from start: CaptureState = .idle) -> CaptureState? {
        var state: CaptureState? = start
        for event in events {
            guard let current = state else { return nil }
            state = CaptureStateMachine.next(from: current, on: event)
        }
        return state
    }

    @Test func screenshotHappyPath() {
        #expect(run([.start(.screenshot)]) == .selecting(.screenshot))
        #expect(run([.start(.screenshot), .selectionMade]) == .adjusting(.screenshot))
        #expect(run([.start(.screenshot), .selectionMade, .finish]) == .idle)
        #expect(run([.start(.screenshot), .selectionMade, .beginAnnotating]) == .annotating)
        #expect(run([.start(.screenshot), .selectionMade, .beginAnnotating, .finish]) == .idle)
    }

    @Test(arguments: [CaptureMode.gif, .video])
    func recordingHappyPath(mode: CaptureMode) {
        #expect(run([.start(mode), .selectionMade, .startRecording]) == .recording(mode))
        #expect(run([.start(mode), .selectionMade, .startRecording, .stopRecording]) == .encoding(mode))
        #expect(run([.start(mode), .selectionMade, .startRecording, .stopRecording, .encodingFinished]) == .idle)
    }

    @Test func escapeLeavesEveryStateExceptRecording() {
        #expect(CaptureStateMachine.next(from: .selecting(.gif), on: .cancel) == .idle)
        #expect(CaptureStateMachine.next(from: .adjusting(.video), on: .cancel) == .idle)
        #expect(CaptureStateMachine.next(from: .annotating, on: .cancel) == .idle)
        #expect(CaptureStateMachine.next(from: .encoding(.gif), on: .cancel) == .idle)
        #expect(CaptureStateMachine.next(from: .recording(.video), on: .cancel) == nil)
        #expect(CaptureStateMachine.next(from: .idle, on: .cancel) == nil)
    }

    @Test func onlyOneFlowAtATime() {
        let busy: [CaptureState] = [.selecting(.screenshot), .adjusting(.gif), .annotating,
                                    .recording(.video), .encoding(.gif)]
        for state in busy {
            for mode in [CaptureMode.screenshot, .gif, .video] {
                #expect(CaptureStateMachine.next(from: state, on: .start(mode)) == nil)
            }
        }
    }

    @Test func modeSpecificTransitionsAreRejected() {
        // Screenshots cannot record; recordings cannot be annotated or "finished".
        #expect(CaptureStateMachine.next(from: .adjusting(.screenshot), on: .startRecording) == nil)
        #expect(CaptureStateMachine.next(from: .adjusting(.video), on: .beginAnnotating) == nil)
        #expect(CaptureStateMachine.next(from: .adjusting(.gif), on: .finish) == nil)
        #expect(CaptureStateMachine.next(from: .selecting(.screenshot), on: .finish) == nil)
        #expect(CaptureStateMachine.next(from: .idle, on: .stopRecording) == nil)
        #expect(CaptureStateMachine.next(from: .recording(.gif), on: .encodingFinished) == nil)
    }

    @Test func stateReportsItsMode() {
        #expect(CaptureState.idle.mode == nil)
        #expect(CaptureState.annotating.mode == .screenshot)
        #expect(CaptureState.recording(.gif).mode == .gif)
    }
}
