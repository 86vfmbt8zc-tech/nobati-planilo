import LocalAuthentication
import UIKit

/// بصمة الوجه، وإن تعذّرت فرمز الهاتف
@MainActor
enum FaceGate {
    enum Answer: Equatable { case ok, cancelled, failed(String) }
    /// نافذة النظام تجعل التطبيق غير نشط لحظة، فلا نعدّ ذلك خروجًا منه
    private(set) static var busy = false

    /// في الهاتف رمز دخول، فيمكن أن نطلب بصمتك للرجوع
    static var ready: Bool { Demo.on || LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    static func ask(_ reason: String) async -> Answer {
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
            return .failed(L("لم نتعرّف عليك."))
        }
    }
}
