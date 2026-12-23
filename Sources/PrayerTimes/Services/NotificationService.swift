import AppKit
import Foundation
import UserNotifications

@MainActor
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    /// The system keeps at most 64 pending requests.
    private static let limit = 60
    private var generation = 0

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    func openSystemSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Replaces all pending notifications. If called again while running, only the latest call finishes.
    func reschedule(with cache: CachedPrayerData?) async {
        generation += 1
        let current = generation
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        guard SettingsStore.notificationsEnabled, let cache else { return }

        let alerts = Self.alerts(
            days: cache.days,
            timeZone: cache.location.timeZone,
            preferences: SettingsStore.notificationPreferences,
            now: Date()
        )
        for alert in alerts.prefix(Self.limit) {
            guard current == generation else { return }
            await schedule(alert, center: center)
        }
    }

    struct Alert: Equatable, Sendable {
        let prayer: Prayer
        let date: Date
        /// `nil` for the notification at the time itself.
        let minutesBefore: Int?
    }

    nonisolated static func alerts(
        days: [DayTimes],
        timeZone: TimeZone,
        preferences: [String: PrayerNotificationPreference],
        now: Date
    ) -> [Alert] {
        var alerts: [Alert] = []
        for day in days {
            let dayStart = day.startOfDay(in: timeZone)
            for prayer in Prayer.notifiablePrayers {
                let pref = preferences[prayer.rawValue] ?? .makeDefault()
                guard pref.enabled,
                      let time = PrayerTimeCalculator.parseTime(day.times.time(for: prayer), on: dayStart, timeZone: timeZone)
                else { continue }

                if pref.notifyAtTime {
                    alerts.append(Alert(prayer: prayer, date: time, minutesBefore: nil))
                }
                if pref.preAlertEnabled {
                    let minutes = PrayerNotificationPreference.clampedMinutes(pref.preAlertMinutes)
                    alerts.append(Alert(prayer: prayer, date: time.addingTimeInterval(-Double(minutes * 60)), minutesBefore: minutes))
                }
            }
        }
        return alerts.filter { $0.date > now }.sorted { $0.date < $1.date }
    }

    private func schedule(_ alert: Alert, center: UNUserNotificationCenter) async {
        // Use time-interval triggers (absolute fire date) instead of calendar
        // components — UNCalendarNotificationTrigger can fire ~1 minute late.
        let interval = alert.date.timeIntervalSinceNow
        guard interval > 0 else { return }

        let name = alert.prayer.localizedName
        let content = UNMutableNotificationContent()
        if let minutes = alert.minutesBefore {
            content.title = L10n.format("notification.pre_alert_title", name)
            content.body = L10n.format("notification.pre_alert_body", minutes)
        } else {
            content.title = L10n.format("notification.prayer_title", name)
            // Sunrise ends the morning prayer time; it is not itself a time to pray.
            content.body = L10n.text(alert.prayer == .gunes ? "notification.sunrise_body" : "notification.prayer_body")
        }
        content.sound = .default
        content.interruptionLevel = .timeSensitive

        let kind = alert.minutesBefore == nil ? "prayer" : "pre"
        let request = UNNotificationRequest(
            identifier: "\(kind)-\(alert.prayer.rawValue)-\(Int(alert.date.timeIntervalSince1970))",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        )
        try? await center.add(request)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in MenuBarController.shared.showPanelOrSettings() }
        completionHandler()
    }
}
