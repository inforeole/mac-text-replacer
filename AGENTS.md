# AGENTS.md guide le développement du projet

Les instructions globales du poste s’appliquent avant ce fichier.

## Le projet conserve ses invariants de sécurité

Le runtime ne traite les frappes que lorsque Brave stable, beta ou nightly est au premier plan.
Il refuse les champs sécurisés et les éléments dont l’éditabilité Accessibility (Accessibilité) n’est pas confirmée.
Il ne journalise et ne persiste aucune frappe.
Il utilise brièvement le presse-papiers pour coller un remplacement, restaure tous ses formats si aucune autre application ne l’a modifié et n’effectue aucun appel réseau.
Les événements synthétiques portent un marqueur et le tap les ignore.

## La logique reste séparée du runtime

Le module `MacTextReplacerCore` contient la détection, les règles d’éligibilité et le format plist.
Le module exécutable contient AppKit, Accessibility (Accessibilité), ServiceManagement (gestion des services) et le CGEvent tap (point d’écoute CGEvent).
Tout nouveau comportement déterministe doit rester dans le module principal lorsqu’il peut être testé sans session graphique macOS.

## Les validations prouvent les comportements demandés

Exécutez `swift test` après une modification de la logique.
Exécutez `Scripts/check-behavior.sh` pour vérifier le parcours déterministe lorsque le framework de tests Xcode n’est pas disponible localement.
Exécutez `swift build -c release` après une modification du runtime.
Exécutez `Scripts/build-app.sh` après une modification du bundle ou des scripts.
Le projet cible Swift 6.3, macOS 13 ou une version plus récente et Apple Silicon.
