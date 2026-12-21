import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum OutputKind: Sendable {
    case png, mp4, gif

    var fileExtension: String {
        switch self {
        case .png: return "png"
        case .mp4: return "mp4"
        case .gif: return "gif"
        }
    }
}

enum FileSaverError: Error {
    case encodingFailed
}

/// File naming, PNG encoding and writing to the save directories.
enum FileSaver {
    /// `Shotpin_yyyy-MM-dd_HH.mm.ss.<ext>`
    static func fileName(for kind: OutputKind, date: Date = Date(), timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd_HH.mm.ss"
        return "Shotpin_\(formatter.string(from: date)).\(kind.fileExtension)"
    }

    /// Returns a URL in `directory` that does not exist yet, appending `_2`, `_3`, … if needed.
    static func uniqueURL(in directory: URL, fileName: String,
                          exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> URL {
        let candidate = directory.appendingPathComponent(fileName)
        guard exists(candidate) else { return candidate }
        let ext = candidate.pathExtension
        let stem = candidate.deletingPathExtension().lastPathComponent
        var index = 2
        while true {
            let next = directory.appendingPathComponent("\(stem)_\(index).\(ext)")
            if !exists(next) { return next }
            index += 1
        }
    }

    /// PNG data in physical pixels, tagged with the DPI that makes it display at its point size.
    static func pngData(_ captured: CapturedImage) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data, UTType.png.identifier as CFString, 1, nil) else {
            throw FileSaverError.encodingFailed
        }
        let dpi = 72 * captured.scale
        let properties: [CFString: Any] = [
            kCGImagePropertyDPIWidth: dpi,
            kCGImagePropertyDPIHeight: dpi,
        ]
        CGImageDestinationAddImage(destination, captured.image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw FileSaverError.encodingFailed
        }
        return data as Data
    }

    /// The destination for a new file of `kind` in `directory` (created if missing).
    static func destination(for kind: OutputKind, in directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return uniqueURL(in: directory, fileName: fileName(for: kind))
    }

    /// Encodes and writes a screenshot. Safe to call off the main thread.
    @discardableResult
    static func savePNG(_ captured: CapturedImage, to url: URL) throws -> URL {
        try pngData(captured).write(to: url, options: .atomic)
        return url
    }

    @discardableResult
    static func savePNG(_ captured: CapturedImage, in directory: URL) throws -> URL {
        try savePNG(captured, to: destination(for: .png, in: directory))
    }
}
