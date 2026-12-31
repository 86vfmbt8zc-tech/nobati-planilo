import SwiftUI

// بطاقة اليوم. أعلاها شريط واحد في كل الأشكال، فتقرأ أسبوعك من أطراف البطاقات وهي فوق بعضها.
// تحته خمسة أشكال تختار منها: المنظر، والتذكرة، ولوحة المواعيد، والساعة، وبطاقة الدوام

struct CardInfo: Equatable {
    var day: Date
    var title: String            // غدًا، ثم أسماء الأيام
    var real: [Stay?]            // دخولك وخروجك الفعلي
    var shifts: [Interval]
    var guise = Guise()
    var pay = 0
    var mates = 0
    var note = false
    var changed = false
    var kind: DayKind { DayKind(shifts, on: day) }
    var hours: Double { shifts.reduce(0) { $0 + $1.hours } }

    @MainActor
    init(_ p: DayPlan, guise: Guise? = nil) {
        day = p.date
        title = relativeDayName(p.date).firstUp
        shifts = p.intervals.sorted { $0.start < $1.start }
        real = shifts.map { Stays.shared.stay(for: $0) }
        self.guise = guise ?? Looks.shared[p.kind]
        let s = Store.shared
        pay = s.earn(p.hours)
        mates = s.together(p)
        note = !Notes.shared[p.date].isEmpty
        changed = Changes.shared.fresh.contains { rome.isDate($0.day, inSameDayAs: p.date) }
    }

    /// الأرقام أسفل البطاقة
    var fields: [(String, String)] {
        guard !shifts.isEmpty else { return [] }
        var l = [(tr("العمل", "Work", "Arbeit", "Lavoro"), hoursLabel(hours)), (tr("الأجر", "Pay", "Verdienst", "Paga"), euroText(pay))]
        if mates > 0 { l.append((tr("معك", "With you", "Mit dir", "Con te"), matesText(mates))) }
        return l
    }
    var spoken: String {
        let what = shifts.isEmpty ? restWord : shifts.map { $0.period.name + " " + ltr($0.text) }.joined(separator: andWord)
        return title + comma + dayMonth(day) + comma + what
    }
}

/// 5 زملاء
func matesText(_ n: Int) -> String {
    switch Lang.now {
    case .ar: return n == 1 ? "زميل" : n == 2 ? "زميلان" : loc("\(n)") + (n <= 10 ? " زملاء" : " زميلًا")
    case .en: return "\(n)"
    case .de: return "\(n)"
    case .it: return "\(n)"
    }
}

struct DayFace: View, Equatable {
    static let strip: CGFloat = 64, corner: CGFloat = 20
    static func tall(_ w: CGFloat) -> CGFloat { (w * 0.64).rounded() }
    static func == (a: DayFace, b: DayFace) -> Bool { a.info == b.info && a.width == b.width && a.live == b.live }

    let info: CardInfo
    let width: CGFloat
    var live = false            // مفتوحة أمامك: القلّابات تدور

