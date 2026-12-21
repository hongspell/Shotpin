import AppKit

/// What the general pasteboard currently offers for pinning.
enum ClipboardContent {
    case image(CapturedImage)
    case text(String)
}

@MainActor
enum ClipboardReader {
    /// An image if there is one, else non-empty text, else `nil`.
    static func read(from pasteboard: NSPasteboard = .general) -> ClipboardContent? {
        if let image = image(from: pasteboard) {
            return .image(image)
        }
        if let text = pasteboard.string(forType: .string),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .text(text)
        }
        return nil
    }

    private static func image(from pasteboard: NSPasteboard) -> CapturedImage? {
        guard pasteboard.canReadObject(forClasses: [NSImage.self], options: nil),
              let image = NSImage(pasteboard: pasteboard),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              image.size.width > 0 else { return nil }
        // Pixel width over point width recovers the density the image was captured at.
        let scale = max(CGFloat(cgImage.width) / image.size.width, 1)
        return CapturedImage(image: cgImage, scale: scale)
    }
}
