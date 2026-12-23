import AppKit
import Testing
@testable import PrayerTimes

/// Captures the app's own windows for visual checks, the README and the App Store.
/// Skipped unless `SNAPSHOT_DIR` is set; see `scripts/snapshots.sh`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] != nil))
struct SnapshotTests {
    private let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] ?? NSTemporaryDirectory())
    private let languages = (ProcessInfo.processInfo.environment["SNAPSHOT_LANGS"] ?? "tr").split(separator: ",").map(String.init)

    @Test func capturePanelAndSettings() async throws {
        let store = AppCoordinator.shared.store
        for _ in 0..<100 where store.today == nil { await pause(100) }
        try #require(store.today != nil)
        SettingsStore.loginSuggestionAnswered = ProcessInfo.processInfo.environment["SNAPSHOT_LOGIN", default: ""].isEmpty

        if !ProcessInfo.processInfo.environment["SNAPSHOT_MANUAL", default: ""].isEmpty {
            SettingsStore.locationMode = .manual
            await store.applyLocation(.istanbul)
        }
        defer { SettingsStore.locationMode = .automatic }
        // Glass needs something behind it; alone it is captured as flat gray.
        let backdrop = makeBackdrop()
        defer { backdrop.close() }

        for code in languages {
            LanguageManager.shared.apply(AppLanguage.from(storageValue: code))
            for (scheme, name) in [("dark", NSAppearance.Name.darkAqua), ("light", .aqua)] {
                NSApp.appearance = NSAppearance(named: name)
                backdrop.backgroundColor = NSColor(white: scheme == "dark" ? 0.16 : 0.96, alpha: 1)
                backdrop.orderFrontRegardless()
                await pause(400)
                for style in PanelViewStyle.allCases {
                    PanelLayout.shared.viewStyle = style
                    MenuBarController.shared.openPopover()
                    await pause(500)
                    try save(popoverWindow, over: backdrop, "\(code)-\(scheme)-panel-\(style.rawValue)")
                    MenuBarController.shared.closePopover()
                    #expect(!MenuBarController.shared.isPanelShown)
                }
                for pane in SettingsPane.allCases {
                    SettingsWindowController.shared.show(pane)
                    await pause(650)
                    try save(NSApp.windows.first { $0.isVisible && $0.toolbarStyle == .preference }, "\(code)-\(scheme)-settings-\(pane.rawValue)")
                }
                SettingsWindowController.shared.close()
                await pause(200)
            }
        }
    }

    /// Menus run their own event loop, so a timer takes the picture and closes them.
    @Test func captureMenus() async throws {
        LanguageManager.shared.apply(AppLanguage.from(storageValue: languages[0]))
        capture("menu-right-click") { AppMenu.commandMenu().popUp(positioning: nil, at: NSPoint(x: 300, y: 600), in: nil) }

        MenuBarController.shared.openPopover()
        await pause(500)
        let window = try #require(popoverWindow)
        let location = NSPoint(x: window.frame.width - 43, y: window.frame.height - 45)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: location, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
            NSApp.postEvent(event, atStart: false)
        }
        capture("menu-panel") {}
        await pause(1500)
        MenuBarController.shared.closePopover()
    }

    private func capture(_ name: String, during action: () -> Void) {
        let timer = Timer(timeInterval: 0.8, repeats: false) { _ in
            MainActor.assumeIsolated {
                let menu = NSApp.windows.first { $0.isVisible && String(describing: type(of: $0)).contains("Menu") }
                do { try save(menu, name) } catch { Issue.record(error) }
                if let event = NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: 0, context: nil, characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53
                ) { NSApp.postEvent(event, atStart: true) }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        action()
    }

    private var popoverWindow: NSWindow? {
        NSApp.windows.first { $0.isVisible && String(describing: type(of: $0)).contains("Popover") }
    }

    private func pause(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

    private func makeBackdrop() -> NSWindow {
        let window = NSWindow(contentRect: NSScreen.main?.frame ?? .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
    }

    /// An app may capture its own windows without the Screen Recording permission.
    private func save(_ window: NSWindow?, over backdrop: NSWindow? = nil, _ name: String) throws {
        let window = try #require(window)
        let top = NSScreen.screens[0].frame.maxY
        let bounds = CGRect(x: window.frame.minX, y: top - window.frame.maxY, width: window.frame.width, height: window.frame.height)
        var image = try capture([window], bounds)
        if let backdrop {
            image = try cut(capture([window, backdrop], bounds), with: image)
        }
        let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        try png.write(to: folder.appendingPathComponent("\(name).png"))
    }

    private func capture(_ windows: [NSWindow], _ bounds: CGRect) throws -> CGImage {
        typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?
        let symbol = try #require(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImageFromArray"))
        var ids = windows.map { UnsafeRawPointer(bitPattern: $0.windowNumber) }
        let list = try #require(CFArrayCreate(nil, &ids, ids.count, nil))
        // kCGWindowImageBoundsIgnoreFraming | kCGWindowImageBestResolution
        return try #require(unsafeBitCast(symbol, to: Capture.self)(bounds, list, 1 | 1 << 3)).takeRetainedValue()
    }

    /// Removes the backdrop outside the window's own shape.
    private func cut(_ image: CGImage, with shape: CGImage) throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.draw(image, in: rect)
        context.setBlendMode(.destinationIn)
        context.draw(shape, in: rect)
        return try #require(context.makeImage())
    }
}
