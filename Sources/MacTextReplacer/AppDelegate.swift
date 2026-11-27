import AppKit
import ApplicationServices
import MacTextReplacerCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var toggleItem: NSMenuItem?
    private var loginItem: NSMenuItem?
    private var monitor: EventMonitor?
    private var store: LocalReplacementStore?
    private var replacements: [Replacement] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMenu()

        do {
            let store = try LocalReplacementStore()
            self.store = store
            replacements = try store.load()
        } catch {
            showError(title: "Les données locales sont indisponibles", error: error)
        }

        requestRequiredPermissions()
        let monitor = EventMonitor(replacements: replacements)
        self.monitor = monitor
        if !monitor.start() {
            showMessage(
                title: "L’autorisation est requise",
                message: "Autorisez Mac Text Replacer dans Réglages Système > Confidentialité et sécurité > Contrôle de l’appareil et accès aux données, ainsi que dans Surveillance de l’entrée, puis relancez l’application."
            )
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor?.stop()
    }

    private func configureMenu() {
        statusItem.button?.image = NSImage(
            systemSymbolName: "text.badge.plus",
            accessibilityDescription: "Mac Text Replacer"
        )
        statusItem.button?.toolTip = "Mac Text Replacer"

        let menu = NSMenu()
        let toggle = NSMenuItem(title: "Pause", action: #selector(toggleEnabled), keyEquivalent: "")
        toggle.target = self
        toggleItem = toggle
        menu.addItem(toggle)

        menu.addItem(.separator())
        menu.addItem(item(title: "Importer les remplacements macOS…", action: #selector(importSystemReplacements)))
        menu.addItem(item(title: "Importer un plist…", action: #selector(importPlist)))
        menu.addItem(.separator())

        let login = item(title: "Démarrer à l’ouverture de session", action: #selector(toggleLoginItem))
        loginItem = login
        updateLoginItem()
        menu.addItem(login)
        menu.addItem(item(title: "Ouvrir le dossier de données", action: #selector(openDataDirectory)))
        menu.addItem(.separator())
        menu.addItem(item(title: "Quitter", action: #selector(quit)))
        statusItem.menu = menu
    }

    private func item(title: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func toggleEnabled() {
        guard let monitor else {
            return
        }
        monitor.isEnabled.toggle()
        toggleItem?.title = monitor.isEnabled ? "Pause" : "Activer"
        statusItem.button?.appearsDisabled = !monitor.isEnabled
    }

    @objc private func importSystemReplacements() {
        do {
            try replaceLocalCatalog(with: SystemReplacementSource.load())
        } catch {
            showError(title: "L’import macOS a échoué", error: error)
        }
    }

    @objc private func importPlist() {
        let panel = NSOpenPanel()
        panel.title = "Importer des remplacements"
        panel.allowedContentTypes = [.propertyList]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }
        do {
            try replaceLocalCatalog(with: PlistReplacementImporter.parse(data: Data(contentsOf: url)))
        } catch {
            showError(title: "L’import du plist a échoué", error: error)
        }
    }

    private func replaceLocalCatalog(with replacements: [Replacement]) throws {
        guard let store else {
            throw CocoaError(.fileNoSuchFile)
        }
        try store.save(replacements)
        self.replacements = ReplacementCatalog.normalized(replacements)
        monitor?.update(replacements: self.replacements)
        showMessage(
            title: "L’import est terminé",
            message: "\(self.replacements.count) remplacement(s) sont disponibles."
        )
    }

    @objc private func toggleLoginItem() {
        do {
            switch SMAppService.mainApp.status {
            case .enabled, .requiresApproval:
                try SMAppService.mainApp.unregister()
            default:
                try SMAppService.mainApp.register()
            }
            updateLoginItem()
        } catch {
            showError(title: "Le démarrage automatique n’a pas été modifié", error: error)
        }
    }

    private func updateLoginItem() {
        loginItem?.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func openDataDirectory() {
        guard let store else {
            return
        }
        NSWorkspace.shared.open(store.directoryURL)
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }

    private func requestRequiredPermissions() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if !CGPreflightListenEventAccess() {
            _ = CGRequestListenEventAccess()
        }
        if !CGPreflightPostEventAccess() {
            _ = CGRequestPostEventAccess()
        }
    }

    private func showError(title: String, error: Error) {
        showMessage(title: title, message: error.localizedDescription)
    }

    private func showMessage(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.runModal()
    }
}
