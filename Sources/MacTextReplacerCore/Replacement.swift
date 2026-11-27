import Foundation

public struct Replacement: Codable, Equatable, Hashable, Sendable {
    public let shortcut: String
    public let replacement: String

    public init(shortcut: String, replacement: String) {
        self.shortcut = shortcut
        self.replacement = replacement
    }
}

public enum ReplacementCatalog {
    public static func normalized(_ replacements: [Replacement]) -> [Replacement] {
        var values: [String: String] = [:]
        for replacement in replacements where !replacement.shortcut.isEmpty {
            values[replacement.shortcut] = trimmingTrailingWhitespace(replacement.replacement)
        }
        return values
            .map(Replacement.init(shortcut:replacement:))
            .sorted { $0.shortcut < $1.shortcut }
    }

    private static func trimmingTrailingWhitespace(_ value: String) -> String {
        var trimmed = value
        while trimmed.last?.isWhitespace == true {
            trimmed.removeLast()
        }
        return trimmed
    }
}
