import AppKit

/// AppKit owns the lifecycle: the app is a status item, a popover and a settings window,
/// so there is no SwiftUI scene that could influence when the process ends.
@main
@MainActor
enum PrayerTimesApp {
    private static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.run()
    }
}
