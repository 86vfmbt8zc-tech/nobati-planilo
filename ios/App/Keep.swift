import SwiftUI

// ما يحفظه التطبيق عنك في الهاتف وحده: شكل البطاقات، وملاحظاتك، وما بدّله الفندق في جدولك

/// مفتاح اليوم: 2026-12-31
func dayKey(_ d: Date) -> String {
    let c = rome.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
}

private enum Shelf {
    static func read<T: Decodable>(_ key: String, _ type: T.Type) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
    static func write(_ v: some Encodable, _ key: String) { UserDefaults.standard.set(try? JSONEncoder().encode(v), forKey: key) }
}

// MARK: شكل البطاقات

enum Look: Int, CaseIterable, Codable, Identifiable {
    case scene, ticket, board, dial, punch
    var id: Int { rawValue }
    var name: String {
        switch self {
        case .scene: return tr("المنظر", "Scene", "Landschaft", "Paesaggio")
        case .ticket: return tr("التذكرة", "Ticket", "Ticket", "Biglietto")
        case .board: return tr("اللوحة", "Board", "Anzeigetafel", "Tabellone")
        case .dial: return tr("الساعة", "Watch", "Uhr", "Orologio")
        case .punch: return tr("بطاقة الدوام", "Time card", "Stempelkarte", "Cartellino")
        }
    }
    /// اللوحة والورقة لهما لونهما
    var tinted: Bool { self == .scene || self == .ticket || self == .dial }
}

struct Guise: Codable, Hashable {
    var look = Look.scene
    var hue: Hue?           // فارغ: لون نوع اليوم
}

/// لكل نوع من الأيام شكله وحده، فتغيير بطاقة الصباح لا يمس بطاقة المساء
@MainActor
final class Looks: ObservableObject {
    static let shared = Looks()
    @Published private var all: [String: Guise] = Shelf.read("looks", [String: Guise].self) ?? [:]
    subscript(_ k: DayKind) -> Guise {
        get {
            #if DEBUG
            if let n = UserDefaults.standard.string(forKey: "look").flatMap(Int.init), let l = Look(rawValue: n) { return Guise(look: l) }
            #endif
            return all[k.rawValue] ?? Guise()
        }
        set { all[k.rawValue] = newValue; Shelf.write(all, "looks") }
    }
    func same(as g: Guise) { for k in DayKind.allCases { all[k.rawValue] = Guise(look: g.look, hue: g.hue) }; Shelf.write(all, "looks") }
}

// MARK: الملاحظات

/// سطر تكتبه ليوم معيّن، ويظهر على بطاقته وفي ملخص الليلة التي قبله
@MainActor
final class Notes: ObservableObject {
    static let shared = Notes()
    @Published private var all: [String: String] = Shelf.read("notes", [String: String].self) ?? [:]
    subscript(_ d: Date) -> String {
        get { all[dayKey(d)] ?? "" }
        set {
            let t = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            all[dayKey(d)] = t.isEmpty ? nil : t
            let old = dayKey(Date().addingTimeInterval(-200 * 86400))
            all = all.filter { $0.key > old }
            Shelf.write(all, "notes")
        }
    }
    #if DEBUG
    func load(_ d: Date, _ t: String) { all[dayKey(d)] = t }
    #endif
}

// MARK: إسكات منبّه يوم واحد

@MainActor
enum Quiet {
    static func on(_ d: Date) -> Bool { days.contains(dayKey(d)) }
    static func set(_ d: Date, _ on: Bool) {
        let today = dayKey(Date())
        var l = days.filter { $0 >= today && $0 != dayKey(d) }
        if on { l.append(dayKey(d)) }
        UserDefaults.standard.set(l, forKey: "quietDays")
    }
    private static var days: [String] { UserDefaults.standard.stringArray(forKey: "quietDays") ?? [] }
}

// MARK: سجل التغييرات

/// يوم بدّله الفندق: كيف كان، وكيف صار، ومتى عرفنا
struct Change: Codable, Identifiable, Hashable {
    var day: Date
    var old: [String]        // «7:40 - 12:10»، وفارغة: راحة
    var new: [String]
    var seen: Date
    var id: String { dayKey(day) + "@\(Int(seen.timeIntervalSince1970))" }
}

