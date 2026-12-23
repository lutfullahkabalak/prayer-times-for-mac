import Foundation
import Observation

@MainActor
@Observable
final class PrayerStore {
    private(set) var cache: CachedPrayerData?
    private(set) var activeState: ActivePrayerState?
    private(set) var errorMessage: String?
    private(set) var now = Date()
    private var loadsInFlight = 0

    var isLoading: Bool { loadsInFlight > 0 }
    var location: SavedLocation? { cache?.location }
    var days: [DayTimes] { cache?.days ?? [] }
    var timeZone: TimeZone { cache?.location.timeZone ?? .current }

    var today: DayTimes? {
        PrayerTimeCalculator.todayDay(from: days, now: now, timeZone: timeZone)
    }

    /// Runs after new times are stored.
    @ObservationIgnored var onTimesUpdated: (() async -> Void)?

    @ObservationIgnored private let api = DiyanetAPI()
    @ObservationIgnored private var maintenanceTask: Task<Void, Never>?
    @ObservationIgnored private var panelOpen = false
    /// Boundaries only change with the data or when a period ends, so the state is reused between ticks.
    @ObservationIgnored private var currentState: ActivePrayerState?

    func start() {
        cache = PrayerCache.load()
        currentState = nil
        tick()
        maintenanceTask?.cancel()
        maintenanceTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(60))
                } catch {
                    return
                }
                SessionLog.shared.heartbeat()
                await self?.refresh(force: false)
            }
        }
    }

    func setPanelOpen(_ open: Bool) {
        panelOpen = open
        tick()
    }

    /// Called every second by the menu bar. Views are only invalidated while the panel is open
    /// or when the period changes.
    @discardableResult
    func tick(now date: Date = Date()) -> ActivePrayerState? {
        if let currentState, currentState.contains(date) {
            self.currentState = currentState.advanced(to: date)
        } else {
            currentState = PrayerTimeCalculator.activePrayer(now: date, days: days, timeZone: timeZone)
        }
        if panelOpen || activeState?.nextBoundary != currentState?.nextBoundary {
            now = date
            activeState = currentState
        }
        return currentState
    }

    func refresh(force: Bool) async {
        if !force {
            guard !isLoading else { return }
            if let cache, !cache.needsRefresh(at: Date()) { return }
        }

        guard let location = SettingsStore.savedLocation ?? cache?.location else {
            errorMessage = L10n.text("error.no_location")
            return
        }

        loadsInFlight += 1
        errorMessage = nil
        defer { loadsInFlight -= 1 }

        do {
            let fetched = try await fetchDays(for: location)
            // The location may have changed while this request was running.
            guard (SettingsStore.savedLocation ?? location).district.id == location.district.id else { return }

            let previous = cache?.districtId == location.district.id ? cache?.days ?? [] : []
            let newCache = CachedPrayerData(
                location: location,
                days: Self.mergeDays(previous: previous, fetched: fetched),
                fetchedAt: Date(),
                districtId: location.district.id
            )
            cache = newCache
            currentState = nil
            now = Date()
            tick()
            try? PrayerCache.save(newCache)
            await onTimesUpdated?()
        } catch {
            now = Date()
            if today == nil {
                errorMessage = L10n.text("error.times_unavailable")
            }
        }
    }

    func applyLocation(_ location: SavedLocation) async {
        SettingsStore.savedLocation = location
        cache = nil
        currentState = nil
        tick()
        await refresh(force: true)
    }

    /// The API returns one calendar month. Near its end the next month is added,
    /// so times and notifications keep working offline over the month change.
    private func fetchDays(for location: SavedLocation) async throws -> [DayTimes] {
        var days = try await api.fetchMonthlyPrayerTimes(districtId: location.district.id)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = location.timeZone
        let today = Date()
        if let nextMonth = calendar.dateInterval(of: .month, for: today)?.end,
           nextMonth.timeIntervalSince(today) < CachedPrayerData.lookahead {
            let parts = calendar.dateComponents([.year, .month], from: nextMonth)
            let start = String(format: "%04d-%02d-01", parts.year ?? 0, parts.month ?? 0)
            days += (try? await api.fetchMonthlyPrayerTimes(districtId: location.district.id, startDate: start)) ?? []
        }
        return days
    }

    static func mergeDays(previous: [DayTimes], fetched: [DayTimes], now: Date = Date()) -> [DayTimes] {
        var byDay: [String: DayTimes] = [:]
        for day in previous + fetched {
            byDay[day.id] = day
        }
        let oldest = now.addingTimeInterval(-3 * 24 * 60 * 60)
        return byDay.values.filter { $0.date > oldest }.sorted { $0.date < $1.date }
    }
}
