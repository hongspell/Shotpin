import AppKit

/// Recording: start, stop, interruption and delivering the finished file.
extension CaptureCoordinator {
    static let gifMaxDuration: Duration = .seconds(60)

    static var microphoneAvailable: Bool {
        if #available(macOS 15.0, *) { return true }
        return false
    }

    func recordingOptions(for mode: CaptureMode) -> RecordingOptions {
        RecordingOptions(
            systemAudio: mode == .video && settings.recordSystemAudio,
            microphone: mode == .video && Self.microphoneAvailable && settings.recordMicrophone,
            microphoneAvailable: Self.microphoneAvailable,
            fps: mode == .gif ? settings.gifFPS : settings.videoFPS)
    }

    /// Turning the microphone on asks for permission the first time; a refusal turns it back off.
    func toggleMicrophone(in overlay: OverlayController) {
        guard Self.microphoneAvailable else { return }
        if settings.recordMicrophone {
            settings.recordMicrophone = false
            overlay.setRecordingOptions(recordingOptions(for: overlay.mode))
            return
        }
        Task {
            let granted = await PermissionManager.requestMicrophoneAccess()
            settings.recordMicrophone = granted
            overlay.setRecordingOptions(recordingOptions(for: overlay.mode))
            if !granted {
                let alert = NSAlert()
                alert.messageText = L("record.microphoneDenied.title")
                alert.informativeText = L("record.microphoneDenied.body")
                alert.window.level = .screenSaver + 1
                alert.runModal()
            }
        }
    }

    // MARK: Start

    func startRecording(_ mode: CaptureMode, target: RecordingTarget) {
        let options = recordingOptions(for: mode)
        let directory = settings.recordingDirectory
        let showsCursor = settings.showsCursor
        guard state == .adjusting(mode) else { return }
        // Leaving the overlay un-freezes the screen.
        endFlow(with: .startRecording)

        let frame = RecordFrameWindow(around: target.screenRect)
        let hud = RecordHUD(below: target.screenRect, on: target.display.frame)
        hud.onStop = { [weak self] in self?.stopRecording() }
        frame.orderFrontRegardless()
        hud.orderFrontRegardless()
        recordFrame = frame
        recordHUD = hud

        do {
            // GIFs are recorded as a temporary movie and transcoded afterwards.
            let outputURL = mode == .gif
                ? FileManager.default.temporaryDirectory.appendingPathComponent("Shotpin-\(UUID().uuidString).mp4")
                : try FileSaver.destination(for: .mp4, in: directory)
            let session = try RecordSession(
                configuration: RecordSession.Configuration(
                    displayID: target.display.displayID,
                    geometry: RecordingGeometry(selection: target.localRect, scale: target.display.scale),
                    fps: options.fps,
                    showsCursor: showsCursor,
                    systemAudio: options.systemAudio,
                    microphone: options.microphone,
                    outputURL: outputURL,
                    excludedWindowIDs: [CGWindowID(frame.windowNumber), CGWindowID(hud.windowNumber)]),
                onInterrupted: { [weak self] _ in
                    Task { @MainActor in self?.stopRecording(interrupted: true) }
                })
            recordSession = session
            Task {
                do {
                    try await session.start()
                    guard recordSession === session else { return }
                    hud.startTimer()
                    if mode == .gif { scheduleGIFLimit() }
                } catch {
                    Log.record.error("Starting the recording failed: \(error.localizedDescription, privacy: .public)")
                    guard recordSession === session else { return }
                    stopRecording()
                }
            }
        } catch {
            Log.record.error("Preparing the recording failed: \(error.localizedDescription, privacy: .public)")
            stopRecording()
        }
    }

    private func scheduleGIFLimit() {
        recordLimitTask = Task { [weak self] in
            try? await Task.sleep(for: Self.gifMaxDuration)
            guard !Task.isCancelled else { return }
            self?.stopRecording()
        }
    }

    // MARK: Stop

    /// Stops the current recording: hotkey, HUD button, menu bar icon, GIF limit or interruption.
    func stopRecording(interrupted: Bool = false) {
        guard case .recording(let mode) = state, send(.stopRecording) else { return }
        recordLimitTask?.cancel()
        recordLimitTask = nil
        recordHUD?.stopTimer()
        recordHUD?.close()
        recordFrame?.close()
        recordHUD = nil
        recordFrame = nil
        let session = recordSession
        recordSession = nil

        Task {
            let movie = await session?.stop()
            await deliver(movie, mode: mode, interrupted: interrupted)
            send(.encodingFinished)
        }
    }

    private func deliver(_ movie: URL?, mode: CaptureMode, interrupted: Bool) async {
        guard let movie else {
            Notifier.shared.notifyFailure(title: L("record.failed.title"), message: L("record.failed.body"))
            return
        }
        if interrupted {
            Notifier.shared.notifyFailure(title: L("record.interrupted.title"),
                                          message: L("record.interrupted.body"))
        }
        switch mode {
        case .video, .screenshot:
            Log.record.info("Saved \(movie.path, privacy: .public)")
            rememberRecording(movie, kind: .video)
            Notifier.shared.notifySaved(movie, title: L("record.saved.video"))
        case .gif:
            await deliverGIF(from: movie)
        }
    }
}

extension CaptureCoordinator {
    /// Transcodes the temporary movie into a GIF, shows progress, then saves, copies and notifies.
    func deliverGIF(from movie: URL) async {
        defer { try? FileManager.default.removeItem(at: movie) }
        let options = GifEncoder.Options(fps: settings.gifFPS, maxWidth: settings.gifMaxWidth)
        do {
            let destination = try FileSaver.destination(for: .gif, in: settings.recordingDirectory)
            let (progress, task) = GifEncoder.encode(movie: movie, to: destination, options: options)
            let window = GifProgressWindow()
            window.onCancel = { task.cancel() }
            window.show()
            defer { window.close() }
            for await value in progress {
                window.progress = value
            }
            try await task.value
            ClipboardWriter.write(fileURL: destination)
            Log.record.info("Saved \(destination.path, privacy: .public)")
            rememberRecording(destination, kind: .gif)
            Notifier.shared.notifySaved(destination, title: L("record.saved.gif"))
        } catch is CancellationError {
            Log.record.info("GIF transcoding cancelled")
        } catch {
            Log.record.error("GIF transcoding failed: \(error.localizedDescription, privacy: .public)")
            Notifier.shared.notifyFailure(title: L("record.failed.title"), message: error.localizedDescription)
        }
    }
}
