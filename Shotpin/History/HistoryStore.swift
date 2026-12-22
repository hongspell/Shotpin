import AppKit
import ImageIO

/// Remembers recent captures so they can be brought back from the menu bar.
///
/// Screenshots are copied into the history directory as PNGs (also the ones that were only
/// copied to the clipboard); recordings are remembered by the path they were saved to.
@MainActor
final class HistoryStore {
    static let thumbnailPixels = 160

    let directory: URL
    private(set) var entries: [HistoryEntry] = []
    private var thumbnails: [UUID: NSImage] = [:]
    private var indexURL: URL { directory.appendingPathComponent("index.json") }

    init(directory: URL = HistoryStore.defaultDirectory) {
        self.directory = directory
        load()
    }

    static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        return base.appendingPathComponent("Shotpin/History", isDirectory: true)
    }

    // MARK: Adding

    /// Stores a copy of `image`. Encoding happens off the main thread.
    @discardableResult
    func addScreenshot(_ image: CapturedImage, limit: Int, date: Date = Date()) async -> HistoryEntry? {
        guard limit > 0 else { return nil }
        let id = UUID()
        let entry = HistoryEntry(id: id, date: date, kind: .screenshot, path: "\(id.uuidString).png",
                                 pixelWidth: image.image.width, pixelHeight: image.image.height,
                                 scale: Double(image.scale))
        let url = fileURL(for: entry)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try await Task.detached(priority: .utility) { _ = try FileSaver.savePNG(image, to: url) }.value
        } catch {
            Log.output.error("History: saving failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        insert(entry, limit: limit)
        return entry
    }

    /// Remembers a saved recording without copying it.
    @discardableResult
    func addRecording(_ url: URL, kind: HistoryEntry.Kind, pixelSize: CGSize = .zero, limit: Int,
                      date: Date = Date()) -> HistoryEntry? {
        guard limit > 0 else { return nil }
        let entry = HistoryEntry(id: UUID(), date: date, kind: kind, path: url.path,
                                 pixelWidth: Int(pixelSize.width), pixelHeight: Int(pixelSize.height), scale: 1)
        insert(entry, limit: limit)
        return entry
    }

    private func insert(_ entry: HistoryEntry, limit: Int) {
        let result = HistoryIndex.adding(entry, to: entries, limit: limit)
        entries = result.kept
        discard(result.removed)
        save()
    }

    // MARK: Removing

    /// Applies a new size limit (0 turns the history off and empties it).
    func trim(to limit: Int) {
        let result = HistoryIndex.trimming(entries, to: limit)
        guard !result.removed.isEmpty else { return }
        entries = result.kept
        discard(result.removed)
        save()
    }

    /// Forgets everything. Saved recordings stay where the user put them.
    func clear() {
        trim(to: 0)
    }

    /// Drops entries whose file is gone (a recording the user deleted or moved).
    func removeMissing() {
        let missing = entries.filter { !FileManager.default.fileExists(atPath: fileURL(for: $0).path) }
        guard !missing.isEmpty else { return }
        entries.removeAll { missing.contains($0) }
        discard(missing)
        save()
    }

    private func discard(_ removed: [HistoryEntry]) {
        for entry in removed {
            thumbnails[entry.id] = nil
            if entry.isOwnedFile {
                try? FileManager.default.removeItem(at: fileURL(for: entry))
            }
        }
    }

    // MARK: Reading

    func fileURL(for entry: HistoryEntry) -> URL {
        entry.isOwnedFile ? directory.appendingPathComponent(entry.path) : URL(fileURLWithPath: entry.path)
    }

    /// Loads a stored screenshot back at its original scale.
    func image(for entry: HistoryEntry) -> CapturedImage? {
        guard entry.kind == .screenshot,
              let source = CGImageSourceCreateWithURL(fileURL(for: entry) as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return CapturedImage(image: image, scale: CGFloat(entry.scale > 0 ? entry.scale : 1))
    }

    /// A small preview for menus; nil for recordings and unreadable files.
    func thumbnail(for entry: HistoryEntry) -> NSImage? {
        if let cached = thumbnails[entry.id] { return cached }
        guard entry.kind != .video,
              let source = CGImageSourceCreateWithURL(fileURL(for: entry) as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.thumbnailPixels,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let image = NSImage(cgImage: small, size: CGSize(width: small.width / 2, height: small.height / 2))
        thumbnails[entry.id] = image
        return image
    }

    // MARK: Persistence

    private func load() {
        guard let data = try? Data(contentsOf: indexURL) else { return }
        let decoder = JSONDecoder()
        do {
            entries = try decoder.decode([HistoryEntry].self, from: data)
        } catch {
            Log.output.error("History: unreadable index: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try encoder.encode(entries).write(to: indexURL, options: .atomic)
        } catch {
            Log.output.error("History: writing the index failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
