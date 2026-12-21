import AppKit
@preconcurrency import UserNotifications

/// System notifications for finished recordings. Clicking one reveals the file in Finder.
@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    private nonisolated static let pathKey = "path"

    /// Must be called once at launch so clicks on old notifications are handled.
    func activate() {
        UNUserNotificationCenter.current().delegate = self
    }

    func notifySaved(_ url: URL, title: String) {
        let center = UNUserNotificationCenter.current()
        let path = url.path
        let name = url.lastPathComponent
        Task {
            do {
                guard try await center.requestAuthorization(options: [.alert]) else { return }
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = name
                content.userInfo = [Self.pathKey: path]
                try await center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content,
                                                           trigger: nil))
            } catch {
                Log.output.error("Notification failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func notifyFailure(title: String, message: String) {
        let center = UNUserNotificationCenter.current()
        Task {
            guard (try? await center.requestAuthorization(options: [.alert])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = message
            try? await center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content,
                                                        trigger: nil))
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        guard let path = response.notification.request.content.userInfo[Self.pathKey] as? String else { return }
        await MainActor.run {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        }
    }
}
