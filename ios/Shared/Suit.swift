import SwiftUI
import UIKit

// شكل ميقات في التطبيق والأداة والجزيرة: بدلة السهرة. أسود وأبيض وفضة، وخيط أحمر واحد يقول أين وصل يومك.
// لكل نوع من الأيام بدلته، وأنت تختار قماشها ووردتها

enum Ink {
    // على القميص والبطاقة البيضاء
    static let ink = Color(hex: 0x101114)
    static let soft = Color(hex: 0x5A5D66)
    static let past = Color(hex: 0x85878F)
    static let wine = Color(hex: 0x7A1018)
    static let card = Color(hex: 0xFBFBFA)
    static let line = Color(hex: 0xD9DBE0)
    // على القماش الأسود
    static let chalk = Color(hex: 0xF3F3F1)
    static let ash = Color(hex: 0xACAEB6)
    static let dim = Color(hex: 0x6E717A)
    static let coal = Color(hex: 0x0C0C0E)
    static let cloth = Color(hex: 0x1C1C20)
    /// الخيط الأحمر: ما مضى من وقتك، وما يحتاج انتباهك
    static let thread = Color(hex: 0xC3202C)
    static let rose = Color(hex: 0xE4414A)
    /// المال في الجزيرة وحدها
    static let cash = Color(hex: 0x30D166)
}

extension Color {
    init(hex v: UInt32) { self.init(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
}

// MARK: الخط

/// خط مركزي: للعربية واللاتينية معًا. حروفه أصغر من خط النظام، فقياساته أكبر
enum Heft: String { case regular = "Regular", medium = "Medium", semi = "SemiBold", bold = "Bold" }

extension Font {
    static func suit(_ size: CGFloat, _ w: Heft = .medium, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("MiqatMarkazi-" + w.rawValue, size: size, relativeTo: style)
    }
    /// للعدّاد: أرقامه متساوية العرض فلا يرقص، ولا يكبر مع حجم النص
    static func clock(_ size: CGFloat) -> Font { .custom("MiqatMarkazi-Clock", fixedSize: size) }
}

extension View {
    /// الخط حوله فراغ كثير في الأرقام الكبيرة: يُرسم بقياسه، ويحجز هذا الارتفاع فقط
    func tight(_ height: CGFloat) -> some View { fixedSize(horizontal: false, vertical: true).frame(height: height) }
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

    init(startHour: Double) { self = startHour < 14 ? .morning : .evening }
}

extension Interval {
    var period: Period { Period(startHour: Double(rome.component(.hour, from: start))) }
}

extension DayPlan {
    var hours: Double { intervals.reduce(0) { $0 + $1.hours } }
    var kind: DayKind { DayKind(intervals, on: date) }
    var shifts: [Interval] { intervals.sorted { $0.start < $1.start } }
    func has(_ p: Period) -> Bool { intervals.contains { $0.period == p } }
}

/// الساعة من بداية اليوم (تتعدى 24 إذا النوبة تكمل بعد منتصف الليل)
func dayHour(_ d: Date, in day: Date) -> Double {
    d.timeIntervalSince(rome.startOfDay(for: day)) / 3600
}

// MARK: البدلة

/// قماش السترة. الرقم محفوظ في الهاتف، فلا يتغير ترتيبه
enum Cloth: Int, CaseIterable, Codable, Identifiable {
    case black, navy, grey, wine, green, ivory
    var id: Int { rawValue }
    /// اسم صوره
    var file: String { ["black", "navy", "grey", "wine", "green", "ivory"][rawValue] }
    var name: String {
        switch self {
        case .black: return tr("أسود", "Black", "Schwarz", "Nero")
        case .navy: return tr("كحلي", "Navy", "Marine", "Blu notte")
        case .grey: return tr("رمادي", "Grey", "Grau", "Grigio")
        case .wine: return tr("خمري", "Wine", "Weinrot", "Bordeaux")
        case .green: return tr("أخضر", "Green", "Grün", "Verde")
        case .ivory: return tr("عاجي", "Ivory", "Elfenbein", "Avorio")
        }
    }
}

enum Flower: Int, CaseIterable, Codable, Identifiable {
    case red, white, none
    var id: Int { rawValue }
    var file: String { self == .white ? "white" : "red" }
    var name: String {
        switch self {
        case .red: return tr("وردة حمراء", "Red rose", "Rote Rose", "Rosa rossa")
        case .white: return tr("وردة بيضاء", "White rose", "Weiße Rose", "Rosa bianca")
        case .none: return tr("بلا وردة", "No flower", "Ohne Blume", "Senza fiore")
        }
    }
}

struct Attire: Codable, Hashable {
    var cloth = Cloth.black
    var flower = Flower.red
}

/// نوع اليوم، ومنه بدلته
enum DayKind: String, CaseIterable, Codable, Identifiable {
    case whole, morning, evening, rest, holiday
    var id: String { rawValue }
    /// ما يُلبس فيه شيء
    static let worn: [DayKind] = [.whole, .morning, .evening, .holiday]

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
    /// قبل أن تختار أنت
    var usual: Attire {
        switch self {
        case .whole, .rest: return Attire(cloth: .black)
        case .morning: return Attire(cloth: .grey)
        case .evening: return Attire(cloth: .navy)
        case .holiday: return Attire(cloth: .ivory)
        }
    }
}

/// بدلات الأيام في سطر واحد، تنتقل بين التطبيق والأداة: «00-20-10-50»
enum Wardrobe {
    static func pack(_ m: [DayKind: Attire]) -> String {
        DayKind.worn.map { k in let a = m[k] ?? k.usual; return "\(a.cloth.rawValue)\(a.flower.rawValue)" }.joined(separator: "-")
    }
    static func open(_ s: String?) -> [DayKind: Attire] {
        var out: [DayKind: Attire] = [:]
        for (k, part) in zip(DayKind.worn, (s ?? "").split(separator: "-")) {
            let n = part.compactMap(\.wholeNumberValue)
            if n.count == 2, let c = Cloth(rawValue: n[0]), let f = Flower(rawValue: n[1]) { out[k] = Attire(cloth: c, flower: f) }
        }
        return out
    }
}

// MARK: النهار والليل

enum Daylight {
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
}

// MARK: الخيط

/// درزة: خط من غرز قصيرة
struct Seam: Shape {
    var vertical = false
    func path(in r: CGRect) -> Path {
        Path { p in
            if vertical { p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY)) }
            else { p.move(to: CGPoint(x: r.minX, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)) }
        }
    }
    static func stitch(_ w: CGFloat = 2) -> StrokeStyle { StrokeStyle(lineWidth: w, lineCap: .round, dash: [w * 2.6, w * 2.4]) }
}

/// خيط أحمر يُخاط من البداية إلى حيث الوقت، وما بقي غرز فضية خافتة
struct ThreadBar: View {
    var part: Double
    var weight: CGFloat = 2.4
    var rest = Color.white.opacity(0.28)
    var body: some View {
        GeometryReader { g in
            let w = max(0, min(1, part)) * g.size.width
            ZStack(alignment: .leading) {
                Seam().stroke(rest, style: Seam.stitch(weight))
                Seam().stroke(Ink.thread, style: Seam.stitch(weight)).frame(width: g.size.width).mask(alignment: .leading) { Rectangle().frame(width: w) }
                Circle().fill(Ink.thread).frame(width: weight * 3.2, height: weight * 3.2).offset(x: w - weight * 1.6)
            }
            .frame(height: g.size.height)
        }
        .frame(height: weight * 3.4)
        .accessibilityHidden(true)
    }
}
