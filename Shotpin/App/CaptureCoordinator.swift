import AppKit

/// The only owner of the app's capture state. Overlay, Record, Pin and Output never talk to
/// each other; they report here and are driven from here.
@MainActor
final class CaptureCoordinator: OverlayControllerDelegate {
    private(set) var state: CaptureState = .idle {
        didSet { if state != oldValue { onStateChange?(state) } }
    }
    var onStateChange: ((CaptureState) -> Void)?

    let settings = Settings.shared
    private let permissionGuide = PermissionGuideController()
    private let settingsWindow = SettingsWindowController()
    let pins = PinManager()
    let history: HistoryStore
    private var overlay: OverlayController?

    // Recording (see CaptureCoordinator+Recording.swift)
    var recordSession: RecordSession?
    var recordFrame: RecordFrameWindow?
    var recordHUD: RecordHUD?
    var recordLimitTask: Task<Void, Never>?

    init(history: HistoryStore = HistoryStore()) {
        self.history = history
        pins.onCopy = { ClipboardWriter.write($0) }
        pins.onSave = { [settings] in Self.save($0, in: settings.imageDirectory) }
    }

    // MARK: State machine

    /// Every state change goes through here. Illegal transitions are logged and ignored.
    @discardableResult
    func send(_ event: CaptureEvent) -> Bool {
        guard let next = CaptureStateMachine.next(from: state, on: event) else {
            Log.app.info("Ignored \(String(describing: event), privacy: .public) in \(String(describing: self.state), privacy: .public)")
            return false
        }
        state = next
        return true
    }

    // MARK: Entry points (hotkeys, menu)

    func perform(_ action: HotkeyAction) {
        switch action {
        case .screenshot: start(.screenshot)
        case .recordGIF: start(.gif)
        case .recordVideo: start(.video)
        case .pinClipboard: pinClipboard()
        }
    }

    func showPermissionGuide() {
        permissionGuide.show()
    }

    /// Shows the screenshot folder or the recording folder in Finder, creating it if needed.
    func openSaveFolder(recordings: Bool) {
        let directory = recordings ? settings.recordingDirectory : settings.imageDirectory
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            NSWorkspace.shared.open(directory)
        } catch {
            Log.output.error("Cannot open \(directory.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Pins the clipboard image, or its text rendered as an image. Does nothing otherwise.
    func pinClipboard() {
        switch ClipboardReader.read() {
        case .image(let image):
            pins.pinCentered(image)
        case .text(let text):
            let scale = NSScreen.main?.backingScaleFactor ?? 2
            if let image = TextImageRenderer.render(text, scale: scale) {
                pins.pinCentered(image)
            }
        case nil:
            Log.app.info("Nothing on the clipboard to pin")
        }
    }

    func closeAllPins() {
        pins.closeAll()
    }

    func openSettings(tab: SettingsTabs.Tab? = nil) {
        settingsWindow.show(tab: tab)
    }

    // MARK: Capture flow

    private func start(_ mode: CaptureMode) {
        if case .recording(let current) = state {
            if current == mode { stopRecording() }
            return
        }
        guard PermissionManager.hasScreenAccess else {
            if state == .idle { permissionGuide.show() }
            return
        }
        guard send(.start(mode)) else { return }
        let displays = DisplayInfo.current()
        let windows = WindowDetector.currentWindows()
        Task {
            do {
                let snapshots = try await ScreenCapturer.captureAll(displays)
                guard state == .selecting(mode), overlay == nil else { return }
                let overlay = OverlayController(mode: mode, snapshots: snapshots, selectableWindows: windows,
                                                recordingOptions: recordingOptions(for: mode))
                overlay.delegate = self
                self.overlay = overlay
                overlay.show()
            } catch {
                Log.capture.error("Freezing the screen failed: \(error.localizedDescription, privacy: .public)")
                endFlow(with: .cancel)
            }
        }
    }

    /// Closes the overlay (releasing the frozen frames) and applies `event`.
    func endFlow(with event: CaptureEvent) {
        overlay?.close()
        overlay = nil
        send(event)
    }

    // MARK: OverlayControllerDelegate

    func overlayDidMakeSelection(_ overlay: OverlayController) {
        if send(.selectionMade) {
            overlay.setPhase(.adjusting)
        }
    }

    func overlay(_ overlay: OverlayController, didRequest action: OverlayAction) {
        switch action {
        case .cancel:
            // Esc first drops the annotation selection, then leaves.
            if state == .annotating, overlay.deselectAnnotation() { return }
            endFlow(with: .cancel)
        case .selectTool(let tool):
            if state == .annotating || send(.beginAnnotating) {
                overlay.beginAnnotating(with: tool)
            }
        case .toggleSystemAudio:
            settings.recordSystemAudio.toggle()
            overlay.setRecordingOptions(recordingOptions(for: overlay.mode))
        case .toggleMicrophone:
            toggleMicrophone(in: overlay)
        case .primary:
            if let mode = state.mode, mode.isRecording {
                if let target = overlay.recordingTarget() { startRecording(mode, target: target) }
                return
            }
            finishScreenshot { [settings] capture in
                ClipboardWriter.write(capture.image)
                if settings.autoSaveAfterCapture {
                    Self.save(capture.image, in: settings.imageDirectory)
                }
            }
        case .save(let chooseLocation):
            guard state.mode == .screenshot else { return }
            finishScreenshot { [settings] capture in
                if chooseLocation {
                    Self.saveWithPanel(capture.image, directory: settings.imageDirectory)
                } else {
                    Self.save(capture.image, in: settings.imageDirectory)
                }
            }
        case .pin:
            guard state.mode == .screenshot else { return }
            finishScreenshot { [pins] capture in
                pins.pin(capture.image, at: capture.screenRect)
            }
        case .copyColor(let hex):
            ClipboardWriter.write(text: hex)
            endFlow(with: .cancel)
        }
    }

    /// Crops the selection, leaves the overlay, then hands the image to `output`.
    private func finishScreenshot(_ output: (OverlayCapture) -> Void) {
        guard state == .adjusting(.screenshot) || state == .annotating,
              let capture = overlay?.capture() else { return }
        endFlow(with: .finish)
        remember(capture.image)
        output(capture)
    }

    // MARK: Saving

    private static func save(_ image: CapturedImage, in directory: URL) {
        Task.detached(priority: .userInitiated) {
            do {
                let url = try FileSaver.savePNG(image, in: directory)
                Log.output.info("Saved \(url.path, privacy: .public)")
            } catch {
                Log.output.error("Saving failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private static func saveWithPanel(_ image: CapturedImage, directory: URL) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.directoryURL = directory
        panel.nameFieldStringValue = FileSaver.fileName(for: .png)
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task.detached(priority: .userInitiated) {
            do {
                try FileSaver.savePNG(image, to: url)
            } catch {
                Log.output.error("Saving failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
