import ActivityKit
import Foundation
import UIKit
import UserNotifications

/// ما يظهر في الجزيرة وعلى شاشة القفل. في iOS 26 يبدأ في وقته وحده ولو كان التطبيق مغلقًا
@MainActor
enum Island {
    /// في اليوم نفسه: قبل الإقلاع بست ساعات. النظام يسمح بثماني ساعات للبطاقة الواحدة
    static let lead: TimeInterval = 6 * 3600

    /// متى تتبدل البطاقة
    static func turn(_ s: FlightState, _ now: Date = Date()) -> Date? {
        ([begin(s), s.ready, s.walk, s.board, s.shut, s.depart, s.arrive] + [s.leave, s.rail?.go, s.rail?.land].compactMap { $0 }).filter { $0 > now }.min()
    }
    /// أول ظهورها: قبل الإقلاع بست ساعات، أو قبل خروجك من البيت بثلثي ساعة إذا كان الطريق طويلًا.
    /// النظام لا يبقي البطاقة أكثر من ثماني ساعات، وبطاقة البوابة تكمل بعدها
    static func begin(_ s: FlightState) -> Date {
        let l = [s.depart.addingTimeInterval(-lead), s.leave?.addingTimeInterval(-40 * 60), s.rail?.go.addingTimeInterval(-90 * 60)].compactMap { $0 }
        return max(l.min()!, s.walk.addingTimeInterval(-7.75 * 3600))
    }

    // طلبان في اللحظة نفسها قد يفتحان بطاقتين. ننتظر السابق
    private static var last: Task<Void, Never>?
    private static func line(_ work: @escaping @MainActor () async -> Void) async {
        let before = last
        let t = Task { @MainActor in await before?.value; await work() }
        last = t
        await t.value
    }

