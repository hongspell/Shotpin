import CoreGraphics
import Testing
@testable import Shotpin

@Suite struct ImageCropperTests {
    /// 8×8 image: left half red, right half blue.
    private func source() throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 8))
        context.setFillColor(CGColor(red: 0, green: 0, blue: 1, alpha: 1))
        context.fill(CGRect(x: 4, y: 0, width: 4, height: 8))
        return try #require(context.makeImage())
    }

    private func pixel(_ image: CGImage, x: Int, y: Int) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 4)
        let context = try #require(CGContext(
            data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        // Top-left based lookup.
        context.draw(image, in: CGRect(x: -x, y: -(image.height - 1 - y), width: image.width, height: image.height))
        return bytes
    }

    @Test func cropHasRequestedPixelSize() throws {
        let cropped = try #require(ImageCropper.crop(try source(), pixelRect: CGRect(x: 2, y: 1, width: 4, height: 3), scale: 2))
        #expect(cropped.width == 4)
        #expect(cropped.height == 3)
        #expect(try pixel(cropped, x: 0, y: 0)[0] > 200)   // red part
        #expect(try pixel(cropped, x: 3, y: 0)[2] > 200)   // blue part
    }

    @Test func cropIsClampedToTheImage() throws {
        let cropped = try #require(ImageCropper.crop(try source(), pixelRect: CGRect(x: 6, y: 6, width: 10, height: 10), scale: 1))
        #expect(cropped.width == 2)
        #expect(cropped.height == 2)
        #expect(ImageCropper.crop(try source(), pixelRect: CGRect(x: 20, y: 20, width: 4, height: 4), scale: 1) == nil)
    }

    @Test func overlayDrawsInTopLeftPointCoordinates() throws {
        let cropped = try #require(ImageCropper.crop(try source(), pixelRect: CGRect(x: 0, y: 0, width: 8, height: 8), scale: 2) { context in
            context.setFillColor(CGColor(red: 0, green: 1, blue: 0, alpha: 1))
            // 1×1 point at the top-left corner = 2×2 pixels at scale 2.
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        })
        #expect(try pixel(cropped, x: 1, y: 1)[1] > 200)
        #expect(try pixel(cropped, x: 2, y: 2)[1] < 50)
        #expect(try pixel(cropped, x: 0, y: 7)[1] < 50)
    }
}
