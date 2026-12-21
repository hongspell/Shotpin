import Foundation

/// Looks up a user-visible string in `Localizable.xcstrings` by its key.
func L(_ key: String) -> String {
    NSLocalizedString(key, comment: "")
}

/// Looks up a format string and fills in its arguments.
func L(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: NSLocalizedString(key, comment: ""), arguments: arguments)
}
