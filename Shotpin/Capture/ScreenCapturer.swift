import AppKit
@preconcurrency import ScreenCaptureKit

/// Geometry of one display, read on the main thread and passed to background capture.
struct DisplayInfo: Sendable, Equatable {
    let displayID: CGDirectDisplayID
    /// AppKit global frame, in points.
    let frame: CGRect
    /// CG global bounds, in points (origin at the primary display's top-left corner).
    let cgBounds: CGRect
    let scale: CGFloat

    @MainActor
    static func current() -> [DisplayInfo] {
        NSScreen.screens.compactMap { screen in
            let key = NSDeviceDescriptionKey("NSScreenNumber")
            guard let number = screen.deviceDescription[key] as? NSNumber else { return nil }
            let displayID = number.uint32Value
            return DisplayInfo(displayID: displayID, frame: screen.frame, cgBounds: CGDisplayBounds(displayID),
                               scale: screen.backingScaleFactor)
        }
    }
}

/// One frozen frame of one display.
struct DisplaySnapshot: @unchecked Sendable {
    let display: DisplayInfo
    /// Physical pixels: point size × scale.
    let image: CGImage
}

enum ScreenCapturerError: Error {
    case noDisplays
}

/// Single-frame capture with ScreenCaptureKit.
enum ScreenCapturer {
    /// The first `SCShareableContent` query is slow; do it once after launch.
    static func prewarm() async {
        _ = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    }

    /// Captures every display concurrently and returns once all frames are ready.
    static func captureAll(_ displays: [DisplayInfo]) async throws -> [DisplaySnapshot] {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let snapshots = try await withThrowingTaskGroup(of: DisplaySnapshot.self) { group in
            for info in displays {
                guard let display = content.displays.first(where: { $0.displayID == info.displayID }) else {
                    Log.capture.warning("No SCDisplay for display \(info.displayID)")
                    continue
                }
                group.addTask {
                    let filter = SCContentFilter(display: display, excludingWindows: [])
                    let configuration = SCStreamConfiguration()
                    configuration.width = Int((info.frame.width * info.scale).rounded())
                    configuration.height = Int((info.frame.height * info.scale).rounded())
                    configuration.showsCursor = false
                    configuration.captureResolution = .best
                    let image = try await SCScreenshotManager.captureImage(
                        contentFilter: filter, configuration: configuration)
                    return DisplaySnapshot(display: info, image: image)
                }
            }
            var result: [DisplaySnapshot] = []
            for try await snapshot in group {
                result.append(snapshot)
            }
            return result
        }
        guard !snapshots.isEmpty else { throw ScreenCapturerError.noDisplays }
        return snapshots
    }
}
