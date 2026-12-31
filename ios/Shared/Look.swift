import SwiftUI
import UIKit

// شكل ميقات في التطبيق والأداة معًا: قماش وذهب، ولكل نوع من الأيام لونه ومنظره.
// الأخضر للمال وحده، والأحمر للتأخير والعطل

enum Ink {
    static let gilt = Color(hex: 0xE8CF92)
    static let pale = Color(hex: 0xF8EBC8)
    /// المال فوق الألوان الغامقة
    static let money = Color(hex: 0x8FE0AE)
    /// المال على خلفية الشاشة، فاتحة كانت أو داكنة
    static let cash = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.56, green: 0.88, blue: 0.68, alpha: 1) : UIColor(red: 0.07, green: 0.46, blue: 0.29, alpha: 1) })
}

extension Color {
    init(hex v: UInt32) { self = RGB(v).color }
}

extension Font {
    /// خط العناوين فوق البطاقات: كوفي بالعربية، وخط النظام المذيّل بغيرها. بقية النصوص بخط النظام
    static func kufi(_ size: CGFloat, relativeTo style: Font.TextStyle = .title3) -> Font {
        Lang.now == .ar ? .custom("KhaznaKufi-SemiBold", size: size, relativeTo: style) : .system(size: size * 0.86, weight: .semibold, design: .serif)
    }
}

