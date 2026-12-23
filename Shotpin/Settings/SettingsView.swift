import AppKit
@preconcurrency import KeyboardShortcuts
import SwiftUI

/// The settings window content. Deliberately free of `@State` so it also builds with the
/// Command Line Tools toolchain (which lacks SwiftUI's macro plugins).
struct SettingsView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var loginItem: LoginItem

    static let repositoryURL = URL(string: "https://github.com/hongspell/Shotpin")

    var body: some View {
        TabView {
            general.padding(.horizontal, 16).tabItem { Label(L("settings.general"), systemImage: "gearshape") }
            shortcuts.padding(.horizontal, 16).tabItem { Label(L("settings.shortcuts"), systemImage: "keyboard") }
            recording.padding(.horizontal, 16).tabItem { Label(L("settings.recording"), systemImage: "record.circle") }
            about.tabItem { Label(L("settings.about"), systemImage: "info.circle") }
        }
        // Wide enough for the longest English labels; the form clips rather than wraps them.
        .frame(width: 540)
        .padding(20)
    }

    // MARK: Tabs

    private var general: some View {
        Form {
            Toggle(L("settings.launchAtLogin"),
                   isOn: Binding(get: { loginItem.isEnabled }, set: { loginItem.setEnabled($0) }))
            if let error = loginItem.lastError {
                Text(error).font(.caption).foregroundColor(.red)
            }
            directoryRow(L("settings.imageDirectory"), url: settings.imageDirectory) {
                settings.imageDirectory = $0
            }
            directoryRow(L("settings.recordingDirectory"), url: settings.recordingDirectory) {
                settings.recordingDirectory = $0
            }
            Toggle(L("settings.autoSave"),
                   isOn: Binding(get: { settings.autoSaveAfterCapture }, set: { settings.autoSaveAfterCapture = $0 }))
            Picker(L("settings.history"),
                   selection: Binding(get: { settings.historyLimit }, set: { settings.historyLimit = $0 })) {
                ForEach(Settings.historyLimitOptions, id: \.self) { count in
                    Text(count == 0 ? L("settings.history.off") : L("settings.history.count", count)).tag(count)
                }
            }
            Text(L("settings.history.note"))
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var shortcuts: some View {
        Form {
            KeyboardShortcuts.Recorder(L("menu.screenshot"), name: .captureScreenshot)
            KeyboardShortcuts.Recorder(L("menu.pin"), name: .pinClipboard)
            KeyboardShortcuts.Recorder(L("menu.recordGIF"), name: .recordGIF)
            KeyboardShortcuts.Recorder(L("menu.recordVideo"), name: .recordVideo)
            Text(L("settings.shortcutsNote"))
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var recording: some View {
        Form {
            Picker(L("settings.videoFPS"),
                   selection: Binding(get: { settings.videoFPS }, set: { settings.videoFPS = $0 })) {
                ForEach(Settings.videoFPSOptions, id: \.self) { Text("\($0) fps").tag($0) }
            }
            Picker(L("settings.gifFPS"),
                   selection: Binding(get: { settings.gifFPS }, set: { settings.gifFPS = $0 })) {
                ForEach(Settings.gifFPSOptions, id: \.self) { Text("\($0) fps").tag($0) }
            }
            Stepper(value: Binding(get: { settings.gifMaxWidth }, set: { settings.gifMaxWidth = $0 }),
                    in: Settings.gifMaxWidthRange, step: 80) {
                Text(L("settings.gifMaxWidth", settings.gifMaxWidth))
            }
            Toggle(L("settings.showsCursor"),
                   isOn: Binding(get: { settings.showsCursor }, set: { settings.showsCursor = $0 }))
        }
    }

    private var about: some View {
        VStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
            Text("Shotpin").font(.title2).bold()
            Text(L("settings.version", Self.versionString)).foregroundColor(.secondary)
            if let url = Self.repositoryURL {
                Link("github.com/hongspell/Shotpin", destination: url)
            }
            Text(L("settings.license")).font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    // MARK: Helpers

    static var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }

    private func directoryRow(_ title: String, url: URL, onPick: @escaping (URL) -> Void) -> some View {
        LabeledContent(title) {
            HStack {
                Text((url.path as NSString).abbreviatingWithTildeInPath)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundColor(.secondary)
                Button(L("settings.choose")) {
                    let panel = NSOpenPanel()
                    panel.canChooseDirectories = true
                    panel.canChooseFiles = false
                    panel.canCreateDirectories = true
                    panel.directoryURL = url
                    if panel.runModal() == .OK, let picked = panel.url {
                        onPick(picked)
                    }
                }
            }
        }
    }
}
