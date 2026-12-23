import AppKit
import SwiftUI

/// Content of the menu bar popover. The popover supplies its own material, so no background is set here.
struct PanelView: View {
    let store: PrayerStore
    @Bindable private var layout = PanelLayout.shared
    private let language = LanguageManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PanelHeader(store: store, layout: layout)
            content
            LoginSuggestion()
            Text(L10n.text("label.source"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
        .padding(14)
        .frame(width: width)
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.layoutDirection, language.layoutDirection)
        .environment(\.locale, language.locale)
        .id(language.currentCode)
        .onExitCommand { MenuBarController.shared.closePopover() }
    }

    private var width: CGFloat {
        layout.viewStyle == .list ? 300 : 390
    }

    @ViewBuilder
    private var content: some View {
        if let today = store.today {
            let slots = slots(for: today)
            switch layout.viewStyle {
            case .cards:
                VStack(spacing: 6) {
                    ForEach(slots) { PrayerCard(slot: $0) }
                }
            case .grid:
                Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                    GridRow { ForEach(slots.prefix(3)) { PrayerGridCell(slot: $0) } }
                    GridRow { ForEach(slots.suffix(3)) { PrayerGridCell(slot: $0) } }
                }
            case .list:
                currentPeriod
                Divider()
                VStack(spacing: 0) {
                    ForEach(slots) { PrayerListRow(slot: $0) }
                }
                .padding(.horizontal, -4)
            case .tiles:
                currentPeriod
                Divider()
                PrayerTilesRow(slots: slots)
                    .padding(.horizontal, -4)
            }
        } else if store.isLoading || store.errorMessage == nil {
            ProgressView(L10n.text("label.loading"))
                .controlSize(.small)
                .frame(maxWidth: .infinity, minHeight: 180)
        } else {
            VStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(store.errorMessage ?? "")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button(L10n.text("label.retry")) {
                    Task { await store.refresh(force: true) }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 180)
        }
    }

    @ViewBuilder
    private var currentPeriod: some View {
        if let state = store.activeState {
            CurrentPeriodView(state: state)
        }
    }

    private func slots(for today: DayTimes) -> [PrayerSlot] {
        let dayStart = today.startOfDay(in: store.timeZone)
        return Prayer.allCases.map { prayer in
            let time = today.times.time(for: prayer)
            let active = store.activeState?.prayer == prayer ? store.activeState : nil
            let start = PrayerTimeCalculator.parseTime(time, on: dayStart, timeZone: store.timeZone)
            return PrayerSlot(
                prayer: prayer,
                time: time,
                active: active,
                hasPassed: active == nil && (start ?? .distantFuture) <= store.now
            )
        }
    }
}

private struct PanelHeader: View {
    let store: PrayerStore
    @Bindable var layout: PanelLayout
    @ObservedObject private var resolver = AppCoordinator.shared.locationResolver
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(store.location.map { LocationName.display($0.district.name) } ?? L10n.text("label.no_location"))
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                    // The arrow means "current location", so manual places do not get it.
                    if store.location != nil, SettingsStore.locationMode == .automatic, resolver.errorMessage == nil {
                        Image(systemName: "location.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(L10n.text("settings.location_automatic"))
                    }
                }
                if let today = store.today {
                    Text(dates(for: today))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            menu
        }
    }

    private var menu: some View {
        Menu {
            Picker(L10n.text("settings.view_style"), selection: $layout.viewStyle) {
                ForEach(PanelViewStyle.allCases) { style in
                    Label(style.displayName, systemImage: style.systemImage).tag(style)
                }
            }
            .pickerStyle(.inline)
            Divider()
            Button(L10n.text("menu.refresh"), systemImage: "arrow.clockwise") { AppCommands.shared.refresh() }
                .keyboardShortcut("r")
            Button(L10n.text("settings.title") + "…", systemImage: "gearshape") { AppCommands.shared.openSettings() }
                .keyboardShortcut(",")
            Divider()
            Button(L10n.text("label.quit"), systemImage: "power") { AppCommands.shared.quit() }
                .keyboardShortcut("q")
        } label: {
            Label(L10n.text("menu.more"), systemImage: "ellipsis")
                .labelStyle(.iconOnly)
                .frame(width: 16, height: 16)
        }
        .menuIndicator(.hidden)
        .menuStyle(.button)
        .modifier(CircularToolButton())
        .fixedSize()
        .help(L10n.text("menu.more"))
    }

    private func dates(for day: DayTimes) -> String {
        var style = Date.FormatStyle(date: .long, time: .omitted, locale: locale)
        style.timeZone = store.timeZone
        let gregorian = day.startOfDay(in: store.timeZone).formatted(style)
        return [gregorian, day.hijriDate?.localized(locale)].compactMap(\.self).joined(separator: " · ")
    }
}

/// Liquid Glass on macOS 26 and later, the regular bordered style before that.
private struct CircularToolButton: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.buttonStyle(.glass).buttonBorderShape(.circle)
        } else {
            content.buttonStyle(.bordered).buttonBorderShape(.circle)
        }
    }
}

/// Asks once whether the app may open at login. Without it the times are gone after a restart.
private struct LoginSuggestion: View {
    @State private var isVisible = !SettingsStore.loginSuggestionAnswered && !LaunchAtLogin.isEnabled

    var body: some View {
        if isVisible {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.text("login.title")).font(.headline)
                Text(L10n.text("login.message"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button(L10n.text("login.not_now")) { answer(false) }
                    Button(L10n.text("login.turn_on")) { answer(true) }
                        .buttonStyle(.borderedProminent)
                }
                .controlSize(.small)
            }
            .padding(12)
            .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func answer(_ enable: Bool) {
        SettingsStore.loginSuggestionAnswered = true
        if enable { LaunchAtLogin.set(true) }
        withAnimation { isVisible = false }
    }
}
