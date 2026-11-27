import Foundation
import MacTextReplacerCore

enum SystemReplacementSource {
    static func load() throws -> [Replacement] {
        guard let entries = UserDefaults.standard.array(forKey: "NSUserDictionaryReplacementItems") else {
            return []
        }
        let data = try PropertyListSerialization.data(
            fromPropertyList: entries,
            format: .binary,
            options: 0
        )
        return try PlistReplacementImporter.parse(data: data)
    }
}
