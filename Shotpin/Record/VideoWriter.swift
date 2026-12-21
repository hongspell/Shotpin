@preconcurrency import AVFoundation
import CoreMedia

/// `AVAssetWriter` wrapper: H.264 video plus optional AAC tracks for system audio and microphone.
///
/// Sample buffers arrive on the stream's callback queue while `finish()` is called from
/// elsewhere, so all state is guarded by a lock.
final class VideoWriter: @unchecked Sendable {
    struct Configuration: Sendable {
        let url: URL
        /// Pixels; both must be even.
        let width: Int
        let height: Int
        let fps: Int
        let systemAudio: Bool
        let microphone: Bool

        /// `width × height × fps × 0.1` bits per second.
        var bitRate: Int {
            Int(Double(width * height * fps) * 0.1)
        }
    }

    enum WriterError: Error {
        case cannotAddInput
    }

    let configuration: Configuration
    private let writer: AVAssetWriter
    private let videoInput: AVAssetWriterInput
    private let systemAudioInput: AVAssetWriterInput?
    private let microphoneInput: AVAssetWriterInput?

    private let lock = NSLock()
    private var sessionStarted = false
    private var finished = false
    private var lastVideoTime = CMTime.invalid

    init(configuration: Configuration) throws {
        self.configuration = configuration
        writer = try AVAssetWriter(outputURL: configuration.url, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true

        videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: configuration.width,
            AVVideoHeightKey: configuration.height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: configuration.bitRate,
                AVVideoExpectedSourceFrameRateKey: configuration.fps,
                AVVideoMaxKeyFrameIntervalKey: configuration.fps * 2,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            ] as [String: Any],
        ])
        videoInput.expectsMediaDataInRealTime = true

        systemAudioInput = configuration.systemAudio ? Self.audioInput(channels: 2) : nil
        microphoneInput = configuration.microphone ? Self.audioInput(channels: 1) : nil

        for input in [videoInput, systemAudioInput, microphoneInput].compactMap({ $0 }) {
            guard writer.canAdd(input) else { throw WriterError.cannotAddInput }
            writer.add(input)
        }
        guard writer.startWriting() else {
            throw writer.error ?? WriterError.cannotAddInput
        }
    }

    private static func audioInput(channels: Int) -> AVAssetWriterInput {
        let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48_000,
            AVNumberOfChannelsKey: channels,
            AVEncoderBitRateKey: channels == 1 ? 96_000 : 160_000,
        ])
        input.expectsMediaDataInRealTime = true
        return input
    }

    /// Appends a complete video frame. The first one starts the session at its timestamp.
    func appendVideo(_ sampleBuffer: CMSampleBuffer) {
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return }
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        if !sessionStarted {
            writer.startSession(atSourceTime: time)
            sessionStarted = true
        }
        lastVideoTime = time
        if videoInput.isReadyForMoreMediaData, !videoInput.append(sampleBuffer) {
            Log.record.error("Video append failed: \(self.writer.error?.localizedDescription ?? "unknown", privacy: .public)")
        }
    }

    /// Notes that the screen was still unchanged at `time`, so the last frame lasts until then.
    func extendVideo(to time: CMTime) {
        lock.lock()
        defer { lock.unlock() }
        if sessionStarted, !finished, time > lastVideoTime {
            lastVideoTime = time
        }
    }

    func appendSystemAudio(_ sampleBuffer: CMSampleBuffer) {
        appendAudio(sampleBuffer, to: systemAudioInput)
    }

    func appendMicrophone(_ sampleBuffer: CMSampleBuffer) {
        appendAudio(sampleBuffer, to: microphoneInput)
    }

    private func appendAudio(_ sampleBuffer: CMSampleBuffer, to input: AVAssetWriterInput?) {
        lock.lock()
        defer { lock.unlock() }
        // Audio before the first video frame would start the movie with a black gap.
        guard let input, sessionStarted, !finished, input.isReadyForMoreMediaData else { return }
        if !input.append(sampleBuffer) {
            Log.record.error("Audio append failed: \(self.writer.error?.localizedDescription ?? "unknown", privacy: .public)")
        }
    }

    /// Finalizes the file. Returns its URL, or `nil` if no frame was ever written.
    func finish() async -> URL? {
        let hasContent: Bool = lock.withLock {
            guard !finished else { return false }
            finished = true
            guard sessionStarted, writer.status == .writing else { return false }
            for input in [videoInput, systemAudioInput, microphoneInput].compactMap({ $0 }) {
                input.markAsFinished()
            }
            if lastVideoTime.isValid {
                writer.endSession(atSourceTime: lastVideoTime)
            }
            return true
        }
        guard hasContent else {
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: configuration.url)
            return nil
        }
        await writer.finishWriting()
        if writer.status == .completed {
            return configuration.url
        }
        Log.record.error("Finishing the movie failed: \(self.writer.error?.localizedDescription ?? "unknown", privacy: .public)")
        return nil
    }
}
