import CoreMedia
import CoreVideo
import Foundation
@testable import Shotpin

/// Builds small synthetic movies so recording code can be tested without capturing the screen.
enum TestMovie {
    enum MovieError: Error {
        case bufferCreationFailed
        case writerProducedNothing
    }

    /// A solid-color BGRA frame; `shade` (0…255) goes into every channel.
    static func sampleBuffer(width: Int, height: Int, shade: UInt8, time: CMTime) throws -> CMSampleBuffer {
        var pixelBuffer: CVPixelBuffer?
        let attributes: [CFString: Any] = [kCVPixelBufferIOSurfacePropertiesKey: [:] as [String: Any]]
        CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
                            attributes as CFDictionary, &pixelBuffer)
        guard let pixelBuffer else { throw MovieError.bufferCreationFailed }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        if let base = CVPixelBufferGetBaseAddress(pixelBuffer) {
            memset(base, Int32(shade), CVPixelBufferGetBytesPerRow(pixelBuffer) * height)
        }
        CVPixelBufferUnlockBaseAddress(pixelBuffer, [])

        var format: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer,
                                                     formatDescriptionOut: &format)
        guard let format else { throw MovieError.bufferCreationFailed }
        var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: time, decodeTimeStamp: .invalid)
        var sampleBuffer: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer,
                                                 formatDescription: format, sampleTiming: &timing,
                                                 sampleBufferOut: &sampleBuffer)
        guard let sampleBuffer else { throw MovieError.bufferCreationFailed }
        return sampleBuffer
    }

    static func temporaryURL(_ fileExtension: String) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("ShotpinTests-\(UUID().uuidString).\(fileExtension)")
    }

    /// Writes `frameCount` frames at `fps`, starting at an arbitrary host-clock-like time,
    /// then holds the last frame for `tail` seconds.
    static func write(width: Int = 64, height: Int = 48, fps: Int = 10, frameCount: Int = 10,
                      tail: Double = 0) async throws -> URL {
        let url = temporaryURL("mp4")
        let writer = try VideoWriter(configuration: VideoWriter.Configuration(
            url: url, width: width, height: height, fps: fps, systemAudio: false, microphone: false))
        let start = CMTime(seconds: 1000, preferredTimescale: 600)
        var last = start
        for index in 0..<frameCount {
            last = start + CMTime(value: CMTimeValue(index), timescale: CMTimeScale(fps))
            let shade = UInt8(index * 255 / max(frameCount - 1, 1))
            writer.appendVideo(try sampleBuffer(width: width, height: height, shade: shade, time: last))
            // Real-time inputs drop frames when fed faster than they can encode.
            try await Task.sleep(for: .milliseconds(30))
        }
        let end = last + CMTime(value: 1, timescale: CMTimeScale(fps)) + CMTime(seconds: tail, preferredTimescale: 600)
        writer.extendVideo(to: end)
        guard let result = await writer.finish() else { throw MovieError.writerProducedNothing }
        return result
    }
}
