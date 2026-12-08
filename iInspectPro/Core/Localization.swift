import SwiftUI

enum AppLanguage: String, CaseIterable {
    case ar = "ar"
    case en = "en"

    var isArabic: Bool { self == .ar }
    var layoutDirection: LayoutDirection { self == .ar ? .rightToLeft : .leftToRight }
    var toggleLabel: String { self == .ar ? "EN" : "عربي" }
}

@MainActor
final class LocalizationManager: ObservableObject {
    private static let languageKey = "iInspectPro.language"

    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Self.languageKey)
        }
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.languageKey) ?? AppLanguage.ar.rawValue
        self.language = AppLanguage(rawValue: saved) ?? .ar
    }

    var isArabic: Bool { language.isArabic }

    func toggle() {
        language = (language == .ar) ? .en : .ar
    }

    func t(_ ar: String, _ en: String) -> String {
        language == .ar ? ar : en
    }
}
