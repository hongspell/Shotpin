import AppKit

/// The "History" submenu, rebuilt every time it opens.
extension StatusBarController: NSMenuDelegate {
    static let historyMenuLimit = 20

    func makeHistoryItem() -> NSMenuItem {
        let item = NSMenuItem(title: L("menu.history"), action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: L("menu.history"))
        submenu.delegate = self
        item.submenu = submenu
        return item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu !== self.menu else {
            refreshShortcutHints()
            return
        }
        menu.removeAllItems()
        let entries = coordinator.historyEntries()
        guard !entries.isEmpty else {
            let empty = NSMenuItem(title: L("menu.history.empty"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
            return
        }
        for entry in entries.prefix(Self.historyMenuLimit) {
            let item = NSMenuItem(title: Self.title(for: entry), action: #selector(openHistoryEntry(_:)),
                                  keyEquivalent: "")
            item.target = self
            item.representedObject = entry.id
            item.image = coordinator.history.thumbnail(for: entry)
                ?? NSImage(systemSymbolName: "film", accessibilityDescription: nil)
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let clear = NSMenuItem(title: L("menu.history.clear"), action: #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)
    }

    static func title(for entry: HistoryEntry, formatter: DateFormatter = historyDateFormatter) -> String {
        var parts = [formatter.string(from: entry.date)]
        switch entry.kind {
        case .screenshot: break
        case .gif: parts.append("GIF")
        case .video: parts.append(L("menu.history.video"))
        }
        if entry.pixelWidth > 0, entry.pixelHeight > 0 {
            parts.append("\(entry.pixelWidth) × \(entry.pixelHeight)")
        }
        return parts.joined(separator: "  ·  ")
    }

    static let historyDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm:ss"
        return formatter
    }()

    @objc func openHistoryEntry(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let entry = coordinator.history.entries.first(where: { $0.id == id }) else { return }
        coordinator.openHistoryEntry(entry)
    }

    @objc func clearHistory() {
        coordinator.clearHistory()
    }
}
