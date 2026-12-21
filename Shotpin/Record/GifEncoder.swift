@preconcurrency import AVFoundation
import CoreGraphics

/// Converts a recorded movie into an animated GIF (ImageIO encodes each frame,
/// `GifStreamWriter` assembles the file).
enum GifEncoder {
    struct Options: Sendable, Equatable {
        /// Frames closer together than `1 / fps` are dropped.
        var fps: Int
        /// Wider movies are scaled down proportionally.
        var maxWidth: Int
    }

    enum EncoderError: Error {
        case noVideoTrack
        case noFrames
        case cannotCreateDestination
        case readFailed
        case finalizeFailed
    }

    /// One GIF frame: which movie frame to use and how long to show it.
    struct FramePlan: Equatable, Sendable {
        let sourceIndex: Int
        let delay: Double
    }

    /// Starts transcoding. Iterate `progress` (0…1) for UI; await `task` for the result.
    /// Cancelling `task` stops the work and removes the partial file.
    static func encode(movie: URL, to destination: URL, options: Options)
        -> (progress: AsyncStream<Double>, task: Task<Void, Error>) {
        let (progress, continuation) = AsyncStream.makeStream(of: Double.self, bufferingPolicy: .bufferingNewest(1))
        let task = Task.detached(priority: .userInitiated) {
            defer { continuation.finish() }
            do {
                try await run(movie: movie, destination: destination, options: options) {
                    continuation.yield($0)
                }
            } catch {
                try? FileManager.default.removeItem(at: destination)
                throw error
            }
        }
        return (progress, task)
    }

    // MARK: Planning (pure)

    /// Picks the frames to keep at `fps` and gives each the time until the next kept frame.
    /// - Parameters:
    ///   - times: presentation times of the movie's frames in seconds, ascending.
    ///   - end: when the last frame stops being shown.
    static func plan(times: [Double], end: Double, fps: Int) -> [FramePlan] {
        guard let first = times.first else { return [] }
        let interval = 1 / Double(max(fps, 1))
        var kept: [(index: Int, time: Double)] = [(0, first)]
        for (index, time) in times.enumerated().dropFirst() {
            // Half a centisecond of slack absorbs timestamp jitter.
            if let last = kept.last, time - last.time >= interval - 0.005 {
                kept.append((index, time))
            }
        }
        return kept.enumerated().map { position, frame in
            let next = position + 1 < kept.count ? kept[position + 1].time : max(end, frame.time + interval)
            // GIF delays are whole centiseconds; players treat very small ones as "as fast as possible".
            let delay = max(((next - frame.time) * 100).rounded() / 100, 0.02)
            return FramePlan(sourceIndex: frame.index, delay: delay)
        }
    }

    /// The output size for a movie of `size` limited to `maxWidth`.
    static func outputSize(for size: CGSize, maxWidth: Int) -> (width: Int, height: Int) {
        let width = max(min(Int(size.width.rounded()), max(maxWidth, 1)), 1)
        guard size.width > 0 else { return (width, max(Int(size.height.rounded()), 1)) }
        let height = max(Int((size.height * CGFloat(width) / size.width).rounded()), 1)
        return (width, height)
    }

    // MARK: Transcoding

    private static func run(movie: URL, destination: URL, options: Options,
                            report: (Double) -> Void) async throws {
        let asset = AVURLAsset(url: movie)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw EncoderError.noVideoTrack
        }
        let naturalSize = try await track.load(.naturalSize)
        let timeRange = try await track.load(.timeRange)

        // Pass 1: timestamps only (no decoding), to know each frame's duration before writing it.
        let times = try readTimes(asset: asset, track: track)
        let frames = plan(times: times, end: timeRange.end.seconds, fps: options.fps)
        guard !frames.isEmpty else { throw EncoderError.noFrames }

        let size = outputSize(for: naturalSize, maxWidth: options.maxWidth)
        guard let scaler = CGContext(data: nil, width: size.width, height: size.height, bitsPerComponent: 8,
                                     bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)
                                         ?? CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
                                         | CGBitmapInfo.byteOrder32Little.rawValue) else {
            throw EncoderError.cannotCreateDestination
        }
        scaler.interpolationQuality = .high
        let gif = try GifStreamWriter(url: destination, width: size.width, height: size.height)

        // Pass 2: decode, scale and append one frame at a time.
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else { throw reader.error ?? EncoderError.readFailed }

        var sourceIndex = 0
        var planned = 0
        do {
            while planned < frames.count, let sample = output.copyNextSampleBuffer() {
                try Task.checkCancellation()
                defer { sourceIndex += 1 }
                guard sourceIndex == frames[planned].sourceIndex else { continue }
                // Everything a frame allocates is released before the next one is decoded.
                try autoreleasepool {
                    guard let pixelBuffer = CMSampleBufferGetImageBuffer(sample),
                          let frame = scaled(pixelBuffer, in: scaler) else { throw EncoderError.readFailed }
                    try gif.append(frame, delay: frames[planned].delay)
                }
                planned += 1
                report(Double(planned) / Double(frames.count))
            }
            if reader.status == .failed { throw reader.error ?? EncoderError.readFailed }
            guard planned == frames.count else { throw EncoderError.finalizeFailed }
            try gif.finish()
        } catch {
            reader.cancelReading()
            gif.cancel()
            throw error
        }
    }

    private static func readTimes(asset: AVAsset, track: AVAssetTrack) throws -> [Double] {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else { throw reader.error ?? EncoderError.readFailed }
        var times: [Double] = []
        while let sample = output.copyNextSampleBuffer() {
            if Task.isCancelled {
                reader.cancelReading()
                throw CancellationError()
            }
            if CMSampleBufferGetNumSamples(sample) > 0 {
                times.append(CMSampleBufferGetPresentationTimeStamp(sample).seconds)
            }
        }
        // Compressed samples come in decode order; frames are presented in time order.
        return times.sorted()
    }

    /// Draws `pixelBuffer` into the reusable `scaler` context and snapshots it.
    private static func scaled(_ pixelBuffer: CVPixelBuffer, in scaler: CGContext) -> CGImage? {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer),
              let source = CGContext(data: base, width: CVPixelBufferGetWidth(pixelBuffer),
                                     height: CVPixelBufferGetHeight(pixelBuffer), bitsPerComponent: 8,
                                     bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
                                     space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
                                         | CGBitmapInfo.byteOrder32Little.rawValue),
              let image = source.makeImage() else { return nil }
        scaler.draw(image, in: CGRect(x: 0, y: 0, width: scaler.width, height: scaler.height))
        return scaler.makeImage()
    }
}
