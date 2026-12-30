import Foundation

enum Language: String, CaseIterable, Identifiable {
    case system = ""
    case english = "en"
    case serbianLatin = "sr-Latn"
    case serbianCyrillic = "sr"
    case russian = "ru"

    static let storageKey = "language"

    var id: String { rawValue }

    /// Languages are listed by their own names.
    var title: String {
        switch self {
        case .system: return tr("menu.language.system")
        case .english: return "English"
        case .serbianLatin: return "Srpski (latinica)"
        case .serbianCyrillic: return "Српски (ћирилица)"
        case .russian: return "Русский"
        }
    }

    static var current: Language {
        Language(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
    }
}

/// Looks up a string in the language chosen in the app, or in the system language.
func tr(_ key: String, _ arguments: CVarArg...) -> String {
    var bundle = Bundle.main
    let language = Language.current
    if language != .system,
       let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
       let localized = Bundle(path: path) {
        bundle = localized
    }
    let format = bundle.localizedString(forKey: key, value: nil, table: nil)
    return arguments.isEmpty ? format : String(format: format, arguments: arguments)
}
