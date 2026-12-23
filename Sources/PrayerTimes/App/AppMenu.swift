import AppKit

/// Commands shared by the main menu and the status item's menu.
@MainActor
final class AppCommands: NSObject {
    static let shared = AppCommands()

    @objc func openSettings() {
        MenuBarController.shared.closePopover()
        SettingsWindowController.shared.show()
    }

    @objc func openAbout() {
        MenuBarController.shared.closePopover()
        SettingsWindowController.shared.show(.about)
    }

    @objc func refresh() {
        Task { await AppCoordinator.shared.store.refresh(force: true) }
    }

    @objc func checkForUpdates() {
        UpdateController.shared.checkForUpdates()
    }

    @objc func quit() {
        SessionLog.shared.willQuit(.user)
        NSApp.terminate(nil)
    }
}

@MainActor
enum AppMenu {
    /// The main menu is mostly invisible for a menu bar app, but it provides ⌘, ⌘W and ⌘Q.
    static func install() {
        let main = NSMenu()

        let app = NSMenuItem()
        app.submenu = commandMenu()
        main.addItem(app)

        let window = NSMenu(title: L10n.text("menu.window"))
        window.addItem(withTitle: L10n.text("menu.close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let windowItem = NSMenuItem()
        windowItem.submenu = window
        main.addItem(windowItem)

        NSApp.mainMenu = main
    }

    /// Settings, refresh, updates, about and quit, in the order macOS menus use.
    static func commandMenu() -> NSMenu {
        let commands = AppCommands.shared
        let menu = NSMenu()

        func add(_ title: String, _ symbol: String, _ action: Selector, _ key: String = "") {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = commands
            // Keeps ⌘, on layouts such as Turkish, where the system would show another key.
            item.allowsAutomaticKeyEquivalentLocalization = false
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            menu.addItem(item)
        }

        add(L10n.text("menu.about"), "info.circle", #selector(AppCommands.openAbout))
        if UpdateController.isAvailable {
            add(L10n.text("settings.check_for_updates") + "…", "arrow.down.circle", #selector(AppCommands.checkForUpdates))
        }
        menu.addItem(.separator())
        add(L10n.text("menu.refresh"), "arrow.clockwise", #selector(AppCommands.refresh), "r")
        add(L10n.text("settings.title") + "…", "gearshape", #selector(AppCommands.openSettings), ",")
        menu.addItem(.separator())
        add(L10n.text("label.quit"), "power", #selector(AppCommands.quit), "q")
        return menu
    }
}
