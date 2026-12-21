import CoreGraphics

/// A finished image in physical pixels plus the scale it was captured at.
struct CapturedImage: @unchecked Sendable {
    let image: CGImage
    /// Pixels per point of the source display (2 on Retina).
    let scale: CGFloat

    var pointSize: CGSize {
        CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
    }
}