@MainActor
final class Changes: ObservableObject {
    static let shared = Changes()
    @Published private(set) var all: [Change] = Shelf.read("changes", [Change].self) ?? []
    @Published private(set) var readAt = Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "changesRead"))
    private static let key = "changesLast"
    /// 18:15-22:15 للمقارنة، و6:15 - 10:15 للعرض
    private static func mark(_ iv: Interval) -> String {
        func at(_ d: Date) -> String { let c = rome.dateComponents([.hour, .minute], from: d); return String(format: "%02d:%02d", c.hour!, c.minute!) }
        return at(iv.start) + "-" + at(iv.end)
    }
    private static func said(_ m: String) -> String { m.split(separator: "-").map { twelveHour(String($0)) }.joined(separator: " - ") }

    /// ما تغيّر ولم تفتحه بعد، من اليوم فصاعدًا
    var fresh: [Change] { all.filter { $0.seen > readAt && $0.day >= rome.startOfDay(for: Date()) } }
    func on(_ d: Date) -> [Change] { all.filter { rome.isDate($0.day, inSameDayAs: d) } }
    func read() {
        guard !fresh.isEmpty else { return }
        readAt = Date()
        UserDefaults.standard.set(readAt.timeIntervalSince1970, forKey: "changesRead")
    }

    /// يقارن الجدول الجديد بآخر جدول رأيناه. يوم يظهر لأول مرة ليس تغييرًا
    func compare(_ days: [DayPlan]) {
        let today = rome.startOfDay(for: Date())
        let now = Dictionary(days.filter { $0.date >= today }.map { (dayKey($0.date), $0.intervals.map(Self.mark)) }, uniquingKeysWith: { a, _ in a })
        guard !now.isEmpty else { return }
        let old = Shelf.read(Self.key, [String: [String]].self)
        Shelf.write(now, Self.key)
        guard let old else { return }
        var found: [Change] = []
        for p in days where p.date >= today {
            let k = dayKey(p.date)
            if let o = old[k], let n = now[k], o != n { found.append(Change(day: p.date, old: o.map(Self.said), new: n.map(Self.said), seen: Date())) }
        }
        guard !found.isEmpty else { return }
        let limit = Date().addingTimeInterval(-90 * 86400)
        all = (all + found).filter { $0.seen > limit }
        Shelf.write(all, "changes")
    }
    #if DEBUG
    func load(_ l: [Change]) { all = l; readAt = .distantPast }
    #endif
}

// MARK: من يعمل معك

struct Mate: Identifiable {
    let id: Int
    let name: String         // أول الاسم، بحروف لغتك
    let label: String        // ومعه 👨 أو 👩
    let times: [(start: Date, end: Date)]

    /// كم ساعة تعملان معًا
    func shared(_ mine: [Interval]) -> Double {
        times.reduce(0) { sum, t in sum + mine.reduce(0) { $0 + max(0, min(t.end, $1.end).timeIntervalSince(max(t.start, $1.start))) } } / 3600
    }
}

extension Store {
    /// كل من في جدول ذلك اليوم غيرك، والأكثر وقتًا معك أولًا
    func crew(_ day: Date) -> [Mate] {
        let key = Lang.now.rawValue + dayKey(day)
        if let known = crews[key] { return known }
        let list = count(day)
        crews[key] = list
        return list
    }
    private func count(_ day: Date) -> [Mate] {
        guard let t = team.first(where: { parseDay($0.date).map { rome.isDate($0, inSameDayAs: day) } ?? false }) else { return [] }
        let mine = days.first { rome.isDate($0.date, inSameDayAs: day) }?.intervals ?? []
        let list = t.people.enumerated().compactMap { i, p -> Mate? in
            guard !(p.mine ?? false) else { return nil }
            let times = p.times.compactMap { r -> (start: Date, end: Date)? in
                guard r.count == 2, let s = DayPlan.time(r[0], on: day), var e = DayPlan.time(r[1], on: day) else { return nil }
                if e <= s { e = e.addingTimeInterval(86400) }
                return (s, e)
            }
            guard !times.isEmpty else { return nil }
            let first = p.name.split(separator: " ").first.map(String.init) ?? p.name
            return Mate(id: i, name: arabicName(first), label: teamLabel(p.name), times: times)
        }
        return list.sorted { ($0.shared(mine), $1.times[0].start) > ($1.shared(mine), $0.times[0].start) }
    }
    /// كم زميلًا يعمل في وقتك
    func together(_ plan: DayPlan) -> Int { crew(plan.date).filter { $0.shared(plan.intervals) > 0 }.count }

