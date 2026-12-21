import CoreGraphics

enum AnnotationTool: String, CaseIterable, Sendable {
    case rectangle, ellipse, arrow, pen, text, mosaic, counter
}

/// An sRGB color that is `Equatable` and `Sendable` (unlike `CGColor`).
struct RGBAColor: Equatable, Sendable {
    var red: CGFloat
    var green: CGFloat
    var blue: CGFloat
    var alpha: CGFloat = 1

    var cgColor: CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    /// Black or white, whichever reads better on top of this color.
    var contrastingColor: RGBAColor {
        let luminance = 0.299 * red + 0.587 * green + 0.114 * blue
        return luminance > 0.6 ? RGBAColor(red: 0, green: 0, blue: 0) : RGBAColor(red: 1, green: 1, blue: 1)
    }

    /// The six preset colors offered in the style bar.
    static let presets: [RGBAColor] = [
        RGBAColor(red: 1.00, green: 0.23, blue: 0.19),  // red
        RGBAColor(red: 1.00, green: 0.80, blue: 0.00),  // yellow
        RGBAColor(red: 0.20, green: 0.78, blue: 0.35),  // green
        RGBAColor(red: 0.00, green: 0.48, blue: 1.00),  // blue
        RGBAColor(red: 1.00, green: 1.00, blue: 1.00),  // white
        RGBAColor(red: 0.00, green: 0.00, blue: 0.00),  // black
    ]
}

/// Color and one of three thickness levels. What a level means depends on the tool.
struct AnnotationStyle: Equatable, Sendable {
    static let levels = 1...3

    var color: RGBAColor = RGBAColor.presets[0]
    /// 1, 2 or 3.
    var level: Int = 2 {
        didSet { level = min(max(level, Self.levels.lowerBound), Self.levels.upperBound) }
    }

    /// Stroke width in points for shapes, arrows and the pen.
    var lineWidth: CGFloat { CGFloat(level) * 2 }
    var fontSize: CGFloat { [14, 20, 28][level - 1] }
    /// Mosaic block size in physical pixels.
    var mosaicBlock: Int { level * 6 }
    var counterRadius: CGFloat { [10, 13, 17][level - 1] }
}
