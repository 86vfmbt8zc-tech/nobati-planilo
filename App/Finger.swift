import SwiftUI

/// إصبعك على كومة البطاقات. كل بطاقة تقرأ منه ما يخصها وحده، فلا تُعاد القائمة كلها مع كل حركة
@MainActor @Observable final class Finger {
    struct Splash: Equatable { var id: UUID; var at: CGPoint; var n: Int }
    struct Wave: Equatable { var from: Int; var power: CGFloat; var n: Int }

    // تحت الإصبع
    private(set) var id: UUID?
    private(set) var index: Int?
    private(set) var lean = CGSize.zero             // أين الإصبع من البطاقة، من -1 إلى 1
    private(set) var splash: Splash?
    private(set) var wave = Wave(from: 0, power: 0, n: 0)
    // في يدك
    private(set) var lifted: UUID?
    private(set) var top: CGFloat = 0
    private(set) var bare: CGFloat = 0              // ما كان ظاهرًا منها قبل أن ترفعها
    private(set) var move = CGSize.zero
    private(set) var sway = CGSize.zero             // تميل مع سرعتك
    private(set) var landing = false

    /// كم تخرج البطاقة من جيبها حين تلمسها
    static let rise: CGFloat = 15
    /// وكم تفسح لها التي أمامها
    static let gap: CGFloat = 11
    /// لعبت بها بإصبعك يمينًا ويسارًا، فرفعه ليس لمسة تفتحها
    @ObservationIgnored private(set) var strayed = false
    /// البطاقة التي نزل عليها إصبعك: هي التي تنفتح، لا جارتها ولو تحركتا تحته
    @ObservationIgnored private var target: (id: UUID, time: Date)?
    @ObservationIgnored private var start = CGPoint.zero
    @ObservationIgnored private var notch: CGFloat = 0
    @ObservationIgnored private var drop: CGFloat = 0
    @ObservationIgnored private var stuff = Foley.Stuff.paper
    @ObservationIgnored private var last = (at: CGPoint.zero, time: 0.0)
    @ObservationIgnored private var speed = CGSize.zero
    @ObservationIgnored private var calmDown: Task<Void, Never>?
    @ObservationIgnored private var left: (id: UUID, time: Date)?
    @ObservationIgnored private let soft = UIImpactFeedbackGenerator(style: .soft)
    @ObservationIgnored private let hard = UIImpactFeedbackGenerator(style: .rigid)
    @ObservationIgnored private let deep = UIImpactFeedbackGenerator(style: .heavy)

    private var still: Bool { UIAccessibility.isReduceMotionEnabled }

    // MARK: اللمس

    /// لحظة نزول الإصبع، قبل أي حركة
    func aim(_ d: UUID?) { target = d.map { ($0, Date()) } }
    /// ما أردته باللمسة. فارغ: ليست لمسة إصبع، فالزر نفسه يعرف
    func aimed() -> UUID? {
        defer { target = nil }
        guard let target, Date().timeIntervalSince(target.time) < 3 else { return nil }
        return target.id
    }
    /// at: مكان الإصبع داخل البطاقة، من زاويتها
    func press(_ d: Doc, _ i: Int, at p: CGPoint, size: CGSize) {
        guard lifted == nil else { return }
        stuff = Foley.stuff(d)
        strayed = false
        start = p
        notch = p.x
        drop = p.x
        feel(stuff)
        guard !still else { return }
        withAnimation(.spring(duration: 0.34, bounce: 0.46)) { id = d.id; index = i; lean = Self.side(p, size) }
        splash = Splash(id: d.id, at: p, n: (splash?.n ?? 0) + 1)
    }
    func slide(_ p: CGPoint, size: CGSize) {
        guard let id, lifted == nil else { return }
        if abs(p.x - start.x) > 22 { strayed = true }
        // تحس بخامتها وإصبعك يمشي عليها، وتتبعه الموجة
        if abs(p.x - notch) > 24 { notch = p.x; feel(stuff, 0.5) }
        if abs(p.x - drop) > 70 { drop = p.x; splash = Splash(id: id, at: p, n: (splash?.n ?? 0) + 1) }
        withAnimation(.interactiveSpring(response: 0.20, dampingFraction: 0.72)) { lean = Self.side(p, size) }
    }
    func release() {
        guard let i = id else { return }
        left = (i, Date())
        withAnimation(.spring(duration: 0.50, bounce: 0.48)) { id = nil; index = nil; lean = .zero }
    }
    private static func side(_ p: CGPoint, _ s: CGSize) -> CGSize {
        guard s.width > 0, s.height > 0 else { return .zero }
        return CGSize(width: min(1, max(-1, p.x / s.width * 2 - 1)), height: min(1, max(-1, p.y / s.height * 2 - 1)))
    }
    /// كم هي مرتفعة الآن، فتبدأ الوثيقة انفتاحها من حيث هي
    func up(_ i: UUID) -> CGFloat {
        if id == i { return Self.rise }
        if let left, left.id == i, Date().timeIntervalSince(left.time) < 0.10 { return Self.rise }
        return 0
    }
    /// كم تبتعد جاراتها عنها: القريبة كثيرًا والبعيدة قليلًا
    func part(_ i: Int) -> CGFloat {
        guard let k = index else { return 0 }
        if i == k { return -Self.rise }
        let far = CGFloat(abs(i - k) - 1)
        return i > k ? Self.gap * exp(-far / 1.7) : -5 * exp(-far / 1.3)
    }
    /// لكل خامة لمستها: النحاس حاد، والقماش ناعم
    private func feel(_ s: Foley.Stuff, _ k: CGFloat = 1) {
        switch s {
        case .metal, .doors: hard.impactOccurred(intensity: 0.75 * k)
        case .glass: hard.impactOccurred(intensity: 0.45 * k)
        case .clack, .keys: hard.impactOccurred(intensity: 0.60 * k)
        case .stone: deep.impactOccurred(intensity: 0.55 * k)
        case .wood: deep.impactOccurred(intensity: 0.40 * k)
        case .leather: soft.impactOccurred(intensity: 0.90 * k)
        case .cloth: soft.impactOccurred(intensity: 0.55 * k)
        case .paper, .tear: soft.impactOccurred(intensity: 0.75 * k)
        }
    }

