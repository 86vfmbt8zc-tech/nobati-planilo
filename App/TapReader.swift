import SwiftUI

// قارئ التذاكر: جهاز من زجاج أسود تحت بطاقة المواصلات، تنزل إليه وتلمسه فيخضرّ. وشريط منه في أسفل الشاشة الرئيسية.
// جسمه وأضواؤه صور محسوبة في Design/reader، كل ضوء وحده، فنلوّنه ونحرّكه هنا

/// ما يقوله ضوء القارئ
enum ReaderLight: Equatable {
    case wait, look, go, no
    var tint: Color {
        switch self {
        case .wait, .look: return Color(red: 0.49, green: 0.94, blue: 0.89)
        case .go: return Color(red: 0.30, green: 0.94, blue: 0.53)
        case .no: return Color(red: 1, green: 0.36, blue: 0.32)
        }
    }
}

struct ReaderPad: View {
    static let ratio: CGFloat = 1083 / 1059         // عرض الصورة على ارتفاعها
    /// الفراغ الشفاف فوق الجهاز داخل الصورة، بالنسبة إلى عرضها
    static let air: CGFloat = 0.092
    let light: ReaderLight
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var drawn: CGFloat = 0           // كم رُسم من علامة النجاح
    @State private var flash = 0.0                  // وهج اللمسة، يعلو ثم يهدأ
    @State private var shake: CGFloat = 0
    private var still: Bool { calm || Demo.still }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, c = light.tint
            ZStack {
                // الضوء على ما حول الجهاز
                Ellipse().fill(c).frame(width: w * 0.86, height: w * 0.80).blur(radius: w * 0.14).opacity(0.10 + 0.34 * flash)
                Image("Reader/body").resizable().shadow(color: .black.opacity(0.34), radius: 22, y: 14)
                lit("ring", c, light == .look ? 0.26 : 1)
                if light == .look { Sweep(image: "Reader/ring", tint: c, still: still).transition(.opacity) }
                lit("waves", .white, light == .go ? 0 : light == .no ? 0.35 : 0.94)
                lit("check", c, light == .go ? 1 : 0)
                    .mask(alignment: .leading) { Rectangle().frame(width: w * (0.30 + 0.42 * drawn)) }
            }
            .frame(width: w, height: g.size.height)
        }
        .environment(\.layoutDirection, .leftToRight)
        .aspectRatio(Self.ratio, contentMode: .fit)
        .modifier(Shake(at: shake))
        .onChange(of: light, initial: true) { old, l in
            if l == .go {
                guard !still, old != l else { drawn = 1; flash = 0.35; return }
                withAnimation(.timingCurve(0.3, 0, 0.2, 1, duration: 0.30).delay(0.05).speed(1 / Demo.pace)) { drawn = 1 }
                withAnimation(.easeOut(duration: 0.12).speed(1 / Demo.pace)) { flash = 1 }
                withAnimation(.easeOut(duration: 0.7).delay(0.14).speed(1 / Demo.pace)) { flash = 0.35 }
            } else {
                drawn = 0
                withAnimation(.easeOut(duration: 0.3)) { flash = 0 }
                if l == .no, !still { withAnimation(.linear(duration: 0.38)) { shake += 1 } }
            }
        }
        .accessibilityHidden(true)
    }

    /// الضوء نفسه، ووهج حوله
    private func lit(_ n: String, _ c: Color, _ power: Double) -> some View {
        ZStack {
            Image("Reader/" + n).renderingMode(.template).resizable().foregroundStyle(c).blur(radius: 9).opacity(0.75)
            Image("Reader/" + n).renderingMode(.template).resizable().foregroundStyle(c)
        }
        .opacity(power)
        .animation(.easeOut(duration: 0.18), value: light)
    }

    /// وخزنة تنظر إلى وجهك: ضوء يدور في الحلقة
    private struct Sweep: View {
        let image: String
        let tint: Color
        let still: Bool
        var body: some View {
            TimelineView(.animation(minimumInterval: nil, paused: still)) { t in
                let a = still ? 0 : t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.15) / 1.15 * 360
                ZStack {
                    Image(image).renderingMode(.template).resizable().foregroundStyle(tint).blur(radius: 9)
                    Image(image).renderingMode(.template).resizable().foregroundStyle(tint)
                }
                .mask { AngularGradient(stops: [.init(color: .clear, location: 0), .init(color: .clear, location: 0.42), .init(color: .black, location: 0.97), .init(color: .clear, location: 1)], center: UnitPoint(x: 0.5, y: 0.492), angle: .degrees(a)) }
            }
        }
    }
    private struct Shake: GeometryEffect {
        var at: CGFloat
        var animatableData: CGFloat { get { at } set { at = newValue } }
        func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: 9 * sin(at * .pi * 6) * (1 - (at - at.rounded(.down))), y: 0)) }
    }
}

