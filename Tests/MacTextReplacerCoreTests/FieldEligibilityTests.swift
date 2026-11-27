import Testing
@testable import MacTextReplacerCore

@Test func secureFieldIsRejectedEvenWhenEditable() {
    let field = EditableField(
        role: "AXTextField",
        subrole: "AXSecureTextField",
        valueIsSettable: true,
        selectedTextIsSettable: true,
        isProtected: false
    )
    #expect(!field.allowsTextReplacement)
}

@Test func protectedFieldIsRejectedWithoutSecureSubrole() {
    let field = EditableField(
        role: "AXTextField",
        subrole: nil,
        valueIsSettable: true,
        selectedTextIsSettable: true,
        isProtected: true
    )
    #expect(!field.allowsTextReplacement)
}

@Test func unconfirmedEditableContextIsRejected() {
    let field = EditableField(
        role: "AXTextField",
        subrole: nil,
        valueIsSettable: false,
        selectedTextIsSettable: false,
        isProtected: false
    )
    #expect(!field.allowsTextReplacement)
}

@Test func editableTextAreaIsAllowed() {
    let field = EditableField(
        role: "AXTextArea",
        subrole: nil,
        valueIsSettable: true,
        selectedTextIsSettable: false,
        isProtected: false
    )
    #expect(field.allowsTextReplacement)
}

@Test func onlyBraveReleaseChannelsAreAllowed() {
    #expect(BravePolicy.allows(bundleIdentifier: "com.brave.Browser"))
    #expect(BravePolicy.allows(bundleIdentifier: "com.brave.Browser.beta"))
    #expect(BravePolicy.allows(bundleIdentifier: "com.brave.Browser.nightly"))
    #expect(!BravePolicy.allows(bundleIdentifier: "com.google.Chrome"))
    #expect(!BravePolicy.allows(bundleIdentifier: "com.brave.Browser.dev"))
}