struct RGB: Equatable {
    var r: Double, g: Double, b: Double
    init(_ v: UInt32) { r = Double(v >> 16 & 255) / 255; g = Double(v >> 8 & 255) / 255; b = Double(v & 255) / 255 }
    private init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    func mix(_ o: RGB, _ t: Double) -> RGB { RGB(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    var color: Color { Color(red: r, green: g, blue: b) }
}

/// أعلى السماء، والأفق خلف الجبال، والجبل نفسه
struct Tone: Equatable {
    var top: RGB, low: RGB, body: RGB
    init(_ top: UInt32, _ low: UInt32, _ body: UInt32) { self.top = RGB(top); self.low = RGB(low); self.body = RGB(body) }
    func mix(_ o: Tone, _ t: Double) -> Tone {
        var n = self
        n.top = top.mix(o.top, t)
        n.low = low.mix(o.low, t)
        n.body = body.mix(o.body, t)
        return n
    }
}

enum Hue: Int, CaseIterable, Codable, Identifiable {
    case petrol, navy, green, wine, graphite
    var id: Int { rawValue }
    var tone: Tone {
        switch self {
        case .petrol: return Tone(0x0C4555, 0x5AA3A6, 0x052731)
        case .navy: return Tone(0x0A1A46, 0x34589C, 0x040E22)
        case .green: return Tone(0x0A4735, 0x58A586, 0x03241B)
        case .wine: return Tone(0x5A060C, 0xA9474D, 0x280204)
        case .graphite: return Tone(0x1A1D23, 0x66707B, 0x090A0D)
        }
    }
    var name: String {
        switch self {
        case .petrol: return tr("بترولي", "Petrol", "Petrol", "Petrolio")
        case .navy: return tr("كحلي", "Navy", "Marine", "Blu notte")
        case .green: return tr("أخضر", "Green", "Grün", "Verde")
        case .wine: return tr("خمري", "Wine", "Weinrot", "Bordeaux")
        case .graphite: return tr("فحمي", "Graphite", "Graphit", "Grafite")
        }
    }
}

// MARK: الصباح والمساء

enum Period {
    case morning, evening

    var name: String {
        self == .morning ? tr("الصباح", "Morning", "Frühschicht", "Mattina") : tr("المساء", "Evening", "Spätschicht", "Sera")
    }
    /// النوبة كاملة وسط الجملة: «نوبة الصباح»
    var shift: String {
        self == .morning ? tr("نوبة الصباح", "morning shift", "Frühschicht", "turno del mattino")
                         : tr("نوبة المساء", "evening shift", "Spätschicht", "turno serale")
    }
    var icon: String { self == .morning ? "sun.max.fill" : "moon.fill" }
    var color: Color { self == .morning ? Palette.morning : Palette.evening }

    init(startHour: Double) { self = startHour < 14 ? .morning : .evening }
}

extension Interval {
    var period: Period { Period(startHour: Double(rome.component(.hour, from: start))) }
}

extension DayPlan {
    var hours: Double { intervals.reduce(0) { $0 + $1.hours } }
    var kind: DayKind { DayKind(intervals, on: date) }
    func has(_ p: Period) -> Bool { intervals.contains { $0.period == p } }
}

/// نوع اليوم، ومنه لون بطاقته ومنظرها
enum DayKind: String, CaseIterable, Codable, Identifiable {
    case whole, morning, evening, rest, holiday
    var id: String { rawValue }

    init(_ list: [Interval], on day: Date) {
        let m = list.contains { $0.period == .morning }, e = list.contains { $0.period == .evening }
        if list.isEmpty { self = .rest } else if isHoliday(day) { self = .holiday } else { self = m && e ? .whole : m ? .morning : .evening }
    }
    var name: String {
        switch self {
        case .whole: return tr("يوم كامل", "Full day", "Ganzer Tag", "Giornata intera")
        case .morning: return Period.morning.name
        case .evening: return Period.evening.name
        case .rest: return restWord
        case .holiday: return tr("عطلة رسمية", "Holiday", "Feiertag", "Festivo")
        }
    }
    /// يسار السماء ويمينها. اليوم الكامل يبدأ صباحًا وينتهي ليلًا
    var heaven: (Tone, Tone) {
        switch self {
        case .whole: return (Hue.petrol.tone, Hue.navy.tone)
        case .morning: return (Hue.petrol.tone, Hue.petrol.tone)
        case .evening: return (Hue.navy.tone, Hue.navy.tone)
        case .rest: return (Hue.green.tone, Hue.green.tone)
        case .holiday: return (Hue.wine.tone, Hue.wine.tone)
        }
    }
    var art: String {
        switch self {
        case .whole, .holiday: return "whole"
        case .morning: return "dawn"
        case .evening: return "dusk"
        case .rest: return "lake"
        }
    }
    var night: Double { self == .evening ? 1 : self == .whole ? 0.5 : 0 }
}

/// الساعة من بداية اليوم (تتعدى 24 إذا النوبة تكمل بعد منتصف الليل)
func dayHour(_ d: Date, in day: Date) -> Double {
    d.timeIntervalSince(rome.startOfDay(for: day)) / 3600
}

// MARK: المنظر

/// جبال محفورة بخطوط ذهبية، والسماء خلفها. ما تحت veil يغمق ليُقرأ الكلام فوقه
struct DayScene: View {
    var art = "whole"
    var left: Tone
    var right: Tone
    var veil: CGFloat = 0.66
    var ink = 0.92
    /// كم من النجوم يظهر في الجهة اليمنى، حيث الليل
    var stars = 0.0
    /// كم ترتفع الجبال عن أسفل المنظر حين يغطي الكلام أسفله، أو تنزل (بالسالب) حين يكون الكلام في السماء
    var lift: CGFloat = 0

    init(kind: DayKind, hue: Hue? = nil, veil: CGFloat = 0.66, ink: Double = 0.92, lift: CGFloat = 0) {
        self.ink = ink
        self.lift = lift
        art = kind.art
        left = hue?.tone ?? kind.heaven.0
        right = hue?.tone ?? kind.heaven.1
        self.veil = veil
        stars = hue == nil ? kind.night : 0
    }
    init(art: String, tone: Tone, veil: CGFloat = 0.66, ink: Double = 0.92, lift: CGFloat = 0) {
        self.art = art
        left = tone
        right = tone
        self.veil = veil
        self.ink = ink
        self.lift = lift
    }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, tall = w * 650 / 1083
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [left.top.color, right.top.color], startPoint: .leading, endPoint: .trailing)
                LinearGradient(colors: [left.low.color, right.low.color], startPoint: .leading, endPoint: .trailing)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0.12), .init(color: .black.opacity(0.85), location: 0.82)], startPoint: .top, endPoint: .bottom))
                if stars > 0 { Stars(amount: stars).frame(width: w, height: h) }
                ZStack {
                    Image(art + "-body").resizable().renderingMode(.template)
                        .foregroundStyle(LinearGradient(colors: [left.body.color, right.body.color], startPoint: .leading, endPoint: .trailing))
                    Image(art + "-lines").resizable().renderingMode(.template).foregroundStyle(Ink.gilt.opacity(ink))
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0.42), .init(color: .black.opacity(0.35), location: 0.86)], startPoint: .top, endPoint: .bottom))
                }
                .frame(width: w, height: tall)
                .offset(y: -h * lift)
                .background(alignment: .bottom) {
                    if lift > 0 { LinearGradient(colors: [left.body.color, right.body.color], startPoint: .leading, endPoint: .trailing).frame(width: w, height: h * lift + 2) }
                }
                LinearGradient(stops: [.init(color: .clear, location: max(0, veil - 0.24)), .init(color: right.body.color.opacity(0.86), location: veil), .init(color: right.body.color.opacity(0.96), location: 1)], startPoint: .top, endPoint: .bottom)
            }
            .frame(width: w, height: h)
        }
        .environment(\.layoutDirection, .leftToRight)      // الصباح يسارًا والليل يمينًا، مثل الأوقات المكتوبة
        .accessibilityHidden(true)
    }
}

