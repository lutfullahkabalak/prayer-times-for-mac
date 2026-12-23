import AppKit

#if APPSTORE

/// The Mac App Store delivers updates (App Review 2.4.5 vii), so this build has no updater.
@MainActor
final class UpdateController {
    static let shared = UpdateController()
    static let isAvailable = false

    var checksAutomatically: Bool {
        get { false }
        set { _ = newValue }
    }

    func start() {}
    func checkForUpdates() {}
}

#else

import Sparkle

/// Sparkle updater for the directly distributed build.
/// Checks once on every launch, then again every 24 hours while the app stays open.
@MainActor
final class UpdateController: NSObject, @MainActor SPUStandardUserDriverDelegate {
    static let shared = UpdateController()
    static let isAvailable = true

    private var controller: SPUStandardUpdaterController?

    private override init() {
        super.init()
    }

    var checksAutomatically: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? true }
        set { controller?.updater.automaticallyChecksForUpdates = newValue }
    }

    func start() {
        guard controller == nil else { return }
        let controller = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: self
        )
        self.controller = controller
        if controller.updater.automaticallyChecksForUpdates {
            controller.updater.checkForUpdatesInBackground()
        }
    }

    func checkForUpdates() {
        MenuBarController.shared.closePopover()
        showUpdateUI()
        controller?.checkForUpdates(nil)
    }

    func standardUserDriverWillShowModalAlert() {
        showUpdateUI()
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        if handleShowingUpdate {
            showUpdateUI()
        }
    }

    func standardUserDriverWillFinishUpdateSession() {
        NSApp.setActivationPolicy(.accessory)
    }

    private func showUpdateUI() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}

#endif
