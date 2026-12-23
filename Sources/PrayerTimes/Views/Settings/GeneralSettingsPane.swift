import SwiftUI

struct GeneralSettingsPane: View {
    @Bindable private var layout = PanelLayout.shared
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var checksForUpdates = UpdateController.shared.checksAutomatically

    var body: some View {
        Form {
            Section {
                Toggle(L10n.text("settings.launch_at_login"), isOn: Binding(
                    get: { launchAtLogin },
                    set: { launchAtLogin = LaunchAtLogin.set($0) }
                ))
            }
            Section {
                Picker(L10n.text("settings.view_style"), selection: $layout.viewStyle) {
                    ForEach(PanelViewStyle.allCases) { style in
                        Label(style.displayName, systemImage: style.systemImage).tag(style)
                    }
                }
                Picker(L10n.text("settings.language"), selection: Binding(
                    get: { LanguageManager.shared.selectedLanguage },
                    set: { LanguageManager.shared.apply($0) }
                )) {
                    Text(AppLanguage.system.displayName).tag(AppLanguage.system)
                    Divider()
                    ForEach(AppLanguage.allCases.filter { $0 != .system }) { language in
                        Text(language.displayName).tag(language)
                    }
                }
            }
            if UpdateController.isAvailable {
                Section {
                    Toggle(L10n.text("settings.auto_updates"), isOn: $checksForUpdates)
                        .onChange(of: checksForUpdates) { _, enabled in
                            UpdateController.shared.checksAutomatically = enabled
                        }
                    HStack {
                        Spacer()
                        Button(L10n.text("settings.check_for_updates") + "…") {
                            UpdateController.shared.checkForUpdates()
                        }
                    }
                }
            }
        }
        // People can also change this in System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            launchAtLogin = LaunchAtLogin.isEnabled
        }
        .onAppear { launchAtLogin = LaunchAtLogin.isEnabled }
    }
}

struct MenuBarSettingsPane: View {
    @State private var iconStyle = MenuBarIconStyle.from(storageValue: SettingsStore.menuBarIconStyle)
    @State private var showName = SettingsStore.menuBarShowPrayerName
    @State private var timeDisplay = MenuBarTimeDisplay.from(storageValue: SettingsStore.menuBarTimeDisplay)

    var body: some View {
        Form {
            Picker(L10n.text("settings.menubar_icon"), selection: $iconStyle) {
                ForEach(MenuBarIconStyle.allCases) { Text($0.displayName).tag($0) }
            }
            .onChange(of: iconStyle) { _, style in
                SettingsStore.menuBarIconStyle = style.rawValue
                MenuBarController.shared.refresh()
            }
            Toggle(L10n.text("settings.menubar_show_name"), isOn: $showName)
                .onChange(of: showName) { _, enabled in
                    SettingsStore.menuBarShowPrayerName = enabled
                    MenuBarController.shared.refresh()
                }
            Picker(L10n.text("settings.menubar_time"), selection: $timeDisplay) {
                ForEach(MenuBarTimeDisplay.allCases) { Text($0.displayName).tag($0) }
            }
            .onChange(of: timeDisplay) { _, display in
                SettingsStore.menuBarTimeDisplay = display.rawValue
                MenuBarController.shared.refresh()
            }
        }
    }
}
