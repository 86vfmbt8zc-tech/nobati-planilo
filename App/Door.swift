import SwiftUI
import UIKit

/// باب التطبيق: بصمة وجهك عند الدخول، وعند كل رجوع من خارجه. وراء الباب لا يُفتح شيء ولا يُقرأ تنبيه حتى تدخل
@MainActor
final class Door: ObservableObject {
    static let shared = Door()

    @Published private(set) var shut = !Demo.on || Demo.door
    private var asking = false
    private var tried = false                       // لم تنجح: لا نعيد السؤال وحدنا، ننتظر لمستك
    private var visit = 0
    private var opened = Date.distantPast
    private var guided = false                      // جئت من زر الجواز أو من تنبيه: بصمة الباب نفسها تفتح الوثيقة

    /// غادرت التطبيق
    func leave() {
        guard !Demo.on || Demo.door else { return }
        shut = true
        tried = false
        visit += 1
    }

    /// أنت أمام الباب. مع وضع التسليم لا نسأل من يمسك الهاتف: له قفله، ويفتحه وجهك أنت
    func come() async {
        guard !asking else { return }
        guard shut, !HandOver.shared.on, FaceGate.ready else { pass(); return }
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
            haptic(.success)
            pass()
        } else {
            tried = v == visit                      // خرجت والسؤال أمامك: نسألك حين ترجع
            if case .failed = a { haptic(.error) }
            Curtain.handle(note: FaceGate.wait > 0 ? FaceGate.held : nil) { Task { await Door.shared.ask() } }
        }
    }
    private func pass() {
        shut = false
        Curtain.lift()
    }

    func guide() { guided = Date().timeIntervalSince(opened) < 6 }
    /// تُستعمل مرة واحدة، لحظة الدخول فقط
    func used() -> Bool { defer { guided = false }; return guided && Date().timeIntervalSince(opened) < 6 }
}
