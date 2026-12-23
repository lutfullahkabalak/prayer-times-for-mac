import AppKit
import SwiftUI

enum SettingsPane: String, CaseIterable {
    case general, menuBar, location, notifications, about

    @MainActor var title: String {
        switch self {
        case .general: L10n.text("settings.general")
        case .menuBar: L10n.text("settings.menubar")
        case .location: L10n.text("settings.location")
        case .notifications: L10n.text("settings.notifications")
        case .about: L10n.text("settings.about")
        }
    }

    var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .menuBar: "menubar.rectangle"
        case .location: "location"
        case .notifications: "bell"
        case .about: "info.circle"
        }
    }

    @MainActor @ViewBuilder var content: some View {
        switch self {
        case .general: GeneralSettingsPane()
        case .menuBar: MenuBarSettingsPane()
        case .location: LocationSettingsPane()
        case .notifications: NotificationSettingsPane()
        case .about: AboutPane()
        }
    }
}

/// A standard macOS settings window: one toolbar button per pane, the title follows the pane,
/// and the last pane is restored.
@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()

    private var window: NSWindow?
    private var tabs: SettingsTabViewController?

    func show(_ pane: SettingsPane? = nil) {
        if window == nil { makeWindow() }
        if let pane { tabs?.select(pane) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func close() {
        window?.close()
    }

    func languageDidChange() {
        tabs?.updateTitles()
    }

    private func makeWindow() {
        let tabs = SettingsTabViewController()
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenNone]
        window.center()
        window.setFrameAutosaveName("SettingsWindow")
        self.window = window
        self.tabs = tabs
        tabs.updateTitles()
    }
}

@MainActor
private final class SettingsTabViewController: NSTabViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        tabStyle = .toolbar
        transitionOptions = []
        for pane in SettingsPane.allCases {
            let hosting = NSHostingController(rootView: SettingsPaneContainer { pane.content })
            hosting.sizingOptions = [.preferredContentSize]
            let item = NSTabViewItem(viewController: hosting)
            item.identifier = pane.rawValue
            item.image = NSImage(systemSymbolName: pane.systemImage, accessibilityDescription: nil)
            addTabViewItem(item)
        }
        if let saved = SettingsStore.settingsPane.flatMap(SettingsPane.init) {
            select(saved)
        }
    }

    func select(_ pane: SettingsPane) {
        if let index = tabViewItems.firstIndex(where: { $0.identifier as? String == pane.rawValue }) {
            selectedTabViewItemIndex = index
        }
    }

    func updateTitles() {
        for (item, pane) in zip(tabViewItems, SettingsPane.allCases) {
            item.label = pane.title
            // The tab view controller copies this to the window title.
            item.viewController?.title = pane.title
        }
        updateWindow(animated: false)
    }

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        SettingsStore.settingsPane = tabViewItem?.identifier as? String
        updateWindow(animated: true)
    }

    override func preferredContentSizeDidChange(for viewController: NSViewController) {
        super.preferredContentSizeDidChange(for: viewController)
        updateWindow(animated: true)
    }

    /// Keeps the title in place and fits the window to the pane.
    private func updateWindow(animated: Bool) {
        guard let window = view.window, tabViewItems.indices.contains(selectedTabViewItemIndex) else { return }
        let item = tabViewItems[selectedTabViewItemIndex]
        window.title = item.label
        guard let size = item.viewController?.preferredContentSize, size.width > 0, size.height > 0 else { return }
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
        guard frame != window.frame else { return }
        window.setFrame(frame, display: true, animate: animated && window.isVisible)
    }
}

/// Shared width, language and direction for every pane.
private struct SettingsPaneContainer<Content: View>: View {
    @ViewBuilder let content: () -> Content
    private let language = LanguageManager.shared

    var body: some View {
        content()
            .formStyle(.grouped)
            .scrollDisabled(true)
            .frame(width: 500)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, language.layoutDirection)
            .environment(\.locale, language.locale)
            .id(language.currentCode)
            .onExitCommand { SettingsWindowController.shared.close() }
    }
}
