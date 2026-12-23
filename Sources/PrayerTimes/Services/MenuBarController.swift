import AppKit
import SwiftUI

@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    static let shared = MenuBarController()

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var updateTimer: Timer?
    private var globalClickMonitor: Any?
    private var nextTimeFormatter: DateFormatter?
    private var shown: Appearance?

    private static let iconSize = NSSize(width: 18, height: 18)

    /// What the status item currently displays, to skip redundant redraws every second.
    private struct Appearance: Equatable {
        var icon: Icon?
        var title: String
        var toolTip: String

        enum Icon: Equatable {
            case symbol(String)
            case appMark
            case appIcon
        }
    }

    var isPanelShown: Bool { popover?.isShown ?? false }

    func setup() {
        guard statusItem == nil else { return }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "PrayerTimes"
        if let button = item.button {
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            button.imageScaling = .scaleProportionallyDown
        }
        statusItem = item

        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        let hosting = NSHostingController(rootView: PanelView(store: AppCoordinator.shared.store))
        // The popover follows the preferred size of its content.
        hosting.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hosting
        self.popover = popover

        refresh()
        let timer = Timer(timeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated { MenuBarController.shared.refresh() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        updateTimer = timer
    }

    func teardown() {
        updateTimer?.invalidate()
        updateTimer = nil
        stopDismissMonitor()
        popover?.close()
        popover = nil
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
        statusItem = nil
    }

    // MARK: Panel and menu

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            togglePopover()
        }
    }

    private func showMenu() {
        closePopover()
        // Attaching the menu only for this click keeps the left click for the panel.
        statusItem?.menu = AppMenu.commandMenu()
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }

    func togglePopover() {
        if isPanelShown {
            closePopover()
        } else {
            openPopover()
        }
    }

    func openPopover() {
        guard let popover, !popover.isShown, let button = statusItem?.button else { return }
        AppCoordinator.shared.store.setPanelOpen(true)
        // Otherwise the panel takes the menu bar's look, which depends on the wallpaper.
        popover.appearance = NSApp.effectiveAppearance
        // Opens and closes at once like the system's own menu bar panels, so a quick second click
        // is not lost in a closing animation. Size changes while open are still animated.
        popover.animates = false
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.animates = true
        popover.contentViewController?.view.window?.makeKey()
        startDismissMonitor()
    }

    /// Falls back to the settings window when a full menu bar (or the notch) hides the item.
    func showPanelOrSettings() {
        let isItemVisible = statusItem?.button?.window?.occlusionState.contains(.visible) ?? false
        if isItemVisible {
            openPopover()
        } else {
            SettingsWindowController.shared.show()
        }
    }

    func closePopover() {
        popover?.animates = false
        popover?.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        stopDismissMonitor()
        AppCoordinator.shared.store.setPanelOpen(false)
    }

    /// Transient alone misses other menu-bar status item clicks; close on any outside-app click.
    private func startDismissMonitor() {
        stopDismissMonitor()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { _ in
            Task { @MainActor in MenuBarController.shared.closePopover() }
        }
    }

    private func stopDismissMonitor() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
    }

    // MARK: Status item

    func refresh() {
        let store = AppCoordinator.shared.store
        apply(appearance(for: store.tick(), store: store))
    }

    private func appearance(for state: ActivePrayerState?, store: PrayerStore) -> Appearance {
        let showName = SettingsStore.menuBarShowPrayerName
        let timeDisplay = MenuBarTimeDisplay.from(storageValue: SettingsStore.menuBarTimeDisplay)
        var iconStyle = MenuBarIconStyle.from(storageValue: SettingsStore.menuBarIconStyle)
        if iconStyle == .none, !showName, timeDisplay == .none {
            iconStyle = .prayer
        }

        guard let state else {
            // Without data there is no text, so always keep an icon to click.
            let icon = icon(for: iconStyle, prayer: nil) ?? .appMark
            return Appearance(icon: icon, title: store.isLoading ? "…" : "", toolTip: L10n.appName)
        }

        let name = state.prayer.localizedName
        let nextTime = formattedTime(state.nextBoundary, timeZone: store.timeZone)
        let time: String? = switch timeDisplay {
        case .none: nil
        case .remaining: state.remaining.menuBarCountdownText
        case .nextTime: nextTime
        }

        return Appearance(
            icon: icon(for: iconStyle, prayer: state.prayer),
            title: [showName ? name : nil, time].compactMap(\.self).joined(separator: " "),
            toolTip: "\(name)\n\(state.nextPrayer.localizedName) \(nextTime)"
        )
    }

    private func icon(for style: MenuBarIconStyle, prayer: Prayer?) -> Appearance.Icon? {
        switch style {
        case .none: nil
        case .prayer: prayer.map { .symbol($0.systemImage) } ?? .appMark
        case .appMono: .appMark
        case .appColor: .appIcon
        }
    }

    private func apply(_ new: Appearance) {
        guard new != shown, let button = statusItem?.button else { return }
        if new.icon != shown?.icon {
            button.image = new.icon.flatMap(image)
        }
        button.title = new.title
        button.imagePosition = new.title.isEmpty ? .imageOnly : (new.icon == nil ? .noImage : .imageLeading)
        if new.toolTip != shown?.toolTip {
            button.toolTip = new.toolTip
        }
        button.setAccessibilityLabel(new.toolTip.replacingOccurrences(of: "\n", with: ", "))
        button.setAccessibilityValue(new.title)
        shown = new
    }

    private func image(for icon: Appearance.Icon) -> NSImage? {
        switch icon {
        case .symbol(let name):
            return NSImage(systemSymbolName: name, accessibilityDescription: nil)
        case .appMark:
            let image = NSImage(named: "AppMark")?.copy() as? NSImage
            image?.size = Self.iconSize
            image?.isTemplate = true
            return image
        case .appIcon:
            let image = NSApp.applicationIconImage.copy() as? NSImage
            image?.size = Self.iconSize
            return image
        }
    }

    private func formattedTime(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = nextTimeFormatter ?? {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "HH:mm"
            nextTimeFormatter = formatter
            return formatter
        }()
        if formatter.timeZone != timeZone {
            formatter.timeZone = timeZone
        }
        return formatter.string(from: date)
    }
}
