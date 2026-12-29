import SwiftUI

/// لغة التطبيق. الشيفرة كُتبت بالعربية، وكل نص فيها يمر من L، فيخرج كما هو أو بلغتك
enum Lingo {
    struct Tongue: Identifiable, Hashable { let id: String, name: String }
    static let all = [
        Tongue(id: "ar", name: "العربية"), Tongue(id: "en", name: "English"), Tongue(id: "fr", name: "Français"), Tongue(id: "it", name: "Italiano"), Tongue(id: "de", name: "Deutsch"),
        Tongue(id: "es", name: "Español"), Tongue(id: "tr", name: "Türkçe"), Tongue(id: "pt", name: "Português"), Tongue(id: "ru", name: "Русский"), Tongue(id: "zh-Hans", name: "简体中文")
    ]
    static let slot = "tongue"

    static var code = pick() { didSet { book = table(code); locale = place(code) } }
    private static var book = table(code)
    private(set) static var locale = place(code)
    /// اللغة من اختيارك، وترتيب التاريخ من بلد هاتفك
    private static func place(_ c: String) -> Locale { Locale(identifier: c + (Locale.current.region.map { "_" + $0.identifier } ?? "")) }
    static var arabic: Bool { code == "ar" }
    static var flow: LayoutDirection { arabic ? .rightToLeft : .leftToRight }

    /// ما اخترته أنت، وإلا أول لغة نعرفها من لغات هاتفك. والأداة تتبع التطبيق
    static func pick() -> String {
        let mine = Bundle.main.bundlePath.hasSuffix(".appex") ? Summary.read()?.tongue : UserDefaults.standard.string(forKey: slot)
        if let mine, all.contains(where: { $0.id == mine }) { return mine }
        return match(Locale.preferredLanguages)
    }
    static func match(_ l: [String]) -> String {
        for p in l { if let t = all.first(where: { $0.id.prefix(2) == p.prefix(2) }) { return t.id } }
        return "en"
    }
    static func refresh() { let c = pick(); if c != code { code = c } }

    private static func table(_ c: String) -> Bundle? { c == "ar" ? nil : Bundle.main.path(forResource: c, ofType: "lproj").flatMap(Bundle.init(path:)) }
    static func say(_ k: String) -> String { book?.localizedString(forKey: k, value: k, table: nil) ?? k }
}

func L(_ key: String) -> String { Lingo.say(key) }
/// جملة فيها قيمة أو أكثر. الترجمة تضع كل قيمة في مكانها من لغتها
func L(_ key: String, _ a: String, _ more: String...) -> String { String(format: Lingo.say(key), arguments: [a] + more) }
