import Foundation

enum PrayerTimeCalculator {
    static func parseTime(_ time: String, on day: Date, timeZone: TimeZone) -> Date? {
        let parts = time.split(separator: ":")
        guard parts.count == 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return nil }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let dayComponents = calendar.dateComponents([.year, .month, .day], from: day)
        var components = DateComponents()
        components.year = dayComponents.year
        components.month = dayComponents.month
        components.day = dayComponents.day
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components)
    }

    static func activePrayer(
        now: Date = Date(),
        days: [DayTimes],
        timeZone: TimeZone
    ) -> ActivePrayerState? {
        let boundaries = buildBoundaries(days: days, timeZone: timeZone)
        guard !boundaries.isEmpty else { return nil }

        guard let nextIndex = boundaries.firstIndex(where: { $0.date > now }) else {
            return nil
        }

        let next = boundaries[nextIndex]
        let previous = nextIndex > 0 ? boundaries[nextIndex - 1] : nil

        return ActivePrayerState(
            prayer: previous?.marker ?? .yatsi,
            nextPrayer: next.marker,
            remaining: next.date.timeIntervalSince(now),
            periodStart: previous?.date,
            nextBoundary: next.date
        )
    }

    private struct Boundary: Equatable {
        let marker: Prayer
        let date: Date
    }

    private static func buildBoundaries(days: [DayTimes], timeZone: TimeZone) -> [Boundary] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        let sortedDays = days.sorted { $0.date < $1.date }
        var boundaries: [Boundary] = []

        for day in sortedDays {
            let dayStart = day.startOfDay(in: timeZone)
            for prayer in Prayer.allCases {
                guard let date = parseTime(day.times.time(for: prayer), on: dayStart, timeZone: timeZone) else {
                    continue
                }
                boundaries.append(Boundary(marker: prayer, date: date))
            }
        }

        if let lastDay = sortedDays.last,
           let tomorrow = calendar.date(byAdding: .day, value: 1, to: lastDay.startOfDay(in: timeZone)),
           let tomorrowImsak = parseTime(lastDay.times.imsak, on: tomorrow, timeZone: timeZone) {
            boundaries.append(Boundary(marker: .imsak, date: tomorrowImsak))
        }

        return boundaries.sorted { $0.date < $1.date }
    }

    static func isCardActive(prayer: Prayer, activePrayer: Prayer?) -> Bool {
        prayer == activePrayer
    }

    static func todayDay(from days: [DayTimes], now: Date, timeZone: TimeZone) -> DayTimes? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return days.first { calendar.isDate($0.startOfDay(in: timeZone), inSameDayAs: now) }
    }
}

extension TimeInterval {
    /// Compact form for the menu bar: `1:15` hours, or `4:09` minutes and seconds in the last hour.
    var menuBarCountdownText: String {
        let total = max(0, Int(self))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d", hours, minutes)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    /// Unambiguous form for the panel, with units in the app's language: `1 hr, 15 min`.
    func countdownText(locale: Locale, width: Duration.UnitsFormatStyle.UnitWidth = .abbreviated) -> String {
        let total = max(0, Int(self))
        let units: Set<Duration.UnitsFormatStyle.Unit> = total >= 3600 ? [.hours, .minutes] : [.minutes, .seconds]
        return Duration.seconds(total).formatted(
            .units(allowed: units, width: width, zeroValueUnits: .hide, fractionalPart: .hide(rounded: .down))
                .locale(locale)
        )
    }
}
