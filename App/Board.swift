import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// لوحة المغادرة في المطار: من موقع المطار نفسه، أو من صورة الشاشة في أي مطار
enum Board {
    struct Row: Codable, Hashable {
        var time: Date?             // الموعد كما يعلنه المطار الآن
        var gate = ""
        var desks = ""
        var said: Said?
        var isEmpty: Bool { time == nil && gate.isEmpty && desks.isEmpty && said == nil }
    }

    /// المطارات التي تنشر لوحتها نصًا نقرأه مباشرة
    private static let pages = ["BLQ": "https://www.bologna-airport.it/en/flights/departing-from-bologna/live-flight-information/?idC=62178"]
    static func has(_ code: String) -> Bool { pages[code] != nil }

    /// يسأل المطار الآن. فارغ: لا إنترنت، أو الرحلة ليست في اللوحة بعد
    static func ask(_ f: Flight) async -> Row? {
        guard let u = pages[f.from].flatMap(URL.init) else { return nil }
        var q = URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        q.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        guard let (d, r) = try? await URLSession.shared.data(for: q), (r as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return await Task.detached(priority: .userInitiated) { page(String(decoding: d, as: UTF8.self), f) }.value
    }

    // MARK: رقم الرحلة

    nonisolated(unsafe) private static let number = #/\b([A-Z]{2}|[A-Z][0-9]|[0-9][A-Z])[ \u{00A0}]?0*([1-9][0-9]{1,3})\b/#
    nonisolated(unsafe) private static let hour = #/\b([01]?[0-9]|2[0-3])[:.]([0-5][0-9])\b/#

    private static func code(_ s: String) -> String { s.uppercased().firstMatch(of: number).map { String($0.1 + $0.2) } ?? "" }
    private static func codes(_ s: String) -> Set<String> { Set(s.uppercased().matches(of: number).map { String($0.1 + $0.2) }) }

    // MARK: من صفحة المطار

    static func page(_ html: String, _ f: Flight) -> Row? {
        let me = code(f.number)
        guard !me.isEmpty, let go = f.depart else { return nil }
        func best(_ mine: (String) -> Bool) -> Row? {
            Html.rows(html, mine, alone: { t in codes(t) == [me] && t.contains(hour) })
                .compactMap { read($0.lines.joined(separator: "\n"), go, f, $0.day) }.filter { $0.1 < 6 * 3600 }.min { $0.1 < $1.1 }?.0
        }
        // بعض المطارات تكتب رمز الشركة بثلاثة حروف: LBT123 بدل BJ123
        let n = me.dropFirst(2)
        return best { codes($0).contains(me) } ?? best { $0.uppercased().matches(of: #/\b[A-Z]{3}[ \u{00A0}]?0*([1-9][0-9]{1,3})\b/#).contains { $0.1 == n } }
    }

    // MARK: من صورة الشاشة

    /// كلمات الصورة وأماكنها. رقم البوابة يكون في سطر الرحلة وتحت كلمة «البوابة»
    static func photo(_ l: [(String, CGRect)], _ f: Flight) -> Row? {
        let me = code(f.number), l = l.map { (latin($0.0), $0.1) }
        guard !me.isEmpty, let go = f.depart else { return nil }
        func row(_ w: (String, CGRect)) -> [(String, CGRect)] { l.filter { abs($0.1.midY - w.1.midY) < max($0.1.height, w.1.height) * 0.55 }.sorted { $0.1.minX < $1.1.minX } }
        // الرقم قد يُقرأ في كلمتين: BJ ثم 123
        guard let mine = l.first(where: { codes($0.0).contains(me) }) ?? l.first(where: { w in let r = row(w); return w.0.count <= 3 && codes(r.map(\.0).joined(separator: " ")).contains(me) }) else { return nil }
        let cells = row(mine), text = cells.map(\.0).joined(separator: "   ")
        var out = read(text, go, f)?.0 ?? Row()
        guard out.gate.isEmpty else { return out }
        let head = l.first { $0.0.count < 24 && $0.0.lowercased().contains(#/\b(gate|gates|porte|porta|uscita|cancello|tor|puerta|kapı|بوابة|البوابة)\b/#) && $0.1.midY > mine.1.midY }
        let token = #/^[A-Z]?[0-9]{1,3}[A-Z]?$|^[A-Z]$/#
        if let head {
            let near = cells.filter { $0.0.trimmingCharacters(in: .whitespaces).uppercased().contains(token) }.min { abs($0.1.midX - head.1.midX) < abs($1.1.midX - head.1.midX) }
            if let near, abs(near.1.midX - head.1.midX) < max(near.1.width, head.1.width) * 1.3 { out.gate = near.0.trimmingCharacters(in: .whitespaces).uppercased() }
        }
        if out.gate.isEmpty {
            // بلا عنوان: الرقم القصير الوحيد في السطر بعد حذف الساعات ورقم الرحلة
            let rest = text.uppercased().replacing(hour, with: " ").replacing(number, with: " ").split(whereSeparator: \.isWhitespace).map(String.init).filter { $0.contains(#/^[A-Z]?[0-9]{1,2}[A-Z]?$/#) }
            if rest.count == 1 { out.gate = rest[0] }
        }
        return out.isEmpty ? nil : out
    }

    // MARK: السطر نفسه

    private static func read(_ raw: String, _ go: Date, _ f: Flight, _ day: DateComponents? = nil) -> (Row, TimeInterval)? {
        let text = latin(raw)
        let low = text.folding(options: .diacriticInsensitive, locale: nil).lowercased()
        var r = Row()
        r.said = said(low)
        if let m = low.firstMatch(of: #/\b(?:gate|porte|porta|uscita|cancello|tor|puerta|بوابة|البوابة)[\s:°n.]*([a-z]?[0-9]{1,3}[a-z]?)\b/#) { r.gate = m.1.uppercased() }
        if r.said == .desk, let m = low.firstMatch(of: #/check.?in(?:\s*(?:counters?|desks?|banchi|banco|open|aperto))*[\s:]*([a-z])?\s?([0-9]{1,3})(?:\s*(?:-|–|→|>|\/|to|a)\s*[a-z]?([0-9]{1,3}))?\b/#) {
            r.desks = (m.1 ?? "").uppercased() + String(m.2) + (m.3.map { "-" + $0 } ?? "")
        }
        // الأولى موعد الرحلة، والأخيرة الموعد المتوقع أو وقت الإقلاع الفعلي
        let zone = f.start?.tz ?? .current
        let hm = text.matches(of: hour).compactMap { m in Int(m.1).flatMap { h in Int(m.2).map { (h, $0) } } }
        guard let h = hm.first else { return r.isEmpty ? nil : (r, .infinity) }
        let first = near(h.0, h.1, go, zone, day), times = [first] + hm.dropFirst().map { near($0.0, $0.1, first, zone, nil) }
        r.time = times.last
        return (r, abs(first.timeIntervalSince(go)))
    }

    private static func latin(_ s: String) -> String { String(s.map { c in c.isASCII ? c : c.wholeNumberValue.map { Character(String($0)) } ?? c }) }

    /// الساعة نفسها في اليوم المكتوب فوق السطر، وإلا ففي أقرب يوم إلى موعدنا
    private static func near(_ h: Int, _ m: Int, _ go: Date, _ zone: TimeZone, _ day: DateComponents?) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        if let day, let t = c.date(from: DateComponents(year: day.year ?? c.component(.year, from: go), month: day.month, day: day.day, hour: h, minute: m)) { return t }
        let d = c.date(bySettingHour: h, minute: m, second: 0, of: go) ?? go
        return [-86400.0, 0, 86400].map { d.addingTimeInterval($0) }.min { abs($0.timeIntervalSince(go)) < abs($1.timeIntervalSince(go)) }!
    }

    /// حالة الرحلة بلغات المطارات القريبة
    private static func said(_ s: String) -> Said? {
        func any(_ l: [String]) -> Bool { l.contains(where: s.contains) }
        if any(["cancel", "annull", "annule", "gestrichen", "الغيت", "ملغاة", "ملغية"]) { return .off }
        if any(["departed", "partito", "partita", "decollato", "decolle", "airborne", "took off", "gestartet", "اقلعت", "غادرت"]) { return .left }
        if any(["last call", "final call", "ultima chiamata", "dernier appel", "letzter aufruf", "النداء الاخير"]) { return .last }
        if any(["gate closed", "gate chiuso", "imbarco chiuso", "chiuso", "porte fermee", "embarquement termine", "geschlossen", "اغلقت البوابة"]), !any(["check-in closed", "check-in chiuso", "check in closed", "check in chiuso"]) { return .closed }
        if s.contains(#/\bboarding(?! ?(?:gate|time|pass|card))|\bimbarco(?! ?(?:[a-z]?[0-9]|chiuso))|\bembarquement(?! ?(?:porte|termine))|الصعود جار|بدا الصعود/#) { return .boarding }
        if any(["go to gate", "gate open", "proceed to gate", "vai al gate", "gate aperto", "allez porte", "zum gate", "توجه الى البوابة"]) { return .gate }
        if any(["check-in", "check in", "accettazione", "enregistrement", "التسجيل"]) { return .desk }
        return nil
    }
}
