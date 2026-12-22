import CoreGraphics
import Foundation
import Testing
@testable import Shotpin

@Suite struct HistoryIndexTests {
    private func entry(_ index: Int) -> HistoryEntry {
        HistoryEntry(id: UUID(), date: Date(timeIntervalSince1970: Double(index)), kind: .screenshot,
                     path: "\(index).png", pixelWidth: 10, pixelHeight: 10, scale: 2)
    }

    @Test func newestGoesFirstAndOldestFallsOff() {
        let old = [entry(2), entry(1)]
        let new = entry(3)
        let result = HistoryIndex.adding(new, to: old, limit: 2)
        #expect(result.kept == [new, old[0]])
        #expect(result.removed == [old[1]])
    }

    @Test func addingTheSameEntryTwiceDoesNotDuplicate() {
        let one = entry(1)
        #expect(HistoryIndex.adding(one, to: [one], limit: 5).kept == [one])
    }

    @Test func zeroOrNegativeLimitKeepsNothing() {
        let all = [entry(2), entry(1)]
        #expect(HistoryIndex.trimming(all, to: 0).removed == all)
        #expect(HistoryIndex.trimming(all, to: -3).kept.isEmpty)
        #expect(HistoryIndex.trimming(all, to: 9).removed.isEmpty)
    }
}

@MainActor
@Suite struct HistoryStoreTests {
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("shotpin-history-\(UUID().uuidString)", isDirectory: true)

    private func image(width: Int = 40, height: Int = 20) throws -> CapturedImage {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return CapturedImage(image: try #require(context.makeImage()), scale: 2)
    }

    private func cleanUp() { try? FileManager.default.removeItem(at: directory) }

    @Test func screenshotsAreStoredAndSurviveARelaunch() async throws {
        defer { cleanUp() }
        let store = HistoryStore(directory: directory)
        let entry = try #require(await store.addScreenshot(try image(), limit: 5))
        #expect(FileManager.default.fileExists(atPath: store.fileURL(for: entry).path))

        let reopened = HistoryStore(directory: directory)
        #expect(reopened.entries == [entry])
        let restored = try #require(reopened.image(for: entry))
        #expect(restored.image.width == 40)
        #expect(restored.scale == 2)
        #expect(reopened.thumbnail(for: entry) != nil)
    }

    @Test func limitDeletesTheOldestFiles() async throws {
        defer { cleanUp() }
        let store = HistoryStore(directory: directory)
        let first = try #require(await store.addScreenshot(try image(), limit: 2))
        _ = await store.addScreenshot(try image(), limit: 2)
        let third = try #require(await store.addScreenshot(try image(), limit: 2))
        #expect(store.entries.count == 2)
        #expect(store.entries.first == third)
        #expect(!FileManager.default.fileExists(atPath: store.fileURL(for: first).path))
    }

    @Test func turnedOffStoresNothing() async throws {
        defer { cleanUp() }
        let store = HistoryStore(directory: directory)
        #expect(await store.addScreenshot(try image(), limit: 0) == nil)
        #expect(store.addRecording(URL(fileURLWithPath: "/tmp/x.mp4"), kind: .video, limit: 0) == nil)
        #expect(store.entries.isEmpty)
    }

    @Test func clearingKeepsSavedRecordings() async throws {
        defer { cleanUp() }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let movie = directory.appendingPathComponent("saved.mp4")
        try Data([1, 2, 3]).write(to: movie)
        let store = HistoryStore(directory: directory)
        let shot = try #require(await store.addScreenshot(try image(), limit: 5))
        let recording = try #require(store.addRecording(movie, kind: .video, limit: 5))
        #expect(store.fileURL(for: recording) == movie)

        store.clear()
        #expect(store.entries.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: store.fileURL(for: shot).path))
        #expect(FileManager.default.fileExists(atPath: movie.path))
    }

    @Test func entriesWithMissingFilesAreDropped() async throws {
        defer { cleanUp() }
        let store = HistoryStore(directory: directory)
        let kept = try #require(await store.addScreenshot(try image(), limit: 5))
        store.addRecording(directory.appendingPathComponent("gone.gif"), kind: .gif, limit: 5)
        store.removeMissing()
        #expect(store.entries == [kept])
    }

    @Test func menuTitleShowsKindAndSize() {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = TimeZone(identifier: "UTC")
        let gif = HistoryEntry(id: UUID(), date: Date(timeIntervalSince1970: 3600), kind: .gif, path: "/a.gif",
                               pixelWidth: 0, pixelHeight: 0, scale: 1)
        #expect(StatusBarController.title(for: gif, formatter: formatter) == "01:00  ·  GIF")
        let shot = HistoryEntry(id: UUID(), date: Date(timeIntervalSince1970: 0), kind: .screenshot, path: "a.png",
                                pixelWidth: 1280, pixelHeight: 720, scale: 2)
        #expect(StatusBarController.title(for: shot, formatter: formatter) == "00:00  ·  1280 × 720")
    }
}
