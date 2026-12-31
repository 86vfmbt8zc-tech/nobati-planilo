import LocalAuthentication
import UIKit

/// بصمة الوجه، وإن تعذّرت فرمز الهاتف
@MainActor
enum FaceGate {
    enum Answer: Equatable { case ok, cancelled, failed(String) }
    /// نافذة النظام تجعل التطبيق غير نشط لحظة، فلا نعدّ ذلك خروجًا منه
    private(set) static var busy = false

    /// سؤال من النظام فوقنا، مثل إذن الكاميرا: لا ينزل الباب خلفه
    static func quiet(_ work: () async -> Void) async { busy = true; await work(); busy = false }

    /// في الهاتف رمز دخول، فيمكن أن نطلب بصمتك للرجوع
    static var ready: Bool { Demo.on || LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    /// خمس محاولات فاشلة متتابعة: خمس دقائق لا يُسأل فيها أحد، ولو أُغلق التطبيق
    private static let limit = 5, rest = 300.0
    private static var misses: Int { get { UserDefaults.standard.integer(forKey: "gate-misses") } set { UserDefaults.standard.set(newValue, forKey: "gate-misses") } }
    /// كم دقيقة بقيت على القفل
    static var wait: Int {
        let left = UserDefaults.standard.double(forKey: "gate-until") - Date().timeIntervalSince1970
        return left > 0 && left <= rest ? Int((left / 60).rounded(.up)) : 0
    }
    static var held: String { L("خزنة مقفلة بعد خمس محاولات. حاول بعد %@.", minutesText(wait)) }
    static func miss() {
        misses += 1
        if misses >= limit { misses = 0; UserDefaults.standard.set(Date().timeIntervalSince1970 + rest, forKey: "gate-until") }
    }

    static func ask(_ reason: String) async -> Answer {
        if wait > 0 { return .failed(held) }
        await Lookout.shared.rest()
        let a = await check(reason)
        Lookout.shared.back()
        if a == .ok { misses = 0 }
        return a
    }
    private static func check(_ reason: String) async -> Answer {
        busy = true
        defer { busy = false }
        if Demo.on {
            try? await Task.sleep(for: .seconds(1.2))
            if Demo.stranger { Demo.stranger = false; return .failed(L("لم نتعرّف عليك.")) }
            return .ok
        }
        // فُتح التطبيق للتو من زر: ننتظر حتى يصير أمامك، وإلا رفض النظام الطلب
        for _ in 0..<30 where UIApplication.shared.applicationState != .active { try? await Task.sleep(for: .milliseconds(100)) }
        let c = LAContext()
        c.localizedFallbackTitle = L("رمز الهاتف")
        var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else {
            return .failed(L("فعّل رمز الدخول في هاتفك أولًا، فبدونه لا يمكن قفل الوثائق."))
        }
        do {
            return try await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) ? .ok : .cancelled
        } catch let err as LAError where [.userCancel, .systemCancel, .appCancel].contains(err.code) {
            return .cancelled
        } catch {
            if (error as? LAError)?.code == .authenticationFailed { miss() }
            return .failed(wait > 0 ? held : L("لم نتعرّف عليك."))
        }
    }
}
