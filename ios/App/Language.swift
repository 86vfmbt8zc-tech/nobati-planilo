import SwiftUI
import UIKit

// اختيار اللغة. مكان واحد يحفظها: `lang` لنصوصنا، وAppleLanguages لما يكتبه النظام داخل التطبيق
// (الأزرار، والأذونات، واتجاه الأشرطة). تغييرها من إعدادات الآيفون يصل إلى هنا أيضًا
@MainActor
enum Language {
    private static let system = "AppleLanguages"

    /// عند التشغيل، قبل رسم أي شيء
    static func start() {
        let ud = UserDefaults.standard
        let own = Bundle.main.bundleIdentifier.flatMap { ud.persistentDomain(forName: $0) }?[system] as? [String]
        if let code = own?.first?.prefix(2), let l = Lang(rawValue: String(code)), l != Lang.now, ud.volatileDomain(forName: UserDefaults.argumentDomain)["lang"] == nil {
            ud.set(l.rawValue, forKey: "lang")
            Lang.now = l
        }
        apply()
    }

    static func choose(_ l: Lang) {
        guard l != Lang.now else { return }
        Lang.now = l
        apply()
        UserDefaults.standard.set(l.rawValue, forKey: "lang")
        Commute.shared.retell()
        Task { await Store.shared.refresh() }
    }

    private static func apply() {
        let l = Lang.now
        let ud = UserDefaults.standard
        #if DEBUG
        if ud.volatileDomain(forName: UserDefaults.argumentDomain)["lang"] != nil { return bars(l) }     // لغة التصوير لا تُحفظ
        #endif
        let phone = (ud.persistentDomain(forName: UserDefaults.globalDomain)?[system] as? [String])?.first ?? ""
        // لغة الهاتف نفسها: نترك النظام على حاله
        if phone.hasPrefix(l.rawValue) { ud.removeObject(forKey: system) } else { ud.set([l.rawValue], forKey: system) }
        KeyBox.save(l.rawValue, .lang)
        bars(l)
    }

    /// الأشرطة يرسمها النظام: اتجاهها يتبدّل فورًا بلا إعادة تشغيل
    private static func bars(_ l: Lang) {
        let way: UISemanticContentAttribute = l.rtl ? .forceRightToLeft : .forceLeftToRight
        UIView.appearance().semanticContentAttribute = way
        UINavigationBar.appearance().semanticContentAttribute = way
        // العناوين بخط التطبيق
        if let f = UIFont(name: "MiqatMarkazi-SemiBold", size: 24) { UINavigationBar.appearance().titleTextAttributes = [.font: f, .foregroundColor: UIColor(Ink.chalk)] }
        if let f = UIFont(name: "MiqatMarkazi-Medium", size: 20) { UIBarButtonItem.appearance().setTitleTextAttributes([.font: f], for: .normal) }
    }

    /// أسماء اللغات: كلها بالعربية في الواجهة العربية، وكل لغة باسمها في غيرها
    static func name(_ l: Lang) -> String {
        switch l {
        case .ar: return "العربية"
        case .en: return tr("الإنجليزية", "English", "English", "English")
        case .de: return tr("الألمانية", "Deutsch", "Deutsch", "Deutsch")
        case .it: return tr("الإيطالية", "Italiano", "Italiano", "Italiano")
        }
    }
}
