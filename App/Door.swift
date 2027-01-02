import SwiftUI
import UIKit

/// باب التطبيق: بصمة وجهك عند الدخول. وإن خرجت ورجعت قبل أن تمضي المهلة دخلت بلا سؤال، وكذلك تفتح وثائقك.
/// وراء الباب لا يُفتح شيء ولا يُقرأ تنبيه حتى تدخل
@MainActor
final class Door: ObservableObject {
    static let shared = Door()

    @Published private(set) var shut = !Demo.on || Demo.door
    private var asking = false
    private var tried = false                       // لم تنجح: لا نعيد السؤال وحدنا، ننتظر لمستك
    private var visit = 0
    private var opened = Date.distantPast
    /// كم دقيقة تبقى بصمتك صالحة بعد أن تخرج. صفر: نسألك كل مرة
    static let slot = "gate-minutes", choices = [0, 5, 15, 60]
    static var minutes: Int { choices.contains(UserDefaults.standard.object(forKey: slot) as? Int ?? 15) ? UserDefaults.standard.object(forKey: slot) as? Int ?? 15 : 15 }
    private var known = false                       // رأينا وجهك منذ أقلع التطبيق
    private var left: ContinuousClock.Instant?      // متى خرجت. ساعة لا يغيّرها تبديل وقت الهاتف، وتمشي وهو نائم
    private var locked = false                      // أُقفل الهاتف ونحن خارجه
    private lazy var ear: NSObjectProtocol = NotificationCenter.default.addObserver(forName: UIApplication.protectedDataWillBecomeUnavailableNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Door.shared.locked = true } }
    /// بصمتك ما زالت صالحة: لا نسأل مرة أخرى
    var trusted: Bool { known && !locked && Self.minutes > 0 && (left.map { $0.duration(to: .now) < .seconds(Self.minutes * 60) } ?? true) }

    private var guided = false                      // جئت من زر الجواز أو من تنبيه: بصمة الباب نفسها تفتح الوثيقة

    /// غادرت التطبيق
    func leave() {
        guard !Demo.on || Demo.door else { return }
        _ = ear
        if left == nil { left = .now }
        shut = true
        tried = false
        visit += 1
    }

    /// أنت أمام الباب. مع وضع التسليم لا نسأل من يمسك الهاتف: له قفله، ويفتحه وجهك أنت
    func come() async {
        guard !asking else { return }
        guard shut, !HandOver.shared.on, FaceGate.ready else { pass(); return }
        if trusted { left = nil; pass(quick: true); return }
        known = false
        guard !tried else { return }
        await ask()
    }

    func ask() async {
        guard shut, !asking else { return }
        asking = true
        Curtain.drop(force: true)                   // لا يظهر شيء وراء السؤال
        Curtain.handle(nil)
        let v = visit
        let a = await FaceGate.ask(L("لدخول خزنة"))
        asking = false
        if a == .ok {
            opened = Date()
            known = true
            left = nil
            locked = false
            haptic(.success)
            pass()
        } else {
            tried = v == visit                      // خرجت والسؤال أمامك: نسألك حين ترجع
            if case .failed = a { haptic(.error) }
            Curtain.handle(note: FaceGate.wait > 0 ? FaceGate.held : nil) { Task { await Door.shared.ask() } }
        }
    }
    private func pass(quick: Bool = false) {
        shut = false
        Curtain.lift(quick: quick)
    }

    func guide() { guided = Date().timeIntervalSince(opened) < 6 }
    /// تُستعمل مرة واحدة، لحظة الدخول فقط
    func used() -> Bool { defer { guided = false }; return guided && Date().timeIntervalSince(opened) < 6 }
}
