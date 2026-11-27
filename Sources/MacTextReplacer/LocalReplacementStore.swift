import Foundation
import MacTextReplacerCore

struct LocalReplacementStore {
    let directoryURL: URL
    let fileURL: URL

    init(fileManager: FileManager = .default) throws {
        let baseURL = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        directoryURL = baseURL.appendingPathComponent("Mac Text Replacer", isDirectory: true)
        fileURL = directoryURL.appendingPathComponent("replacements.plist", isDirectory: false)
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    func load() throws -> [Replacement] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }
        return try PlistReplacementImporter.parse(data: Data(contentsOf: fileURL))
    }

    func save(_ replacements: [Replacement]) throws {
        let data = try PlistReplacementImporter.data(for: replacements)
        try data.write(to: fileURL, options: .atomic)
    }
}
