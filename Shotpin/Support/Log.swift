import Foundation
import os

/// Central `os.Logger` instances. The subsystem is the bundle identifier.
enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "io.github.hongspell.shotpin"

    static let app = Logger(subsystem: subsystem, category: "app")
    static let capture = Logger(subsystem: subsystem, category: "capture")
    static let overlay = Logger(subsystem: subsystem, category: "overlay")
    static let record = Logger(subsystem: subsystem, category: "record")
    static let output = Logger(subsystem: subsystem, category: "output")
}
