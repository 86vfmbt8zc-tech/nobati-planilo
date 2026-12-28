import SwiftUI
import UIKit

/// باب الخزنة: ينزل فوق كل شيء، حتى شاشات النظام، لحظة تترك التطبيق. فلا يظهر في مبدّل التطبيقات غير الشعار.
/// وحين ترجع ينشقّ من وسطه بابين
@MainActor
enum Curtain {
    /// قياس الشعار وهو نفسه في شاشة الإقلاع، فلا يقفز حين تُسلّم إليه
    static let crest: CGFloat = 330
    private static var window: UIWindow?
    private static var doors = Doors()

    /// force: خرجت فعلًا. وإلا فقد تكون نافذة بصمة الوجه وحدها فوقنا
    static func drop(force: Bool = false) {
        guard window == nil, force || !FaceGate.busy,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let w = UIWindow(windowScene: scene)
        doors = Doors()
        w.windowLevel = .alert + 1
        w.backgroundColor = .clear
        let host = UIHostingController(rootView: Shield(doors: doors))
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        w.rootViewController = host
        w.isHidden = false
        window = w
    }

    static func lift() {
        guard let w = window else { return }
        window = nil
        w.isUserInteractionEnabled = false              // ما تحته يُلمس من أول لحظة
        if UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.2, animations: { w.alpha = 0 }, completion: { _ in w.isHidden = true })
            return
        }
        let d = doors
        // ضوء ينزل في الشق، ثم ينفتح البابان على مهل ويسرعان ثم يهدآن
        withAnimation(.easeOut(duration: 0.18 * Demo.pace)) { d.seam = 1 }
        withAnimation(.timingCurve(0.58, 0, 0.18, 1, duration: 0.68 * Demo.pace).delay(0.12 * Demo.pace)) { d.part = 1 }
        Task {
            try? await Task.sleep(for: .seconds(0.13 * Demo.pace))
            tap(.soft)
            try? await Task.sleep(for: .seconds(0.72 * Demo.pace))
            w.isHidden = true
        }
    }

    private final class Doors: ObservableObject {
        @Published var seam: CGFloat = 0
        @Published var part: CGFloat = 0
    }

    private struct Shield: View {
        @ObservedObject var doors: Doors
        var body: some View {
            GeometryReader { geo in
                ZStack {
                    leaf(geo.size, left: true)
                    leaf(geo.size, left: false)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .ignoresSafeArea()
            .accessibilityElement()
            .accessibilityLabel("خزنة مقفلة")
            .accessibilityIdentifier("curtain")
        }

        /// نصف الباب ونصف الشعار، وحافته ذهبية من جهة الشق
        private func leaf(_ s: CGSize, left: Bool) -> some View {
            let half = s.width / 2
            return ZStack {
                Ink.wine
                Image("Cloth").resizable().scaledToFill().frame(width: s.width, height: s.height).clipped()
                Image("Crest").resizable().scaledToFit().frame(width: Curtain.crest, height: Curtain.crest)
            }
            .frame(width: s.width, height: s.height)
            .mask(alignment: left ? .leading : .trailing) { Rectangle().frame(width: half) }
            .drawingGroup()                                     // تُرسم مرة، ثم تُحرَّك صورة واحدة
            .overlay(alignment: left ? .leading : .trailing) {
                ZStack(alignment: left ? .trailing : .leading) {
                    // ظل الباب على ما يظهر خلفه
                    LinearGradient(colors: [.black.opacity(0.42), .clear], startPoint: left ? .leading : .trailing, endPoint: left ? .trailing : .leading)
                        .frame(width: 28).offset(x: left ? 28 : -28).opacity(min(1, doors.part * 6))
                    LinearGradient(colors: [Color(red: 1, green: 0.95, blue: 0.78), Ink.gilt, Color(red: 0.72, green: 0.52, blue: 0.22)], startPoint: .top, endPoint: .bottom)
                        .frame(width: 2.5).scaleEffect(x: 1, y: doors.seam, anchor: .top)
                }
                .frame(width: half, height: s.height, alignment: left ? .trailing : .leading)
            }
            .offset(x: (left ? -1 : 1) * doors.part * (half + 30))
        }
    }
}
