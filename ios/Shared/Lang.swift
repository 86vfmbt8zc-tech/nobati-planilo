import Foundation

/// لغة التطبيق. كل نص يُكتب بلغاته الأربع في مكانه عبر `tr`، فلا يبقى نص بلا ترجمة
enum Lang: String, CaseIterable, Codable {
    case ar, en, de, it

    /// لغة النصوص في هذه العملية: التطبيق من إعداده، والأداة مما حفظه التطبيق
    static var now: Lang = saved ?? .ar
    static var saved: Lang? { UserDefaults.standard.string(forKey: "lang").flatMap(Lang.init) }

    var rtl: Bool { self == .ar }
    var locale: Locale { self == .ar ? Lang.phone : Locale(identifier: rawValue) }

    /// إعداد الهاتف نفسه (ومنه شكل الأرقام)، حتى بعد أن كان التطبيق بلغة أخرى
    static var phone: Locale {
        if Locale.current.language.languageCode == .arabic { return .current }
        return UserDefaults.standard.string(forKey: "AppleLocale").map(Locale.init(identifier:)) ?? .current
    }
}

/// النص بلغة التطبيق
func tr(_ ar: @autoclosure () -> String, _ en: @autoclosure () -> String,
        _ de: @autoclosure () -> String, _ it: @autoclosure () -> String, in lang: Lang = .now) -> String {
    switch lang {
    case .ar: return ar()
    case .en: return en()
    case .de: return de()
    case .it: return it()
    }
}

var appName: String { tr("ميقات", "Miqat", "Miqat", "Miqat") }

extension String {
    /// أول حرف كبير، حين يبدأ النص سطرًا
    var firstUp: String { prefix(1).uppercased() + dropFirst() }
}
