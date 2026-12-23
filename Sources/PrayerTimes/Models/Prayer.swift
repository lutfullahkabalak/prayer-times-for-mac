import SwiftUI

enum Prayer: String, CaseIterable, Codable, Sendable, Identifiable {
    case imsak
    case gunes
    case ogle
    case ikindi
    case aksam
    case yatsi

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .imsak: L10n.text("prayer.imsak")
        case .gunes: L10n.text("prayer.gunes")
        case .ogle: L10n.text("prayer.ogle")
        case .ikindi: L10n.text("prayer.ikindi")
        case .aksam: L10n.text("prayer.aksam")
        case .yatsi: L10n.text("prayer.yatsi")
        }
    }

    var systemImage: String {
        switch self {
        case .imsak: "moon.stars.fill"
        case .gunes: "sunrise.fill"
        case .ogle: "sun.max.fill"
        case .ikindi: "sun.haze.fill"
        case .aksam: "sunset.fill"
        case .yatsi: "moon.fill"
        }
    }

    /// System colors adapt to light and dark appearance and to increased contrast.
    var tint: Color {
        switch self {
        case .imsak: .indigo
        case .gunes: .orange
        case .ogle: .blue
        case .ikindi: .orange
        case .aksam: .pink
        case .yatsi: .purple
        }
    }

    /// Times that can receive notifications (includes sunrise).
    static let notifiablePrayers: [Prayer] = [.imsak, .gunes, .ogle, .ikindi, .aksam, .yatsi]
}

struct PrayerTimesPayload: Codable, Sendable, Equatable {
    let imsak: String
    let gunes: String
    let ogle: String
    let ikindi: String
    let aksam: String
    let yatsi: String

    func time(for prayer: Prayer) -> String {
        switch prayer {
        case .imsak: imsak
        case .gunes: gunes
        case .ogle: ogle
        case .ikindi: ikindi
        case .aksam: aksam
        case .yatsi: yatsi
        }
    }
}

struct HijriDate: Codable, Sendable, Equatable {
    let day: Int
    let month: Int
    let monthName: String
    let monthNameEn: String
    let year: Int
    let fullDate: String

    enum CodingKeys: String, CodingKey {
        case day, month, year
        case monthName = "month_name"
        case monthNameEn = "month_name_en"
        case fullDate = "full_date"
    }

    /// The API only names months in Turkish and English; other languages use the system's names.
    func localized(_ locale: Locale) -> String {
        guard locale.language.languageCode?.identifier != "tr" else { return fullDate }
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.locale = locale
        let months = calendar.monthSymbols
        guard months.indices.contains(month - 1) else { return fullDate }
        return "\(day) \(months[month - 1]) \(year)"
    }
}

struct DayTimes: Codable, Sendable, Identifiable, Equatable {
    let date: Date
    let times: PrayerTimesPayload
    let hijriDate: HijriDate?

    var id: String {
        AppDateFormatters.dayKey.string(from: date)
    }

    /// The API marks a calendar day as midnight UTC. Midnight of that same day in another time zone
    /// is a different instant; west of Greenwich `date` itself still falls on the previous day.
    func startOfDay(in timeZone: TimeZone) -> Date {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone
        let parts = utc.dateComponents([.year, .month, .day], from: date)
        return local.date(from: parts).map(local.startOfDay) ?? date
    }

    enum CodingKeys: String, CodingKey {
        case date, times
        case hijriDate = "hijri_date"
    }

    init(date: Date, times: PrayerTimesPayload, hijriDate: HijriDate?) {
        self.date = date
        self.times = times
        self.hijriDate = hijriDate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        times = try container.decode(PrayerTimesPayload.self, forKey: .times)
        hijriDate = try container.decodeIfPresent(HijriDate.self, forKey: .hijriDate)

        if let dateString = try? container.decode(String.self, forKey: .date) {
            date = AppDateFormatters.apiDate.date(from: dateString)
                ?? AppDateFormatters.dayKey.date(from: String(dateString.prefix(10)))
                ?? Date()
        } else {
            date = Date()
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(AppDateFormatters.apiDate.string(from: date), forKey: .date)
        try container.encode(times, forKey: .times)
        try container.encodeIfPresent(hijriDate, forKey: .hijriDate)
    }
}

struct ActivePrayerState: Equatable, Sendable {
    let prayer: Prayer
    /// The time that ends this period.
    let nextPrayer: Prayer
    let remaining: TimeInterval
    /// `nil` when the previous day is not in the cache.
    let periodStart: Date?
    let nextBoundary: Date

    /// Share of the period that has passed, 0…1.
    var progress: Double? {
        guard let periodStart else { return nil }
        let length = nextBoundary.timeIntervalSince(periodStart)
        guard length > 0 else { return nil }
        return min(1, max(0, 1 - remaining / length))
    }

    func contains(_ date: Date) -> Bool {
        date < nextBoundary && date >= (periodStart ?? .distantPast)
    }

    func advanced(to date: Date) -> ActivePrayerState {
        ActivePrayerState(
            prayer: prayer,
            nextPrayer: nextPrayer,
            remaining: nextBoundary.timeIntervalSince(date),
            periodStart: periodStart,
            nextBoundary: nextBoundary
        )
    }
}

enum AppDateFormatters {
    nonisolated(unsafe) static let apiDate: Foundation.ISO8601DateFormatter = {
        let formatter = Foundation.ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    nonisolated(unsafe) static let dayKey: Foundation.ISO8601DateFormatter = {
        let formatter = Foundation.ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter
    }()
}
