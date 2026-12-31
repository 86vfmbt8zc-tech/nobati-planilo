import SwiftUI

/// العتم: فتحة كاميرا من شفرات معتمة تنغلق فوق الوثيقة، وفي وسطها رمز يقول ماذا رأينا. وحين يزول الخطر تنفتح
struct Fogged: ViewModifier {
    let on: Bool
    var round: CGFloat = CardFace.corner
    var blades = true               // الصفحة تأخذ الشفرات، والمعلومات تحتها دخانًا فقط
    @State private var leaving = false
    @Environment(\.accessibilityReduceMotion) private var calm
    func body(content: Content) -> some View {
        // لا يبقى تحت العتم ما يُقرأ، من أول لحظة. والحركة زينة فوقه
        content
            .opacity(on ? 0 : 1)
            .overlay { if on || leaving { Dusk(on: on, blades: blades, still: calm || Demo.still).clipShape(RoundedRectangle(cornerRadius: round, style: .continuous)) } }
            .allowsHitTesting(!on)
            .accessibilityHidden(on)
            .onChange(of: on) { _, now in
                leaving = !now && !calm && !Demo.still
                if leaving { Task { try? await Task.sleep(for: .seconds(0.6)); if !on || !now { leaving = false } } }
            }
    }
}

private struct Dusk: View {
    let on: Bool, blades: Bool, still: Bool
    @State private var shut: CGFloat = 0        // من صفر مفتوحة إلى واحد مغلقة
    var body: some View {
        ZStack {
            Smoke(still: still).opacity(on ? 1 : 0).animation(on ? nil : .easeOut(duration: 0.25), value: on)
            if blades { Iris(shut: shut) }
        }
        .onAppear {
            guard on else { return }
            if still { shut = 1 } else { withAnimation(.spring(duration: 0.55, bounce: 0.16)) { shut = 1 } }
        }
        .onChange(of: on) { _, now in withAnimation(still ? nil : now ? .spring(duration: 0.55, bounce: 0.16) : .easeIn(duration: 0.42)) { shut = now ? 1 : 0 } }
    }
}

/// دخان عنابي وفحمي يمشي ببطء على سواد
private struct Smoke: View {
    let still: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { t in
            Canvas { c, s in
                let k = t.date.timeIntervalSinceReferenceDate
                c.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: [Color(red: 0.115, green: 0.03, blue: 0.045), Color(red: 0.03, green: 0.012, blue: 0.02)]), startPoint: .zero, endPoint: CGPoint(x: s.width, y: s.height)))
                c.addFilter(.blur(radius: max(18, s.width * 0.085)))
                for i in 0..<8 {
                    let d = Double(i), w = s.width * (0.46 + 0.12 * sin(d * 2.1)), h = max(70, s.height * 0.42)
                    let x = s.width * (0.5 + 0.58 * sin(k * 0.21 + d * 1.7)), y = s.height * (0.5 + 0.46 * cos(k * 0.17 + d * 2.3))
                    let ink = i % 3 == 0 ? Color(red: 0.62, green: 0.10, blue: 0.16).opacity(0.50) : i % 3 == 1 ? Color(red: 0.36, green: 0.27, blue: 0.28).opacity(0.55) : Color(red: 0.80, green: 0.62, blue: 0.36).opacity(0.13)
                    c.fill(Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)), with: .color(ink))
                }
            }
        }
    }
}