    // MARK: في يدك

    func raise(_ d: UUID, _ i: Int, top t: CGFloat, bare b: CGFloat, at p: CGPoint) {
        top = t + (id == d ? -Self.rise : 0)
        bare = b + (id == d ? Self.rise + Self.gap : 0)     // جارتها ابتعدت عنها قليلًا
        start = p
        last = (p, CACurrentMediaTime())
        speed = .zero
        move = .zero
        sway = .zero
        landing = false
        lifted = d
        withAnimation(.spring(duration: 0.45, bounce: 0.40)) { id = nil; index = nil; lean = .zero }
        deep.impactOccurred(intensity: 0.8)
        ring(i, 9)
        hard.prepare()
    }
    func carry(_ p: CGPoint) {
        guard lifted != nil, !landing else { return }
        let now = CACurrentMediaTime(), dt = max(0.004, now - last.time)
        speed.width += ((p.x - last.at.x) / dt - speed.width) * 0.30
        speed.height += ((p.y - last.at.y) / dt - speed.height) * 0.30
        last = (p, now)
        move = CGSize(width: p.x - start.x, height: p.y - start.y)
        guard !still else { return }
        let s = CGSize(width: min(1, max(-1, speed.width / 900)), height: min(1, max(-1, speed.height / 1100)))
        withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.62)) { sway = s }
        calmDown?.cancel()
        calmDown = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled, let self else { return }
            speed = .zero
            withAnimation(.spring(duration: 0.55, bounce: 0.52)) { self.sway = .zero }
        }
    }
    /// دخلت بين بطاقتين
    func tick() {
        hard.impactOccurred(intensity: 0.55)
        hard.prepare()
    }
    func land(_ i: Int, done: @escaping () -> Void) {
        guard lifted != nil, !landing else { return }
        calmDown?.cancel()
        deep.prepare()
        // تنزل في مكانها تمامًا، ثم تأخذ البطاقة الحقيقية مكانها، وعندها فقط تهتز الكومة. قبلها يظهر ما خلفها
        withAnimation(.timingCurve(0.25, 0.1, 0.15, 1, duration: 0.30), completionCriteria: .logicallyComplete) {
            landing = true
            sway = .zero
        } completion: { [weak self] in
            guard let self else { return }
            lifted = nil
            landing = false
            deep.impactOccurred(intensity: 1)
            ring(i, 12)
            done()
        }
    }
    /// موجة تمشي في الكومة من هذه البطاقة إلى جاراتها
    private func ring(_ i: Int, _ power: CGFloat) {
        guard !still else { return }
        wave = Wave(from: i, power: power, n: wave.n + 1)
    }
}

