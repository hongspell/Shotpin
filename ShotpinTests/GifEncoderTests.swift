import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Shotpin

@Suite struct GifEncoderPlanTests {
    @Test func keepsEveryFrameAtTheSourceRate() {
        let times = [0.0, 0.1, 0.2, 0.3]
        let plan = GifEncoder.plan(times: times, end: 0.4, fps: 10)
        #expect(plan.map(\.sourceIndex) == [0, 1, 2, 3])
        #expect(plan.map(\.delay) == [0.1, 0.1, 0.1, 0.1])
    }

    @Test func dropsFramesAboveTheTargetRate() {
        let times = (0..<12).map { Double($0) / 30 }   // 30 fps source
        let plan = GifEncoder.plan(times: times, end: 0.4, fps: 10)
        #expect(plan.map(\.sourceIndex) == [0, 3, 6, 9])
        #expect(plan.map(\.delay) == [0.1, 0.1, 0.1, 0.1])
    }

    @Test func stillScreenBecomesOneLongFrame() {
        // The screen did not change between 0.2s and 3s.
        let plan = GifEncoder.plan(times: [0, 0.1, 0.2, 3.0], end: 3.5, fps: 10)
        #expect(plan.map(\.delay) == [0.1, 0.1, 2.8, 0.5])
    }

    @Test func totalDelayMatchesTheMovieLength() {
        let times = [10.0, 10.083, 10.167, 10.25, 10.9]
        let plan = GifEncoder.plan(times: times, end: 11.0, fps: 12)
        #expect(abs(plan.reduce(0) { $0 + $1.delay } - 1.0) < 0.03)
    }

    @Test func emptyAndSingleFrameMovies() {
        #expect(GifEncoder.plan(times: [], end: 1, fps: 12).isEmpty)
        let single = GifEncoder.plan(times: [5], end: 5, fps: 10)
        #expect(single == [GifEncoder.FramePlan(sourceIndex: 0, delay: 0.1)])
    }

    @Test func outputSizeKeepsAspectRatio() {
        #expect(GifEncoder.outputSize(for: CGSize(width: 1920, height: 1080), maxWidth: 960) == (960, 540))
        #expect(GifEncoder.outputSize(for: CGSize(width: 640, height: 480), maxWidth: 960) == (640, 480))
        #expect(GifEncoder.outputSize(for: CGSize(width: 1000, height: 1), maxWidth: 10) == (10, 1))
    }
}

@Suite struct GifEncoderTests {
    @Test func transcodesAMovieIntoALoopingGIF() async throws {
        let movie = try await TestMovie.write(width: 64, height: 48, fps: 10, frameCount: 10)
        let gif = TestMovie.temporaryURL("gif")
        defer {
            try? FileManager.default.removeItem(at: movie)
            try? FileManager.default.removeItem(at: gif)
        }
        let (progress, task) = GifEncoder.encode(movie: movie, to: gif,
                                                 options: GifEncoder.Options(fps: 5, maxWidth: 32))
        var last = 0.0
        for await value in progress {
            #expect(value >= last)
            last = value
        }
        try await task.value
        #expect(last == 1)

        let source = try #require(CGImageSourceCreateWithURL(gif as CFURL, nil))
        let count = CGImageSourceGetCount(source)
        #expect(count == 5)
        let fileProperties = try #require(CGImageSourceCopyProperties(source, nil) as? [CFString: Any])
        let fileGIF = try #require(fileProperties[kCGImagePropertyGIFDictionary] as? [CFString: Any])
        #expect(fileGIF[kCGImagePropertyGIFLoopCount] as? Int == 0)

        var total = 0.0
        for index in 0..<count {
            let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any])
            #expect(properties[kCGImagePropertyPixelWidth] as? Int == 32)
            #expect(properties[kCGImagePropertyPixelHeight] as? Int == 24)
            let frameGIF = try #require(properties[kCGImagePropertyGIFDictionary] as? [CFString: Any])
            total += try #require(frameGIF[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
        }
        #expect(abs(total - 1.0) < 0.15)
    }

    @Test func cancellingRemovesThePartialFile() async throws {
        let movie = try await TestMovie.write(width: 64, height: 48, fps: 10, frameCount: 10)
        let gif = TestMovie.temporaryURL("gif")
        defer { try? FileManager.default.removeItem(at: movie) }
        let (_, task) = GifEncoder.encode(movie: movie, to: gif, options: GifEncoder.Options(fps: 10, maxWidth: 64))
        task.cancel()
        _ = await task.result
        // Either it was cancelled in time (no file) or it had already finished (complete file).
        if case .failure = await task.result {
            #expect(!FileManager.default.fileExists(atPath: gif.path))
        }
        try? FileManager.default.removeItem(at: gif)
    }

    @Test func missingMovieFails() async {
        let gif = TestMovie.temporaryURL("gif")
        let (_, task) = GifEncoder.encode(movie: URL(fileURLWithPath: "/nonexistent/movie.mp4"), to: gif,
                                          options: GifEncoder.Options(fps: 10, maxWidth: 64))
        let result = await task.result
        #expect(throws: (any Error).self) { try result.get() }
    }
}