/// ثماني شفرات تدور وهي تنغلق، حوافها ذهب رفيع
private struct Iris: View, Animatable {
    var shut: CGFloat
    var animatableData: CGFloat {
        get { shut }
        set { shut = newValue }
    }
    var body: some View {
        Canvas { c, s in
            let m = CGPoint(x: s.width / 2, y: s.height / 2), far = hypot(s.width, s.height) / 2 * 1.12, n = 8
            // الفتحة لا تنغلق تمامًا: يبقى فيها الرمز
            let hole = far + (min(s.width, s.height) * 0.47 - far) * shut, spin = Double(shut) * 0.95
            guard shut > 0.01 else { return }
            let p = (0...n + 1).map { i -> CGPoint in let a = Double(i) / Double(n) * 2 * .pi + spin; return CGPoint(x: m.x + cos(a) * hole, y: m.y + sin(a) * hole) }
            func way(_ a: CGPoint, _ b: CGPoint) -> CGVector { let l = max(0.001, hypot(b.x - a.x, b.y - a.y)); return CGVector(dx: (b.x - a.x) / l, dy: (b.y - a.y) / l) }
            for i in 0..<n {
                let a = p[i], b = p[i + 1], back = i == 0 ? p[n - 1] : p[i - 1], d0 = way(back, a), d1 = way(a, b), reach = far * 2.4
                let a2 = CGPoint(x: a.x + d0.dx * reach, y: a.y + d0.dy * reach), b2 = CGPoint(x: b.x + d1.dx * reach, y: b.y + d1.dy * reach)
                var q = Path()
                q.addLines([a, a2, b2, b])
                q.closeSubpath()
                let light = 0.5 + 0.5 * cos(Double(i) / Double(n) * 2 * .pi + spin - 2.2)
                c.fill(q, with: .linearGradient(Gradient(colors: [Color(red: 0.16 + 0.15 * light, green: 0.022 + 0.03 * light, blue: 0.035 + 0.04 * light), Color(red: 0.05 + 0.04 * light, green: 0.010, blue: 0.016)]), startPoint: a, endPoint: CGPoint(x: a.x + (a.x - m.x) * 1.4, y: a.y + (a.y - m.y) * 1.4)))
                var e = Path()
                e.move(to: a)
                e.addLine(to: b2)
                c.stroke(e, with: .linearGradient(Gradient(colors: [Ink.gilt.opacity(0.95), Ink.gilt.opacity(0.10)]), startPoint: a, endPoint: CGPoint(x: a.x + d1.dx * far, y: a.y + d1.dy * far)), lineWidth: 1.1)
            }
        }
        .allowsHitTesting(false)
    }
}

/// ماذا رأينا، وزر إن كنت راضيًا
struct Caught: View {
    let lens: Eye.Lens
    var big = false
    let trust: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var here = false
    private var what: String {
        switch lens {
        case .phone: return L("هاتف موجّه إلى شاشتك")
        case .camera: return L("كاميرا موجّهة إلى شاشتك")
        case .guardCam: return L("كاميرا مراقبة أمامك")
        case .person: return L("الوثيقة مخفية حتى تسمح له")
        }
    }
    var body: some View {
        VStack(spacing: big ? 18 : 8) {
            Emblem(person: lens == .person, still: calm || Demo.still).frame(width: big ? 148 : 86, height: big ? 148 : 86)
                .scaleEffect(here ? 1 : 0.4).opacity(here ? 1 : 0)
            VStack(spacing: 2) {
                Text(lens == .person ? L("شخص ينظر إلى شاشتك") : L("يتم تصويرك الآن، احذر")).font(big ? .title2.weight(.bold) : .headline).foregroundStyle(Color(red: 0.98, green: 0.93, blue: 0.82))
                Text(what).font(.subheadline).foregroundStyle(Ink.gilt.opacity(0.85))
            }
            .offset(y: here ? 0 : 8).opacity(here ? 1 : 0)
            Button { tap(.light); trust() } label: {
                Text(lens == .person ? L("أسمح له") : L("اسمح هذه المرة")).font(.footnote.weight(.semibold)).foregroundStyle(Ink.gilt)
                    .padding(.horizontal, 18).frame(height: big ? 44 : 33).background(.black.opacity(0.42), in: Capsule()).overlay { Capsule().strokeBorder(Ink.gilt.opacity(0.55), lineWidth: 1) }
            }
            .buttonStyle(Squeeze(by: 0.95)).accessibilityIdentifier("trust").opacity(here ? 1 : 0)
        }
        .multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 14)
        .shadow(color: .black.opacity(0.7), radius: 6)
        .onAppear { withAnimation(calm || Demo.still ? nil : .spring(duration: 0.5, bounce: 0.35).delay(0.10)) { here = true } }
        .accessibilityElement(children: .contain).accessibilityIdentifier("caught")
    }
}

