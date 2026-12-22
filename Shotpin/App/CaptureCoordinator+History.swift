import AppKit

/// History: what gets remembered and what happens when an entry is picked.
extension CaptureCoordinator {
    func remember(_ image: CapturedImage) {
        let limit = settings.historyLimit
        guard limit > 0 else { return }
        Task { await history.addScreenshot(image, limit: limit) }
    }

    func rememberRecording(_ url: URL, kind: HistoryEntry.Kind) {
        history.addRecording(url, kind: kind, limit: settings.historyLimit)
    }

    /// Entries whose files still exist, newest first.
    func historyEntries() -> [HistoryEntry] {
        history.trim(to: settings.historyLimit)
        history.removeMissing()
        return history.entries
    }

    /// Screenshots come back as a pin (copy or save it from its context menu);
    /// recordings are shown in Finder.
    func openHistoryEntry(_ entry: HistoryEntry) {
        switch entry.kind {
        case .screenshot:
            guard let image = history.image(for: entry) else {
                history.removeMissing()
                return
            }
            pins.pinCentered(image)
        case .gif, .video:
            NSWorkspace.shared.activateFileViewerSelecting([history.fileURL(for: entry)])
        }
    }

    func clearHistory() {
        history.clear()
    }
}
