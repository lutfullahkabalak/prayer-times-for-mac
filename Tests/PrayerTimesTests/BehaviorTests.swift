import AppKit
import SwiftUI
import Testing
@testable import PrayerTimes

private let sampleTimes = PrayerTimesPayload(
    imsak: "05:00", gunes: "06:30", ogle: "12:00", ikindi: "15:00", aksam: "18:00", yatsi: "19:30"
)

private func day(_ d: Int, month: Int = 12) -> DayTimes {
    DayTimes(date: apiDay(2026, month, d), times: sampleTimes, hijriDate: nil)
}

private func date(_ text: String, _ zone: String) -> Date {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: zone)
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter.date(from: text)!
}

@Test(arguments: ["Europe/Istanbul", "America/New_York", "America/Los_Angeles", "Pacific/Auckland", "UTC"])
func todayIsTheLocalCalendarDay(zone: String) {
    let timeZone = TimeZone(identifier: zone)!
    let days = [day(22), day(23), day(24)]
    for time in ["00:05", "12:00", "23:55"] {
        let today = PrayerTimeCalculator.todayDay(from: days, now: date("2026-12-23 \(time)", zone), timeZone: timeZone)
        #expect(today?.id == "2026-12-23", "\(zone) \(time)")
    }
}

@Test func periodKnowsStartNextAndProgress() throws {
    let zone = TimeZone(identifier: "America/New_York")!
    let state = try #require(PrayerTimeCalculator.activePrayer(
        now: date("2026-12-23 16:30", "America/New_York"), days: [day(23)], timeZone: zone
    ))
    #expect(state.prayer == .ikindi)
    #expect(state.nextPrayer == .aksam)
    #expect(state.progress == 0.5)
    #expect(state.advanced(to: date("2026-12-23 17:15", "America/New_York")).progress == 0.75)
    #expect(!state.contains(state.nextBoundary))
}

@Test func cacheAsksForNextMonthBeforeItRunsOut() {
    func cache(until last: Int, fetched: Date) -> CachedPrayerData {
        CachedPrayerData(location: .istanbul, days: (1...last).map { day($0) }, fetchedAt: fetched, districtId: "9541")
    }
    let now = date("2026-12-20 12:00", "Europe/Istanbul")
    #expect(!cache(until: 31, fetched: now).needsRefresh(at: now))
    #expect(cache(until: 19, fetched: now).needsRefresh(at: now))
    let nearEnd = date("2026-12-28 12:00", "Europe/Istanbul")
    #expect(!cache(until: 31, fetched: nearEnd.addingTimeInterval(-3600)).needsRefresh(at: nearEnd))
    #expect(cache(until: 31, fetched: nearEnd.addingTimeInterval(-7 * 3600)).needsRefresh(at: nearEnd))
}

@MainActor @Test func mergingDropsOldDays() {
    let merged = PrayerStore.mergeDays(
        previous: [day(1), day(22)], fetched: [day(22), day(23)], now: date("2026-12-23 12:00", "UTC")
    )
    #expect(merged.map(\.id) == ["2026-12-22", "2026-12-23"])
}

@Test func alertsAreSortedAndFollowPreferences() {
    var preferences = Dictionary(uniqueKeysWithValues: Prayer.notifiablePrayers.map {
        ($0.rawValue, PrayerNotificationPreference(enabled: false, notifyAtTime: true, preAlertEnabled: true, preAlertMinutes: 10))
    })
    preferences["aksam"] = PrayerNotificationPreference(enabled: true, notifyAtTime: true, preAlertEnabled: true, preAlertMinutes: 15)
    let zone = "America/Chicago"
    let alerts = NotificationService.alerts(
        days: [day(23)], timeZone: TimeZone(identifier: zone)!, preferences: preferences, now: date("2026-12-23 08:00", zone)
    )
    #expect(alerts == [
        .init(prayer: .aksam, date: date("2026-12-23 17:45", zone), minutesBefore: 15),
        .init(prayer: .aksam, date: date("2026-12-23 18:00", zone), minutesBefore: nil),
    ])
}

@Test func preferenceControlsKeepTheStoredFormatConsistent() {
    var preference = PrayerNotificationPreference(enabled: false, notifyAtTime: true, preAlertEnabled: true, preAlertMinutes: 30)
    #expect(!preference.alertsAtTime)
    #expect(preference.reminderMinutes == 0)
    preference.setReminderMinutes(20)
    #expect(preference.reminderMinutes == 20)
    #expect(!preference.alertsAtTime, "turning on the reminder must not turn on the other notification")
    preference.setAlertsAtTime(true)
    preference.setReminderMinutes(0)
    #expect(preference.alertsAtTime)
    preference.setAlertsAtTime(false)
    #expect(!preference.enabled)
}

@Test(arguments: Prayer.allCases)
func whiteTextIsReadableOnEverySky(prayer: Prayer) throws {
    let color = try #require(NSColor(SkyPalette.palette(for: prayer).middle).usingColorSpace(.sRGB))
    func linear(_ value: CGFloat) -> Double { value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
    let luminance = 0.2126 * linear(color.redComponent) + 0.7152 * linear(color.greenComponent) + 0.0722 * linear(color.blueComponent)
    #expect(1.05 / (luminance + 0.05) >= 4.5, "WCAG AA for \(prayer)")
}

@MainActor @Test func everyLanguageHasEveryKeyAndMatchingPlaceholders() {
    #expect(L10n.problems() == [])
}

@Test func countryNamesFollowTheLanguage() {
    let germany = Country(id: "13", name: "ALMANYA", nameEn: "ALMANYA")
    #expect(CountryNameMapper.displayName(for: germany, locale: Locale(identifier: "en")) == "Germany")
    #expect(CountryNameMapper.displayName(for: germany, locale: Locale(identifier: "tr")) == "Almanya")
    let unknown = Country(id: "1", name: "KUZEY KIBRIS", nameEn: nil)
    #expect(CountryNameMapper.displayName(for: unknown, locale: Locale(identifier: "tr")) == "Kuzey Kıbrıs")
}

@MainActor @Test func sessionLogExplainsHowARunEnded() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }

    let clean = SessionLog(folder: folder)
    clean.begin()
    clean.willQuit(.user)
    clean.end()
    let crashed = SessionLog(folder: folder)
    crashed.begin()
    crashed.heartbeat()
    // No end(): the process died.
    let next = SessionLog(folder: folder)
    next.begin()

    let lines = try String(contentsOf: next.logURL, encoding: .utf8).split(separator: "\n")
    #expect(lines.count == 5)
    #expect(lines[1].contains("quit chosen in the app"))
    #expect(lines[3].contains("UNEXPECTED END"))
}

@Test func hijriMonthFollowsTheLanguage() {
    let date = HijriDate(day: 14, month: 7, monthName: "Recep", monthNameEn: "Rajab", year: 1448, fullDate: "14 Recep 1448")
    #expect(date.localized(Locale(identifier: "tr_TR")) == "14 Recep 1448")
    #expect(date.localized(Locale(identifier: "en_US")) == "14 Rajab 1448")
    #expect(date.localized(Locale(identifier: "ar")) == "14 رجب 1448")
}
