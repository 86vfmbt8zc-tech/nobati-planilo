import CoreMotion
import SwiftUI

/// ميل الهاتف كما يحسه جهاز الاتزان فيه. يعمل ما دامت وثيقة تلمع أمامك، ولا يُحفظ منه شيء
@MainActor @Observable
final class Tilt {
    static let shared = Tilt()
    /// صفر حين تمسك الهاتف مرتاحًا، ونصف تقريبًا عند ميل خمس وعشرين درجة
    private(set) var now = Tilt.rest
    static let rest = CGVector(dx: 0.10, dy: -0.04)

    @ObservationIgnored private let motion = CMMotionManager()
    @ObservationIgnored private var users = 0
    @ObservationIgnored private var tick = 0
    @ObservationIgnored private var home: (x: Double, y: Double)?
    @ObservationIgnored private var soft = (x: 0.0, y: 0.0)

    func join() { users += 1; if users == 1 { start() } }
    func leave() { users = max(0, users - 1); if users == 0 { stop() } }

    private func start() {
        if let t = Demo.tilt { now = t; return }
        if Demo.sway {      // المحاكي بلا جهاز اتزان: نهزّه نحن بنفس السرعة
            Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { let t = Date().timeIntervalSinceReferenceDate; self?.take(x: 0.2 * sin(t * 2), y: -0.6 + 0.1 * sin(t * 1.3), z: -0.7, dt: 1.0 / 60) } }
            return
        }
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        home = nil
        let rate = ProcessInfo.processInfo.isLowPowerModeEnabled ? 1.0 / 30 : 1.0 / 60
        motion.deviceMotionUpdateInterval = rate
        motion.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
            guard let g = m?.gravity else { return }
            MainActor.assumeIsolated { self?.take(x: g.x, y: g.y, z: g.z, dt: rate) }
        }
    }
    private func stop() { motion.stopDeviceMotionUpdates(); home = nil }

    /// الاتجاه من الجاذبية. وضع الراحة يتبع يدك ببطء، فتلمع الوثيقة جالسًا كنت أو مستلقيًا
    func take(x: Double, y: Double, z: Double, dt: Double) {
        let roll = asin(max(-1, min(1, x))), pitch = atan2(-y, -z)
        guard var h = home else { home = (roll, pitch); soft = (0, 0); return }
        let dx = roll - h.x, dy = atan2(sin(pitch - h.y), cos(pitch - h.y)), slow = dt / 7
        h.x += dx * slow
        h.y += dy * slow
        home = h
        let k = 1 - exp(-dt * 11)
        soft.x += (max(-0.8, min(0.8, dx * 1.15)) - soft.x) * k
        soft.y += (max(-0.8, min(0.8, dy * 1.15)) - soft.y) * k
        // بطاقات كثيرة أمامك معًا: نصف السرعة يكفي العين ويوفّر البطارية
        tick &+= 1
        if users > 3, tick % 2 == 1 { return }
        let next = CGVector(dx: Tilt.rest.dx + soft.x, dy: Tilt.rest.dy + soft.y)
        if abs(next.dx - now.dx) + abs(next.dy - now.dy) > 0.0012 { now = next }
    }
}

/// اللمعة نفسها: على الغلاف ذهب يعكس الضوء، وعلى الصفحة أشكال بلدها تدور وتنقلب مع الميل. glow وband طبقة ضوء وحدها
struct Shine: ViewModifier {
    enum Kind { case cover, page, glow, band }
    static let store = "shine"
    let kind: Kind
    var nation: Nation?
    var on = true
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    @Environment(\.displayScale) private var scale
    @AppStorage(Shine.store) private var wanted = true
    @State private var joined = false
    @State private var began = Date()

    func body(content: Content) -> some View {
        if on, wanted {
            Group {
                if kind == .page {
                    // الصفحة المفتوحة وحدها تدور ولو ثبتت يدك. البقية يحركها الميل فقط
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still || phase != .active || ProcessInfo.processInfo.isLowPowerModeEnabled)) { t in content.colorEffect(shader(still ? 0 : Shine.turn(t.date.timeIntervalSince(began)))) }
                } else { content.colorEffect(shader(0)) }
            }
            .onAppear { began = Date(); join(phase != .background) }
            .onDisappear { join(false) }
            .onChange(of: phase) { _, p in join(p != .background) }
        } else { content }
    }
    private var still: Bool { calm || Demo.still }

    /// تدخل بدورة سريعة تهدأ، ثم دورة كاملة كل نصف دقيقة
    static func turn(_ t: TimeInterval) -> Double { 0.55 * (1 - exp(-max(0, t) * 1.5)) + max(0, t) * 0.034 }

    private func shader(_ turn: Double) -> Shader {
        let t = calm ? Tilt.rest : Tilt.shared.now
        if kind == .cover { return ShaderLibrary.foilCover(.boundingRect, .float2(t)) }
        let a = FoilArt.of(nation)
        if kind == .page { return ShaderLibrary.foilPage(.boundingRect, .float2(t), .float(turn), .float(scale), .float3(a.one[0], a.one[1], a.one[2]), .float3(a.two[0], a.two[1], a.two[2]), .image(a.image)) }
        return ShaderLibrary.foilGlow(.boundingRect, .float2(t), .float(kind == .glow ? 1 : 0), .float(scale), .float3(a.one[0], a.one[1], a.one[2]), .float3(a.two[0], a.two[1], a.two[2]), .image(a.image))
    }
    private func join(_ yes: Bool) {
        guard yes != joined, !calm || !yes else { return }
        joined = yes
        if yes { Tilt.shared.join() } else { Tilt.shared.leave() }
    }
}

/// ضوء فوق غلاف مرسوم أو مصوّر، بلا أن يُعاد رسم الغلاف نفسه عند كل حركة
struct Glow: View {
    var lines = true
    var nation: Nation?
    @AppStorage(Shine.store) private var wanted = true
    var body: some View {
        if wanted { Rectangle().fill(.white).modifier(Shine(kind: lines ? .glow : .band, nation: nation)).allowsHitTesting(false).accessibilityHidden(true) }
    }
}