    /// الأيام التي لها جدول فعلًا، من اليوم
    func coming(_ n: Int = 21) -> [DayPlan] {
        let today = rome.startOfDay(for: Date())
        return Array(days.filter { $0.date >= today }.prefix(n))
    }
    /// أقرب يوم راحة بعد اليوم
    var nextRest: DayPlan? { coming().dropFirst().first(where: \.isRest) }
}

// MARK: خط اليوم

/// محطة من يومك: الاستيقاظ، والخروج، والوصول، والنوبة، والراحة
struct Station: Identifiable {
    enum Kind: String { case wake, leave, arrive, start, end, left, pause }
    let id: Int
    let kind: Kind
    let at: Date
    let title: String
    var note: String?
    var real = false         // وقع فعلًا، لا تقدير
    var icon: String {
        switch kind {
        case .wake: return "alarm.fill"
        case .leave: return "figure.walk"
        case .arrive: return "door.left.hand.open"
        case .start: return Period(startHour: Double(rome.component(.hour, from: at))).icon
        case .end: return "flag.checkered"
        case .left: return "house.fill"
        case .pause: return "cup.and.saucer.fill"
        }
    }
}

@MainActor
enum DayLine {
    static func build(_ plan: DayPlan) async -> [Station] {
        let store = Store.shared, cm = Commute.shared
        let shifts = plan.intervals.sorted { $0.start < $1.start }
        var out: [Station] = []
        func add(_ k: Station.Kind, _ at: Date, _ title: String, _ note: String? = nil, real: Bool = false) {
            out.append(Station(id: out.count, kind: k, at: at, title: title, note: note, real: real))
        }
        for (i, iv) in shifts.enumerated() {
            let gap = i == 0 ? Double.infinity : iv.start.timeIntervalSince(shifts[i - 1].end)
            let trip = gap > 40 * 60 ? await cm.plan(for: iv.start) : nil
            let stay = Stays.shared.stay(for: iv)
            if i == 0, let w = store.wakeTime(for: iv, plan: trip) {
                add(.wake, w, tr("المنبّه", "Alarm", "Wecker", "Sveglia"))
            }
            if let c = stay?.came {
                add(.arrive, c, tr("وصلت إلى العمل", "You got to work", "Du warst da", "Sei arrivato"), real: true)
            } else if let t = trip {
                let how = minutesText(t.minutes) + " " + t.by.how + (t.sky.map { comma + $0.name } ?? "")
                add(.leave, t.leave, t.fromHome ? tr("اخرج من البيت", "Leave home", "Von zu Hause los", "Esci di casa") : tr("انطلق إلى العمل", "Set off for work", "Los zur Arbeit", "Parti per il lavoro"), how)
                add(.arrive, t.arrive, tr("تصل إلى العمل", "You get to work", "Ankunft bei der Arbeit", "Arrivi al lavoro"))
            }
            add(.start, iv.start, tr("تبدأ \(iv.period.shift)", "The \(iv.period.shift) starts", "\(iv.period.shift) beginnt", "Inizia il \(iv.period.shift)"), hoursLabel(iv.hours))
            add(.end, iv.end, tr("تنتهي \(iv.period.shift)", "The \(iv.period.shift) ends", "\(iv.period.shift) endet", "Finisce il \(iv.period.shift)"))
            if let l = stay?.left { add(.left, l, tr("خرجت من العمل", "You left work", "Du bist gegangen", "Sei uscito dal lavoro"), real: true) }
            if i + 1 < shifts.count {
                let rest = shifts[i + 1].start.timeIntervalSince(iv.end)
                if rest > 15 * 60 { add(.pause, max(iv.end, stay?.left ?? iv.end).addingTimeInterval(1), tr("استراحة", "Break", "Pause", "Pausa"), spanText(rest)) }
            }
        }
        return out
    }
}
