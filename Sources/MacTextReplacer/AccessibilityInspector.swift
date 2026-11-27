import ApplicationServices
import MacTextReplacerCore

struct InspectedField {
    let element: AXUIElement
    let descriptor: EditableField
}

enum AccessibilityInspector {
    static func focusedField() -> InspectedField? {
        let system = AXUIElementCreateSystemWide()
        var rawElement: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            system,
            kAXFocusedUIElementAttribute as CFString,
            &rawElement
        ) == .success,
        let rawElement else {
            return nil
        }

        let element = unsafeDowncast(rawElement, to: AXUIElement.self)
        let role = stringAttribute(kAXRoleAttribute, from: element)
        let subrole = stringAttribute(kAXSubroleAttribute, from: element)
        let protected = boolAttribute("AXProtectedContent", from: element) ?? false

        var valueIsSettable = DarwinBoolean(false)
        var selectedTextIsSettable = DarwinBoolean(false)
        AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &valueIsSettable)
        AXUIElementIsAttributeSettable(
            element,
            kAXSelectedTextAttribute as CFString,
            &selectedTextIsSettable
        )

        return InspectedField(
            element: element,
            descriptor: EditableField(
                role: role,
                subrole: subrole,
                valueIsSettable: valueIsSettable.boolValue,
                selectedTextIsSettable: selectedTextIsSettable.boolValue,
                isProtected: protected
            )
        )
    }

    private static func stringAttribute(_ name: String, from element: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value as? String
    }

    private static func boolAttribute(_ name: String, from element: AXUIElement) -> Bool? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value as? Bool
    }
}
