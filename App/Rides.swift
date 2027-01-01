import SwiftUI

// بطاقة المواصلات: أربعة أغلفة تتبادل وحدها في آخر القائمة، وتحت كل غلاف وهو مقفل ما يكمّله.
// الصور محسوبة بالضوء في Design/ride

/// أي غلاف الآن. يتبدّل وأنت تنظر إليها، ومع كل مرة تعود إليها. ولا يتبدّل وهي مفتوحة
@Observable
final class Rota {
    static let shared = Rota()
    private static let slot = "ride-turn"
    private(set) var turn: Int
    @ObservationIgnored private let fixed: Bool         // في التجارب: غلاف بعينه
    var guise: Guise { Guise.rides[turn % Guise.rides.count] }

    init() {
        #if DEBUG && targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments, one = (0..<Guise.rides.count).first { args.contains("-look\($0)") }
        fixed = one != nil || (args.contains("-demo") && !args.contains("-moving"))
        turn = one ?? 0
        #else
        fixed = false
        turn = max(0, UserDefaults.standard.integer(forKey: Self.slot)) + 1
        #endif
    }
    func next() {
        guard !fixed else { return }
        turn += 1
        UserDefaults.standard.set(turn % 1000, forKey: Self.slot)
    }
}

/// حافة ناعمة تمشي من اليمين إلى اليسار: ما وراءها يختفي، وما أمامها باقٍ
struct SoftEdge: View {
    var at: Double              // كم مشت
    var soft = 0.3
    var hides = true            // أو تكشف ما وراءها
    var body: some View {
        let a = min(1, max(0, at - soft / 2)), b = min(1, max(0, at + soft / 2))
        LinearGradient(stops: [.init(color: hides ? .clear : .black, location: a), .init(color: hides ? .black : .clear, location: b)], startPoint: .trailing, endPoint: .leading)
            .padding(.horizontal, at > 0 && at < 1 ? 0 : -20).padding(.vertical, -20)
    }
}
private struct Wipe: ViewModifier, Animatable {
    var at: Double
    var animatableData: Double { get { at } set { at = newValue } }
    func body(content: Content) -> some View { content.mask { SoftEdge(at: at, soft: 0.5, hides: false) } }
}

/// بطاقة المواصلات في آخر القائمة
struct RideCard: View {
    @EnvironmentObject private var vault: Vault
    let doc: Doc
    let out: Bool               // مفتوحة الآن فوق القائمة
    let away: Bool              // وثيقة مفتوحة، فتنزل عن الشاشة
    let turning: Bool           // أمام عينيك، فتتبادل أغلفتها
    let open: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var cover: UIImage?

    var body: some View {
        let look = doc.outfit
        Button(action: open) {
            ZStack {
                // كل غلاف يحمل شكله معه: الذاهب يبقى كما هو والقادم يمرّ فوقه
                CardFace(doc: wearing(look), cover: look == .seal ? cover : nil).id(look)
                    .zIndex(Double(Rota.shared.turn))
                    .transition(.asymmetric(insertion: calm ? .opacity : .modifier(active: Wipe(at: -0.25), identity: Wipe(at: 1.25)), removal: .opacity.animation(.linear(duration: 0.01).delay(1.4))))
            }
            .shadow(color: .black.opacity(0.16), radius: 6, y: -1)
            .contentShape(Rectangle())
        }
        .buttonStyle(Squeeze(by: 0.97))
        .opacity(out || away ? 0 : 1)
        .animation(out ? nil : .easeOut(duration: 0.25), value: away)
        .offset(y: away && !out ? 150 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(doc.name).accessibilityValue(look.name).accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("card-transit")
        .accessibilityAction { open() }
        .task(id: doc) { cover = vault.cover(doc) }
        .task(id: turning && doc.rotates) {
            guard turning, doc.rotates else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 1.3)) { Rota.shared.next() }
            }
        }
    }
    private func wearing(_ g: Guise) -> Doc { var d = doc; if d.rotates { d.guise = g.rawValue }; return d }
}

