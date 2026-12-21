import CoreGraphics

/// What the recording toolbar shows and toggles.
struct RecordingOptions: Equatable, Sendable {
    var systemAudio: Bool
    var microphone: Bool
    /// Microphone capture needs macOS 15.
    var microphoneAvailable: Bool
    var fps: Int
}

/// Everything needed to start recording the current selection.
struct RecordingTarget: Sendable {
    let display: DisplayInfo
    /// The selection in display-local points.
    let localRect: CGRect
    /// The selection in AppKit global points.
    let screenRect: CGRect
}