/// بطاقة المواصلات في آخر القائمة: شريط من القارئ نفسه. لمسة واحدة تفتحها
struct ReaderDock: View {
    /// يملأ العرض في كل هاتف، وارتفاعه يتبعه
    static func tall(_ w: CGFloat) -> CGFloat { w * 300 / 1083 }
    /// وسط طرفه المستدير، وفيه دائرة التقريب
    private var cap: CGFloat { wide * 0.1564 }
    let doc: Doc
    let wide: CGFloat
    let away: Bool          // وثيقة مفتوحة، فينزل عن الشاشة
    let open: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    private var warn: Bool { doc.validity?.warn == true }

    var body: some View {
        Button(action: open) {
            HStack(spacing: 15) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(doc.name).font(Lingo.arabic ? .custom("KhaznaKufi-SemiBold", fixedSize: 23) : .system(size: 19, weight: .semibold)).foregroundStyle(.white)
                    if warn, let v = doc.validity { Text(v.text).font(.system(size: 13, weight: .medium)).foregroundStyle(ReaderLight.no.tint) }
                }
                .lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 0)
            }
            .padding(.leading, cap + 38).padding(.trailing, wide * 0.1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(Press(warn: warn, cap: cap))
        .dynamicTypeSize(.large)
        .frame(width: wide, height: Self.tall(wide))
        .offset(y: away && !calm ? 190 : 0)
        .opacity(away ? 0 : 1)
        .animation(Demo.still ? nil : away ? .easeIn(duration: 0.20).speed(1 / Demo.pace) : .spring(duration: 0.5, bounce: 0.14).delay(0.12).speed(1 / Demo.pace), value: away)
        .simultaneousGesture(DragGesture(minimumDistance: 18).onEnded { if $0.translation.height < -24 { open() } })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(warn ? L("%1$@، %2$@", doc.name, doc.validity?.text ?? "") : doc.name).accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("card-transit")
        .accessibilityAction { open() }
    }

    /// يضيء تحت إصبعك
    private struct Press: ButtonStyle {
        let warn: Bool
        let cap: CGFloat
        func makeBody(configuration: Configuration) -> some View {
            let on = configuration.isPressed, c = warn ? ReaderLight.no.tint : ReaderLight.wait.tint
            return configuration.label
                .background {
                    Image("Reader/bar").resizable().scaleEffect(x: Lingo.arabic ? -1 : 1).aspectRatio(1083 / 300, contentMode: .fit)
                        .shadow(color: .black.opacity(0.35), radius: 12, y: 7)
                }
                .overlay(alignment: .leading) {
                    ZStack {
                        Circle().fill(c).frame(width: 46, height: 46).blur(radius: 16).opacity(on ? 0.75 : 0.22)
                        Circle().strokeBorder(c, lineWidth: 2.4).frame(width: 48, height: 48).shadow(color: c.opacity(on ? 1 : 0.6), radius: on ? 9 : 5)
                        Image(systemName: "wave.3.right").font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .padding(.leading, cap - 24)
                }
                .scaleEffect(on ? 0.975 : 1)
                .animation(.spring(duration: 0.26, bounce: 0.1), value: on)
                .onChange(of: on) { _, p in if p { tap(.soft) } }
        }
    }
}
