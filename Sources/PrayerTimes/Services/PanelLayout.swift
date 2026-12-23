import Foundation
import Observation

/// Live copy of the panel's layout choice, shared by the panel menu and the settings window.
@MainActor
@Observable
final class PanelLayout {
    static let shared = PanelLayout()

    var viewStyle = PanelViewStyle.from(storageValue: SettingsStore.panelViewStyle) {
        didSet { SettingsStore.panelViewStyle = viewStyle.rawValue }
    }
}