    private var k: CGFloat { width / 361 }
    private var tone: Tone { (info.guise.hue?.tone ?? info.kind.heaven.0) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.corner, style: .continuous)
        ZStack(alignment: .top) {
            switch info.guise.look {
            case .scene: scene
            case .ticket: ticket
            case .board: board
            case .dial: dial
            case .punch: punch
            }
        }
        .frame(width: width, height: Self.tall(width))
        .clipShape(shape)
        .overlay { shape.strokeBorder(.white.opacity(info.guise.look == .punch ? 0 : 0.16), lineWidth: 0.6) }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }

    // MARK: المنظر

    private var scene: some View {
        ZStack(alignment: .top) {
            DayScene(kind: info.kind, hue: info.guise.hue, veil: info.shifts.isEmpty ? 0.96 : 0.80)
            if !info.shifts.isEmpty {
                SunPath(intervals: info.shifts, day: info.day, labels: true).frame(height: 104 * k).padding(.horizontal, 6 * k).padding(.top, 66 * k)
            }
            VStack(spacing: 0) {
                CardStrip(info: info)
                Spacer(minLength: 0)
                if info.shifts.isEmpty { EmptyView() } else { Fields(list: info.fields).padding(.horizontal, 18).padding(.bottom, 13 * k) }
            }
        }
    }

    // MARK: التذكرة

    private var ticket: some View {
        let cut = Self.tall(width) * 0.715
        return ZStack(alignment: .top) {
            LinearGradient(colors: [tone.top.color, tone.body.mix(tone.top, 0.45).color], startPoint: .top, endPoint: .bottom)
            Rays().padding(.top, 20 * k)
            VStack(spacing: 0) {
                CardStrip(info: info)
                VStack(spacing: info.shifts.count > 1 ? 6 * k : 0) {
                    if info.shifts.isEmpty {
                        Text(tr("بلا مواعيد اليوم", "Nothing on the schedule", "Keine Termine", "Nessun impegno")).font(.kufi(19 * k)).foregroundStyle(Ink.pale.opacity(0.85))
                    }
                    ForEach(info.shifts, id: \.self) { ride($0, info.shifts.count == 1) }
                }
                .padding(.horizontal, 20)
                .frame(height: cut - Self.strip)
                Spacer(minLength: 0)
            }
            Dashes().stroke(Ink.gilt.opacity(0.6), style: StrokeStyle(lineWidth: 1.4, dash: [5, 4])).frame(height: 1).padding(.horizontal, 16).offset(y: cut)
            VStack { Spacer(minLength: 0); Fields(list: info.fields).padding(.horizontal, 20).padding(.bottom, 11 * k) }
        }
        .clipShape(TicketShape(cut: cut, bite: 9 * k, corner: Self.corner))
    }
    /// من البداية إلى النهاية، والشمس أو القمر في منتصف الطريق
    private func ride(_ iv: Interval, _ alone: Bool) -> some View {
        let big = (alone ? 34 : 25) * k
        func time(_ d: Date) -> some View {
            Text(loc(clockText(d))).font(.system(size: big, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(.white).fixedSize()
        }
        return HStack(spacing: 12 * k) {
            time(iv.start)
            ZStack {
                Dashes().stroke(Ink.gilt.opacity(0.75), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: [0.5, 5])).frame(height: 2)
                HStack { Circle().strokeBorder(Ink.gilt, lineWidth: 1.8).frame(width: 7, height: 7); Spacer(); Circle().fill(Ink.gilt).frame(width: 7, height: 7) }
                Canvas { c, s in Orb.draw(c, at: CGPoint(x: s.width / 2, y: s.height / 2), night: iv.period == .evening, r: alone ? 9 : 7, in: s) }.frame(width: 60, height: 60).frame(height: 24)
            }
            time(iv.end)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    // MARK: لوحة المواعيد

    private var board: some View {
        let row = (info.shifts.count > 1 ? 44 : 60) * k
        return ZStack(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0x1D2C47), Color(hex: 0x0B1322)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                CardStrip(info: info)
                VStack(spacing: 6 * k) {
                    if info.shifts.isEmpty { FlapRow(name: restWord, start: nil, end: nil, tall: row, live: live) }
                    ForEach(Array(info.shifts.enumerated()), id: \.offset) { i, iv in FlapRow(name: iv.period.name, start: iv.start, end: iv.end, tall: row, turn: i, live: live) }
                }
                .padding(8 * k).frame(maxWidth: .infinity)
                .background(Color(hex: 0x07080B), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.10), lineWidth: 0.8) }
                .padding(.horizontal, 12)
                Spacer(minLength: 0)
                Fields(list: info.fields).padding(.horizontal, 18).padding(.bottom, 11 * k)
            }
        }
    }

    // MARK: الساعة

    private var dial: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [tone.top.color, tone.body.color], startPoint: .top, endPoint: .bottom)
            Rays(middle: UnitPoint(x: Lang.now.rtl ? 0.24 : 0.76, y: 0.66)).opacity(0.8)
            VStack(spacing: 0) {
                CardStrip(info: info, bare: true)
                HStack(alignment: .center, spacing: 14 * k) {
                    VStack(alignment: .leading, spacing: 9 * k) {
                        ForEach(info.shifts, id: \.self) { iv in
                            VStack(alignment: .leading, spacing: 0) {
                                Label(iv.period.name, systemImage: iv.period.icon).font(.system(size: 12.5 * k, weight: .medium)).foregroundStyle(Ink.gilt)
                                Text(ltr(iv.text)).font(.system(size: 21 * k, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(.white)
                            }
                        }
                        if info.shifts.isEmpty { Text(restWord).font(.kufi(30 * k)).foregroundStyle(Ink.pale) }
                        if !info.shifts.isEmpty { Text(euroText(info.pay) + (info.mates > 0 ? "  ·  " + tr("معك ", "with ", "mit ", "con ") + matesText(info.mates) : "")).font(.system(size: 13 * k, weight: .medium)).foregroundStyle(.white.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.8) }
                    }
                    Spacer(minLength: 0)
                    DayDial(shifts: info.shifts, day: info.day, hours: info.hours).frame(width: 142 * k, height: 142 * k)
                }
                .padding(.horizontal, 18)
                .frame(maxHeight: .infinity)
                .padding(.bottom, 8 * k)
            }
        }
    }

    // MARK: بطاقة الدوام

    private var punch: some View {
        let ink = Color(hex: 0x28344A), line = Color(hex: 0x8FA3AE)
        return ZStack(alignment: .top) {
            Color(hex: 0xF2E9D3)
            Image("Card/paper").resizable().opacity(0.75)
            VStack(spacing: 0) {
                CardStrip(info: info, name: ink, text: ink, soft: ink.opacity(0.7))
                Rectangle().fill(Color(hex: 0xA8343B)).frame(height: 2).padding(.horizontal, 16)
                Punches(info: info, ink: ink, line: line, k: k).padding(.horizontal, 16).padding(.top, 8 * k)
                Spacer(minLength: 0)
            }
        }
        .clipShape(Clipped(cut: 26 * k, corner: Self.corner))
        .overlay { Clipped(cut: 26 * k, corner: Self.corner).stroke(Color(hex: 0xB9AC8C), lineWidth: 0.8) }
    }
}

