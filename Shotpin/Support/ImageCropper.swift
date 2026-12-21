import CoreGraphics

/// Cuts the selection out of a frozen frame into a standalone bitmap.
enum ImageCropper {
    /// Copies `pixelRect` of `image` into a new image that does not keep the source alive.
    ///
    /// `overlay` draws on top (annotations). Its context is set up in points with the origin at
    /// the top-left corner of the crop and y growing downwards, matching the overlay view.
    static func crop(_ image: CGImage, pixelRect: CGRect, scale: CGFloat,
                     overlay: ((CGContext) -> Void)? = nil) -> CGImage? {
        let rect = pixelRect.integral.intersection(
            CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard !rect.isNull, rect.width >= 1, rect.height >= 1,
              let cropped = image.cropping(to: rect) else { return nil }
        let width = Int(rect.width)
        let height = Int(rect.height)
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let colorSpace = image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil }
            ?? CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: colorSpace, bitmapInfo: bitmapInfo)
            ?? CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                         bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmapInfo)
        else { return nil }
        context.interpolationQuality = .none
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: width, height: height))
        if let overlay {
            context.interpolationQuality = .high
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: scale, y: -scale)
            overlay(context)
        }
        return context.makeImage()
    }
}
