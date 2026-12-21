import CoreGraphics

/// Conversions between the coordinate spaces Shotpin deals with.
///
/// - CG global: origin at the top-left corner of the primary display, y grows downwards
///   (`CGWindowListCopyWindowInfo`, `CGDisplayBounds`, `CGWarpMouseCursorPosition`).
/// - AppKit global: origin at the bottom-left corner of the primary display, y grows upwards
///   (`NSScreen.frame`, `NSWindow.frame`, `NSEvent.mouseLocation`).
/// - Display local: origin at the top-left corner of one display, y grows downwards.
///   This is the space of the (flipped) overlay view and of `SCStreamConfiguration.sourceRect`.
///
/// Everything is in points; pixels only appear in `pixelRect`.
enum ScreenGeometry {
    /// CG global <-> AppKit global. The conversion is its own inverse.
    static func flipGlobal(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    static func flipGlobal(_ point: CGPoint, primaryHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: primaryHeight - point.y)
    }

    /// AppKit global rect -> display local rect, given the display's AppKit frame.
    static func toDisplayLocal(_ rect: CGRect, displayFrame: CGRect) -> CGRect {
        CGRect(x: rect.minX - displayFrame.minX,
               y: displayFrame.maxY - rect.maxY,
               width: rect.width,
               height: rect.height)
    }

    /// Display local rect -> AppKit global rect, given the display's AppKit frame.
    static func toAppKitGlobal(_ rect: CGRect, displayFrame: CGRect) -> CGRect {
        CGRect(x: displayFrame.minX + rect.minX,
               y: displayFrame.maxY - rect.maxY,
               width: rect.width,
               height: rect.height)
    }

    /// Display local point -> CG global point, given the display's CG bounds.
    static func toCGGlobal(_ point: CGPoint, displayBounds: CGRect) -> CGPoint {
        CGPoint(x: displayBounds.minX + point.x, y: displayBounds.minY + point.y)
    }

    /// Snaps a point rect to the display's pixel grid.
    static func snapToPixels(_ rect: CGRect, scale: CGFloat) -> CGRect {
        let pixels = pixelRect(rect, scale: scale)
        return CGRect(x: pixels.minX / scale, y: pixels.minY / scale,
                      width: pixels.width / scale, height: pixels.height / scale)
    }

    /// Point rect -> integral pixel rect (edges rounded to the nearest pixel).
    static func pixelRect(_ rect: CGRect, scale: CGFloat) -> CGRect {
        let minX = (rect.minX * scale).rounded()
        let minY = (rect.minY * scale).rounded()
        let maxX = (rect.maxX * scale).rounded()
        let maxY = (rect.maxY * scale).rounded()
        return CGRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }
}
