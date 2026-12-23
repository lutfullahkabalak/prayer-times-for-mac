import Observation
import SwiftUI

/// Loads the country, province and district lists and applies a finished choice.
@MainActor
@Observable
final class LocationPickerModel {
    private(set) var countries: [Country] = []
    private(set) var provinces: [Province] = []
    private(set) var districts: [District] = []
    private(set) var loadFailed = false
    private(set) var isLoading = false

    private(set) var country: Country?
    private(set) var province: Province?
    private(set) var district: District?

    @ObservationIgnored private let api = DiyanetAPI()

    /// Shows the saved place in the pickers and loads the lists around it.
    func load(_ saved: SavedLocation?) async {
        country = saved?.country
        province = saved?.province
        district = saved?.district
        await run {
            async let countries = self.api.fetchCountries()
            if let country = self.country {
                self.provinces = try await self.api.fetchProvinces(countryId: country.id)
            }
            if let province = self.province {
                self.districts = try await self.api.fetchDistricts(stateId: province.id)
            }
            self.countries = try await countries
        }
    }

    func select(country: Country) async {
        guard country.id != self.country?.id else { return }
        self.country = country
        province = nil
        district = nil
        provinces = []
        districts = []
        await run {
            let loaded = try await self.api.fetchProvinces(countryId: country.id)
            guard self.country?.id == country.id else { return }
            self.provinces = loaded
        }
        // Small countries have a single region; skip a choice with one answer.
        if provinces.count == 1, let only = provinces.first {
            await select(province: only)
        }
    }

    func select(province: Province) async {
        guard province.id != self.province?.id else { return }
        self.province = province
        district = nil
        districts = []
        await run {
            let loaded = try await self.api.fetchDistricts(stateId: province.id)
            guard self.province?.id == province.id else { return }
            self.districts = loaded
        }
        guard self.province?.id == province.id else { return }
        // Start with the province centre, which has the same name, so one choice is enough.
        if let centre = districts.first(where: { $0.name == province.name }) ?? (districts.count == 1 ? districts.first : nil) {
            await select(district: centre)
        }
    }

    func select(district: District) async {
        guard let country, let province else { return }
        self.district = district
        let coordinator = AppCoordinator.shared
        SettingsStore.locationMode = .manual
        let location = await coordinator.locationResolver.resolveTimeZone(for: SavedLocation(
            country: country,
            province: province,
            district: district,
            displayName: LocationName.display(district.name),
            timeZoneIdentifier: nil
        ))
        guard self.district?.id == district.id, SettingsStore.locationMode == .manual else { return }
        await coordinator.store.applyLocation(location)
    }

    private func run(_ work: () async throws -> Void) async {
        isLoading = true
        loadFailed = false
        do { try await work() } catch { loadFailed = true }
        isLoading = false
    }
}

struct LocationSettingsPane: View {
    private let store = AppCoordinator.shared.store
    @ObservedObject private var resolver = AppCoordinator.shared.locationResolver
    @State private var model = LocationPickerModel()
    @State private var isAutomatic = SettingsStore.locationMode == .automatic
    @Environment(\.locale) private var locale

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    if isAutomatic, resolver.isResolving {
                        ProgressView().controlSize(.small)
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isAutomatic && resolver.errorMessage == nil ? "location.fill" : "mappin.and.ellipse")
                            .font(.title2)
                            .foregroundStyle(.tint)
                            .frame(width: 28)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(placeTitle).font(.headline)
                            if let placeSubtitle {
                                Text(placeSubtitle)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Toggle(L10n.text("settings.location_automatic"), isOn: Binding(
                    get: { isAutomatic },
                    set: setAutomatic
                ))
                if isAutomatic, let error = resolver.errorMessage {
                    LabeledContent {
                        Button(L10n.text("settings.open_system_settings") + "…", action: openLocationServices)
                    } label: {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .symbolRenderingMode(.multicolor)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } footer: {
                Text(L10n.text("settings.location_privacy"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !isAutomatic {
                Section {
                    PlacePicker(
                        title: L10n.text("settings.country"),
                        items: model.countries,
                        selected: model.country,
                        name: { CountryNameMapper.displayName(for: $0, locale: locale) },
                        onSelect: { country in Task { await model.select(country: country) } }
                    )
                    PlacePicker(
                        title: L10n.text("settings.state"),
                        items: model.provinces,
                        selected: model.province,
                        name: { LocationName.display($0.name) },
                        onSelect: { province in Task { await model.select(province: province) } }
                    )
                    PlacePicker(
                        title: L10n.text("settings.district"),
                        items: model.districts,
                        selected: model.district,
                        name: { LocationName.display($0.name) },
                        onSelect: { district in Task { await model.select(district: district) } }
                    )
                } footer: {
                    if model.loadFailed {
                        HStack {
                            Text(L10n.text("error.times_unavailable"))
                            Button(L10n.text("label.retry")) { Task { await model.load(store.location) } }
                                .buttonStyle(.link)
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .task(id: isAutomatic) {
            if !isAutomatic { await model.load(store.location ?? SettingsStore.savedLocation) }
        }
    }

    private func setAutomatic(_ enabled: Bool) {
        isAutomatic = enabled
        SettingsStore.locationMode = enabled ? .automatic : .manual
        if enabled {
            Task { await AppCoordinator.shared.refreshAutomaticLocation() }
        }
    }

    private func openLocationServices() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_LocationServices") {
            NSWorkspace.shared.open(url)
        }
    }

    private var placeTitle: String {
        store.location.map { LocationName.display($0.district.name) } ?? L10n.text("label.no_location")
    }

    private var placeSubtitle: String? {
        guard let location = store.location else { return nil }
        let country = CountryNameMapper.displayName(for: location.country, locale: locale)
        let province = LocationName.display(location.province.name)
        return province == LocationName.display(location.district.name) ? country : "\(province), \(country)"
    }
}

/// A pop-up button. Its menu supports typing the first letters to jump to a place.
private struct PlacePicker<Item: Identifiable & Hashable>: View where Item.ID == String {
    let title: String
    let items: [Item]
    let selected: Item?
    let name: (Item) -> String
    let onSelect: (Item) -> Void

    var body: some View {
        let options = sortedOptions
        Picker(title, selection: Binding(
            get: { selected?.id ?? "" },
            set: { id in
                if let item = items.first(where: { $0.id == id }) { onSelect(item) }
            }
        )) {
            if selected == nil {
                Text("—").tag("")
            }
            ForEach(options, id: \.id) { Text($0.name).tag($0.id) }
        }
        .disabled(items.isEmpty)
    }

    private var sortedOptions: [(id: String, name: String)] {
        var all = items
        // Keep the saved choice visible while its list is still loading.
        if let selected, !all.contains(where: { $0.id == selected.id }) { all.append(selected) }
        return all.map { ($0.id, name($0)) }
            .sorted { $0.1.compare($1.1, locale: LocationName.locale) == .orderedAscending }
    }
}
