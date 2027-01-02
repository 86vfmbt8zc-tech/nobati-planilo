import SwiftUI

// خانتان أسفل الشاشة: المحفظة والمواصلات. واحدة فقط حيّة، والأخرى مغلقة بالكامل،
// فقوة الهاتف كلها لما هو أمامك. والجزيرة تعمل معهما معًا

/// أي خانة أمامك، وأيها حيّة
@MainActor
final class Stage: ObservableObject {
    enum Side: String, Identifiable { case wallet, net; var id: String { rawValue } }
    static let shared = Stage()
    @Published private(set) var side = Side.wallet      // ما اخترته: الشريط يتبعك فورًا
    @Published private(set) var wallet = true           // المحفظة مبنية
    @Published private(set) var net = false             // الخريطة مبنية
    @Published private(set) var turn = 0                // كل دخول إلى المواصلات مشهد جديد
    @Published var bare = false                         // وثيقة مفتوحة: الشاشة كلها لها
    private init() {}

    func go(_ s: Side) {
        guard s != side else { return }
        side = s
        switch s {
        case .net:
            turn += 1
            net = true
            RideDesk.shared.alone(false)                // الخريطة نفسها تتابع رحلتك
            Task {
                // غطاها المشهد: تُغلق وتترك ما رسمته
                try? await Task.sleep(for: .seconds(0.6))
                guard side == .net else { return }
                wallet = false
                Vault.shared.hush = true
                Lookout.shared.cool()
                EarthShot.drop()
                PagePeek.drop()
            }
        case .wallet:
            wallet = true
            Vault.shared.hush = false
            // خرجت من التطبيق والخريطة أمامك: المحفظة وراء بابها
            if Door.shared.shut { Task { await Door.shared.come() } }
        }
    }
    /// وقفت الخريطة وذابت: تُغلق
    func slept() {
        guard side == .wallet else { return }
        net = false
        RideDesk.shared.alone(true)
    }
}

struct Tabs: View {
    @ObservedObject private var stage = Stage.shared
    @EnvironmentObject private var router: Router
    @Environment(\.scenePhase) private var phase

    var body: some View {
        GeometryReader { g in
            let i = g.safeAreaInsets, lift: CGFloat = i.bottom > 0 ? 21 : 10, top = lift + TabBar.high
            ZStack(alignment: .bottom) {
                Color(.systemBackground).ignoresSafeArea()
                if stage.wallet { WalletView().environment(\.foot, max(0, top + 10 - i.bottom)).zIndex(0) }
                if stage.net { NetGate(from: TabBar.spot(.net, in: CGSize(width: g.size.width + i.leading + i.trailing, height: g.size.height + i.top + i.bottom), lift: lift), foot: top + 8).id(stage.turn).zIndex(1) }
                TabBar().offset(y: i.bottom - lift + (stage.bare ? 150 : 0)).opacity(stage.bare ? 0 : 1)
                    .animation(.spring(duration: 0.42, bounce: 0.10), value: stage.bare)
                    .allowsHitTesting(!stage.bare).accessibilityHidden(stage.bare).zIndex(2)
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .bottom)
        }
        .ignoresSafeArea(.keyboard)
        .onChange(of: router.target) { _, t in
            guard let t, stage.side == .net else { return }
            // ما عدا الخريطة نفسها يُفتح في المحفظة
            if t == .net { router.target = nil } else { stage.go(.wallet) }
        }
        .onChange(of: phase) { _, p in if p == .background, stage.side == .net { Door.shared.leave() } }
        .task { RideDesk.shared.alone(stage.side == .wallet) }
    }
}

