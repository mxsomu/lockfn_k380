import Foundation

enum LanguageCode: String, CaseIterable {
    case en = "en"
    case zhHans = "zh-Hans"

    var lprojName: String { rawValue }
}

enum LanguagePreference: String, CaseIterable {
    case system
    case en
    case zhHans = "zh-Hans"
}

enum Language {
    static let didChange = Notification.Name("com.github.cobalto.k380fn.languageDidChange")

    static func resolve(preferredLanguages: [String], override: LanguagePreference) -> LanguageCode {
        switch override {
        case .en:
            return .en
        case .zhHans:
            return .zhHans
        case .system:
            for tag in preferredLanguages {
                let folded = tag.replacingOccurrences(of: "_", with: "-").lowercased()
                if folded == "en" || folded.hasPrefix("en-") {
                    return .en
                }
                if folded == "zh" || folded == "zh-hans" || folded.hasPrefix("zh-hans-")
                    || folded == "zh-cn" || folded == "zh-sg" {
                    return .zhHans
                }
            }
            return .en
        }
    }

    static var current: LanguageCode {
        resolve(
            preferredLanguages: Locale.preferredLanguages,
            override: Preferences.shared.languageOverride
        )
    }

    static var bundle: Bundle {
        if let path = Bundle.main.path(forResource: current.lprojName, ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle
        }
        if let path = Bundle.main.path(forResource: LanguageCode.en.lprojName, ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle
        }
        return .main
    }

    static func apply(_ preference: LanguagePreference) {
        Preferences.shared.languageOverride = preference
        NotificationCenter.default.post(name: didChange, object: nil)
    }
}

func L(_ key: String) -> String {
    let value = Language.bundle.localizedString(forKey: key, value: "\u{0}", table: nil)
    if value != "\u{0}" { return value }
    if let path = Bundle.main.path(forResource: "en", ofType: "lproj"),
       let en = Bundle(path: path) {
        return en.localizedString(forKey: key, value: key, table: nil)
    }
    return key
}