    static var allowed: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }
    /// الرحلة ظاهرة الآن
    static var running: Bool { Activity<FlightActivity>.activities.contains { $0.activityState == .active || $0.activityState == .stale } }

    /// لهذه التذكرة بطاقة ظاهرة أو منتظرة وقتها
    static func has(_ doc: UUID) -> Bool { Activity<FlightActivity>.activities.contains { $0.attributes.facts.doc == doc && $0.activityState != .ended && $0.activityState != .dismissed } }

    /// صحيح في المرة الأولى فقط. ما أزلته بيدك لا يرجع وحده
    private static func first(_ k: String) -> Bool {
        var l = UserDefaults.standard.stringArray(forKey: "shown") ?? []
        guard !l.contains(k) else { return false }
        l.append(k)
        UserDefaults.standard.set(Array(l.suffix(30)), forKey: "shown")
        return true
    }

    /// again: طلبتها أنت من صفحة الرحلة
    static func flight(_ u: Upcoming?, _ l: Live, news: (title: String, body: String)? = nil, again: Bool = false) async {
        guard allowed else { if let news, let u { await tell(news, u) }; return }
        await line { await show(u, l, news, again) }
    }

    private static func show(_ u: Upcoming?, _ l: Live, _ news: (title: String, body: String)?, _ again: Bool) async {
        typealias A = Activity<FlightActivity>
        guard let u else { for a in A.activities { await a.end(nil, dismissalPolicy: .immediate) }; return }
        var s = l.state(u)
        let now = Date(), facts = u.facts
        if FlightNow(s, now) == .air { s.sky = l.sky(u, now) }
        let walk = s.walk, begin = begin(s)
        var mine: [A] = []
        for a in A.activities {
            if a.attributes.facts == facts, a.activityState != .ended, a.activityState != .dismissed { mine.append(a) } else { await a.end(nil, dismissalPolicy: .immediate) }
        }
        var waiting: [A] = []
        if #available(iOS 26.0, *) { waiting = mine.filter { $0.activityState == .pending } }
        let running = mine.filter { a in !waiting.contains { $0.id == a.id } }.sorted { $0.attributes.starts > $1.attributes.starts }

        // الآن
        if now >= begin, now < s.arrive.addingTimeInterval(1800), s.said != .off || !running.isEmpty {
            let c = ActivityContent(state: s, staleDate: now < walk ? walk : now < s.depart ? s.depart : s.arrive, relevanceScore: now < walk ? 50 : 100)
            if let a = running.first {
                if let news { await a.update(c, alertConfiguration: AlertConfiguration(title: LocalizedStringResource(stringLiteral: news.title), body: LocalizedStringResource(stringLiteral: news.body), sound: .default)) }
                else if a.content.state != s || a.content.staleDate != c.staleDate { await a.update(c) }
                for b in running.dropFirst() { await b.end(nil, dismissalPolicy: .immediate) }
            } else if UIApplication.shared.applicationState != .background, again || first(u.key + (now < walk ? "day" : "gate")) {
                _ = try? A.request(attributes: FlightActivity(facts: facts, stage: now < walk ? .day : .gate, starts: now), content: c)
            } else if let news { await tell(news, u) }
        } else {
            for a in running { await a.end(nil, dismissalPolicy: .immediate) }
            if let news { await tell(news, u) }
        }

        // وما بعد الآن
        guard #available(iOS 26.0, *) else { return }
        func later(_ stage: FlightActivity.Stage, _ at: Date, _ stale: Date, _ title: String, _ body: String) async {
            let old = waiting.filter { $0.attributes.stage == stage }
            guard at.timeIntervalSince(now) > 20, s.said != .off else { return }        // بدأت أو على وشك
            let c = ActivityContent(state: s, staleDate: stale, relevanceScore: stage == .day ? 50 : 100)
            // من الخلفية لا نستطيع طلب بطاقة جديدة، فنحدّث المنتظرة كما هي
            if let a = old.first, a.attributes.starts == at || UIApplication.shared.applicationState == .background {
                if a.content.state != s { await a.update(c) }
                return
            }
            for a in old { await a.end(nil, dismissalPolicy: .immediate) }
            let new = try? A.request(attributes: FlightActivity(facts: facts, stage: stage, starts: at), content: c, pushType: nil, style: .standard,
                                     alertConfiguration: AlertConfiguration(title: LocalizedStringResource(stringLiteral: title), body: LocalizedStringResource(stringLiteral: body), sound: .default), start: at)
            if new != nil { _ = first(u.key + stage.rawValue) }
        }
        let go = hourText(s.depart, TimeZone(identifier: facts.fromZone))
        await later(.day, begin, walk, L("رحلتك اليوم إلى %@", facts.to), L("الإقلاع %@", go))
        await later(.gate, walk, s.depart, s.gate.isEmpty ? L("امشِ الآن إلى بوابتك") : L("امشِ الآن إلى البوابة %@", ltr(digits(s.gate))), L("الصعود %@", hourText(s.board, TimeZone(identifier: facts.fromZone))))
    }

    // MARK: مواعيد الوثائق الأخرى

    struct Note: Equatable { var doc: UUID; var icon: String; var from: Date; var to: Date; var state: NoteActivity.ContentState; var place = "" }

    /// فندق اليوم، وقطار اليوم، وموعد في وثيقة، وآخر يوم في الصلاحية أو لطلب التجديد
    static func notes(of all: [Doc]) -> [Note] {
        // قطار مربوط برحلة تعرضه بطاقتها، فلا بطاقة ثانية له
        // وتذكرة من يسافر معك في القطار نفسه لا تحتاج بطاقة ثانية أيضًا
        let docs = all.filter { Trips.host($0, all) == nil && !(Trips.other($0, all) && !Trips.mates($0, all).isEmpty) }
        let cal = Calendar.current
        func at(_ d: Date, _ h: Int) -> Date { cal.date(bySettingHour: h, minute: 0, second: 0, of: d) ?? d }
        var out: [Note] = []
        for d in docs {
            if let t = d.start, d.flights?.isEmpty ?? true {
                let c = cal.dateComponents([.hour, .minute], from: t)
                let (word, line, lead, tail): (String, String, Double, Double) = d.kind == .hotel ? (L("حتى الدخول"), L("الدخول من %@"), 4, 4) : d.kind == .ticket ? (L("حتى الانطلاق"), L("الانطلاق %@"), 3, 0.4) : (L("حتى الموعد"), L("موعدك %@"), 3, 1)
                // يوم بلا ساعة: يظهر من الثامنة صباحًا بلا عدّ
                if c.hour == 0, c.minute == 0 { out.append(Note(doc: d.id, icon: d.symbol, from: at(t, 8), to: at(t, 21), state: .init(title: d.name, line: L("اليوم")), place: d.place ?? "")) }
                else { out.append(Note(doc: d.id, icon: d.symbol, from: t.addingTimeInterval(-lead * 3600), to: t.addingTimeInterval(tail * 3600), state: .init(title: d.name, line: String(format: line, hourText(t, nil)), goal: t, word: word), place: d.place ?? "")) }
            }
            guard let e = d.expiry, d.kind != .hotel, d.kind != .ticket else { continue }
            out.append(Note(doc: d.id, icon: d.symbol, from: at(e, 9), to: at(e, 21), state: .init(title: L("تنتهي الصلاحية اليوم"), line: d.name)))
            if d.kind == .residence, let l = cal.date(byAdding: .day, value: -60, to: e) {
                out.append(Note(doc: d.id, icon: d.symbol, from: at(l, 9), to: at(l, 21), state: .init(title: L("آخر يوم لطلب التجديد"), line: L("%1$@ تنتهي %2$@", d.name, dateText(e)))))
            }
        }
        return out.sorted { $0.from < $1.from }
    }

    static func notes(_ docs: [Doc]) async {
        guard allowed else { return }
        let all = notes(of: docs)
        await line { await show(all) }
    }
    private static func show(_ all: [Note]) async {
        typealias A = Activity<NoteActivity>
        let now = Date(), key = { (n: Note) in n.doc.uuidString + String(Int(n.from.timeIntervalSince1970)) }
        var left = A.activities.filter { $0.activityState != .ended && $0.activityState != .dismissed }
        for n in all.filter({ $0.to > now && $0.from < now.addingTimeInterval(14 * 86400) }).prefix(4) {
            let a = NoteActivity(doc: n.doc, icon: n.icon, starts: n.from, place: n.place)
            let c = ActivityContent(state: n.state, staleDate: n.to, relevanceScore: 20)
            if let i = left.firstIndex(where: { $0.attributes == a }) {
                let old = left.remove(at: i)
                if old.content.state != n.state { await old.update(c) }
            } else if n.from <= now.addingTimeInterval(20) {
                if first(key(n)) { _ = try? A.request(attributes: a, content: c) }
            } else if #available(iOS 26.0, *) {
                let new = try? A.request(attributes: a, content: c, pushType: nil, style: .standard,
                                         alertConfiguration: AlertConfiguration(title: LocalizedStringResource(stringLiteral: n.state.title), body: LocalizedStringResource(stringLiteral: n.state.line), sound: .default), start: n.from)
                if new != nil { _ = first(key(n)) }
            }
        }
        for a in left { await a.end(nil, dismissalPolicy: .immediate) }
    }

    /// تنبيه عادي حين لا توجد بطاقة نحدّثها
    static func tell(_ news: (title: String, body: String), _ u: Upcoming) async {
        let n = UNMutableNotificationContent()
        n.title = news.title
        n.body = news.body
        n.sound = .default
        n.userInfo = ["trip": u.doc.uuidString]
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "live-" + u.key, content: n, trigger: nil))
    }
}
