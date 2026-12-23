import Foundation

struct Country: Codable, Sendable, Identifiable, Hashable {
    let id: String
    let name: String
    let nameEn: String?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case name
        case nameEn = "name_en"
    }
}

struct Province: Codable, Sendable, Identifiable, Hashable {
    let id: String
    let name: String
    let nameEn: String?
    let countryId: String

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case name
        case nameEn = "name_en"
        case countryId = "country_id"
    }
}

struct District: Codable, Sendable, Identifiable, Hashable {
    let id: String
    let name: String
    let nameEn: String?
    let stateId: String
    let countryId: String

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case name
        case nameEn = "name_en"
        case stateId = "state_id"
        case countryId = "country_id"
    }
}

struct SavedLocation: Codable, Sendable, Equatable {
    var country: Country
    var province: Province
    var district: District
    var displayName: String
    var timeZoneIdentifier: String?

    var timeZone: TimeZone {
        if let timeZoneIdentifier,
           let zone = TimeZone(identifier: timeZoneIdentifier) {
            return zone
        }
        return .current
    }

    var fullDisplayName: String {
        "\(LocationName.display(district.name)), \(LocationName.display(province.name)), \(LocationName.display(country.name))"
    }

    static let istanbul = SavedLocation(
        country: Country(id: "2", name: "TÜRKİYE", nameEn: "TÜRKİYE"),
        province: Province(id: "539", name: "İSTANBUL", nameEn: "İSTANBUL", countryId: "2"),
        district: District(id: "9541", name: "İSTANBUL", nameEn: "ISTANBUL", stateId: "539", countryId: "2"),
        displayName: "İstanbul",
        timeZoneIdentifier: "Europe/Istanbul"
    )
}

struct CachedPrayerData: Codable, Sendable {
    let location: SavedLocation
    let days: [DayTimes]
    let fetchedAt: Date
    let districtId: String

    /// How far ahead times should be available for notifications and offline use.
    static let lookahead: TimeInterval = 7 * 24 * 60 * 60

    func needsRefresh(at now: Date) -> Bool {
        let age = now.timeIntervalSince(fetchedAt)
        if age > 3 * 24 * 60 * 60 { return true }
        if PrayerTimeCalculator.todayDay(from: days, now: now, timeZone: location.timeZone) == nil { return true }
        // Next month may not be published yet, so do not ask for it more than a few times a day.
        let lastDay = days.map(\.date).max() ?? .distantPast
        return lastDay.timeIntervalSince(now) < Self.lookahead - 24 * 60 * 60 && age > 6 * 60 * 60
    }
}

enum LocationMode: String, Codable, Sendable {
    case automatic
    case manual
}

enum LocationName {
    static let locale = Locale(identifier: "tr_TR")

    /// Diyanet names arrive in Turkish uppercase (`İSTANBUL`, `ADIYAMAN`).
    static func display(_ raw: String) -> String {
        raw.capitalized(with: locale)
    }

    static func ascending(_ lhs: String, _ rhs: String) -> Bool {
        display(lhs).compare(display(rhs), locale: locale) == .orderedAscending
    }
}
