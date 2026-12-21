import CoreGraphics

/// Pure math behind pin window zooming and opacity.
enum PinGeometry {
    static let scaleRange: ClosedRange<CGFloat> = 0.1...5.0
    static let opacityRange: ClosedRange<CGFloat> = 0.2...1.0

    static func clampScale(_ scale: CGFloat) -> CGFloat {
        min(max(scale, scaleRange.lowerBound), scaleRange.upperBound)
    }

    static func clampOpacity(_ opacity: CGFloat) -> CGFloat {
        min(max(opacity, opacityRange.lowerBound), opacityRange.upperBound)
    }

    /// The scale after one scroll event. Each scroll unit changes the size by 2%.
    static func scale(_ scale: CGFloat, scrolledBy delta: CGFloat) -> CGFloat {
        clampScale(scale * pow(1.02, delta))
    }

    /// The window frame for `scale`, keeping the image point under `anchor` where it is.
    /// `frame` and `anchor` are in the same (screen) coordinates.
    static func zoomedFrame(_ frame: CGRect, baseSize: CGSize, scale: CGFloat, anchor: CGPoint) -> CGRect {
        let newSize = CGSize(width: max((baseSize.width * scale).rounded(), 1),
                             height: max((baseSize.height * scale).rounded(), 1))
        guard frame.width > 0, frame.height > 0 else {
            return CGRect(origin: frame.origin, size: newSize)
        }
        let relativeX = (anchor.x - frame.minX) / frame.width
        let relativeY = (anchor.y - frame.minY) / frame.height
        return CGRect(x: anchor.x - relativeX * newSize.width,
                      y: anchor.y - relativeY * newSize.height,
                      width: newSize.width, height: newSize.height)
    }

    /// The largest scale ≤ 1 at which `size` fits into `fraction` of `available`.
    static func fittingScale(for size: CGSize, in available: CGSize, fraction: CGFloat = 0.9) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return 1 }
        return min(1, available.width * fraction / size.width, available.height * fraction / size.height)
    }
}