/// نجوم في أماكن ثابتة، أكثرها إلى اليمين وفي أعلى السماء
struct Stars: View {
    var amount = 1.0
    var seed: UInt64 = 7
    var body: some View {
        Canvas { ctx, size in
            var s = seed
            func next() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double(s >> 33) / Double(1 << 31) }
            for _ in 0..<64 {
                let x = next(), y = next(), big = next()
                let side = amount >= 1 ? 1 : max(0, (x - 0.45) / 0.55)
                let r = 0.45 + big * big * 0.95
                let glow = (0.25 + 0.6 * big) * side * (1 - y * 0.8)
                guard glow > 0.03 else { continue }
                ctx.fill(Path(ellipseIn: CGRect(x: x * size.width - r, y: y * size.height * 0.62 - r, width: r * 2, height: r * 2)), with: .color(Ink.pale.opacity(glow)))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: طريق الشمس

/// قوس من الفجر إلى الليل فوق الجبال. نوباتك قطع مضيئة عليه، والشمس أو القمر حيث الوقت الآن
struct SunPath: View {
    let intervals: [Interval]
    let day: Date
    var now: Date?
    var labels = false
    var weight: CGFloat = 4.5
    var flat = false            // النظام يلوّن الأداة بلون واحد

    private struct Map {
        let lo: Double, hi: Double, c: CGPoint, rx: CGFloat, ry: CGFloat
        init(_ l: [Interval], _ day: Date, _ size: CGSize, _ edge: CGFloat, _ roof: CGFloat) {
            let starts = l.map { dayHour($0.start, in: day) }, ends = l.map { dayHour($0.end, in: day) }
            lo = min(5, (starts.min() ?? 6) - 0.7)
            hi = max(22.3, (ends.max() ?? 21) + 0.7)
            c = CGPoint(x: size.width / 2, y: size.height - 11)        // القمر عند الأفق يظهر كاملًا
            rx = size.width / 2 - edge
            ry = size.height - 11 - roof
        }
        func frac(_ h: Double) -> Double { min(1, max(0, (h - lo) / (hi - lo))) }
        func at(_ f: Double) -> CGPoint {
            let a = Double.pi * (1 + f)
            return CGPoint(x: c.x + rx * CGFloat(cos(a)), y: c.y + ry * CGFloat(sin(a)))
        }
        /// خارج القوس عند هذه النقطة
        func out(_ f: Double) -> CGPoint {
            let a = Double.pi * (1 + f), x = CGFloat(cos(a)) * ry, y = CGFloat(sin(a)) * rx, n = max(0.001, hypot(x, y))
            return CGPoint(x: x / n, y: y / n)
        }
        func path(_ a: Double, _ b: Double) -> Path {
            Path { p in
                let n = max(2, Int((b - a) * 90))
                for i in 0...n {
                    let q = at(a + (b - a) * Double(i) / Double(n))
                    if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
                }
            }
        }
    }

    var body: some View {
        Canvas { ctx, size in
            let m = Map(intervals, day, size, labels ? 46 : 18, labels ? 24 : 14)
            ctx.stroke(m.path(0, 1), with: .color(Ink.gilt.opacity(0.62)), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, dash: [0.4, 5.4]))
            for iv in intervals {
                let a = m.frac(dayHour(iv.start, in: day)), b = m.frac(dayHour(iv.end, in: day))
                let style = StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round)
                var glow = ctx
                glow.addFilter(.shadow(color: Ink.gilt.opacity(0.55), radius: 5))
                let t = now.map { min(b, max(a, m.frac(dayHour($0, in: day)))) } ?? b
                if t < b { ctx.stroke(m.path(a, b), with: .color(Ink.gilt.opacity(0.42)), style: style) }
                if t > a { glow.stroke(m.path(a, t), with: .color(Ink.pale), style: style) }
                for f in [a, b] {
                    let q = m.at(f), r = weight * 0.95
                    ctx.fill(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)), with: .color(Ink.pale))
                }
                if labels {
                    for (f, d) in [(a, iv.start), (b, iv.end)] {
                        let text = ctx.resolve(Text(ltr(clockText(d))).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit().foregroundColor(.white))
                        // خارج القوس بقدر قياس الوقت نفسه، فلا يقع على الخط أينما كان
                        let box = text.measure(in: size), p = m.at(f), n = m.out(f)
                        let q = CGPoint(x: p.x + n.x * (box.width / 2 + 9), y: p.y + n.y * (box.height / 2 + 7))
                        ctx.draw(text, at: CGPoint(x: min(size.width - box.width / 2 - 2, max(box.width / 2 + 2, q.x)), y: q.y))
                    }
                }
            }
            if let now {
                let f = (dayHour(now, in: day) - m.lo) / (m.hi - m.lo)
                if f >= 0, f <= 1 { Orb.draw(ctx, at: m.at(f), night: Orb.isNight(now), r: 9.5, in: size, flat: flat) }
            } else {
                for iv in intervals {
                    let f = (m.frac(dayHour(iv.start, in: day)) + m.frac(dayHour(iv.end, in: day))) / 2
                    Orb.draw(ctx, at: m.at(f), night: iv.period == .evening, r: 8, in: size, flat: flat)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// الشمس نهارًا والقمر ليلًا
enum Orb {
    /// شروق وغروب تقريبيان لجبال الألب، يكفيان لاختيار الشمس أو القمر
    static func sun(_ d: Date) -> (rise: Double, set: Double) {
        let n = Double(rome.ordinality(of: .day, in: .year, for: d) ?? 1)
        let tilt = -23.44 * cos(2 * .pi / 365 * (n + 10)) * .pi / 180, place = 46.6 * Double.pi / 180
        let half = acos(max(-1, min(1, (sin(-0.0145) - sin(place) * sin(tilt)) / (cos(place) * cos(tilt))))) * 12 / .pi
        let b = 2 * Double.pi * (n - 81) / 364, late = 9.87 * sin(2 * b) - 7.53 * cos(b) - 1.5 * sin(b)
        let zone = Double(rome.timeZone.secondsFromGMT(for: d)) / 3600
        let noon = 12 + zone - 10.6 / 15 - late / 60
        return (noon - half, noon + half)
    }
    static func isNight(_ d: Date) -> Bool {
        let h = dayHour(d, in: d), s = sun(d)
        return h < s.rise || h > s.set
    }

    static func draw(_ ctx: GraphicsContext, at p: CGPoint, night: Bool, r: CGFloat, in size: CGSize, flat: Bool = false) {
        // الهالة لا تُقص عند الحافة: تصغر كلما اقتربت من الأفق
        let halo = min(r * 3.1, p.x, size.width - p.x, p.y, size.height - p.y)
        if halo > r * 1.2 {
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - halo, y: p.y - halo, width: halo * 2, height: halo * 2)),
                     with: .radialGradient(Gradient(colors: [Ink.pale.opacity(night ? 0.34 : 0.55), Ink.pale.opacity(0)]), center: p, startRadius: r * 0.7, endRadius: halo))
        }
        let disc = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        if night {
            let bite = Path(ellipseIn: CGRect(x: p.x - r * 0.42, y: p.y - r * 1.22, width: r * 1.76, height: r * 1.76))
            if !flat { ctx.fill(disc, with: .color(Color(hex: 0x18245C))) }
            ctx.fill(disc.subtracting(bite), with: .color(Ink.pale))
        } else {
            ctx.fill(disc, with: .color(Ink.pale))
            var rays = Path()
            for i in 0..<12 {
                let a = Double(i) / 12 * 2 * .pi, x = CGFloat(cos(a)), y = CGFloat(sin(a))
                rays.move(to: CGPoint(x: p.x + x * r * 1.36, y: p.y + y * r * 1.36))
                rays.addLine(to: CGPoint(x: p.x + x * r * 1.76, y: p.y + y * r * 1.76))
            }
            ctx.stroke(rays, with: .color(Ink.pale), style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
        }
    }
}
