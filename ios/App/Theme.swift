import SwiftUI
import UIKit

// اللمس والحركة. ما تلمسه يستجيب في لحظته، وما تفتحه يخرج من مكانه ويرجع إليه

func tap(_ s: UIImpactFeedbackGenerator.FeedbackStyle = .light) { UIImpactFeedbackGenerator(style: s).impactOccurred() }
func haptic(_ t: UINotificationFeedbackGenerator.FeedbackType) { UINotificationFeedbackGenerator().notificationOccurred(t) }

/// عمل يكتمل ولو خرجت من التطبيق في لحظتها
@MainActor func finish(_ work: @escaping @MainActor () async -> Void) {
    var id = UIBackgroundTaskIdentifier.invalid
    func end() { if id != .invalid { UIApplication.shared.endBackgroundTask(id); id = .invalid } }
    id = UIApplication.shared.beginBackgroundTask { end() }
    Task { @MainActor in await work(); end() }
}

/// للتصوير في المحاكي فقط: الحركة المستمرة تتوقف، والسريعة تبطؤ
enum Demo {
    #if DEBUG
    private static let args = ProcessInfo.processInfo.arguments
    static let still = args.contains("-shots") && !args.contains("-moving")
    static let pace: Double = args.contains("-slow") ? 3.5 : 1
    /// وقت ثابت للتصوير: ‎-at 19.5 يعني السابعة والنصف مساءً
    static let hour: Double? = UserDefaults.standard.string(forKey: "at").flatMap(Double.init)
    #else
    static let still = false
    static let pace = 1.0
    static let hour: Double? = nil
    #endif
    static var now: Date {
        guard let h = hour else { return Date() }
        return rome.startOfDay(for: Date()).addingTimeInterval(h * 3600)
    }
}

// MARK: الحركة

/// ينضغط تحت إصبعك ويرجع
struct Squeeze: ButtonStyle {
    var by: CGFloat = 0.97
    func makeBody(configuration c: Configuration) -> some View {
        c.label
            .scaleEffect(c.isPressed ? by : 1)
            .animation(c.isPressed ? .easeOut(duration: 0.11) : .spring(duration: 0.32, bounce: 0.34), value: c.isPressed)
    }
}

/// محتوى الصفحة يصعد إلى مكانه جزءًا بعد جزء
struct Cascade: ViewModifier {
    let turn: Int
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .offset(y: on || calm ? 0 : 30 + CGFloat(min(turn, 5)) * 12)
            .scaleEffect(on || calm ? 1 : 0.965, anchor: .top)
            .opacity(on ? 1 : 0)
            .onAppear {
                withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.50, bounce: 0.18).delay(0.06 + Double(min(turn, 5)) * 0.045).speed(1 / Demo.pace)) { on = true }
            }
    }
}

/// أعمدة تنمو واحدًا خلف واحد. الوقت كله رقم واحد، فلا يقفز عمود فوق قياسه
struct Grow<V: View>: View, Animatable {
    var t: Double
    var step = 0.02
    let view: (@escaping (Int) -> CGFloat) -> V
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }
    var body: some View {
        let now = t, step = step
        view { i in
            let x = min(1, max(0, (now - Double(i) * step) / Wave.each))
            return CGFloat(1 - pow(1 - x, 3))
        }
    }
}
enum Wave {
    static let each = 0.55          // ما يأخذه العمود الواحد
    /// كم يلزم حتى يكتمل آخر عمود
    static func whole(_ n: Int, _ step: Double = 0.02) -> Double { each + Double(max(0, n - 1)) * step }
}

extension View {
    /// الزر الذي تخرج منه الصفحة، والصفحة التي تكبر منه وترجع إليه. في الأنظمة الأقدم تصعد من أسفل كالمعتاد
    @ViewBuilder func source(of id: String, in space: Namespace.ID, round: CGFloat) -> some View {
        if #available(iOS 18.0, *) { matchedTransitionSource(id: id, in: space) { $0.clipShape(RoundedRectangle(cornerRadius: round, style: .continuous)) } } else { self }
    }
    @ViewBuilder func grown(from id: String?, in space: Namespace.ID) -> some View {
        if #available(iOS 18.0, *), let id { navigationTransition(.zoom(sourceID: id, in: space)) } else { self }
    }
}

// MARK: النظام

/// الصفحات الصاعدة لا ترث الاتجاه واللغة من الصفحة التي تحتها
struct Tongue: ViewModifier {
    @AppStorage("lang") private var lang = Lang.ar.rawValue      // ليُعاد الحساب حين تتبدّل اللغة
    func body(content: Content) -> some View {
        content
            .environment(\.layoutDirection, Lang.now.rtl ? .rightToLeft : .leftToRight)
            .environment(\.locale, Lang.now.locale)
            .environmentObject(Store.shared)
    }
}

/// يعطي شاشات النظام مكانًا تظهر فوقه
@MainActor
enum Native {
    static var top: UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState != .background }
        var vc = scene?.windows.first { $0.isKeyWindow }?.rootViewController ?? scene?.windows.first?.rootViewController
        while let next = vc?.presentedViewController, !next.isBeingDismissed { vc = next }
        return vc
    }
    static func share(_ items: [Any]) {
        guard let top else { return }
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.popoverPresentationController?.sourceView = top.view
        top.present(vc, animated: true)
    }
}
