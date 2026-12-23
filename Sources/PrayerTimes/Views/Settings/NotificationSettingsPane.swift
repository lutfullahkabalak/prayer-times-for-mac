import SwiftUI

struct NotificationSettingsPane: View {
    private let store = AppCoordinator.shared.store
    @State private var isEnabled = SettingsStore.notificationsEnabled
    @State private var preferences = SettingsStore.notificationPreferences
    @State private var isDenied = false

    var body: some View {
        Form {
            Section {
                Toggle(L10n.text("settings.enable_notifications"), isOn: $isEnabled)
                    .onChange(of: isEnabled) { _, enabled in
                        SettingsStore.notificationsEnabled = enabled
                        Task {
                            if enabled { await NotificationService.shared.requestAuthorization() }
                            await updateStatus()
                            await NotificationService.shared.reschedule(with: store.cache)
                        }
                    }
                if isEnabled, isDenied {
                    LabeledContent {
                        Button(L10n.text("settings.open_system_settings") + "…") {
                            NotificationService.shared.openSystemSettings()
                        }
                    } label: {
                        Label(L10n.text("settings.notifications_denied"), systemImage: "exclamationmark.triangle.fill")
                            .symbolRenderingMode(.multicolor)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if isEnabled {
                Section {
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                        GridRow {
                            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                            Text(L10n.text("settings.notify_at_time")).gridColumnAlignment(.center)
                            Text(L10n.text("settings.pre_alert_enabled")).gridColumnAlignment(.trailing)
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        ForEach(Prayer.notifiablePrayers) { row(for: $0) }
                    }
                }
            }
        }
        .task { await updateStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await updateStatus() }
        }
    }

    @ViewBuilder
    private func row(for prayer: Prayer) -> some View {
        let preference = preferences[prayer.rawValue] ?? .makeDefault()
        GridRow {
            Label {
                Text(prayer.localizedName)
            } icon: {
                Image(systemName: prayer.systemImage)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(prayer.tint)
                    .frame(width: 20)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Toggle("\(prayer.localizedName), \(L10n.text("settings.notify_at_time"))", isOn: Binding(
                get: { preference.alertsAtTime },
                set: { value in update(prayer) { $0.setAlertsAtTime(value) } }
            ))
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()

            Picker("\(prayer.localizedName), \(L10n.text("settings.pre_alert_enabled"))", selection: Binding(
                get: { preference.reminderMinutes },
                set: { value in update(prayer) { $0.setReminderMinutes(value) } }
            )) {
                Text(L10n.text("settings.menubar_icon_none")).tag(0)
                Divider()
                ForEach(Array(stride(from: 5, through: 60, by: 5)), id: \.self) { minutes in
                    Text(L10n.format("settings.pre_alert_minutes", minutes)).tag(minutes)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    private func update(_ prayer: Prayer, _ change: (inout PrayerNotificationPreference) -> Void) {
        var preference = preferences[prayer.rawValue] ?? .makeDefault()
        change(&preference)
        preferences[prayer.rawValue] = preference
        SettingsStore.setPreference(preference, for: prayer)
        Task { await NotificationService.shared.reschedule(with: store.cache) }
    }

    private func updateStatus() async {
        isDenied = await NotificationService.shared.isDenied()
    }
}
