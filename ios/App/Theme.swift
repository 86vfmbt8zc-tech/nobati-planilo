import SwiftUI
import UIKit

// اللمس والحركة والزجاج. ما تلمسه يستجيب في لحظته، وما تفتحه يخرج من مكانه ويرجع إليه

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

/// أول شاشة ترتفع إلى مكانها، قطعة خلف قطعة، مرة عند فتح التطبيق
struct Rise: ViewModifier {
    let up: Bool
    let turn: Int
    var from: CGFloat = 54
    @Environment(\.accessibilityReduceMotion) private var calm
    func body(content: Content) -> some View {
        content
            .offset(y: up || calm ? 0 : from + CGFloat(min(turn, 8)) * 9)
            .opacity(up ? 1 : 0.011)        // ليس صفرًا: تُرسم خلف الباب وهو مغلق، فتصعد لحظة ينفتح
            .animation(.spring(duration: 0.55, bounce: 0.16).delay(0.2 + Double(min(turn, 8)) * 0.034).speed(1 / Demo.pace), value: up)      // حين يكون الباب قد انفرج
    }
}

/// ما تحت البطاقة المفتوحة يصعد إلى مكانه جزءًا بعد جزء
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

/// كم سُحبت القائمة إلى الأسفل بعد أولها
struct Stretch: ViewModifier {
    @Binding var value: CGFloat
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { max(0, -($0.contentOffset.y + $0.contentInsets.top)) } action: { _, v in value = v }
        } else { content }
    }
}

/// بطاقة مفتوحة: السحب إلى الأسفل من أعلى الصفحة يغلقها عند رفع الإصبع
struct PullToClose: ViewModifier {
    let on: Bool
    let close: () -> Void
    @State private var over: CGFloat = 0
    @State private var armed = false

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .onScrollGeometryChange(for: CGFloat.self) { max(0, -($0.contentOffset.y + $0.contentInsets.top)) } action: { _, v in
                    over = v
                    guard on, (v > 62) != armed else { return }
                    armed.toggle()
                    if armed { tap() }
                }
                .onScrollPhaseChange { old, new, c in
                    guard on, old == .interacting, new != .interacting else { return }
                    if over > 62 || (over > 16 && abs(c.velocity?.dy ?? 0) > 900) { close() }
                }
        } else { content }                // الأقدم: لمس الكومة في الأسفل يرجع البطاقة
    }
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

// MARK: الزجاج

// من iOS 26 زجاج النظام نفسه، وقبله الشكل المعتاد. البطاقات محتوى فلا زجاج عليها، الزجاج لما يُلمس فوقها
extension View {
    @ViewBuilder func glassy(_ shape: ButtonBorderShape = .capsule) -> some View {
        if #available(iOS 26.0, *) { buttonStyle(.glass).buttonBorderShape(shape) }
        else { buttonStyle(.bordered).buttonBorderShape(shape) }
    }
    @ViewBuilder func glassyMain() -> some View {
        if #available(iOS 26.0, *) { buttonStyle(.glassProminent).buttonBorderShape(.capsule).foregroundStyle(Color(.systemBackground)) }
        else { buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 15)).foregroundStyle(Color(.systemBackground)) }
    }

    /// شريط ملوّن في الصفحة، بحافة علوية يلمسها الضوء
    func slab(_ top: Color, _ low: Color, radius: CGFloat = 26) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(LinearGradient(colors: [top, low], startPoint: .top, endPoint: .bottom))
                .overlay { RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 0.7) }
        }
    }

    /// مجموعة صفوف على خلفية الشاشة، باستدارة قوائم النظام
    func panel() -> some View {
        var r: CGFloat = 18
        if #available(iOS 26.0, *) { r = 26 }
        return background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: r, style: .continuous))
    }

    /// الرأس الملوّن يصل إلى أعلى الورقة، فلا يذوب تحت الشريط العلوي
    @ViewBuilder func headless() -> some View {
        if #available(iOS 26.0, *) { toolbarBackground(.hidden, for: .navigationBar).scrollEdgeEffectHidden(true, for: .top) }
        else { toolbarBackground(.hidden, for: .navigationBar) }
    }
}

struct GlassGroup<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        if #available(iOS 26.0, *) { GlassEffectContainer(spacing: 6) { content } } else { content }
    }
}

// MARK: قطع مشتركة

/// أيقونة بلون التطبيق في مربع خفيف
struct Badge: View {
    let icon: String
    var tint = Color.accentColor
    var side: CGFloat = 40
    var body: some View {
        Image(systemName: icon).font(.system(size: side * 0.47, weight: .medium)).foregroundStyle(tint)
            .frame(width: side, height: side).background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: side * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// عنوان قسم
struct Heading: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View {
        Text(text).font(.title3.weight(.bold)).padding(.horizontal, 6).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// معلومة في خانتها
struct FactTile: View {
    let title: String, value: String
    var note: String?
    var tint: Color = .primary
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
            Text(value).font(.system(.title3, design: .rounded).weight(.semibold)).foregroundStyle(tint).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
            if let note { Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7) }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panel()
        .accessibilityElement(children: .combine)
    }
}

/// صفحة تصعد فوق الصفحة الأولى، وزر «تم» يرجعك
struct Leaf<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            content
                .background(Color(.systemGroupedBackground))
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { DoneButton { dismiss() } } }
        }
        .modifier(Tongue())
    }
}

struct DoneButton: View {
    let go: () -> Void
    var body: some View {
        Button(action: go) { Text(tr("تم", "Done", "Fertig", "Fatto")).fontWeight(.semibold) }.accessibilityIdentifier("done")
    }
}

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
