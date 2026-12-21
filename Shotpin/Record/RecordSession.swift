@preconcurrency import AVFoundation
import CoreMedia
@preconcurrency import ScreenCaptureKit

/// The even pixel size and matching source rect of a recording.
struct RecordingGeometry: Equatable, Sendable {
    let width: Int
    let height: Int
    /// The captured area in display-local points; exactly `width × height` pixels.
    let sourceRect: CGRect

    /// H.264 needs even dimensions: the selection loses at most one pixel per axis.
    init(selection: CGRect, scale: CGFloat) {
        let pixels = ScreenGeometry.pixelRect(selection, scale: scale)
        width = max(Int(pixels.width) & ~1, 2)
        height = max(Int(pixels.height) & ~1, 2)
        sourceRect = CGRect(x: pixels.minX / scale, y: pixels.minY / scale,
                            width: CGFloat(width) / scale, height: CGFloat(height) / scale)
    }
}

/// One `SCStream` recording into an mp4 file.
final class RecordSession: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    struct Configuration: Sendable {
        let displayID: CGDirectDisplayID
        let geometry: RecordingGeometry
        let fps: Int
        let showsCursor: Bool
        let systemAudio: Bool
        let microphone: Bool
        let outputURL: URL
        /// Our own border and HUD windows, which must not appear in the recording.
        let excludedWindowIDs: [CGWindowID]
    }

    enum SessionError: Error {
        case displayNotFound
    }

    private let configuration: Configuration
    private let writer: VideoWriter
    private let sampleQueue = DispatchQueue(label: "io.github.hongspell.shotpin.record", qos: .userInitiated)
    private var stream: SCStream?
    /// Called (on an arbitrary thread) when the system stops the stream, e.g. display unplugged.
    private let onInterrupted: @Sendable (Error) -> Void

    init(configuration: Configuration, onInterrupted: @escaping @Sendable (Error) -> Void) throws {
        self.configuration = configuration
        self.onInterrupted = onInterrupted
        writer = try VideoWriter(configuration: VideoWriter.Configuration(
            url: configuration.outputURL,
            width: configuration.geometry.width,
            height: configuration.geometry.height,
            fps: configuration.fps,
            systemAudio: configuration.systemAudio,
            microphone: configuration.microphone))
    }

    func start() async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == configuration.displayID }) else {
            throw SessionError.displayNotFound
        }
        let excluded = content.windows.filter { configuration.excludedWindowIDs.contains($0.windowID) }
        let filter = SCContentFilter(display: display, excludingWindows: excluded)

        let streamConfiguration = SCStreamConfiguration()
        streamConfiguration.sourceRect = configuration.geometry.sourceRect
        streamConfiguration.width = configuration.geometry.width
        streamConfiguration.height = configuration.geometry.height
        streamConfiguration.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(configuration.fps))
        streamConfiguration.showsCursor = configuration.showsCursor
        streamConfiguration.pixelFormat = kCVPixelFormatType_32BGRA
        streamConfiguration.queueDepth = 6
        streamConfiguration.capturesAudio = configuration.systemAudio
        streamConfiguration.sampleRate = 48_000
        streamConfiguration.channelCount = 2
        streamConfiguration.excludesCurrentProcessAudio = true
        if #available(macOS 15.0, *) {
            streamConfiguration.captureMicrophone = configuration.microphone
        }

        let stream = SCStream(filter: filter, configuration: streamConfiguration, delegate: self)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: sampleQueue)
        if configuration.systemAudio {
            try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: sampleQueue)
        }
        if #available(macOS 15.0, *), configuration.microphone {
            try stream.addStreamOutput(self, type: .microphone, sampleHandlerQueue: sampleQueue)
        }
        self.stream = stream
        try await stream.startCapture()
    }

    /// Stops capturing and finalizes the file. Returns `nil` if nothing was recorded.
    func stop() async -> URL? {
        if let stream {
            self.stream = nil
            do {
                try await stream.stopCapture()
            } catch {
                // Already stopped by the system; the writer still gets finalized below.
                Log.record.info("stopCapture: \(error.localizedDescription, privacy: .public)")
            }
        }
        return await writer.finish()
    }

    // MARK: SCStreamOutput

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        guard sampleBuffer.isValid else { return }
        switch type {
        case .screen:
            switch Self.frameStatus(of: sampleBuffer) {
            case .complete:
                writer.appendVideo(sampleBuffer)
            case .idle:
                // Nothing changed on screen; just remember how long the last frame has lasted.
                writer.extendVideo(to: CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
            default:
                break
            }
        case .audio:
            writer.appendSystemAudio(sampleBuffer)
        case .microphone:
            writer.appendMicrophone(sampleBuffer)
        @unknown default:
            break
        }
    }

    private static func frameStatus(of sampleBuffer: CMSampleBuffer) -> SCFrameStatus? {
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]],
              let rawValue = attachments.first?[.status] as? Int else { return nil }
        return SCFrameStatus(rawValue: rawValue)
    }

    // MARK: SCStreamDelegate

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        Log.record.error("Stream stopped: \(error.localizedDescription, privacy: .public)")
        onInterrupted(error)
    }
}
