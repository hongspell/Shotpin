import AVFoundation
import AppKit
import CoreGraphics

/// Screen recording and microphone permission checks.
@MainActor
enum PermissionManager {
    static var hasScreenAccess: Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Registers the app in System Settings › Screen Recording (shows the system prompt once).
    static func requestScreenAccess() {
        CGRequestScreenCaptureAccess()
    }

    static func openScreenRecordingSettings() {
        let string = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        if let url = URL(string: string) {
            NSWorkspace.shared.open(url)
        }
    }

    /// Asks for microphone access the first time; returns whether it is granted.
    static func requestMicrophoneAccess() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio)
        default: return false
        }
    }

    /// Starts a fresh copy of the app and quits this one.
    static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            if let error {
                Log.app.error("Relaunch failed: \(error.localizedDescription, privacy: .public)")
            }
            Task { @MainActor in NSApp.terminate(nil) }
        }
    }
}