@Suite struct GifStreamWriterTests {
    private func image(width: Int, height: Int, gray: CGFloat) throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(gray: gray, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return try #require(context.makeImage())
    }

    @Test func parseRejectsGarbage() {
        #expect(GifFrameData.parse(Data()) == nil)
        #expect(GifFrameData.parse(Data("not a gif at all, sorry".utf8)) == nil)
        // A header and screen descriptor followed directly by the trailer: no image.
        var empty = Data("GIF89a".utf8)
        empty.append(contentsOf: [1, 0, 1, 0, 0, 0, 0, 0x3B])
        #expect(GifFrameData.parse(empty) == nil)
    }

    @Test func parseHandlesExtensionsAndGlobalTables() throws {
        var gif = Data("GIF89a".utf8)
        gif.append(contentsOf: [2, 0, 3, 0, 0x80, 0, 0])              // 2×3, global table with 2 colors
        gif.append(contentsOf: [0, 0, 0, 255, 255, 255])              // black, white
        gif.append(contentsOf: [0x21, 0xF9, 0x04, 0, 5, 0, 0, 0])     // graphic control extension
        gif.append(contentsOf: [0x21, 0xFE, 0x02, 0x68, 0x69, 0])     // comment "hi"
        gif.append(contentsOf: [0x2C, 0, 0, 0, 0, 2, 0, 3, 0, 0])     // image descriptor, no local table
        gif.append(contentsOf: [0x02, 0x02, 0x4C, 0x01, 0x00, 0x3B])  // LZW data + trailer
        let frame = try #require(GifFrameData.parse(gif))
        #expect(frame.width == 2)
        #expect(frame.height == 3)
        #expect(frame.colorTable == Data([0, 0, 0, 255, 255, 255]))
        #expect(frame.imageData == Data([0x02, 0x02, 0x4C, 0x01, 0x00]))
        #expect(!frame.interlaced)

        let block = GifStreamWriter.block(for: frame, delay: 0.25)
        #expect([UInt8](block.prefix(8)) == [0x21, 0xF9, 0x04, 0x04, 25, 0, 0, 0])
        #expect(block[8] == 0x2C)
        #expect(block[17] == 0x80)   // local table flag, 2 entries
    }

    @Test func writesFramesThatImageIOCanRead() throws {
        let url = TestMovie.temporaryURL("gif")
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try GifStreamWriter(url: url, width: 20, height: 10)
        try writer.append(try image(width: 20, height: 10, gray: 0), delay: 0.5)
        try writer.append(try image(width: 20, height: 10, gray: 1), delay: 1.25)
        try writer.finish()

        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        #expect(CGImageSourceGetCount(source) == 2)
        var delays: [Double] = []
        var grays: [UInt8] = []
        for index in 0..<2 {
            let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any])
            let gif = try #require(properties[kCGImagePropertyGIFDictionary] as? [CFString: Any])
            delays.append(try #require(gif[kCGImagePropertyGIFUnclampedDelayTime] as? Double))
            let frame = try #require(CGImageSourceCreateImageAtIndex(source, index, nil))
            #expect(frame.width == 20)
            #expect(frame.height == 10)
            grays.append(try #require(PixelSampler.color(in: frame, x: 10, y: 5)).red)
        }
        #expect(delays == [0.5, 1.25])
        #expect(grays[0] < 20)
        #expect(grays[1] > 235)
    }
}
