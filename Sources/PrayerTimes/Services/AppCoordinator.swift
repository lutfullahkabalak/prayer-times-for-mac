import Foundation
import Observation

@MainActor
@Observable
final class AppCoordinator {
    static let shared = AppCoordinator()

    private(set) var didBootstrap = false
    let store = PrayerStore()
    let locationResolver = LocationResolver()

    func bootstrapIfNeeded() async {
        guard !didBootstrap else { return }
        didBootstrap = true

        store.onTimesUpdated = { [store] in
            await NotificationService.shared.reschedule(with: store.cache)
        }

        // Show times first; permission questions follow once the app is already useful.
        if SettingsStore.savedLocation == nil {
            SettingsStore.savedLocation = SavedLocation.istanbul
            SettingsStore.locationMode = .automatic
        }
        store.start()
        await store.refresh(force: store.cache == nil)

        if SettingsStore.locationMode == .automatic {
            await refreshAutomaticLocation()
        }

        if SettingsStore.notificationsEnabled {
            await NotificationService.shared.requestAuthorization()
        }
        await NotificationService.shared.reschedule(with: store.cache)
    }

    /// Automatic mode only. Manual picks stay until the user changes them.
    func refreshLocationAfterWake() async {
        guard didBootstrap else { return }
        try? await Task.sleep(for: .seconds(2))
        if SettingsStore.locationMode == .automatic {
            await refreshAutomaticLocation(reportErrors: false, ignoreRecentFix: true)
        }
        await store.refresh(force: false)
        await NotificationService.shared.reschedule(with: store.cache)
    }

    @discardableResult
    func refreshAutomaticLocation(reportErrors: Bool = true, ignoreRecentFix: Bool = false) async -> SavedLocation? {
        guard let resolved = await locationResolver.resolveAutomaticLocation(
            reportErrors: reportErrors,
            ignoreRecentFix: ignoreRecentFix
        ) else { return nil }
        let location = await locationResolver.resolveTimeZone(for: resolved)
        // Someone may have picked a place by hand while the search was running.
        guard SettingsStore.locationMode == .automatic else { return nil }
        if location != SettingsStore.savedLocation || store.cache == nil {
            await store.applyLocation(location)
        }
        return location
    }
}