/// شريط من زجاج النظام بخانتين. تلمس واحدة، أو تجرّ العدسة إليها
struct TabBar: View {
    static let high: CGFloat = 60
    private static let cell = CGSize(width: 108, height: 52), edge: CGFloat = 4
    private static var order: [Stage.Side] { Lingo.flow == .rightToLeft ? [.net, .wallet] : [.wallet, .net] }
    /// أين الخانة على الشاشة: منها يخرج مشهد الدخول
    static func spot(_ s: Stage.Side, in all: CGSize, lift: CGFloat) -> CGRect {
        let wide = cell.width * CGFloat(order.count) + edge * 2
        return CGRect(x: (all.width - wide) / 2 + edge + cell.width * CGFloat(order.firstIndex(of: s) ?? 0), y: all.height - lift - high + edge, width: cell.width, height: cell.height)
    }

    @ObservedObject private var stage = Stage.shared
    @State private var pull: CGFloat?           // العدسة تحت إصبعك
    @State private var held: Stage.Side?        // الخانة المضغوطة
    @State private var hops: [Stage.Side: Int] = [:]
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        let w = Self.cell.width, home = w * CGFloat(Self.order.firstIndex(of: stage.side) ?? 0)
        ZStack(alignment: .leading) {
            Capsule().fill(.primary.opacity(0.12))
                .overlay { Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom), lineWidth: 0.7) }
                .frame(width: w, height: Self.cell.height)
                .scaleEffect(pull == nil ? 1 : 1.07)
                .offset(x: pull ?? home)
            HStack(spacing: 0) { ForEach(Self.order) { cell($0) } }
        }
        .padding(Self.edge)
        .modifier(BarGlass())
        .contentShape(Capsule())
        .gesture(drag(w, home))
        .animation(calm ? nil : .spring(duration: 0.36, bounce: 0.24), value: stage.side)
        .environment(\.layoutDirection, .leftToRight)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .contain)
    }

    private func cell(_ s: Stage.Side) -> some View {
        let on = stage.side == s
        return VStack(spacing: 2) {
            Image(systemName: s == .wallet ? "wallet.pass.fill" : "bus.fill").font(.system(size: 20, weight: .semibold)).frame(height: 25)
                .symbolEffect(.bounce, options: .speed(1.3), value: hops[s] ?? 0)
            Text(s == .wallet ? L("المحفظة") : L("المواصلات")).font(.system(size: 11.5, weight: on ? .bold : .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(.primary.opacity(on ? 1 : 0.62))
        .scaleEffect(held == s ? 0.92 : 1)
        .animation(.spring(duration: 0.28, bounce: 0.4), value: held)
        .frame(width: Self.cell.width, height: Self.cell.height)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(s == .wallet ? L("المحفظة") : L("المواصلات"))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("tab-" + s.rawValue)
        .accessibilityAction { pick(s) }
    }

    /// لمسة واحدة أو سحبة: الخانة التي يرفع عنها إصبعك
    private func drag(_ w: CGFloat, _ home: CGFloat) -> some Gesture {
        let far = w * CGFloat(Self.order.count - 1)
        func under(_ x: CGFloat) -> Stage.Side { Self.order[min(Self.order.count - 1, max(0, Int((x - Self.edge) / w)))] }
        return DragGesture(minimumDistance: 0)
            .onChanged { v in
                let s = under(v.location.x)
                if held != s { if held != nil { tap(.light) }; held = s }
                guard abs(v.translation.width) > 8 || pull != nil else { return }
                let x = min(far + 5, max(-5, v.location.x - Self.edge - w / 2))
                withAnimation(.interactiveSpring(duration: 0.18)) { pull = x }
            }
            .onEnded { v in
                held = nil
                let away = v.location.y < -60 || v.location.y > Self.high + 60
                withAnimation(calm ? nil : .spring(duration: 0.36, bounce: 0.24)) { pull = nil }
                if !away { pick(under(v.location.x)) }
            }
    }
    private func pick(_ s: Stage.Side) {
        guard s != stage.side else { return }
        tap(.soft)
        hops[s, default: 0] += 1
        stage.go(s)
    }
}

/// زجاج النظام السائل، ومادته الأقدم قبله
private struct BarGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) { content.glassEffect(.regular.interactive(), in: .capsule) }
        else {
            content.background(.ultraThinMaterial, in: Capsule())
                .overlay { Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 0.6) }
                .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        }
    }
}
