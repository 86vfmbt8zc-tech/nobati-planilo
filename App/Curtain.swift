import SwiftUI
import UIKit

/// ستارة فوق كل شيء، حتى شاشات النظام، عندما تترك التطبيق ووثيقة مقفلة ظاهرة.
/// فلا تظهر الوثيقة في مبدّل التطبيقات
@MainActor
enum Curtain {
    /// من يعرض الآن محتوى مقفلًا
    static var guards: Set<String> = []
    private static var window: UIWindow?

    static func drop() {
        guard window == nil, !guards.isEmpty, !FaceGate.busy,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let w = UIWindow(windowScene: scene)
        w.windowLevel = .alert + 1
        w.rootViewController = UIHostingController(rootView: Shield())
        w.isHidden = false
        window = w
    }
    static func lift() {
        guard let w = window else { return }
        window = nil
        UIView.animate(withDuration: 0.2, animations: { w.alpha = 0 }, completion: { _ in w.isHidden = true })
    }

    private struct Shield: View {
        var body: some View {
            ZStack {
                Ink.royal.ignoresSafeArea()
                Image(systemName: "lock.fill").font(.system(size: 44)).foregroundStyle(Ink.gilt)
            }
            .accessibilityLabel("خزنة مقفلة")
        }
    }
}