/// الرمز: عين ذهبية. للكاميرا حدقتها عدسة داخل إطار تصوير يضيق عليها، وللشخص ترمش وتلتفت
private struct Emblem: View {
    let person: Bool, still: Bool
    var body: some View {
        TimelineView(.animation(paused: still)) { t in
            Canvas { c, s in
                let k = still ? 0.4 : t.date.timeIntervalSinceReferenceDate, r = s.width / 2, m = CGPoint(x: r, y: r)
                let gold = GraphicsContext.Shading.linearGradient(Gradient(colors: [Color(red: 0.99, green: 0.93, blue: 0.76), Color(red: 0.85, green: 0.69, blue: 0.38), Color(red: 0.60, green: 0.43, blue: 0.18)]), startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: s.width, y: s.height))
                func disc(_ q: CGFloat, _ at: CGPoint? = nil) -> Path { let o = at ?? m; return Path(ellipseIn: CGRect(x: o.x - q, y: o.y - q, width: q * 2, height: q * 2)) }
                // موجتان تخرجان من العين
                for i in 0..<2 {
                    let f = (k * 0.55 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                    c.stroke(disc(r * (0.55 + 0.45 * f)), with: .color(Color(red: 0.93, green: 0.26, blue: 0.24).opacity(0.55 * (1 - f))), lineWidth: 1.4)
                }
                // جفنان: ترمش مرة كل ثلاث ثوان
                let beat = (k / 3.1).truncatingRemainder(dividingBy: 1), wink = person && beat > 0.93 ? abs((beat - 0.965) / 0.035) : 1.0
                let w = r * 0.80, h = r * 0.52 * CGFloat(max(0.06, wink))
                var lid = Path()
                lid.move(to: CGPoint(x: m.x - w, y: m.y))
                lid.addQuadCurve(to: CGPoint(x: m.x + w, y: m.y), control: CGPoint(x: m.x, y: m.y - h * 2))
                lid.addQuadCurve(to: CGPoint(x: m.x - w, y: m.y), control: CGPoint(x: m.x, y: m.y + h * 2))
                lid.closeSubpath()
                c.fill(lid, with: .color(Color(red: 0.05, green: 0.012, blue: 0.02)))
                c.drawLayer { l in
                    l.clip(to: lid)
                    let side = person ? CGFloat(sin(k * 1.3)) * r * 0.20 : 0, o = CGPoint(x: m.x + side, y: m.y), q = r * 0.40
                    l.fill(disc(q, o), with: .radialGradient(Gradient(colors: [Color(red: 0.86, green: 0.30, blue: 0.24), Color(red: 0.45, green: 0.04, blue: 0.07), Color(red: 0.12, green: 0.01, blue: 0.02)]), center: CGPoint(x: o.x - q * 0.25, y: o.y - q * 0.3), startRadius: 0, endRadius: q))
                    l.stroke(disc(q, o), with: gold, lineWidth: max(1, r * 0.03))
                    if person { l.fill(disc(q * 0.42, o), with: .color(.black)) } else {
                        // عدسة: ست شفرات تضيق وتتسع
                        let gap = q * CGFloat(0.42 + 0.16 * sin(k * 2.2)), turn = Double(gap / q) * 1.6
                        var b = disc(q * 0.94, o)
                        b.addLines((0..<6).map { i in let a = Double(i) / 6 * 2 * .pi + turn; return CGPoint(x: o.x + cos(a) * gap, y: o.y + sin(a) * gap) })
                        b.closeSubpath()
                        l.fill(b, with: .color(Color(red: 0.10, green: 0.02, blue: 0.03).opacity(0.86)), style: FillStyle(eoFill: true))
                        for i in 0..<6 {
                            let a = Double(i) / 6 * 2 * .pi + turn, z = a + 1.2
                            var e = Path()
                            e.move(to: CGPoint(x: o.x + cos(a) * gap, y: o.y + sin(a) * gap))
                            e.addLine(to: CGPoint(x: o.x + cos(z) * q * 0.94, y: o.y + sin(z) * q * 0.94))
                            l.stroke(e, with: .color(Ink.gilt.opacity(0.7)), lineWidth: 0.9)
                        }
                    }
                    l.fill(Path(ellipseIn: CGRect(x: o.x - q * 0.55, y: o.y - q * 0.62, width: q * 0.42, height: q * 0.28)), with: .color(.white.opacity(0.75)))
                }
                c.stroke(lid, with: gold, style: StrokeStyle(lineWidth: max(1.6, r * 0.055), lineJoin: .round))
                guard !person else { return }
                // إطار التصوير يضيق ويتسع، ونقطة التسجيل تومض
                let e = r * CGFloat(0.90 + 0.06 * sin(k * 3)), a = r * 0.24
                for (x, y) in [(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)] {
                    let v = CGPoint(x: m.x + e * x, y: m.y + e * 0.86 * y)
                    var f = Path()
                    f.move(to: CGPoint(x: v.x - a * x, y: v.y)); f.addLine(to: v); f.addLine(to: CGPoint(x: v.x, y: v.y - a * y))
                    c.stroke(f, with: gold, style: StrokeStyle(lineWidth: max(1.4, r * 0.045), lineCap: .round, lineJoin: .round))
                }
                if still || Int(k * 1.8) % 2 == 0 { c.fill(disc(r * 0.075, CGPoint(x: m.x + e * 0.70, y: m.y - e * 0.62)), with: .color(Color(red: 1, green: 0.23, blue: 0.19))) }
            }
        }
        .accessibilityHidden(true)
    }
}
