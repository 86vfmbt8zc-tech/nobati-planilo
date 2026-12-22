import LocalAuthentication
import UIKit

/// بصمة الوجه، وإن تعذّرت فرمز الهاتف
@MainActor
enum FaceGate {
    enum Answer: Equatable { case ok, cancelled, failed(String) }
    /// نافذة النظام تجعل التطبيق غير نشط لحظة، فلا نعدّ ذلك خروجًا منه
    private(set) static var busy = false

    static func ask(_ reason: String) async -> Answer {
        busy = true
        defer { busy = false }
        if Demo.on {
            try? await Task.sleep(for: .seconds(1.2))
            return .ok
        }
        let c = LAContext()
        c.localizedFallbackTitle = "رمز الهاتف"
        var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else {
            return .failed("فعّل رمز الدخول في هاتفك أولًا، فبدونه لا يمكن قفل الوثائق.")
        }
        do {
            return try await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) ? .ok : .cancelled
        } catch let err as LAError where [.userCancel, .systemCancel, .appCancel].contains(err.code) {
            return .cancelled
        } catch {
            return .failed("لم نتعرّف عليك. حاول مرة أخرى.")
        }
    }
}
