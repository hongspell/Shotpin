import Foundation
import Testing

@Suite struct LocalizationTests {
    private func catalogURL() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Shotpin/Resources/Localizable.xcstrings")
    }

    private func sourceFiles() throws -> [URL] {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Shotpin")
        let enumerator = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        return enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
    }

    private func catalog() throws -> [String: [String: Any]] {
        let data = try Data(contentsOf: catalogURL())
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try #require(json["strings"] as? [String: [String: Any]])
    }

    @Test func everyKeyHasEnglishAndChinese() throws {
        for (key, entry) in try catalog() {
            let localizations = try #require(entry["localizations"] as? [String: Any], "\(key)")
            #expect(localizations["en"] != nil, "\(key) is missing English")
            #expect(localizations["zh-Hans"] != nil, "\(key) is missing Simplified Chinese")
        }
    }

    @Test func everyKeyUsedInCodeExists() throws {
        let keys = Set(try catalog().keys)
        let pattern = try NSRegularExpression(pattern: #"\bL\("([A-Za-z0-9_.]+)""#)
        for file in try sourceFiles() {
            let text = try String(contentsOf: file, encoding: .utf8)
            let matches = pattern.matches(in: text, range: NSRange(text.startIndex..., in: text))
            for match in matches {
                let range = try #require(Range(match.range(at: 1), in: text))
                let key = String(text[range])
                #expect(keys.contains(key), "\(key) used in \(file.lastPathComponent) is not in Localizable.xcstrings")
            }
        }
    }
}
