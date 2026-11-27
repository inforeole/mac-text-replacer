# Mac Text Replacer développe vos raccourcis dans Brave

Mac Text Replacer transforme un raccourci suivi d’une espace en texte complet dans les champs éditables de Brave Browser, sans conserver l’espace déclencheuse.
Vous pouvez réutiliser les remplacements configurés dans macOS ou importer un fichier plist, puis travailler sans service distant ni compte.

L’application fonctionne dans la barre des menus et reste inactive dans toutes les autres applications.
Elle accepte Brave stable, Brave Beta et Brave Nightly.

## Vous pouvez installer l’application localement

Mac Text Replacer demande macOS 13 ou une version plus récente et un Mac Apple Silicon.
Swift 6.3 et les outils en ligne de commande de Xcode suffisent pour construire l’application.

Exécutez le script suivant depuis le dépôt :

```sh
Scripts/install-local.sh
```

Le script construit un bundle signé localement dans `.build/app/`, puis l’installe dans `~/Applications`.
Il refuse d’écraser une installation existante.

Vous pouvez aussi construire le bundle sans l’installer :

```sh
Scripts/build-app.sh
```

## Vous devez accorder les accès nécessaires à la saisie

Au premier lancement, macOS ouvre les demandes nécessaires pour écouter le raccourci et insérer son remplacement.
Ouvrez Réglages Système, puis Confidentialité et sécurité.
Activez Mac Text Replacer dans « Contrôle de l’appareil et accès aux données » et dans « Surveillance de l’entrée ».
Relancez ensuite l’application si macOS ne rend pas l’autorisation immédiatement disponible.

Ces permissions permettent à l’application de confirmer qu’un champ accepte du texte, d’écouter le raccourci dans Brave et d’insérer son remplacement.
L’application refuse les champs sécurisés et tout élément dont l’éditabilité ne peut pas être confirmée.

## Vous pouvez importer vos remplacements

Cliquez sur l’icône de texte dans la barre des menus, puis choisissez l’une des commandes suivantes :

- « Importer les remplacements macOS… » relit les substitutions du compte macOS.
- « Importer un plist… » lit une liste macOS qui contient les clés `replace` et `with`.

Chaque import remplace la copie locale précédente.
La copie locale reste dans `~/Library/Application Support/Mac Text Replacer/replacements.plist`.
La commande « Ouvrir le dossier de données » révèle directement ce fichier.

Tapez ensuite un raccourci complet dans un champ éditable de Brave, puis tapez une espace.
L’application remplace le raccourci et retire l’espace déclencheuse.

Le menu permet aussi de mettre le remplacement en pause et d’activer le démarrage à l’ouverture de session.

## L’application protège les données saisies

Mac Text Replacer ne collecte aucune donnée et n’effectue aucun appel réseau.
Il n’écrit aucune frappe dans un journal ou sur le disque.
Il conserve seulement le préfixe du raccourci courant en mémoire, puis le réinitialise après une espace, une navigation, un changement de champ ou une perte de contexte autorisé.

L’insertion sauvegarde temporairement le contenu du presse-papiers, colle le remplacement dans Brave, puis restaure tous les formats après 300 millisecondes.
Si une autre application modifie le presse-papiers pendant cet intervalle, Mac Text Replacer conserve la nouvelle valeur et n’écrase rien.
Aucun contenu du presse-papiers n’est journalisé, conservé sur le disque ou envoyé sur le réseau.

## Les développeurs peuvent vérifier le projet

Les commandes suivantes exécutent les validations principales :

```sh
Scripts/check-behavior.sh
swift test
swift build -c release
```

Le premier contrôle exécute le parcours déterministe sans dépendre du framework de tests fourni avec Xcode.

Le code testable vit dans `MacTextReplacerCore`.
Le runtime macOS contient uniquement le menu AppKit, l’inspection Accessibility (Accessibilité), le CGEvent tap (point d’écoute CGEvent) et l’injection d’événements synthétiques.

## La licence MIT autorise la réutilisation

Mac Text Replacer est distribué sous la [licence MIT](LICENSE).

© 2026 [Inforeole.fr](https://inforeole.fr)
