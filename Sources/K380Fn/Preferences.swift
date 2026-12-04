import Foundation

enum MenuBarDisplay: String {
    case glyph
    case text
    case hidden
}

final class Preferences {
    static let shared = Preferences()

    private enum Key {
        static let fKeysPrimary = "fKeysPrimary"
        static let menuBarDisplay = "menuBarDisplay"
        static let statusUsesText = "statusUsesText"
        static let didCompleteFirstRun = "didCompleteFirstRun"
        static let languageOverride = "languageOverride"
        static let repromptInputMonitoring = "repromptInputMonitoring"
    }

    var fKeysPrimary: Bool {
        get {
            if UserDefaults.standard.object(forKey: Key.fKeysPrimary) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: Key.fKeysPrimary)
        }
        set { UserDefaults.standard.set(newValue, forKey: Key.fKeysPrimary) }
    }

    var menuBarDisplay: MenuBarDisplay {
        get {
            if let raw = UserDefaults.standard.string(forKey: Key.menuBarDisplay),
               let display = MenuBarDisplay(rawValue: raw) {
                return display
            }
            return UserDefaults.standard.bool(forKey: Key.statusUsesText) ? .text : .glyph
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: Key.menuBarDisplay) }
    }

    var didCompleteFirstRun: Bool {
        get { UserDefaults.standard.bool(forKey: Key.didCompleteFirstRun) }
        set { UserDefaults.standard.set(newValue, forKey: Key.didCompleteFirstRun) }
    }

    var languageOverride: LanguagePreference {
        get {
            let raw = UserDefaults.standard.string(forKey: Key.languageOverride) ?? LanguagePreference.system.rawValue
            return LanguagePreference(rawValue: raw) ?? .system
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: Key.languageOverride) }
    }

    /// Set before relaunch after `tccutil reset` so the new process can show Allow.
    var repromptInputMonitoring: Bool {
        get { UserDefaults.standard.bool(forKey: Key.repromptInputMonitoring) }
        set { UserDefaults.standard.set(newValue, forKey: Key.repromptInputMonitoring) }
    }
}
