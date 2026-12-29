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
    var way: [Double]?              // خط العرض والطول للمدينتين، للخريطة الصغيرة
}

/// القطار الذي يوصلك إلى المطار
struct RailState: Codable, Hashable {
    var to: String
    var go: Date
    var land: Date
    var coach = ""
    var seat = ""
    var express = false             // عند وصوله قطار معلّق إلى المطار
}

/// الطائرة في السماء، جاهزة للعرض: الكلام مكتوب بلغة التطبيق
struct Sky: Codable, Hashable {
    var lat: Double
    var lon: Double
    var course: Double
    var name: String                // فوق البحر التيراني
    var line: String                // 10,000 متر، 815 كم في الساعة
    var real: Bool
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
    var rail: RailState?
    var guided: Bool?               // التطبيق معك طول الطريق، فيبدّل العدّ من خطوة إلى خطوة
    var stamp: Bool?                // عليك ختم جواز قبل البوابة
    var up: Date?                   // تركت الأرض
    var sky: Sky?

    /// متى تمشي إلى البوابة
    var walk: Date { board.addingTimeInterval(-FlightNow.walk) }
    /// متى تكون في المطار
    var ready: Date { depart.addingTimeInterval(-FlightNow.ahead) }
}

/// أين أنت من الرحلة الآن، وما الذي عليك فعله. منطق واحد للتطبيق والجزيرة والتجارب
enum FlightNow: Equatable {
    case early, station, riding, link, airport, gate, boarding, closing, air, landed, off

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
        else if t >= s.walk || s.said == .gate { self = .gate }
        else if s.here { self = .airport }
        else if let r = s.rail, t < r.land {
            let home = s.leave ?? r.go.addingTimeInterval(-2 * 3600)
            if t >= r.go { self = .riding } else if t < home { self = .early } else { self = .station }
        }
        else if let l = s.leave, s.rail == nil, t < l || s.guided == true { self = t < l ? .early : .link }
        else if s.rail != nil, s.guided == true { self = .link }
        else if t >= s.ready { self = .airport }
        else { self = .early }
    }

    /// الجملة الكبيرة: ماذا تفعل الآن
    func title(_ a: FlightFacts, _ s: FlightState, _ t: Date = Date()) -> String {
        let gate = s.gate.isEmpty ? "" : ltr(digits(s.gate))
        switch self {
        case .early:
            guard let l = s.leave, l > t else { return L("رحلتك اليوم إلى %@", a.to) }
            return s.rail == nil ? L("انطلق إلى المطار %@", hour(l)) : L("انطلق إلى المحطة %@", hour(l))
        case .station: return L("قطارك إلى %1$@ %2$@", s.rail!.to, hour(s.rail!.go))
        case .riding: return L("في القطار إلى %@", s.rail!.to)
        case .link: return L("في الطريق إلى المطار")
        case .airport:
            if !gate.isEmpty { return L("بوابتك %@", gate) }
            return s.desks.isEmpty ? L("الحقيبة ثم التفتيش") : L("التسجيل %@", ltr(digits(s.desks)))
        case .gate: return gate.isEmpty ? L("امشِ الآن إلى بوابتك") : L("امشِ الآن إلى البوابة %@", gate)
        case .boarding: return gate.isEmpty ? L("وقت الصعود") : L("الصعود من البوابة %@", gate)
        case .closing: return gate.isEmpty ? L("البوابة تغلق") : L("البوابة %@ تغلق", gate)
        case .air: return s.sky?.name ?? L("في الطريق إلى %@", a.to)
        case .landed: return L("الحمد لله على السلامة")
        case .off: return L("أُلغيت الرحلة")
        }
    }
    /// والسطر الصغير تحتها
    func line(_ a: FlightFacts, _ s: FlightState) -> String {
        let seat = s.seat.isEmpty ? "" : L("المقعد %@", ltr(digits(s.seat)))
        func all(_ l: String...) -> String { l.filter { !$0.isEmpty }.joined(separator: L("، ")) }
        switch self {
        case .early:
            if s.late != nil { return L("تغيّر الموعد: الإقلاع %@", hour(s.depart, a.fromZone)) }
            if let r = s.rail { return L("قطارك إلى %1$@ %2$@", r.to, hour(r.go)) }
            return L("كن في المطار %@", hour(s.ready, a.fromZone))
        case .station:
            guard let r = s.rail else { return "" }
            let where_ = all(r.coach.isEmpty ? "" : L("العربة %@", ltr(digits(r.coach))), r.seat.isEmpty ? "" : L("المقعد %@", ltr(digits(r.seat))))
            return where_.isEmpty ? L("يصل %@", hour(r.land)) : where_
        case .riding: return s.rail?.express == true ? L("ثم القطار المعلّق إلى المطار، 8 دقائق") : L("ثم إلى المطار، كن فيه %@", hour(s.ready, a.fromZone))
        case .link: return s.rail?.express == true ? L("Marconi Express من المحطة، 8 دقائق") : L("كن في المطار %@", hour(s.ready, a.fromZone))
        case .airport:
            if s.late != nil { return L("تغيّر الموعد: الإقلاع %@", hour(s.depart, a.fromZone)) }
            if s.gate.isEmpty { return a.live ? L("ننبّهك حين تُعلن البوابة") : L("امشِ إلى البوابة %@", hour(s.walk, a.fromZone)) }
            return s.stamp == true ? L("امشِ إليها %@، وختم الجواز قبلها", hour(s.walk, a.fromZone)) : L("امشِ إليها %@", hour(s.walk, a.fromZone))
        case .gate:
            if s.late != nil { return L("تغيّر الموعد: الإقلاع %@", hour(s.depart, a.fromZone)) }
            return all(L("الصعود %@", hour(s.board, a.fromZone)), seat)
        case .boarding, .closing: return seat.isEmpty ? L("جهّز جوازك وبطاقة الصعود") : L("%@، جهّز جوازك", seat)
        case .air: return s.sky?.line ?? L("الوصول %@", hour(s.arrive, a.toZone))
        case .landed: return L("موعد الوصول إلى %1$@ %2$@", a.to, hour(s.arrive, a.toZone))
        case .off: return L("راجع شركة الطيران")
        }
    }
    private func hour(_ d: Date, _ z: String? = nil) -> String { hourText(d, z.flatMap(TimeZone.init(identifier:))) }

    /// العدّ إلى الخطوة التالية ما دام التطبيق معك: المشي، ثم الصعود، ثم إغلاق البوابة.
    /// وإذا لم يكن معك فإلى الإقلاع دائمًا، فيبقى صحيحًا ولو لم يتحدّث شيء
    func goal(_ s: FlightState) -> Date? {
        let on = s.guided == true
        switch self {
        case .early: return s.leave ?? s.rail?.go ?? s.depart
        case .station: return s.rail?.go
        case .riding: return s.rail?.land
        case .link: return s.ready > Date() ? s.ready : s.depart
        case .airport: return on ? s.walk : s.depart
        case .gate: return on ? s.board : s.depart
        case .boarding: return on ? s.shut : s.depart
        case .closing: return s.depart
        case .air: return s.arrive
        case .landed, .off: return nil
        }
    }
    func goalText(_ s: FlightState) -> String {
        let on = s.guided == true
        switch self {
        case .early: return s.leave != nil ? L("حتى تنطلق") : s.rail != nil ? L("حتى القطار") : L("حتى الإقلاع")
        case .station: return L("حتى القطار")
        case .riding: return L("حتى الوصول")
        case .link: return s.ready > Date() ? L("حتى موعد المطار") : L("حتى الإقلاع")
        case .airport: return on ? L("حتى المشي إليها") : L("حتى الإقلاع")
        case .gate: return on ? L("حتى الصعود") : L("حتى الإقلاع")
        case .boarding: return on ? L("حتى إغلاق البوابة") : L("حتى الإقلاع")
        case .air: return L("حتى الوصول")
        default: return L("حتى الإقلاع")
        }
    }

    var icon: String {
        switch self {
        case .early: return "airplane"
        case .station, .riding: return "tram.fill"
        case .link: return "signpost.right.fill"
        case .air: return "airplane"
        case .airport: return "suitcase.rolling.fill"
        case .gate: return "figure.walk"
        case .boarding, .closing: return "door.right.hand.open"
        case .landed: return "airplane.arrival"
        case .off: return "xmark.octagon.fill"
        }
    }
    /// رقم البوابة أهم من العدّ في هذه اللحظات
    var showsGate: Bool { [.airport, .gate, .boarding, .closing].contains(self) }

    // MARK: خطوات اليوم في صف واحد

    struct Step: Hashable { var icon: String; var at: Date; var zone: String?; var state: Int }     // الحالة: مضت، الآن، قادمة
    func steps(_ a: FlightFacts, _ s: FlightState) -> [Step] {
        var l: [(String, Date, String?, [FlightNow])] = []
        if let r = s.rail {
            if let g = s.leave { l.append(("figure.walk.departure", g, nil, [.early])) }
            l.append(("tram.fill", r.go, nil, [.station, .riding]))
        } else if let g = s.leave, !s.here { l.append(("figure.walk.departure", g, nil, [.early])) }
        l.append(("suitcase.rolling.fill", s.ready, a.fromZone, [.link, .airport]))
        l.append(("figure.walk", s.walk, a.fromZone, [.gate]))
        l.append(("door.right.hand.open", s.board, a.fromZone, [.boarding, .closing]))
        l.append(("airplane.departure", s.depart, a.fromZone, [.air]))
        let now = l.firstIndex { $0.3.contains(self) } ?? (self == .early ? -1 : l.count)
        return l.enumerated().map { i, x in Step(icon: x.0, at: x.1, zone: x.2, state: i < now ? 0 : i == now ? 1 : 2) }
    }
}

/// «11:15»، ومعها ص أو م إذا كان هاتفك بنظام 12 ساعة
func hourText(_ d: Date, _ z: TimeZone?) -> String { let c = clock(d, z); return ltr(c.time) + (c.mark.isEmpty ? "" : " " + c.mark) }
