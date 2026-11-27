import Foundation

public enum PlistImportError: Error, Equatable, LocalizedError {
    case invalidRoot

    public var errorDescription: String? {
        "Le plist ne contient pas une liste de remplacements macOS valide."
    }
}

public enum PlistReplacementImporter {
    public static func parse(data: Data) throws -> [Replacement] {
        let propertyList = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        let entries: [Any]

        if let array = propertyList as? [Any] {
            entries = array
        } else if let dictionary = propertyList as? [String: Any],
                  let array = dictionary["NSUserDictionaryReplacementItems"] as? [Any] {
            entries = array
        } else {
            throw PlistImportError.invalidRoot
        }

        let replacements = entries.compactMap { entry -> Replacement? in
            guard let dictionary = entry as? [String: Any],
                  let shortcut = dictionary["replace"] as? String,
                  let replacement = dictionary["with"] as? String,
                  !shortcut.isEmpty else {
                return nil
            }
            return Replacement(shortcut: shortcut, replacement: replacement)
        }
        return ReplacementCatalog.normalized(replacements)
    }

    public static func data(for replacements: [Replacement]) throws -> Data {
        let entries = ReplacementCatalog.normalized(replacements).map {
            ["replace": $0.shortcut, "with": $0.replacement]
        }
        return try PropertyListSerialization.data(
            fromPropertyList: entries,
            format: .xml,
            options: 0
        )
    }
}
