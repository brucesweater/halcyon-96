import Foundation

/// The languages Halcyon 96 speaks. The choice is read once per boot: changing it in
/// Control Panel asks for a restart, just like 1996 software did.
enum Lang: String, CaseIterable {
    case en, zh, es

    var name: String {
        switch self {
        case .en: "English"
        case .zh: "中文"
        case .es: "Español"
        }
    }

    static var current: Lang = .en

    /// "auto" follows the iPhone's language; anything else is a Lang raw value.
    static func resolve(_ pref: String) -> Lang {
        if let l = Lang(rawValue: pref) { return l }
        let sys = Locale.preferredLanguages.first ?? "en"
        if sys.hasPrefix("zh") { return .zh }
        if sys.hasPrefix("es") { return .es }
        return .en
    }
}

/// Translates an English UI string. The English text is the key; see Strings.swift.
func T(_ s: String) -> String {
    switch Lang.current {
    case .en: return s
    case .zh: return Strings.zh[s] ?? s
    case .es: return Strings.es[s] ?? s
    }
}

/// Translates and fills {0}, {1}… so each language can put the values where it likes.
func T(_ s: String, _ args: Any...) -> String {
    var out = T(s)
    for (i, a) in args.enumerated() { out = out.replacingOccurrences(of: "{\(i)}", with: "\(a)") }
    return out
}

extension Lang {
    var locale: Locale { Locale(identifier: ["en": "en_US", "zh": "zh_CN", "es": "es_ES"][rawValue]!) }
}

/// "1 day" or "12 days" in the current language.
func dayCount(_ n: Int) -> String { n == 1 ? T("1 day") : T("{0} days", n) }

/// A date in the current language's own order, e.g. template "hmma" or "yyMMdd".
func formatDate(_ d: Date, _ template: String) -> String {
    let f = DateFormatter()
    f.locale = Lang.current.locale
    f.setLocalizedDateFormatFromTemplate(template)
    return f.string(from: d)
}
