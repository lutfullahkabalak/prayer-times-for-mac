import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class LanguageManager {
    static let shared = LanguageManager()

    private(set) var currentCode: String

    private init() {
        currentCode = L10n.effectiveLanguageCode
    }

    var selectedLanguage: AppLanguage {
        AppLanguage.from(storageValue: SettingsStore.appLanguage)
    }

    var layoutDirection: LayoutDirection {
        RTLHelper.isRTL(for: currentCode) ? .rightToLeft : .leftToRight
    }

    /// App language with the region settings (calendar, numbers) of the Mac.
    var locale: Locale {
        var components = Locale.Components(locale: .current)
        components.languageComponents.languageCode = Locale.LanguageCode(currentCode)
        components.languageComponents.script = nil
        components.numberingSystem = Locale.NumberingSystem("latn")
        components.calendar = .gregorian
        return Locale(components: components)
    }

    func apply(_ language: AppLanguage) {
        SettingsStore.appLanguage = language.storageValue
        currentCode = L10n.effectiveLanguageCode
        AppMenu.install()
        SettingsWindowController.shared.languageDidChange()
        MenuBarController.shared.refresh()
        Task { await NotificationService.shared.reschedule(with: AppCoordinator.shared.store.cache) }
    }
}
