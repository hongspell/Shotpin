import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The parts of a single-frame GIF needed to re-use it as one frame of an animation.
struct GifFrameData: Equatable {
    var left: UInt16
    var top: UInt16
    var width: UInt16
    var height: UInt16
    var interlaced: Bool
    /// RGB triplets; 2, 4, … 256 entries.
    var colorTable: Data
    /// LZW minimum code size followed by the data sub-blocks and their terminator.
    var imageData: Data

    /// Pulls the first image out of a GIF file's bytes. Returns `nil` for malformed data.
    static func parse(_ gif: Data) -> GifFrameData? {
        let bytes = [UInt8](gif)
        guard bytes.count > 13, bytes[0] == 0x47, bytes[1] == 0x49, bytes[2] == 0x46 else { return nil }
        func word(_ index: Int) -> UInt16 { UInt16(bytes[index]) | UInt16(bytes[index + 1]) << 8 }
        func tableLength(_ packed: UInt8) -> Int { 3 * (1 << (Int(packed & 0x07) + 1)) }
        /// Skips a chain of length-prefixed sub-blocks; returns the index after the terminator.
        func skipSubBlocks(from start: Int) -> Int? {
            var index = start
            while index < bytes.count {
                let length = Int(bytes[index])
                index += 1
                if length == 0 { return index }
                index += length
            }
            return nil
        }

        var index = 13
        var globalTable: Data?
        if bytes[10] & 0x80 != 0 {
            let length = tableLength(bytes[10])
            guard index + length <= bytes.count else { return nil }
            globalTable = Data(bytes[index..<index + length])
            index += length
        }
        while index < bytes.count {
            switch bytes[index] {
            case 0x21:   // extension: introducer, label, sub-blocks
                guard let next = skipSubBlocks(from: index + 2) else { return nil }
                index = next
            case 0x2C:   // image descriptor
                guard index + 10 <= bytes.count else { return nil }
                let packed = bytes[index + 9]
                var frame = GifFrameData(left: word(index + 1), top: word(index + 3),
                                         width: word(index + 5), height: word(index + 7),
                                         interlaced: packed & 0x40 != 0, colorTable: Data(), imageData: Data())
                index += 10
                var table = globalTable
                if packed & 0x80 != 0 {
                    let length = tableLength(packed)
                    guard index + length <= bytes.count else { return nil }
                    table = Data(bytes[index..<index + length])
                    index += length
                }
                guard let table, index < bytes.count, let end = skipSubBlocks(from: index + 1) else { return nil }
                frame.colorTable = table
                frame.imageData = Data(bytes[index..<end])
                return frame
            default:     // trailer or garbage before any image
                return nil
            }
        }
        return nil
    }
}

/// Writes an animated GIF one frame at a time.
///
/// `CGImageDestination` keeps every frame of an animation in memory until it is finalized
/// (about 2 MB per 960×540 frame). Here ImageIO still does the palette and LZW work, but for
/// one frame at a time; the frames are then appended to the file as they come, so memory use
/// does not grow with the length of the recording.
struct GifStreamWriter {
    enum WriterError: Error {
        case cannotCreateFile
        case frameEncodingFailed
    }

    private let handle: FileHandle

    init(url: URL, width: Int, height: Int) throws {
        guard FileManager.default.createFile(atPath: url.path, contents: nil) else {
            throw WriterError.cannotCreateFile
        }
        handle = try FileHandle(forWritingTo: url)
        var header = Data("GIF89a".utf8)
        header.append(contentsOf: Self.word(width) + Self.word(height))
        header.append(contentsOf: [0x70, 0x00, 0x00])   // no global color table
        // NETSCAPE2.0 application extension: loop forever.
        header.append(contentsOf: [0x21, 0xFF, 0x0B])
        header.append(Data("NETSCAPE2.0".utf8))
        header.append(contentsOf: [0x03, 0x01, 0x00, 0x00, 0x00])
        try handle.write(contentsOf: header)
    }

    /// Appends `image`, shown for `delay` seconds.
    func append(_ image: CGImage, delay: Double) throws {
        let single = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(single, UTType.gif.identifier as CFString, 1, nil)
        else { throw WriterError.frameEncodingFailed }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination), let frame = GifFrameData.parse(single as Data) else {
            throw WriterError.frameEncodingFailed
        }
        try handle.write(contentsOf: Self.block(for: frame, delay: delay))
    }

    func finish() throws {
        try handle.write(contentsOf: Data([0x3B]))
        try handle.close()
    }

    /// Abandons the file handle after an error or cancellation.
    func cancel() {
        try? handle.close()
    }

    /// Graphic control extension + image descriptor + local color table + image data.
    static func block(for frame: GifFrameData, delay: Double) -> Data {
        let centiseconds = min(max(Int((delay * 100).rounded()), 2), Int(UInt16.max))
        var data = Data([0x21, 0xF9, 0x04, 0x04])   // disposal: leave in place, no transparency
        data.append(contentsOf: word(centiseconds) + [0x00, 0x00])
        data.append(0x2C)
        data.append(contentsOf: word(Int(frame.left)) + word(Int(frame.top))
            + word(Int(frame.width)) + word(Int(frame.height)))
        let entries = max(frame.colorTable.count / 3, 2)
        let sizeBits = UInt8(max(Int(log2(Double(entries)).rounded(.up)) - 1, 0))
        data.append(0x80 | (frame.interlaced ? 0x40 : 0) | sizeBits)
        data.append(frame.colorTable)
        data.append(frame.imageData)
        return data
    }

    private static func word(_ value: Int) -> [UInt8] {
        [UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF)]
    }
}