/// ما تفعله البطاقة في مكانها حين تلمسها أو تلمس جارتها
struct Feel: ViewModifier {
    let id: UUID
    let i: Int
    let finger: Finger

    func body(content: Content) -> some View {
        let mine = finger.id == id, lean = mine ? finger.lean : .zero, w = finger.wave
        let far = Double(abs(i - w.from)), side: CGFloat = i == w.from ? -0.5 : i > w.from ? 1 : -0.7
        content
            .modifier(Rippled(id: id, finger: finger))
            .rotation3DEffect(.degrees(lean.width * 7), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .rotation3DEffect(.degrees(lean.height * -5), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
            // الجانب القريب منك يكبر مع الميل، فنصغّرها بقدره: لا يخرج حرفها من جانب البطاقات التي أمامها
            .scaleEffect(1 - abs(lean.width) * 0.024 - abs(lean.height) * 0.014)
            .offset(y: finger.part(i))
            .keyframeAnimator(initialValue: CGFloat(0), trigger: w.n) { c, v in c.offset(y: v) } keyframes: { _ in
                LinearKeyframe(0, duration: 0.001 + far * 0.036)
                CubicKeyframe(side * w.power * exp(-far / 2.6), duration: 0.10)
                SpringKeyframe(0, duration: 0.75, spring: Spring(duration: 0.36, bounce: 0.50))
            }
    }
}

/// دائرة تنتشر من مكان إصبعك على وجه البطاقة، كحجر في ماء
struct Rippled: ViewModifier {
    let id: UUID
    let finger: Finger
    @State private var at = CGPoint.zero
    @State private var n = 0
    private static let long = 0.95

    func body(content: Content) -> some View {
        let p = at
        content
            .keyframeAnimator(initialValue: 0.0, trigger: n) { c, t in
                c.layerEffect(ShaderLibrary.splash(.float2(p), .float(t)), maxSampleOffset: CGSize(width: 14, height: 14), isEnabled: t > 0 && t < Self.long)
            } keyframes: { _ in
                MoveKeyframe(0)
                LinearKeyframe(Self.long, duration: Self.long)
                MoveKeyframe(0)
            }
            .onChange(of: finger.splash) { _, s in
                guard let s, s.id == id else { return }
                at = s.at
                n += 1
            }
    }
}

/// البطاقة وهي في يدك: تخرج من بين جاراتها من أعلاها إلى أسفلها، وتميل مع حركتك، ثم تنزل في مكانها
struct Lifted<Face: View>: View {
    let finger: Finger
    let size: CGSize
    let home: CGFloat               // أين تنزل
    let slit: CGFloat               // كم يبقى ظاهرًا منها هناك
    @ViewBuilder let face: Face
    @State private var out = false
    @State private var swing = 0.0          // تنفتح نحوك وهي تخرج، ثم تستوي
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        let up = out && !finger.landing
        let y = finger.landing ? home : finger.top + finger.move.height + (out ? -10 : 0)
        let x = finger.landing ? 0 : finger.move.width * 0.55
        let seen = up ? size.height : finger.landing ? slit : finger.bare
        // تنكشف من فوق جاراتها بحافة ناعمة تنزل إلى آخرها، وتعود كما خرجت حتى تستقر خلفها
        face
            .mask(alignment: .top) {
                ZStack(alignment: .top) {
                    Covered(cut: seen >= size.height - 1 ? size.height + 60 : seen, rest: true).fill(style: FillStyle(eoFill: true))
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: up ? 70 : 0).offset(y: seen)
                }
            }
            .background(alignment: .top) {
                RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous).fill(.black).padding(1).frame(height: seen)
                    .shadow(color: .black.opacity(up ? 0.46 : 0), radius: up ? 24 : 4, y: up ? 18 : 2)
            }
            .animation(.smooth(duration: 0.26), value: seen)
            .rotation3DEffect(.degrees(calm ? 0 : swing + finger.sway.height * -15), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.5)
            .rotation3DEffect(.degrees(calm ? 0 : finger.sway.width * 13), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .rotationEffect(.degrees(calm ? 0 : finger.sway.width * 4.5))
            .scaleEffect(up ? 1.055 : 1)
            .offset(x: x, y: y)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task {
                withAnimation(.spring(duration: 0.46, bounce: 0.34)) { out = true }
                withAnimation(.easeOut(duration: 0.13)) { swing = 13 }
                try? await Task.sleep(for: .milliseconds(130))
                withAnimation(.spring(duration: 0.55, bounce: 0.50)) { swing = 0 }
            }
    }
}
