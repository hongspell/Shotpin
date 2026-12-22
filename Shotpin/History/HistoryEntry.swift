import Foundation

/// One remembered capture.
struct HistoryEntry: Codable, Equatable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable {
        case screenshot, gif, video
    }

    let id: UUID
    let date: Date
    let kind: Kind
    /// Screenshots: a file name inside the history directory (the store owns the file).
    /// Recordings: the absolute path of the file the user saved (the store only points at it).
    let path: String
    let pixelWidth: Int
    let pixelHeight: Int
    /// Pixels per point at capture time; 1 for recordings.
    let scale: Double

    var isOwnedFile: Bool { kind == .screenshot }
}

/// The pure part of the history: ordering and the size limit.
enum HistoryIndex {
    /// Puts `entry` first and cuts the list to `limit`. Returns what stays and what fell off.
    static func adding(_ entry: HistoryEntry, to entries: [HistoryEntry],
                       limit: Int) -> (kept: [HistoryEntry], removed: [HistoryEntry]) {
        trimming([entry] + entries.filter { $0.id != entry.id }, to: limit)
    }

    static func trimming(_ entries: [HistoryEntry], to limit: Int) -> (kept: [HistoryEntry], removed: [HistoryEntry]) {
        let count = max(limit, 0)
        return (Array(entries.prefix(count)), Array(entries.dropFirst(count)))
    }
}
