import CoreMotion
import SwiftUI

/// ميل الهاتف كما يحسه جهاز الاتزان فيه. يعمل ما دامت صفحة مفتوحة أمامك، ولا يُحفظ منه شيء.
/// لا يُعلن تغيّره: من يرسم يسأله وقت الرسم
@MainActor
final class Tilt {
    static let shared = Tilt()
    /// صفر حين تمسك الهاتف مرتاحًا، ونصف تقريبًا عند ميل خمس وعشرين درجة
    private(set) var now = Tilt.rest
    static let rest = CGVector(dx: 0.10, dy: -0.04)

    private let motion = CMMotionManager()
    private var users = 0
    private var home: (x: Double, y: Double)?
    private var soft = (x: 0.0, y: 0.0)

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
        now = CGVector(dx: Tilt.rest.dx + soft.x, dy: Tilt.rest.dy + soft.y)
    }
}

/// رسوم البلد فوق الصفحة المفتوحة وحدها: ثابتة في أماكنها، وتلمع واحدًا بعد واحد مع الميل. مؤقت واحد يحركها، والميل يُقرأ معه، فلا يُعاد رسم شيء مرتين
struct Shine: ViewModifier {
    var nation: Nation?
    var on = true
    var rest = false            // إصبعك يمرّر الصفحة: الأشكال تقف مكانها، والصفحة وحدها تتحرك
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    @Environment(\.displayScale) private var scale
    @State private var joined = false
    @State private var began = Date()
    @State private var pause: (at: Date, tilt: CGVector)?
    @State private var back: (at: Date, tilt: CGVector)?

    func body(content: Content) -> some View {
        if on {
            TimelineView(.animation(minimumInterval: 1.0 / 60, paused: still || rest || phase != .active || ProcessInfo.processInfo.isLowPowerModeEnabled)) { t in
                content.colorEffect(shader(rest ? pause?.at ?? t.date : t.date))
            }
            .onAppear { began = Date(); join(phase != .background) }
            .onDisappear { join(false) }
            .onChange(of: phase) { _, p in join(p != .background) }
            .onChange(of: rest) { _, r in
                // ترجع من حيث وقفت، فلا تقفز
                if r { pause = (Date(), lean(Date())) }
                else if let p = pause { let n = Date(); began += n.timeIntervalSince(p.at); back = (n, p.tilt); pause = nil }
            }
        } else { content }
    }
    private var still: Bool { calm || Demo.still }

    /// ضوء يعبر الصفحة مرة عند الفتح ويهدأ. بعدها لا يتبدّل اللون إلا بيدك
    static func turn(_ t: TimeInterval) -> Double { -0.9 * exp(-max(0, t) * 1.7) }

    private func lean(_ d: Date) -> CGVector {
        let n = calm ? Tilt.rest : Tilt.shared.now
        if let p = pause { return p.tilt }
        guard let b = back else { return n }
        let x = min(1, max(0, d.timeIntervalSince(b.at) / 0.5)), k = x * x * (3 - 2 * x)
        return CGVector(dx: b.tilt.dx + (n.dx - b.tilt.dx) * k, dy: b.tilt.dy + (n.dy - b.tilt.dy) * k)
    }
    private func shader(_ d: Date) -> Shader {
        let turn = still ? 0 : Shine.turn(d.timeIntervalSince(began)), t = lean(d), a = FoilArt.of(nation)
        return ShaderLibrary.foilPage(.boundingRect, .float2(t), .float(turn), .float(scale), .float3(a.one[0], a.one[1], a.one[2]), .float3(a.two[0], a.two[1], a.two[2]), .float(nation == nil || nation?.id == "TN" ? 0 : 1), .image(a.image))
    }
    private func join(_ yes: Bool) {
        guard yes != joined, !calm || !yes else { return }
        joined = yes
        if yes { Tilt.shared.join() } else { Tilt.shared.leave() }
    }
}

/// وردة البلد على غلاف وثيقته: رسم ثابت، يُرسم مرة مع الغلاف ولا يتبع الهاتف
struct SealArt: View {
    var nation: Nation?
    @Environment(\.displayScale) private var scale
    var body: some View {
        let a = FoilArt.of(nation)
        Rectangle().fill(.white)
            .colorEffect(ShaderLibrary.foilSeal(.boundingRect, .float2(Tilt.rest), .float(scale), .float3(a.one[0], a.one[1], a.one[2]), .float3(a.two[0], a.two[1], a.two[2]), .image(a.image)))
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// بصمة خزنة على وثائقك: ختم صغير بارز لوزارة البرمجة والتعريب، وهي من خيال صاحب التطبيق. يُضغط على الصفحة حين تُفتح،
/// ويميل مع الهاتف فتتبدّل ألوانه. يُرى على الشاشة فقط، ولا يدخل في ملف تشاركه
struct MinistrySeal: View {
    var side: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    @Environment(\.displayScale) private var scale
    @State private var began = Date()
    @State private var pressed = false
    @State private var joined = false
    private var still: Bool { calm || Demo.still }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: still || phase != .active)) { t in
            Rectangle().fill(.white).colorEffect(ShaderLibrary.foilCoin(.boundingRect, .float2(lean(t.date)), .float(scale), .image(Image("Cards/coin"))))
        }
        .frame(width: side, height: side)
        .shadow(color: .black.opacity(0.30), radius: side * 0.04, y: side * 0.03)
        .scaleEffect(pressed ? 1 : 1.7)
        .opacity(pressed ? 1 : 0)
        .onAppear {
            began = Date()
            withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.40, bounce: 0.30)) { pressed = true }
            Task { try? await Task.sleep(for: .seconds(0.13)); tap(.rigid) }
            join(phase != .background)
        }
        .onDisappear { join(false) }
        .onChange(of: phase) { _, p in join(p != .background) }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
    /// يهتز قليلًا بعد الضغط ويهدأ، ثم لا يحركه إلا ميل الهاتف
    private func lean(_ d: Date) -> CGVector {
        let n = still ? Tilt.rest : Tilt.shared.now, t = max(0, d.timeIntervalSince(began)), k = still ? 0 : 0.5 * exp(-t * 2.6)
        return CGVector(dx: n.dx + k * cos(t * 6.5), dy: n.dy - k * 0.6 * sin(t * 5.2))
    }
    private func join(_ yes: Bool) {
        guard yes != joined, !calm || !yes else { return }
        joined = yes
        if yes { Tilt.shared.join() } else { Tilt.shared.leave() }
    }
}