/// تحت البطاقة وهي مقفلة: لكل غلاف ما يكمّله، يتحرك وخزنة تنظر إلى وجهك، ويشتدّ حين تعرفك
struct RideStage: View {
    enum Mood { case wait, look, go, no }
    let look: Guise
    let mood: Mood
    let says: String
    var note: String?
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    @State private var born = Date()
    @State private var since = Date()
    private var still: Bool { calm || Demo.still }

    var body: some View {
        GeometryReader { g in
            TimelineView(.animation(minimumInterval: 1.0 / 60, paused: still || phase != .active)) { t in
                let s = still ? 1.2 : t.date.timeIntervalSince(born), m = still ? 9 : max(0, t.date.timeIntervalSince(since))
                ZStack(alignment: .top) {
                    switch look {
                    case .streak: trail(g.size, s, m)
                    case .summit: lake(g.size, s, m)
                    case .aurora: sky(g.size, s, m)
                    default: lens(s, m).padding(.top, 78)
                    }
                }
                .frame(width: g.size.width, height: g.size.height, alignment: .top)
            }
            .overlay(alignment: .top) { words.padding(.top, glass ? 318 : 30) }
        }
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.colorScheme, .dark)
        .onChange(of: mood) { _, _ in since = Date() }
    }
    private var glass: Bool { ![.streak, .summit, .aurora].contains(look) }
    /// وهج النجاح: يعلو فجأة ويهدأ
    private func flash(_ m: Double) -> Double { mood == .go ? smooth(0, 0.10, m) * (1 - 0.72 * smooth(0.16, 0.85, m)) : 0 }

    private var words: some View {
        VStack(spacing: 7) {
            HStack(spacing: 7) {
                if mood == .go, !glass { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(red: 0.42, green: 0.94, blue: 0.58)).transition(.scale(scale: 0.4).combined(with: .opacity)) }
                SwapText(text: says).foregroundStyle(.white)
            }
            .font(.body.weight(.semibold)).animation(.spring(duration: 0.34, bounce: 0.4), value: mood)
            if let note { Text(note).font(.footnote).foregroundStyle(Color(red: 1, green: 0.55, blue: 0.5)).multilineTextAlignment(.center).padding(.horizontal, 40) }
        }
        .shadow(color: .black.opacity(0.55), radius: 7)
        .environment(\.layoutDirection, Lingo.flow)
    }

    // MARK: ضوء الليل

    /// خطوط قطار مرّ والعدسة مفتوحة. يجري فيها ضوء من آخر السكة إليك
    private func trail(_ z: CGSize, _ s: Double, _ m: Double) -> some View {
        let run = mood == .go ? min(1, m / 0.55) : (mood == .look ? m / 1.5 : s / 3.4).truncatingRemainder(dividingBy: 1)
        let far = z.height * 0.95 * run, band = z.height * (mood == .go ? 0.42 : 0.20), power = mood == .go ? 1 - 0.5 * smooth(0.4, 0.9, m) : mood == .no ? 0 : mood == .look ? 0.85 : 0.45
        // أعلى الصورة ليل خالٍ: يختفي خلف البطاقة
        let h = max(z.height / 0.85, z.width / 0.6775), w = h * 0.6775, end = UnitPoint(x: (0.572 * w - (w - z.width) / 2) / z.width, y: 0.316 * h / z.height)
        let art = Image("Ride/trail").resizable().frame(width: w, height: h).offset(y: -0.15 * h).frame(width: z.width, height: z.height, alignment: .top).clipped()
        return art.brightness(0.05 * flash(m)).saturation(mood == .no ? 0.1 : 1).opacity(mood == .no ? 0.5 : mood == .wait ? 0.82 : 1)
            .overlay {
                art.blendMode(.plusLighter).opacity(power)
                    .mask {
                        RadialGradient(stops: [.init(color: .clear, location: 0), .init(color: .clear, location: max(0, (far - band) / (z.height * 1.4))), .init(color: .white, location: max(0.0005, far / (z.height * 1.4))), .init(color: .clear, location: (far + band * 0.5) / (z.height * 1.4) + 0.001)],
                                       center: end, startRadius: 0, endRadius: z.height * 1.4)
                    }
            }
            .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.16)], startPoint: .top, endPoint: .bottom) }
            .clipped()
    }

    // MARK: تيتانيوم

    /// زجاجة مستديرة تتسع منها حلقات. ولغير هذه الأغلفة أيضًا
    private func lens(_ s: Double, _ m: Double) -> some View {
        let warm = mood == .go ? Color(red: 0.62, green: 0.97, blue: 0.72) : mood == .no ? Color(red: 1, green: 0.55, blue: 0.5) : Color(red: 1, green: 0.965, blue: 0.91)
        return ZStack {
            Circle().fill(RadialGradient(colors: [warm.opacity(0.20 + 0.30 * flash(m)), .clear], center: .center, startRadius: 30, endRadius: 210)).frame(width: 420, height: 420)
            ForEach(0..<3, id: \.self) { i in
                let f = mood == .look ? (m / 2.4 + Double(i) / 3 + 0.12).truncatingRemainder(dividingBy: 1) : mood == .go ? min(1, m / 0.7 + Double(i) * 0.16) : Double(i) / 3 + 0.12
                Circle().strokeBorder(warm.opacity((1 - f) * (mood == .go ? 0.9 : 0.55)), lineWidth: 1.7 - f).frame(width: 140 + 200 * f, height: 140 + 200 * f)
            }
            Circle().fill(LinearGradient(colors: [warm.opacity(0.27), warm.opacity(0.07)], startPoint: .topLeading, endPoint: .bottom)).frame(width: 140, height: 140)
                .overlay { Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.8), .white.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: 1.2) }
            OpenMark(style: .finger, face: mood == .look ? .look : mood == .go ? .ok : mood == .no ? .no : .shut, lift: 0, side: 74)
        }
        .frame(width: 220, height: 220)
    }

    // MARK: قمم الغروب

    /// انعكاس الغلاف في ماء تحته، وقطرة تسقط فيه حين تعرفك
    private func lake(_ z: CGSize, _ s: Double, _ m: Double) -> some View {
        let w = z.width - 32, h = min(z.height - 90, w * 1.02)
        return Image("Covers/summit").resizable().scaleEffect(x: Lingo.arabic ? 1 : -1, y: -1).frame(width: w * 1.10, height: h)
            .brightness(-0.05 + 0.16 * flash(m)).saturation(mood == .no ? 0.2 : 0.92)
            .distortionEffect(ShaderLibrary.lake(.float2(w * 1.10, h), .float(s), .float(mood == .go ? min(1, m / 1.1) : 0)), maxSampleOffset: CGSize(width: 30, height: 30), isEnabled: !still)
            .frame(width: w, height: h).clipped()       // أطراف الموج خارج الحافة
            .mask { LinearGradient(stops: [.init(color: .black.opacity(0.85), location: 0), .init(color: .black.opacity(0.5), location: 0.5), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: CardFace.corner, topTrailingRadius: CardFace.corner, style: .continuous))
            .padding(.top, 5)
    }

    // MARK: الشفق

    private static let soft: [Gradient.Stop] = (0...16).map { i in let y = Double(i) / 16; return .init(color: .black.opacity(smooth(0, 0.34, y) * (1 - smooth(0.52, 0.98, y))), location: y) }
    /// ألوان الغلاف نفسها تنساب وتملأ ما تحته
    private func sky(_ z: CGSize, _ s: Double, _ m: Double) -> some View {
        Image("Ride/aurora").resizable().frame(width: z.width * 1.6, height: z.height * 1.3)
            .rotationEffect(.degrees(10 * sin(s * 0.46))).scaleEffect(1.08 + 0.07 * sin(s * 0.62) + 0.14 * flash(m))
            .offset(x: z.width * 0.09 * sin(s * 0.58), y: z.height * 0.05 * cos(s * 0.36))
            .brightness(0.02 + 0.16 * flash(m)).saturation(mood == .no ? 0.15 : 1.05).opacity(mood == .wait ? 0.85 : 1)
            .frame(width: z.width, height: z.height)
            .mask { LinearGradient(stops: Self.soft, startPoint: .top, endPoint: .bottom) }
            .clipped()
    }
}
