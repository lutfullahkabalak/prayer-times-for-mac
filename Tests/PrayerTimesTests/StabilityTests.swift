import AppKit
import Testing
@testable import PrayerTimes

/// Runs inside the real app process, so a crash or an unexpected quit fails the whole test run.
@MainActor
@Suite(.serialized)
struct StabilityTests {
    private func pause(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

    @Test func panelSurvivesRapidUse() async {
        let menuBar = MenuBarController.shared
        menuBar.setup()
        let originalStyle = PanelLayout.shared.viewStyle
        let originalLanguage = SettingsStore.appLanguage
        for round in 0..<40 {
            menuBar.togglePopover()
            await pause(60)
            PanelLayout.shared.viewStyle = PanelViewStyle.allCases[round % PanelViewStyle.allCases.count]
            await pause(60)
            if round.isMultiple(of: 4) {
                SettingsWindowController.shared.show(SettingsPane.allCases[(round / 4) % SettingsPane.allCases.count])
                await pause(80)
            }
            if round % 5 == 0 {
                LanguageManager.shared.apply([.tr, .ar, .en, .fa][(round / 5) % 4])
                await pause(60)
            }
            menuBar.togglePopover()
            await pause(round.isMultiple(of: 3) ? 20 : 300)
        }
        PanelLayout.shared.viewStyle = originalStyle
        LanguageManager.shared.apply(AppLanguage.from(storageValue: originalLanguage))
        SettingsWindowController.shared.close()
        menuBar.closePopover()
    }

    @Test func overlappingRefreshesDoNotCrash() async {
        await withTaskGroup(of: Void.self) { group in
            for index in 0..<12 {
                group.addTask { await AppCoordinator.shared.store.refresh(force: index.isMultiple(of: 3)) }
            }
            group.addTask { await AppCoordinator.shared.refreshLocationAfterWake() }
            group.addTask { await AppCoordinator.shared.refreshLocationAfterWake() }
        }
    }

    @Test func overlappingNotificationReschedules() async {
        for _ in 0..<5 {
            async let first: Void = NotificationService.shared.reschedule(with: AppCoordinator.shared.store.cache)
            async let second: Void = NotificationService.shared.reschedule(with: AppCoordinator.shared.store.cache)
            _ = await (first, second)
        }
    }

    @Test func menuBarAppNeverOptsIntoSilentTermination() {
        #expect(ProcessInfo.processInfo.automaticTerminationSupportEnabled == false)
        #expect(NSApp.delegate?.applicationShouldTerminateAfterLastWindowClosed?(NSApp) == false)
    }
}
