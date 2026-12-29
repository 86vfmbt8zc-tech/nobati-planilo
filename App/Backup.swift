import CommonCrypto
import CryptoKit
import Foundation

/// ملف واحد مشفّر بكلمة سر تختارها. بدونها لا يفتحه أحد، ولا نحن
struct Backup: Codable {
    var docs: [Doc]
    var files: [String: Data]
    var manual: Bool?          // هل الترتيب ترتيبك أنت

    enum Failure: LocalizedError {
        case notOurs, wrongPassword
        var errorDescription: String? {
            switch self {
            case .notOurs: return L("هذا الملف ليس نسخة احتياطية من خزنة.")
            case .wrongPassword: return L("كلمة السر غير صحيحة، أو الملف تالف.")
            }
        }
    }

    private static let magic = Data("KHZ1".utf8)

    /// المفتاح المشتق من كلمة السر. النسخ التلقائي يحفظه هو في سلسلة المفاتيح، لا كلمة السر نفسها
    struct Lock: Equatable, Sendable {
        let salt: Data, key: Data
        init(password: String, salt: Data = Data((0..<16).map { _ in UInt8.random(in: 0...255) })) {
            self.salt = salt
            key = Backup.derive(password, salt: salt)
        }
        /// كما تُحفظ في سلسلة المفاتيح
        var text: String { (salt + key).base64EncodedString() }
        init?(text: String) {
            guard let d = Data(base64Encoded: text), d.count == 48 else { return nil }
            salt = Data(d.prefix(16))
            key = Data(d.suffix(32))
        }
    }

    private static func derive(_ password: String, salt: Data) -> Data {
        var out = [UInt8](repeating: 0, count: 32)
        let pw = Array(password.precomposedStringWithCanonicalMapping.utf8)
        _ = salt.withUnsafeBytes { s in
            pw.withUnsafeBufferPointer { p in
                p.withMemoryRebound(to: CChar.self) { c in
                    CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), c.baseAddress, pw.count,
                                         s.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                         CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 310_000, &out, 32)
                }
            }
        }
        return Data(out)
    }

    static func seal(_ b: Backup, lock: Lock) throws -> Data {
        let e = PropertyListEncoder()
        e.outputFormat = .binary
        let box = try AES.GCM.seal(e.encode(b), using: SymmetricKey(data: lock.key), authenticating: magic)
        return magic + lock.salt + box.combined!
    }

    static func open(_ d: Data, password: String) throws -> Backup {
        let d = Data(d)
        guard d.count > 48, d.prefix(4) == magic else { throw Failure.notOurs }
        let salt = Data(d[4..<20])
        guard let box = try? AES.GCM.SealedBox(combined: Data(d[20...])) else { throw Failure.wrongPassword }
        for p in spellings(password) {
            if let plain = try? AES.GCM.open(box, using: SymmetricKey(data: derive(p, salt: salt)), authenticating: magic) {
                return try PropertyListDecoder().decode(Backup.self, from: plain)
            }
        }
        throw Failure.wrongPassword
    }

    /// لوحة المفاتيح تكتب 123 أو ١٢٣ حسب إعداد الهاتف. الكلمة نفسها بأي شكل للأرقام
    private static func spellings(_ s: String) -> [String] {
        let west = String(s.map { c in c.isASCII ? c : c.wholeNumberValue.flatMap { (0...9).contains($0) ? Character(String($0)) : nil } ?? c })
        let east = String(west.map { c in c.isASCII ? c.wholeNumberValue.map { Character(UnicodeScalar(0x0660 + UInt32($0))!) } ?? c : c })
        return [s] + [west, east].filter { $0 != s }
    }
}
