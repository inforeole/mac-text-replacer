import Foundation

public enum TextInput: Equatable, Sendable {
    case character(String)
    case space
    case backspace
    case navigation
}

public enum DetectionResult: Equatable, Sendable {
    case none
    case replace(shortcut: String, with: String)
}

public struct ShortcutDetector: Sendable {
    private var replacements: [String: String]
    private var candidate = ""
    private var acceptsCurrentToken = true

    public init(replacements: [Replacement] = []) {
        self.replacements = Dictionary(
            uniqueKeysWithValues: ReplacementCatalog.normalized(replacements).map {
                ($0.shortcut, $0.replacement)
            }
        )
    }

    public mutating func update(replacements: [Replacement]) {
        self.replacements = Dictionary(
            uniqueKeysWithValues: ReplacementCatalog.normalized(replacements).map {
                ($0.shortcut, $0.replacement)
            }
        )
        reset()
    }

    public mutating func process(_ input: TextInput) -> DetectionResult {
        switch input {
        case .navigation:
            reset()
            return .none
        case .backspace:
            guard acceptsCurrentToken else {
                return .none
            }
            if !candidate.isEmpty {
                candidate.removeLast()
            }
            return .none
        case .space:
            defer { reset() }
            guard acceptsCurrentToken, let replacement = replacements[candidate] else {
                return .none
            }
            return .replace(shortcut: candidate, with: replacement)
        case let .character(character):
            guard acceptsCurrentToken,
                  character.count == 1,
                  let scalar = character.unicodeScalars.first,
                  !CharacterSet.whitespacesAndNewlines.contains(scalar) else {
                invalidateCurrentToken()
                return .none
            }

            candidate.append(character)
            guard replacements.keys.contains(where: { $0.hasPrefix(candidate) }) else {
                invalidateCurrentToken()
                return .none
            }
            return .none
        }
    }

    public mutating func reset() {
        candidate.removeAll(keepingCapacity: true)
        acceptsCurrentToken = true
    }

    private mutating func invalidateCurrentToken() {
        candidate.removeAll(keepingCapacity: true)
        acceptsCurrentToken = false
    }
}
