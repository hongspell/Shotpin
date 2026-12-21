// Draws the app icon and writes both the asset catalog PNGs and AppIcon.icns.
// Usage: swift scripts/make-icon.swift   (run from the repository root)
import AppKit

func drawIcon(pixels: Int) -> Data? {
    guard let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    let unit = CGFloat(pixels) / 1024
    context.scaleBy(x: unit, y: unit)

    // Rounded-square plate with the standard macOS icon margins.
    let plate = CGRect(x: 100, y: 100, width: 824, height: 824)
    let platePath = CGPath(roundedRect: plate, cornerWidth: 185, cornerHeight: 185, transform: nil)
    context.saveGState()
    context.addPath(platePath)
    context.clip()
    let colors = [CGColor(srgbRed: 0.16, green: 0.56, blue: 1.0, alpha: 1),
                  CGColor(srgbRed: 0.05, green: 0.27, blue: 0.78, alpha: 1)] as CFArray
    if let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors,
                                 locations: [0, 1]) {
        context.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100),
                                   options: [])
    }
    context.restoreGState()

    // Selection corners.
    context.setStrokeColor(CGColor(gray: 1, alpha: 1))
    context.setLineWidth(46)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    let frame = CGRect(x: 270, y: 270, width: 484, height: 484)
    let arm: CGFloat = 120
    for (corner, dx, dy) in [(CGPoint(x: frame.minX, y: frame.minY), 1.0, 1.0),
                             (CGPoint(x: frame.maxX, y: frame.minY), -1.0, 1.0),
                             (CGPoint(x: frame.minX, y: frame.maxY), 1.0, -1.0),
                             (CGPoint(x: frame.maxX, y: frame.maxY), -1.0, -1.0)] {
        context.move(to: CGPoint(x: corner.x + arm * dx, y: corner.y))
        context.addLine(to: corner)
        context.addLine(to: CGPoint(x: corner.x, y: corner.y + arm * dy))
        context.strokePath()
    }

    // The pin: a round head with a needle pointing down-left.
    context.setLineWidth(34)
    context.move(to: CGPoint(x: 512, y: 512))
    context.addLine(to: CGPoint(x: 410, y: 410))
    context.strokePath()
    context.setFillColor(CGColor(srgbRed: 1.0, green: 0.33, blue: 0.28, alpha: 1))
    context.fillEllipse(in: CGRect(x: 462, y: 462, width: 180, height: 180))
    context.setStrokeColor(CGColor(gray: 1, alpha: 1))
    context.setLineWidth(26)
    context.strokeEllipse(in: CGRect(x: 462, y: 462, width: 180, height: 180))

    guard let image = context.makeImage() else { return nil }
    return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
}

let fileManager = FileManager.default
let appIconSet = URL(fileURLWithPath: "Shotpin/Resources/Assets.xcassets/AppIcon.appiconset")
let iconSet = fileManager.temporaryDirectory.appendingPathComponent("Shotpin-\(UUID().uuidString).iconset")
try fileManager.createDirectory(at: appIconSet, withIntermediateDirectories: true)
try fileManager.createDirectory(at: iconSet, withIntermediateDirectories: true)

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        guard let png = drawIcon(pixels: points * scale) else { fatalError("Drawing failed") }
        let suffix = scale == 1 ? "" : "@2x"
        let name = "icon_\(points)x\(points)\(suffix).png"
        try png.write(to: appIconSet.appendingPathComponent(name))
        try png.write(to: iconSet.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}

let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: appIconSet.appendingPathComponent("Contents.json"))
let catalogInfo: [String: Any] = ["info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: catalogInfo, options: [.prettyPrinted, .sortedKeys])
    .write(to: URL(fileURLWithPath: "Shotpin/Resources/Assets.xcassets/Contents.json"))

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconSet.path, "-o", "Shotpin/Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
try? fileManager.removeItem(at: iconSet)
print(iconutil.terminationStatus == 0 ? "Wrote AppIcon.appiconset and AppIcon.icns" : "iconutil failed")
