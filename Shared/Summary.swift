import Foundation
import Security
import WidgetKit

/// ما تراه أداة الشاشة الرئيسية. أسماء وتواريخ فقط: لا أرقام وثائق ولا صور
struct Summary: Codable, Equatable {
    struct Item: Codable, Hashable { var name: String; var icon: String; var ends: Date }
    struct Trip: Codable, Equatable { var from: String; var to: String; var depart: Date; var zone: String; var left: Int? }     // left: ما بقي في قائمة السفر
    var items: [Item] = []
    var trip: Trip?
    var tongue: String?         // لغة التطبيق، فتتبعها الأداة

    static let kind = "com.dh4hr1.khazna.summary"

    func save() {
        guard let d = try? JSONEncoder().encode(self) else { return }
        for g in Summary.groups { UserDefaults(suiteName: g)?.set(d, forKey: "summary") }
        let q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "khazna.summary", kSecAttrAccount: "widget"]
        if SecItemUpdate(q as CFDictionary, [kSecValueData: d] as CFDictionary) == errSecItemNotFound {
            SecItemAdd(q.merging([kSecValueData: d, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock]) { $1 } as CFDictionary, nil)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: Summary.kind)
    }

    static func read() -> Summary? {
        var d = groups.lazy.compactMap { UserDefaults(suiteName: $0)?.data(forKey: "summary") }.first
        if d == nil {
            var r: CFTypeRef?
            let q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "khazna.summary", kSecAttrAccount: "widget", kSecReturnData: true]
            if SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess { d = r as? Data }
        }
        return d.flatMap { try? JSONDecoder().decode(Summary.self, from: $0) }
    }

    /// المجموعات التي تسمح بها الشهادة التي وُقّع بها التطبيق. الأداة موقّعة بها أيضًا، فيصل الاثنان إلى المكان نفسه
    private static let groups: [String] = {
        var b = Bundle.main.bundleURL
        if b.pathExtension == "appex" { b = b.deletingLastPathComponent().deletingLastPathComponent() }
        for u in [Bundle.main.bundleURL, b] {
            guard let d = try? Data(contentsOf: u.appendingPathComponent("embedded.mobileprovision")),
                  let a = d.range(of: Data("<plist".utf8)), let z = d.range(of: Data("</plist>".utf8)),
                  let p = try? PropertyListSerialization.propertyList(from: d[a.lowerBound..<z.upperBound], format: nil) as? [String: Any],
                  let e = p["Entitlements"] as? [String: Any], let g = e["com.apple.security.application-groups"] as? [String] else { continue }
            return g.filter { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
        }
        return []
    }()
}
