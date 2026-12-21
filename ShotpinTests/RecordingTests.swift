import AVFoundation
import CoreGraphics
import Testing
@testable import Shotpin

@Suite struct RecordingGeometryTests {
    @Test func evenSizesPassThrough() {
        let geometry = RecordingGeometry(selection: CGRect(x: 10, y: 20, width: 960, height: 540), scale: 2)
        #expect(geometry.width == 1920)
        #expect(geometry.height == 1080)
        #expect(geometry.sourceRect == CGRect(x: 10, y: 20, width: 960, height: 540))
    }

    @Test func oddSizesLoseOnePixel() {
        let geometry = RecordingGeometry(selection: CGRect(x: 10.5, y: 20, width: 100.5, height: 51.5), scale: 2)
        #expect(geometry.width == 200)
        #expect(geometry.height == 102)
        #expect(geometry.sourceRect == CGRect(x: 10.5, y: 20, width: 100, height: 51))
    }

    @Test func neverSmallerThanTwoPixels() {
        let geometry = RecordingGeometry(selection: CGRect(x: 0, y: 0, width: 1, height: 1), scale: 1)
        #expect(geometry.width == 2)
        #expect(geometry.height == 2)
    }

    @Test func bitRateFollowsTheFormula() {
        let configuration = VideoWriter.Configuration(
            url: URL(fileURLWithPath: "/tmp/x.mp4"), width: 1920, height: 1080, fps: 30,
            systemAudio: false, microphone: false)
        #expect(configuration.bitRate == 6_220_800)
    }
}

@MainActor
@Suite struct RecordHUDTests {
    @Test func elapsedTimeFormat() {
        #expect(RecordHUD.format(elapsed: 0) == "00:00")
        #expect(RecordHUD.format(elapsed: 59.9) == "00:59")
        #expect(RecordHUD.format(elapsed: 61) == "01:01")
        #expect(RecordHUD.format(elapsed: 3600) == "60:00")
        #expect(RecordHUD.format(elapsed: -3) == "00:00")
    }

    @Test func sitsBelowTheBottomRightCorner() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let frame = RecordHUD.frame(for: CGRect(x: 200, y: 300, width: 600, height: 400), in: screen)
        #expect(frame.maxX == 800)
        #expect(frame.maxY == 292)
    }

    @Test func movesInsideWhenThereIsNoRoomBelow() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let frame = RecordHUD.frame(for: CGRect(x: 0, y: 0, width: 1440, height: 900), in: screen)
        #expect(screen.contains(frame))
        #expect(frame.minY == 8)
    }
}

@Suite struct VideoWriterTests {
    @Test func writesAPlayableMovieWithTheRightDuration() async throws {
        let url = try await TestMovie.write(width: 64, height: 48, fps: 10, frameCount: 10)
        defer { try? FileManager.default.removeItem(at: url) }
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        #expect(abs(duration - 1.0) < 0.15)
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        #expect(try await track.load(.naturalSize) == CGSize(width: 64, height: 48))
    }

    @Test func idleScreenExtendsTheLastFrame() async throws {
        let url = try await TestMovie.write(fps: 10, frameCount: 5, tail: 2)
        defer { try? FileManager.default.removeItem(at: url) }
        let duration = try await AVURLAsset(url: url).load(.duration).seconds
        #expect(abs(duration - 2.5) < 0.2)
    }

    @Test func nothingRecordedProducesNoFile() async throws {
        let url = TestMovie.temporaryURL("mp4")
        let writer = try VideoWriter(configuration: VideoWriter.Configuration(
            url: url, width: 64, height: 48, fps: 10, systemAudio: true, microphone: false))
        #expect(await writer.finish() == nil)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}
