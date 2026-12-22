import Combine
import Foundation

/// All persisted preferences. The only place that knows `UserDefaults` keys.
@MainActor
final class Settings: ObservableObject {
    static let shared = Settings()

    private enum Key: String {
        case imageDirectory, recordingDirectory, autoSaveAfterCapture
        case videoFPS, gifFPS, gifMaxWidth, showsCursor
        case recordSystemAudio, recordMicrophone
        case historyLimit
    }

    static let videoFPSOptions = [30, 60]
    static let gifFPSOptions = [8, 12, 15]
    static let gifMaxWidthRange = 320...1920
    /// 0 turns the history off.
    static let historyLimitOptions = [0, 20, 50, 100]

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: General

    var imageDirectory: URL {
        get { url(.imageDirectory) ?? Self.defaultDirectory(.picturesDirectory) }
        set { set(newValue.path, .imageDirectory) }
    }

    var recordingDirectory: URL {
        get { url(.recordingDirectory) ?? Self.defaultDirectory(.moviesDirectory) }
        set { set(newValue.path, .recordingDirectory) }
    }

    /// Also write a file whenever a screenshot is copied.
    var autoSaveAfterCapture: Bool {
        get { defaults.bool(forKey: Key.autoSaveAfterCapture.rawValue) }
        set { set(newValue, .autoSaveAfterCapture) }
    }

    /// How many recent captures the history keeps; 0 keeps none.
    var historyLimit: Int {
        get {
            guard let value = defaults.object(forKey: Key.historyLimit.rawValue) as? Int,
                  Self.historyLimitOptions.contains(value) else { return 50 }
            return value
        }
        set { set(newValue, .historyLimit) }
    }

    // MARK: Recording

    var videoFPS: Int {
        get { option(.videoFPS, in: Self.videoFPSOptions, fallback: 30) }
        set { set(newValue, .videoFPS) }
    }

    var gifFPS: Int {
        get { option(.gifFPS, in: Self.gifFPSOptions, fallback: 12) }
        set { set(newValue, .gifFPS) }
    }

    var gifMaxWidth: Int {
        get {
            let value = defaults.integer(forKey: Key.gifMaxWidth.rawValue)
            return Self.gifMaxWidthRange.contains(value) ? value : 960
        }
        set { set(min(max(newValue, Self.gifMaxWidthRange.lowerBound), Self.gifMaxWidthRange.upperBound), .gifMaxWidth) }
    }

    var showsCursor: Bool {
        get { defaults.object(forKey: Key.showsCursor.rawValue) as? Bool ?? true }
        set { set(newValue, .showsCursor) }
    }

    var recordSystemAudio: Bool {
        get { defaults.bool(forKey: Key.recordSystemAudio.rawValue) }
        set { set(newValue, .recordSystemAudio) }
    }

    var recordMicrophone: Bool {
        get { defaults.bool(forKey: Key.recordMicrophone.rawValue) }
        set { set(newValue, .recordMicrophone) }
    }

    // MARK: Helpers

    private func set(_ value: Any, _ key: Key) {
        objectWillChange.send()
        defaults.set(value, forKey: key.rawValue)
    }

    private func url(_ key: Key) -> URL? {
        guard let path = defaults.string(forKey: key.rawValue), !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    private func option(_ key: Key, in options: [Int], fallback: Int) -> Int {
        let value = defaults.integer(forKey: key.rawValue)
        return options.contains(value) ? value : fallback
    }

    private static func defaultDirectory(_ directory: FileManager.SearchPathDirectory) -> URL {
        let base = FileManager.default.urls(for: directory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        return base.appendingPathComponent("Shotpin", isDirectory: true)
    }
}
