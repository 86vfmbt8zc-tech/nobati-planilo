import CryptoKit
import Foundation
import Security

// المستودع هو الخادم: ملفات مشفّرة يقرؤها التطبيق والأداة مباشرة

enum Repo {
    private static let base = "https://raw.githubusercontent.com/86vfmbt8zc-tech/nobati-planilo/main/data/"
    static let shifts = base + "shifts.enc"
    static let team = base + "team.enc"
    static let pay = base + "pay.enc"
    static let status = base + "status.json"
}

enum Pay {
    /// صافي ساعة الجدول بعد الضرائب. تقدير: الراتب شهري ثابت، والرقم الأكيد في كشف الراتب
    static let netPerHour = 7.8
    static func net(_ hours: Double) -> Int { Int((hours * netPerHour).rounded()) }
}

// غلاف الملفات المشفّرة (النوبات والفريق): data = base64( iv 12 ++ النص المشفّر ++ tag 16 )
struct SealedFile: Codable {
    var v: Int
    var updated: String?
    var data: String

    func open(_ passphrase: String) -> Data? {
        let key = SymmetricKey(data: SHA256.hash(data: Data(passphrase.utf8)))
        guard let raw = Data(base64Encoded: data), let box = try? AES.GCM.SealedBox(combined: raw) else { return nil }
        return try? AES.GCM.open(box, using: key)
    }

    static func download(_ address: String) async -> SealedFile? {
        guard let url = URL(string: address + "?t=\(Int(Date().timeIntervalSince1970))") else { return nil }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 15
        guard let (d, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(SealedFile.self, from: d)
    }
}

// ما تحتاجه الأداة من التطبيق: مفتاح الفريق واللغة وبدلات الأيام ونهاياتك الحقيقية، في سلسلة المفاتيح.
// إذا لم يسمح التوقيع بالمشاركة يُلصق المفتاح في إعدادات الأداة، وتأخذ اللغة من الجزيرة
enum KeyBox {
    enum Slot: String { case key = "miqat.teamKey", lang = "miqat.lang", suits = "miqat.suits", ends = "miqat.ends" }

    private static func item(_ slot: Slot) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: slot.rawValue, kSecAttrAccount as String: "team"]
    }

    static func save(_ value: String, _ slot: Slot = .key) {
        guard value != read(slot) else { return }
        SecItemDelete(item(slot) as CFDictionary)
        guard !value.isEmpty else { return }
        var new = item(slot)
        new[kSecValueData as String] = Data(value.utf8)
        new[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(new as CFDictionary, nil)
    }

    static func read(_ slot: Slot = .key) -> String? {
        var ask = item(slot)
        ask[kSecReturnData as String] = true
        var out: CFTypeRef?
        guard SecItemCopyMatching(ask as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
}
