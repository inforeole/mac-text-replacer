import Foundation

@main
struct BehaviorCheck {
    static func require(_ condition: @autoclosure () -> Bool, _ message: String) {
        guard condition() else {
            fatalError(message)
        }
    }

    static func main() throws {
        var exact = ShortcutDetector(replacements: [
            Replacement(shortcut: "brb", replacement: "be right back")
        ])
        for character in "brb" {
            require(exact.process(.character(String(character))) == .none, "Le raccourci a été déclenché avant l’espace.")
        }
        require(
            exact.process(.space) == .replace(shortcut: "brb", with: "be right back"),
            "L’espace n’a pas déclenché le remplacement."
        )

        var edited = ShortcutDetector(replacements: [
            Replacement(shortcut: "brb", replacement: "be right back")
        ])
        _ = edited.process(.character("b"))
        _ = edited.process(.character("r"))
        _ = edited.process(.backspace)
        _ = edited.process(.character("r"))
        _ = edited.process(.character("b"))
        require(
            edited.process(.space) == .replace(shortcut: "brb", with: "be right back"),
            "Retour arrière n’a pas corrigé le raccourci courant."
        )

        var navigated = ShortcutDetector(replacements: [
            Replacement(shortcut: "brb", replacement: "be right back")
        ])
        _ = navigated.process(.character("b"))
        _ = navigated.process(.character("r"))
        _ = navigated.process(.navigation)
        _ = navigated.process(.character("b"))
        require(navigated.process(.space) == .none, "La navigation n’a pas réinitialisé le raccourci.")

        let plist = try PropertyListSerialization.data(
            fromPropertyList: [["replace": "omw", "with": "On my way!"]],
            format: .xml,
            options: 0
        )
        let imported = try PlistReplacementImporter.parse(data: plist)
        require(
            imported == [Replacement(shortcut: "omw", replacement: "On my way!")],
            "L’import plist a produit un catalogue incorrect."
        )
        require(
            ReplacementCatalog.normalized([
                Replacement(shortcut: "email", replacement: "contact@example.com  \n")
            ]) == [Replacement(shortcut: "email", replacement: "contact@example.com")],
            "Les espaces de fin du remplacement n’ont pas été retirées."
        )

        let secure = EditableField(
            role: "AXTextField",
            subrole: "AXSecureTextField",
            valueIsSettable: true,
            selectedTextIsSettable: true,
            isProtected: false
        )
        require(!secure.allowsTextReplacement, "Un champ sécurisé a été accepté.")

        let unknown = EditableField(
            role: "AXTextField",
            subrole: nil,
            valueIsSettable: false,
            selectedTextIsSettable: false,
            isProtected: false
        )
        require(!unknown.allowsTextReplacement, "Un champ non confirmé a été accepté.")
        require(BravePolicy.allows(bundleIdentifier: "com.brave.Browser"), "Brave stable a été refusé.")
        require(!BravePolicy.allows(bundleIdentifier: "com.google.Chrome"), "Chrome a été accepté.")

        print("Les contrôles de comportement ont réussi.")
    }
}
