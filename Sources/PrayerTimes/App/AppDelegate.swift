import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var wakeObserver: NSObjectProtocol?

    func applicationWillFinishLaunching(_ notification: Notification) {
        // A menu bar app has no windows most of the time. Make sure macOS never treats it as idle.
        ProcessInfo.processInfo.automaticTerminationSupportEnabled = false
        ProcessInfo.processInfo.disableAutomaticTermination("Menu bar item is in use")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        SessionLog.shared.begin()
        AppMenu.install()
        observeWake()
        MenuBarController.shared.setup()

        Task {
            await AppCoordinator.shared.bootstrapIfNeeded()
            UpdateController.shared.start()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Opening the app again (Finder, Spotlight, Launchpad) shows the panel, so people can reach it
    /// even when the menu bar is too full to display the item.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MenuBarController.shared.showPanelOrSettings()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        SessionLog.shared.noteTermination()
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
        MenuBarController.shared.teardown()
        SessionLog.shared.end()
    }

    private func observeWake() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                await AppCoordinator.shared.refreshLocationAfterWake()
            }
        }
    }
}
