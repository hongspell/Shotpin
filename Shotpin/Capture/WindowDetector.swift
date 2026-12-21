import CoreGraphics
import Foundation

/// The geometry of one on-screen window, in CG global points.
struct WindowInfo: Equatable, Sendable {
    let frame: CGRect
    let layer: Int
    let ownerPID: pid_t
}

/// Window list snapshot and hit-testing for hover highlighting.
enum WindowDetector {
    static let minimumSize: CGFloat = 40

    /// On-screen windows in front-to-back order, already filtered for highlighting.
    static func currentWindows(excludingPID pid: pid_t = ProcessInfo.processInfo.processIdentifier) -> [WindowInfo] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[CFString: Any]] else {
            return []
        }
        let windows = list.compactMap { entry -> WindowInfo? in
            guard let boundsDictionary = entry[kCGWindowBounds] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary),
                  let layer = entry[kCGWindowLayer] as? Int,
                  let ownerPID = entry[kCGWindowOwnerPID] as? Int else { return nil }
            return WindowInfo(frame: frame, layer: layer, ownerPID: pid_t(ownerPID))
        }
        return selectable(windows, excludingPID: pid)
    }

    /// Keeps normal (layer 0) windows of other processes that are at least 40×40, in Z order.
    static func selectable(_ windows: [WindowInfo], excludingPID pid: pid_t) -> [WindowInfo] {
        windows.filter { window in
            window.layer == 0
                && window.ownerPID != pid
                && window.frame.width >= minimumSize
                && window.frame.height >= minimumSize
        }
    }

    /// The area a click at `point` selects: the frontmost window under the point, clipped to
    /// the display, or the whole display if there is none. All in CG global points.
    static func hitTest(_ point: CGPoint, windows: [WindowInfo], displayBounds: CGRect) -> CGRect {
        for window in windows where window.frame.contains(point) {
            let visible = window.frame.intersection(displayBounds)
            if !visible.isNull, visible.width >= 1, visible.height >= 1 {
                return visible
            }
        }
        return displayBounds
    }
}
