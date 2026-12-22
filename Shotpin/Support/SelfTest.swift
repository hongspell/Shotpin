#if DEBUG
import AVFoundation
import AppKit

/// Debug-only smoke test of the paths unit tests cannot reach (they need Screen Recording
/// permission): freezing the screen, cropping, recording and GIF transcoding.
///
///     open -n build/Shotpin.app --args --self-test /path/to/output-directory
///
/// Writes `report.txt`, `crop.png`, `recording.mp4`, `frame.png` and `recording.gif` there, then quits.
@MainActor
enum SelfTest {
    static var outputDirectory: URL? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--self-test"), index + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
    }

    static func run(in directory: URL) async {
        var report: [String] = []
        func note(_ line: String) { report.append(line) }
        defer {
            try? report.joined(separator: "\n").write(to: directory.appendingPathComponent("report.txt"),
                                                      atomically: true, encoding: .utf8)
            NSApp.terminate(nil)
        }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        note("screenAccess=\(PermissionManager.hasScreenAccess)")
        guard PermissionManager.hasScreenAccess else { return }

        do {
            let displays = DisplayInfo.current()
            note("displays=\(displays.count)")
            await ScreenCapturer.prewarm()
            let clock = ContinuousClock()
            var snapshots: [DisplaySnapshot] = []
            let elapsed = try await clock.measure { snapshots = try await ScreenCapturer.captureAll(displays) }
            note("freeze=\(elapsed)")
            for snapshot in snapshots {
                let display = snapshot.display
                note("display \(display.displayID) points=\(Int(display.frame.width))x\(Int(display.frame.height))"
                    + " scale=\(display.scale) image=\(snapshot.image.width)x\(snapshot.image.height)")
            }
            guard let main = snapshots.first(where: { $0.display.cgBounds.origin == .zero }) ?? snapshots.first else {
                return
            }
            let display = main.display
            note("windows=\(WindowDetector.currentWindows().count)")

            // Screenshot crop.
            let selection = CGRect(x: 100, y: 100, width: 640, height: 360)
            let pixelRect = ScreenGeometry.pixelRect(selection, scale: display.scale)
            if let cropped = ImageCropper.crop(main.image, pixelRect: pixelRect, scale: display.scale) {
                try FileSaver.savePNG(CapturedImage(image: cropped, scale: display.scale),
                                      to: directory.appendingPathComponent("crop.png"))
                note("crop=\(cropped.width)x\(cropped.height)")
            }

            // Three seconds of video with the frame and HUD on screen.
            let screenRect = ScreenGeometry.toAppKitGlobal(selection, displayFrame: display.frame)
            let frame = RecordFrameWindow(around: screenRect)
            let hud = RecordHUD(below: screenRect, on: display.frame)
            frame.orderFrontRegardless()
            hud.orderFrontRegardless()
            hud.startTimer()
            let movieURL = directory.appendingPathComponent("recording.mp4")
            try? FileManager.default.removeItem(at: movieURL)
            let session = try RecordSession(
                configuration: RecordSession.Configuration(
                    displayID: display.displayID,
                    geometry: RecordingGeometry(selection: selection, scale: display.scale),
                    fps: 30, showsCursor: true, systemAudio: true, microphone: false, outputURL: movieURL,
                    excludedWindowIDs: [CGWindowID(frame.windowNumber), CGWindowID(hud.windowNumber)]),
                onInterrupted: { _ in })
            try await session.start()
            try await Task.sleep(for: .seconds(3))
            let movie = await session.stop()
            hud.stopTimer()
            hud.close()
            frame.close()
            guard let movie else {
                note("recording=FAILED")
                return
            }
            let asset = AVURLAsset(url: movie)
            let duration = try await asset.load(.duration).seconds
            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            let audioTracks = try await asset.loadTracks(withMediaType: .audio)
            let size = try await videoTracks.first?.load(.naturalSize) ?? .zero
            note("recording duration=\(duration) size=\(Int(size.width))x\(Int(size.height))"
                + " video=\(videoTracks.count) audio=\(audioTracks.count)")
            let generator = AVAssetImageGenerator(asset: asset)
            let still = try await generator.image(at: CMTime(seconds: 1, preferredTimescale: 600)).image
            try FileSaver.savePNG(CapturedImage(image: still, scale: 1), to: directory.appendingPathComponent("frame.png"))

            // GIF from the same movie.
            let gifURL = directory.appendingPathComponent("recording.gif")
            let (progress, task) = GifEncoder.encode(movie: movie, to: gifURL,
                                                     options: GifEncoder.Options(fps: 12, maxWidth: 960))
            for await _ in progress {}
            try await task.value
            let gifSize = (try? FileManager.default.attributesOfItem(atPath: gifURL.path)[.size] as? Int) ?? 0
            note("gif bytes=\(gifSize)")

            // History: remember a screenshot and the two recordings, then read the menu back.
            let store = HistoryStore(directory: directory.appendingPathComponent("history", isDirectory: true))
            let coordinator = CaptureCoordinator(history: store)
            let statusBar = StatusBarController(coordinator: coordinator)
            if let cropped = ImageCropper.crop(main.image, pixelRect: pixelRect, scale: display.scale) {
                await store.addScreenshot(CapturedImage(image: cropped, scale: display.scale), limit: 50)
            }
            coordinator.rememberRecording(movie, kind: .video)
            coordinator.rememberRecording(gifURL, kind: .gif)
            if let submenu = statusBar.menu.items.compactMap(\.submenu).first {
                statusBar.menuNeedsUpdate(submenu)
                for item in submenu.items where !item.isSeparatorItem {
                    note("history item: \(item.title) image=\(item.image != nil)")
                }
                if let shot = submenu.items.last(where: { $0.representedObject != nil }) {
                    statusBar.openHistoryEntry(shot)
                    let pinned = NSApp.windows.compactMap { $0 as? PinWindow }
                    note("history pin windows=\(pinned.count) size=\(pinned.first?.frame.size ?? .zero)")
                    pinned.forEach { $0.close() }
                }
            }
            coordinator.clearHistory()
            let left = (try? FileManager.default.contentsOfDirectory(atPath: store.directory.path)) ?? []
            note("history after clear: entries=\(store.entries.count) files=\(left.sorted())"
                + " recordingKept=\(FileManager.default.fileExists(atPath: movie.path))")
            note("done")
        } catch {
            note("error=\(error)")
        }
    }
}
#endif
