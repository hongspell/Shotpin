/// What the current capture flow will produce.
enum CaptureMode: Equatable, Sendable {
    case screenshot, gif, video

    var isRecording: Bool { self != .screenshot }
}

/// The single global state of the app. Owned by `CaptureCoordinator`.
enum CaptureState: Equatable, Sendable {
    case idle
    case selecting(CaptureMode)
    case adjusting(CaptureMode)
    case annotating
    case recording(CaptureMode)
    case encoding(CaptureMode)

    var mode: CaptureMode? {
        switch self {
        case .idle: return nil
        case .selecting(let mode), .adjusting(let mode), .recording(let mode), .encoding(let mode): return mode
        case .annotating: return .screenshot
        }
    }
}

enum CaptureEvent: Equatable, Sendable {
    /// A capture hotkey or menu item.
    case start(CaptureMode)
    /// The user clicked a window or finished dragging a region.
    case selectionMade
    /// The user picked an annotation tool.
    case beginAnnotating
    /// Copy / save / pin completed the screenshot.
    case finish
    case startRecording
    case stopRecording
    case encodingFinished
    /// Esc, the cancel button, or an unrecoverable error.
    case cancel
}

/// Pure transition table. Returns `nil` for an illegal transition, which the coordinator ignores.
enum CaptureStateMachine {
    static func next(from state: CaptureState, on event: CaptureEvent) -> CaptureState? {
        switch (state, event) {
        case (.idle, .start(let mode)):
            return .selecting(mode)
        case (.selecting(let mode), .selectionMade):
            return .adjusting(mode)
        case (.adjusting(.screenshot), .beginAnnotating):
            return .annotating
        case (.adjusting(.screenshot), .finish), (.annotating, .finish):
            return .idle
        case (.adjusting(let mode), .startRecording) where mode.isRecording:
            return .recording(mode)
        case (.recording(let mode), .stopRecording):
            return .encoding(mode)
        case (.encoding, .encodingFinished):
            return .idle
        case (.selecting, .cancel), (.adjusting, .cancel), (.annotating, .cancel), (.encoding, .cancel):
            return .idle
        default:
            // Notably: Esc while recording does nothing, and capture hotkeys are ignored
            // while any flow is active.
            return nil
        }
    }
}
