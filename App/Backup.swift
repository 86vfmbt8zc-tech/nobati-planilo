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
            case .notOurs: return "هذا الملف ليس نسخة احتياطية من خزنة."
            case .wrongPassword: return "كلمة السر غير صحيحة، أو الملف تالف."
            }
        }
    }

    private static let magic = Data("KHZ1".utf8)

    private static func key(_ password: String, salt: Data) -> SymmetricKey {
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
        return SymmetricKey(data: out)
    }

    static func seal(_ b: Backup, password: String) throws -> Data {
        let e = PropertyListEncoder()
        e.outputFormat = .binary
        let salt = Data((0..<16).map { _ in UInt8.random(in: 0...255) })
        let box = try AES.GCM.seal(e.encode(b), using: key(password, salt: salt), authenticating: magic)
        return magic + salt + box.combined!
    }

    static func open(_ d: Data, password: String) throws -> Backup {
        let d = Data(d)
        guard d.count > 48, d.prefix(4) == magic else { throw Failure.notOurs }
        let salt = Data(d[4..<20])
        guard let box = try? AES.GCM.SealedBox(combined: Data(d[20...])),
              let plain = try? AES.GCM.open(box, using: key(password, salt: salt), authenticating: magic) else { throw Failure.wrongPassword }
        return try PropertyListDecoder().decode(Backup.self, from: plain)
    }
}
