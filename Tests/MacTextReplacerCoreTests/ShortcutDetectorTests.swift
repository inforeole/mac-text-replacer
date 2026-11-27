import Testing
@testable import MacTextReplacerCore

@Test func exactShortcutDoesNotTriggerBeforeSpace() {
    var detector = ShortcutDetector(replacements: [Replacement(shortcut: "brb", replacement: "be right back")])
    #expect(detector.process(.character("b")) == .none)
    #expect(detector.process(.character("r")) == .none)
    #expect(detector.process(.character("b")) == .none)
}

@Test func spaceTriggersExactShortcut() {
    var detector = ShortcutDetector(replacements: [Replacement(shortcut: "brb", replacement: "be right back")])
    for character in "brb" {
        #expect(detector.process(.character(String(character))) == .none)
    }
    #expect(detector.process(.space) == .replace(shortcut: "brb", with: "be right back"))
}

@Test func backspaceUpdatesCurrentShortcut() {
    var detector = ShortcutDetector(replacements: [Replacement(shortcut: "brb", replacement: "be right back")])
    #expect(detector.process(.character("b")) == .none)
    #expect(detector.process(.character("r")) == .none)
    #expect(detector.process(.backspace) == .none)
    #expect(detector.process(.character("r")) == .none)
    #expect(detector.process(.character("b")) == .none)
    #expect(detector.process(.space) == .replace(shortcut: "brb", with: "be right back"))
}

@Test func navigationResetsCurrentShortcut() {
    var detector = ShortcutDetector(replacements: [Replacement(shortcut: "brb", replacement: "be right back")])
    #expect(detector.process(.character("b")) == .none)
    #expect(detector.process(.character("r")) == .none)
    #expect(detector.process(.navigation) == .none)
    #expect(detector.process(.character("b")) == .none)
    #expect(detector.process(.space) == .none)
}

@Test func shortcutInsideLongerTokenIsRejected() {
    var detector = ShortcutDetector(replacements: [Replacement(shortcut: "brb", replacement: "be right back")])
    for character in "xbrb" {
        #expect(detector.process(.character(String(character))) == .none)
    }
    #expect(detector.process(.space) == .none)
}