// MARK: الشريط العلوي

struct CardStrip: View {
    let info: CardInfo
    var name = Ink.gilt
    var text = Color.white
    var soft = Color.white.opacity(0.86)
    var bare = false            // بلا أوقات، حين تُكتب كبيرة تحته

    var body: some View {
        HStack(alignment: .center, spacing: 9) {
            VStack(alignment: .leading, spacing: Lang.now.rtl ? -1 : 1) {
                Text(info.title).font(.kufi(23)).foregroundStyle(name).lineLimit(1).minimumScaleFactor(0.7)
                Text(dayMonth(info.day)).font(.system(size: 12.5, weight: .medium)).foregroundStyle(soft).lineLimit(1)
            }
            .layoutPriority(1)
            HStack(spacing: 7) {
                if info.changed { Image(systemName: "arrow.triangle.2.circlepath") }
                if info.note { Image(systemName: "note.text") }
            }
            .font(.system(size: 13, weight: .semibold)).foregroundStyle(name)
            Spacer(minLength: 4)
            if !bare {
                VStack(alignment: .trailing, spacing: 3) {
                    ForEach(info.shifts, id: \.self) { iv in
                        HStack(spacing: 6) {
                            Text(ltr(iv.text)).font(.system(size: info.shifts.count > 1 ? 15.5 : 18, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(text)
                            Image(systemName: iv.period.icon).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(name).frame(width: 15)
                        }
                    }
                    if info.shifts.isEmpty {
                        HStack(spacing: 6) {
                            Text(restWord).font(.kufi(20)).foregroundStyle(text)
                            Image(systemName: "leaf.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(name)
                        }
                    }
                }
                .fixedSize()
            }
        }
        .padding(.horizontal, 17)
        .frame(height: DayFace.strip)
    }
}

struct Fields: View {
    let list: [(String, String)]
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Array(list.enumerated()), id: \.offset) { _, f in
                VStack(alignment: .leading, spacing: 0) {
                    Text(f.0).font(.system(size: 11.5, weight: .medium)).foregroundStyle(Ink.gilt)
                    Text(f.1).font(.system(size: 16.5, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: قطع الأشكال

struct Dashes: Shape {
    func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}

/// زوايا مستديرة وقضمتان عند خط القطع
struct TicketShape: Shape {
    var cut: CGFloat, bite: CGFloat, corner: CGFloat
    func path(in r: CGRect) -> Path {
        var bites = Path()
        for x in [r.minX, r.maxX] { bites.addEllipse(in: CGRect(x: x - bite, y: r.minY + cut - bite, width: 2 * bite, height: 2 * bite)) }
        return Path(roundedRect: r, cornerRadius: corner, style: .continuous).subtracting(bites)
    }
}

/// زاوية مقصوصة كبطاقات الدوام القديمة
struct Clipped: Shape {
    var cut: CGFloat, corner: CGFloat
    func path(in r: CGRect) -> Path {
        var bite = Path()
        bite.move(to: CGPoint(x: r.minX - 1, y: r.minY - 1))
        bite.addLine(to: CGPoint(x: r.minX + cut, y: r.minY - 1))
        bite.addLine(to: CGPoint(x: r.minX - 1, y: r.minY + cut))
        bite.closeSubpath()
        return Path(roundedRect: r, cornerRadius: corner * 0.7, style: .continuous).subtracting(bite)
    }
}

/// أشعة رفيعة ودوائر حول مركز، كنقش أوراق النقد
struct Rays: View {
    var middle = UnitPoint(x: 0.5, y: 0.94)
    var color = Ink.gilt.opacity(0.17)
    var body: some View {
        Canvas { c, s in
            let m = CGPoint(x: s.width * middle.x, y: s.height * middle.y), far = hypot(s.width, s.height)
            var p = Path()
            for i in 0..<96 {
                let a = Double(i) / 96 * 2 * .pi, x = CGFloat(cos(a)), y = CGFloat(sin(a)), r0: CGFloat = i % 2 == 0 ? 34 : 58
                p.move(to: CGPoint(x: m.x + x * r0, y: m.y + y * r0))
                p.addLine(to: CGPoint(x: m.x + x * far, y: m.y + y * far))
            }
            for r in stride(from: CGFloat(34), to: far, by: 24) { p.addEllipse(in: CGRect(x: m.x - r, y: m.y - r, width: 2 * r, height: 2 * r)) }
            c.stroke(p, with: .color(color), lineWidth: 0.6)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// اليوم كله على وجه ساعة: الظهر في الأعلى ومنتصف الليل في الأسفل، ونوباتك قوس ذهبي
struct DayDial: View {
    let shifts: [Interval]
    let day: Date
    let hours: Double
    var now: Date?
    var body: some View {
        Canvas { c, s in
            let r = min(s.width, s.height) / 2, m = CGPoint(x: s.width / 2, y: s.height / 2)
            func turn(_ h: Double) -> Double { h / 24 * 2 * .pi + .pi / 2 }        // منتصف الليل أسفل
            func at(_ h: Double, _ q: CGFloat) -> CGPoint { CGPoint(x: m.x + r * q * CGFloat(cos(turn(h))), y: m.y + r * q * CGFloat(sin(turn(h)))) }
            func ring(_ q: CGFloat) -> Path { Path(ellipseIn: CGRect(x: m.x - r * q, y: m.y - r * q, width: 2 * r * q, height: 2 * r * q)) }
            c.fill(ring(0.99), with: .color(.black.opacity(0.28)))
            c.stroke(ring(0.97), with: .color(Ink.gilt), lineWidth: 1.6)
            c.stroke(ring(0.60), with: .color(Ink.gilt.opacity(0.4)), lineWidth: 0.8)
            let sun = Orb.sun(day)
            for i in 0..<96 {
                let h = Double(i) / 4, big = i % 4 == 0, light = h > sun.rise && h < sun.set
                var p = Path()
                p.move(to: at(h, 0.93))
                p.addLine(to: at(h, big ? 0.87 : 0.90))
                c.stroke(p, with: .color(Ink.gilt.opacity(light ? 0.95 : 0.40)), lineWidth: big ? 1.3 : 0.7)
            }
            for h in [0.0, 6, 12, 18] {
                let n = h == 0 || h == 12 ? 12 : 6
                c.draw(Text(loc("\(n)")).font(.system(size: r * 0.17, weight: .semibold, design: .rounded)).foregroundColor(Ink.gilt.opacity(0.85)), at: at(h, 0.49))
            }
            for iv in shifts {
                let a = dayHour(iv.start, in: day), b = dayHour(iv.end, in: day)
                var p = Path()
                p.addArc(center: m, radius: r * 0.735, startAngle: .radians(turn(a)), endAngle: .radians(turn(b)), clockwise: false)
                c.stroke(p, with: .linearGradient(Gradient(colors: [Ink.pale, Ink.gilt]), startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: s.width, y: s.height)), style: StrokeStyle(lineWidth: r * 0.17, lineCap: .round))
                let mid = at((a + b) / 2, 0.735)
                var sign = c.resolve(Image(systemName: iv.period.icon))
                sign.shading = .color(Color(hex: 0x0A2A34))
                c.draw(sign, in: CGRect(x: mid.x - r * 0.062, y: mid.y - r * 0.062, width: r * 0.124, height: r * 0.124))
            }
            if let now {
                var p = Path()
                p.move(to: at(dayHour(now, in: day), 0.30))
                p.addLine(to: at(dayHour(now, in: day), 0.94))
                c.stroke(p, with: .color(.white), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        .overlay {
            VStack(spacing: -2) {
                Text(hoursText(hours)).font(.system(size: 21, weight: .bold, design: .rounded)).foregroundStyle(.white)
                Text(hoursUnit.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{00A0}")))).font(.system(size: 10.5, weight: .medium)).foregroundStyle(.white.opacity(0.8))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// جدول الدخول والخروج: وقتك في الجدول، وفوقه بختم أحمر وقت دخولك وخروجك الفعلي
private struct Punches: View {
    let info: CardInfo
    let ink: Color, line: Color
    let k: CGFloat
    var body: some View {
        let rows = max(2, info.shifts.count)
        VStack(spacing: 0) {
            row("", tr("دخول", "In", "Kommt", "Entrata"), tr("خروج", "Out", "Geht", "Uscita"), tr("المجموع", "Total", "Summe", "Totale")).font(.system(size: 11.5 * k, weight: .medium)).foregroundStyle(ink.opacity(0.7)).frame(height: 22 * k)
            ForEach(0..<rows, id: \.self) { i in
                Rectangle().fill(line).frame(height: 0.8)
                if info.shifts.indices.contains(i) {
                    let iv = info.shifts[i], stay = info.real[i]
                    HStack(spacing: 0) {
                        cell { Text(iv.period.name).font(.system(size: 13.5 * k, weight: .semibold)).foregroundStyle(ink) }
                        cell { stamp(iv.start, stay?.came) }
                        cell { stamp(iv.end, stay?.left) }
                        cell { Text(hoursText(iv.hours)).font(.system(size: 17 * k, weight: .semibold, design: .monospaced)).foregroundStyle(ink) }
                    }
                    .frame(height: 41 * k)
                } else {
                    Color.clear.frame(height: 41 * k)
                }
            }
            Rectangle().fill(line).frame(height: 0.8)
            HStack {
                Text(info.shifts.isEmpty ? restWord : euroText(info.pay)).font(.system(size: 13 * k, weight: .bold))
                Spacer()
                Text(hoursLabel(info.hours)).font(.system(size: 13 * k, weight: .bold))
            }
            .foregroundStyle(ink).padding(.horizontal, 6).frame(height: 24 * k)
        }
    }
    private func stamp(_ plan: Date, _ real: Date?) -> some View {
        VStack(spacing: -2) {
            Text(loc(clockText(plan))).font(.system(size: 17 * k, weight: .semibold, design: .monospaced)).foregroundStyle(Color(hex: 0x27408B))
            if let real { Text(loc(clockText(real))).font(.system(size: 11 * k, weight: .bold, design: .monospaced)).foregroundStyle(Color(hex: 0xB3262E)).rotationEffect(.degrees(-3)) }
        }
    }
    private func row(_ a: String, _ b: String, _ c: String, _ d: String) -> some View {
        HStack(spacing: 0) { ForEach(Array([a, b, c, d].enumerated()), id: \.offset) { _, t in cell { Text(t) } } }
    }
    private func cell(@ViewBuilder _ v: () -> some View) -> some View { v().lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity) }
}

// MARK: القلّابات

private struct Half: Shape {
    let top: Bool
    func path(in r: CGRect) -> Path { Path(CGRect(x: r.minX, y: top ? r.minY : r.midY, width: r.width, height: r.height / 2)) }
}

/// قلّابة واحدة: تمر على ما قبلها ثم تقف. t: وقت اللوحة كلها
struct Flap: View, Animatable {
    var t: Double
    var delay = 0.0
    let list: [String]
    let size: CGSize
    let font: Font
    var color = Color(hex: 0xF6F3EA)
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    var body: some View {
        let last = max(0, list.count - 1)
        let u = min(max((t - delay) / 0.62, 0), 1)
        let x = (1 - pow(1 - u, 2.1)) * Double(last)
        let i = min(Int(x), last), f = x - Double(min(Int(x), last))
        let now = list[i], next = list[min(i + 1, last)]
        ZStack {
            face(next).clipShape(Half(top: true))
            face(now).clipShape(Half(top: false))
            if f > 0.001, f < 0.5 {
                face(now).overlay(Color.black.opacity(f * 0.9)).clipShape(Half(top: true)).rotation3DEffect(.degrees(-180 * f), axis: (x: 1, y: 0, z: 0), perspective: 0.3)
            } else if f >= 0.5 {
                face(next).overlay(Color.black.opacity((1 - f) * 0.9)).clipShape(Half(top: false)).rotation3DEffect(.degrees(180 * (1 - f)), axis: (x: 1, y: 0, z: 0), perspective: 0.3)
            }
            Rectangle().fill(Color.black.opacity(0.8)).frame(height: max(0.8, size.height * 0.017))
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: size.height * 0.10, style: .continuous))
    }

    private func face(_ s: String) -> some View {
        ZStack {
            LinearGradient(stops: [.init(color: Color(white: 0.21), location: 0), .init(color: Color(white: 0.155), location: 0.495), .init(color: Color(white: 0.085), location: 0.505), .init(color: Color(white: 0.125), location: 1)], startPoint: .top, endPoint: .bottom)
            Text(s).font(font).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.4).padding(.horizontal, size.width * 0.05)
        }
        .frame(width: size.width, height: size.height)
    }

    /// ما يمر على القلّابة قبل رقمها
    static func roll(_ c: Character, _ turns: Int) -> [String] {
        guard let n = c.wholeNumberValue else { return [" ", String(c)] }
        return (0...turns).map { loc("\((n + 20 - turns + $0) % 10)") }
    }
}

/// صف في اللوحة: اسم النوبة ثم بدايتها ونهايتها
private struct FlapRow: View {
    let name: String
    let start: Date?, end: Date?
    let tall: CGFloat
    var turn = 0
    let live: Bool
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var t = 0.0
    private static let sun = Color(hex: 0xF3D486)

    var body: some View {
        let shown = live && !calm ? t : 9
        HStack(spacing: 7) {
            Flap(t: shown, delay: Double(turn) * 0.12, list: names, size: CGSize(width: start == nil ? tall * 4.4 : tall * (Lang.now == .de ? 2.35 : 2.0), height: tall), font: .kufi(tall * 0.46))
            if let start, let end {
                Spacer(minLength: 0)
                HStack(spacing: tall * 0.10) {
                    clock(start, shown, 0.10)
                    Capsule().fill(Self.sun.opacity(0.8)).frame(width: tall * 0.16, height: 2)
                    clock(end, shown, 0.26)
                }
                .environment(\.layoutDirection, .leftToRight)
            }
        }
        .frame(maxWidth: .infinity)
        .task {
            guard live, !calm else { return }
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.linear(duration: 1.7)) { t = 1.5 }
            for _ in 0..<4 { try? await Task.sleep(for: .seconds(0.18)); if Task.isCancelled { return }; tap(.soft) }
        }
    }
    private var names: [String] { [restWord, Period.evening.name, Period.morning.name].filter { $0 != name } + [name] }
    private func clock(_ d: Date, _ t: Double, _ delay: Double) -> some View {
        HStack(spacing: tall * 0.045) {
            ForEach(Array(clockText(d).enumerated()), id: \.offset) { i, x in
                if x.wholeNumberValue == nil {
                    Text(":").font(.system(size: tall * 0.44, weight: .bold)).foregroundStyle(Self.sun).frame(width: tall * 0.13)
                } else {
                    Flap(t: t, delay: delay + Double(turn) * 0.12 + Double(i) * 0.04, list: Flap.roll(x, 5 + i), size: CGSize(width: tall * 0.50, height: tall), font: .system(size: tall * 0.60, weight: .semibold, design: .rounded).monospacedDigit(), color: Self.sun)
                }
            }
        }
    }
}
