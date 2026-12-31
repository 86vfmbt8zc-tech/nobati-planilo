import CryptoKit
import SwiftUI
#if canImport(CoreNFC) && !targetEnvironment(simulator)
import CoreNFC
#endif

/// شريحة البطاقة التي تقرّبها من ظهر الهاتف. نأخذ منها ما يميّزها عن غيرها فقط، ولا نقرأ رصيدها ولا رحلاتها:
/// تلك مقفلة بمفاتيح شركة النقل
@MainActor
final class Chip: NSObject {
    enum Answer: Equatable { case read(String), cancelled, failed(String) }

    private static var running: Chip?
    private static let slot = "chip-refused"

    /// في توقيع التطبيق إذن الاتصال قريب المدى، ولم يرفضه النظام من قبل
    static let ready: Bool = {
        if Demo.on { return Demo.chip }
        #if canImport(CoreNFC) && !targetEnvironment(simulator)
        guard NFCTagReaderSession.readingAvailable, UserDefaults.standard.string(forKey: slot) != stamp else { return false }
        return granted(Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision").flatMap { try? Data(contentsOf: $0) })
        #else
        return false
        #endif
    }()
    /// وقت توقيع هذه النسخة: توقيع جديد قد يحمل الإذن، فنسأل من جديد
    private static var stamp: String {
        let u = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"), d = u.flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }
        return String(Int(d?.timeIntervalSince1970 ?? 0))
    }
    /// ملف التوقيع نص داخل غلاف مشفّر: نقرأ منه الأذون. بلا ملف: وقّعه متجر أبل
    nonisolated static func granted(_ profile: Data?) -> Bool {
        guard let profile else { return true }
        guard let a = profile.range(of: Data("<?xml".utf8)), let b = profile.range(of: Data("</plist>".utf8), in: a.lowerBound..<profile.endIndex),
              let p = try? PropertyListSerialization.propertyList(from: profile[a.lowerBound..<b.upperBound], format: nil) as? [String: Any],
              let e = p["Entitlements"] as? [String: Any] else { return false }
        return e["com.apple.developer.nfc.readersession.formats"] != nil
    }
    /// ما نحفظه: بصمة الرقم لا الرقم نفسه. فارغ: رقم يتبدّل مع كل لمسة، فلا يميّزها
    nonisolated static func print(_ id: Data) -> String? {
        guard !id.isEmpty, !(id.count == 4 && id.first == 0x08) else { return nil }
        return SHA256.hash(data: Data("khazna.chip.".utf8) + id).prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    static func read(_ line: String) async -> Answer {
        if Demo.on { try? await Task.sleep(for: .seconds(1)); return .read(print(Data([4, 1, 2, 3, 4, 5, 6])) ?? "") }
        #if canImport(CoreNFC) && !targetEnvironment(simulator)
        guard running == nil else { return .cancelled }
        let c = Chip()
        running = c
        defer { running = nil }
        return await c.begin(line)
        #else
        return .failed(L("هاتفك لا يقرأ الشرائح."))
        #endif
    }

    #if canImport(CoreNFC) && !targetEnvironment(simulator)
    private var waiting: CheckedContinuation<Answer, Never>?
    private var session: NFCTagReaderSession?

    private func begin(_ line: String) async -> Answer {
        await withCheckedContinuation { c in
            waiting = c
            guard let s = NFCTagReaderSession(pollingOption: [.iso14443, .iso15693], delegate: self, queue: .main) else { answer(.failed(L("هاتفك لا يقرأ الشرائح."))); return }
            s.alertMessage = line
            session = s
            s.begin()
        }
    }
    fileprivate func answer(_ a: Answer) {
        session = nil
        waiting?.resume(returning: a)
        waiting = nil
    }
    fileprivate func refused() { UserDefaults.standard.set(Self.stamp, forKey: Self.slot) }
    #endif
}

#if canImport(CoreNFC) && !targetEnvironment(simulator)
extension Chip: @preconcurrency NFCTagReaderSessionDelegate {
    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        switch (error as? NFCReaderError)?.code {
        case .readerSessionInvalidationErrorUserCanceled, .readerSessionInvalidationErrorFirstNDEFTagRead: answer(.cancelled)
        case .readerSessionInvalidationErrorSessionTimeout: answer(.failed(L("لم نجد البطاقة. قرّبها من أعلى ظهر الهاتف وأبقها لحظة.")))
        case .readerErrorSecurityViolation:
            refused()
            answer(.failed(L("توقيع هذه النسخة لا يسمح بقراءة الشرائح. استعمل طريقة «الاختصارات».")))
        default: answer(.failed(L("انقطعت القراءة. حاول مرة أخرى.")))
        }
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        let id: Data
        switch tags.first {
        case .miFare(let t): id = t.identifier
        case .iso7816(let t): id = t.identifier
        case .iso15693(let t): id = t.identifier
        case .feliCa(let t): id = t.currentIDm
        default: return
        }
        if let p = Self.print(id) {
            session.alertMessage = L("تم")
            answer(.read(p))
            session.invalidate()
        } else {
            answer(.failed(L("رقم هذه الشريحة يتبدّل في كل مرة، فلا نستطيع أن نتعرّف عليها.")))
            session.invalidate(errorMessage: L("رقم هذه الشريحة يتبدّل في كل مرة، فلا نستطيع أن نتعرّف عليها."))
        }
    }
}
#endif
