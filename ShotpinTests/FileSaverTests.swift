import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Shotpin

@Suite struct FileSaverTests {
    private func date() throws -> Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 3
        components.day = 7
        components.hour = 9
        components.minute = 5
        components.second = 2
        components.timeZone = TimeZone(identifier: "UTC")
        return try #require(Calendar(identifier: .gregorian).date(from: components))
    }

    @Test func fileNames() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        #expect(FileSaver.fileName(for: .png, date: try date(), timeZone: utc) == "Shotpin_2026-03-07_09.05.02.png")
        #expect(FileSaver.fileName(for: .mp4, date: try date(), timeZone: utc) == "Shotpin_2026-03-07_09.05.02.mp4")
        #expect(FileSaver.fileName(for: .gif, date: try date(), timeZone: utc) == "Shotpin_2026-03-07_09.05.02.gif")
    }

    @Test func fileNameUsesTheGivenTimeZone() throws {
        let shanghai = try #require(TimeZone(identifier: "Asia/Shanghai"))
        #expect(FileSaver.fileName(for: .png, date: try date(), timeZone: shanghai) == "Shotpin_2026-03-07_17.05.02.png")
    }

    @Test func uniqueURLAppendsCounter() {
        let directory = URL(fileURLWithPath: "/tmp/shots", isDirectory: true)
        let taken: Set<String> = ["a.png", "a_2.png"]
        let exists: (URL) -> Bool = { taken.contains($0.lastPathComponent) }
        #expect(FileSaver.uniqueURL(in: directory, fileName: "b.png", exists: exists).lastPathComponent == "b.png")
        #expect(FileSaver.uniqueURL(in: directory, fileName: "a.png", exists: exists).lastPathComponent == "a_3.png")
    }

    @Test func pngCarriesPixelSizeAndDPI() throws {
        let context = try #require(CGContext(
            data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try #require(context.makeImage())
        let captured = CapturedImage(image: image, scale: 2)
        #expect(captured.pointSize == CGSize(width: 20, height: 10))

        let data = try FileSaver.pngData(captured)
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 40)
        #expect(properties[kCGImagePropertyPixelHeight] as? Int == 20)
        let dpi = try #require(properties[kCGImagePropertyDPIWidth] as? Double)
        #expect(abs(dpi - 144) < 0.5)
    }

    @Test func savePNGCreatesTheDirectory() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShotpinTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let context = try #require(CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try #require(context.makeImage())
        let url = try FileSaver.savePNG(CapturedImage(image: image, scale: 1), in: directory)
        #expect(FileManager.default.fileExists(atPath: url.path))
        #expect(url.lastPathComponent.hasPrefix("Shotpin_"))
        #expect(url.pathExtension == "png")
    }
}
