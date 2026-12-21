import AppKit

/// Writes results to the general pasteboard.
@MainActor
enum ClipboardWriter {
    /// Encodes off the main thread, then puts PNG data on the pasteboard.
    static func write(_ captured: CapturedImage) {
        Task {
            do {
                let data = try await Task.detached(priority: .userInitiated) {
                    try FileSaver.pngData(captured)
                }.value
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setData(data, forType: .png)
            } catch {
                Log.output.error("Copy failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    static func write(text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    /// Puts a file on the pasteboard (used for finished GIFs).
    static func write(fileURL: URL) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([fileURL as NSURL])
    }
}
