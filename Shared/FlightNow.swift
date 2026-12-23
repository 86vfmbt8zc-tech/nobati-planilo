import Foundation

/// آخر ما أعلنه المطار عن الرحلة
enum Said: String, Codable, Hashable { case desk, gate, boarding, last, closed, left, off }

/// ما لا يتغيّر في الرحلة
struct FlightFacts: Codable, Hashable {
    var doc: UUID
    var from: String
    var to: String
    var number: String
    var fromZone: String
    var toZone: String
    var live: Bool                  // لهذا المطار لوحة نقرأها
}

/// وما يتغيّر
struct FlightState: Codable, Hashable {
    var depart: Date
    var arrive: Date
    var board: Date                 // الصعود: كما في بطاقتك، أو قبل الإقلاع بأربعين دقيقة
    var shut: Date                  // إغلاق البوابة
    var gate = ""
    var seat = ""
    var desks = ""                  // مكاتب التسجيل
    var said: Said?
    var here = false                // أنت في المطار
    var leave: Date?                // متى تنطلق من مكانك
    var late: Date?                 // الموعد الأصلي إذا تغيّر
    var at: Date?                   // متى سألنا المطار آخر مرة
}

/// أين أنت من الرحلة الآن، وما الذي عليك فعله. منطق واحد للتطبيق والجزيرة والتجارب
enum FlightNow: Equatable {
    case early, airport, gate, boarding, closing, air, landed, off

    /// قبل الصعود بنصف ساعة تمشي إلى البوابة
    static let walk: TimeInterval = 30 * 60
    /// النصيحة المعتادة: في المطار قبل ساعتين
    static let ahead: TimeInterval = 2 * 3600

    init(_ s: FlightState, _ t: Date = Date()) {
        if s.said == .off { self = .off }
        else if t >= s.arrive { self = .landed }
        else if t >= s.depart || s.said == .left { self = .air }
        else if t >= s.shut || s.said == .closed || s.said == .last { self = .closing }
        else if t >= s.board || s.said == .boarding { self = .boarding }
        else if t >= s.board.addingTimeInterval(-FlightNow.walk) || s.said == .gate || (s.here && !s.gate.isEmpty) { self = .gate }
        else if s.here || t >= s.depart.addingTimeInterval(-FlightNow.ahead) { self = .airport }
        else { self = .early }
    }

    /// الجملة الكبيرة: ماذا تفعل الآن
    func title(_ a: FlightFacts, _ s: FlightState, _ t: Date = Date()) -> String {
        let gate = s.gate.isEmpty ? "" : " " + ltr(digits(s.gate))
        switch self {
        case .early: return s.leave.map { $0 > t } == true ? "انطلق إلى المطار " + hour(s.leave!) : "رحلتك اليوم إلى " + a.to
        case .airport: return s.desks.isEmpty ? "الحقيبة ثم التفتيش" : "التسجيل " + ltr(digits(s.desks))
        case .gate: return gate.isEmpty ? "امشِ إلى بوابتك" : "امشِ إلى البوابة" + gate
        case .boarding: return gate.isEmpty ? "وقت الصعود" : "الصعود من البوابة" + gate
        case .closing: return gate.isEmpty ? "البوابة تغلق" : "البوابة" + gate + " تغلق"
        case .air: return "في الطريق إلى " + a.to
        case .landed: return "الحمد لله على السلامة"
        case .off: return "أُلغيت الرحلة"
        }
    }
    /// والسطر الصغير تحتها
    func line(_ a: FlightFacts, _ s: FlightState) -> String {
        let seat = s.seat.isEmpty ? "" : "المقعد " + ltr(digits(s.seat))
        switch self {
        case .early, .airport, .gate:
            if s.late != nil { return "تغيّر الموعد: الإقلاع " + hour(s.depart, a.fromZone) }
            if self == .early { return "كن في المطار " + hour(s.depart.addingTimeInterval(-FlightNow.ahead), a.fromZone) }
            if self == .airport, s.gate.isEmpty, a.live { return "ننبّهك حين تُعلن البوابة" }
            return [self == .airport && !s.gate.isEmpty ? "البوابة " + ltr(digits(s.gate)) : "", "الصعود " + hour(s.board, a.fromZone), self == .airport ? "" : seat].filter { !$0.isEmpty }.joined(separator: "، ")
        case .boarding, .closing: return seat.isEmpty ? "جهّز جوازك وبطاقة الصعود" : seat + "، جهّز جوازك"
        case .air: return "الوصول " + hour(s.arrive, a.toZone)
        case .landed: return "موعد الوصول إلى " + a.to + " " + hour(s.arrive, a.toZone)
        case .off: return "راجع شركة الطيران"
        }
    }
    private func hour(_ d: Date, _ z: String? = nil) -> String { hourText(d, z.flatMap(TimeZone.init(identifier:))) }

    /// العدّ دائمًا إلى الإقلاع، ثم إلى الوصول. فيبقى صحيحًا ولو لم يتحدّث شيء
    func goal(_ s: FlightState) -> Date? {
        switch self {
        case .air: return s.arrive
        case .landed, .off: return nil
        default: return s.depart
        }
    }
    var goalText: String { self == .air ? "حتى الوصول" : "حتى الإقلاع" }

    var icon: String {
        switch self {
        case .early, .air: return "airplane"
        case .airport: return "suitcase.rolling.fill"
        case .gate: return "figure.walk"
        case .boarding, .closing: return "door.right.hand.open"
        case .landed: return "airplane.arrival"
        case .off: return "xmark.octagon.fill"
        }
    }
    /// رقم البوابة أهم من العدّ في هذه اللحظات
    var showsGate: Bool { [.airport, .gate, .boarding, .closing].contains(self) }
}

/// «11:15»، ومعها ص أو م إذا كان هاتفك بنظام 12 ساعة
func hourText(_ d: Date, _ z: TimeZone?) -> String { let c = clock(d, z); return ltr(c.time) + (c.mark.isEmpty ? "" : " " + c.mark) }
