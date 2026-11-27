import Foundation

public struct EditableField: Equatable, Sendable {
    public let role: String?
    public let subrole: String?
    public let valueIsSettable: Bool
    public let selectedTextIsSettable: Bool
    public let isProtected: Bool

    public init(
        role: String?,
        subrole: String?,
        valueIsSettable: Bool,
        selectedTextIsSettable: Bool,
        isProtected: Bool
    ) {
        self.role = role
        self.subrole = subrole
        self.valueIsSettable = valueIsSettable
        self.selectedTextIsSettable = selectedTextIsSettable
        self.isProtected = isProtected
    }

    public var allowsTextReplacement: Bool {
        guard !isProtected, subrole != "AXSecureTextField" else {
            return false
        }
        let supportedRoles = ["AXTextField", "AXTextArea", "AXComboBox"]
        guard let role, supportedRoles.contains(role) else {
            return false
        }
        return valueIsSettable || selectedTextIsSettable
    }
}

public enum BravePolicy {
    public static let allowedBundleIdentifiers: Set<String> = [
        "com.brave.Browser",
        "com.brave.Browser.beta",
        "com.brave.Browser.nightly"
    ]

    public static func allows(bundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier else {
            return false
        }
        return allowedBundleIdentifiers.contains(bundleIdentifier)
    }
}
