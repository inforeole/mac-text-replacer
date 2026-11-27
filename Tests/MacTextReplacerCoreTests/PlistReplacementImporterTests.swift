import Foundation
import Testing
@testable import MacTextReplacerCore

@Test func importsMacOSReplacementPlist() throws {
    let plist: [[String: String]] = [
        ["replace": "omw", "with": "On my way!"],
        ["replace": "addr", "with": "1 Infinite Loop"]
    ]
    let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    #expect(try PlistReplacementImporter.parse(data: data) == [
        Replacement(shortcut: "addr", replacement: "1 Infinite Loop"),
        Replacement(shortcut: "omw", replacement: "On my way!")
    ])
}

@Test func plistRoundTripPreservesNormalizedCatalog() throws {
    let input = [
        Replacement(shortcut: "z", replacement: "first"),
        Replacement(shortcut: "a", replacement: "alpha"),
        Replacement(shortcut: "z", replacement: "last")
    ]
    let data = try PlistReplacementImporter.data(for: input)
    #expect(try PlistReplacementImporter.parse(data: data) == [
        Replacement(shortcut: "a", replacement: "alpha"),
        Replacement(shortcut: "z", replacement: "last")
    ])
}

@Test func importRemovesTrailingWhitespaceFromReplacement() throws {
    let plist = [["replace": "email", "with": "contact@example.com  \n"]]
    let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    #expect(try PlistReplacementImporter.parse(data: data) == [
        Replacement(shortcut: "email", replacement: "contact@example.com")
    ])
}
