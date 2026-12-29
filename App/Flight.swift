import Foundation

struct Flight: Codable, Hashable {
    var from = ""               // رمز المطار بثلاثة حروف، مثل TUN
    var to = ""
    var number = ""             // مثل BJ 123
    var depart: Date?
    var arrive: Date?
    var boarding: Date?
    var gate = ""
    var seat = ""

    var start: Airport? { Airports.get(from) }
    var end: Airport? { Airports.get(to) }
    var airline: String { rail ? RailText.service(number) : Airlines.name(number) }
    var fromCity: String { start?.city ?? from }
    var toCity: String { end?.city ?? to }
    var isEmpty: Bool { from.isEmpty && to.isEmpty && number.isEmpty && depart == nil }
    /// قطار لا طائرة: محطتان بدل مطارين
    var rail: Bool { from.hasPrefix(Stations.mark) }
    /// الطريق بين المدينتين في السماء
    var way: Airway? { start.flatMap { a in end.flatMap { b in Airway(.init(lat: a.lat, lon: a.lon), .init(lat: b.lat, lon: b.lon)) } } }

    /// وصل، أو مرّ على إقلاعه يوم إذا لم نعرف وقت الوصول
    var over: Bool { (arrive ?? depart?.addingTimeInterval(86400)).map { $0 < Date() } ?? false }

    /// أين الطائرة الآن بين المدينتين. فارغ قبل الإقلاع
    func progress(_ now: Date = Date()) -> Double? {
        guard let d = depart, now >= d else { return nil }
        guard let a = arrive, a > d else { return nil }
        return min(1, now.timeIntervalSince(d) / a.timeIntervalSince(d))
    }

    /// «بعد 19 يومًا»، «بعد 3 ساعات»، «في الجو»
    func status(_ now: Date = Date()) -> String? {
        guard let d = depart else { return nil }
        if let p = progress(now) { return p >= 1 ? L("انتهت الرحلة") : rail ? L("في الطريق") : L("في الجو") }
        if now >= d { return over ? L("انتهت الرحلة") : rail ? L("انطلق القطار") : L("أقلعت") }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = start?.tz ?? .current
        let days = c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: d)).day ?? 0
        if days > 1 { return L("باقي %@", spanText(days: days)) }
        let m = Int(d.timeIntervalSince(now) / 60)
        if m >= 60 { let h = hoursText(m / 60); return days == 1 ? L("غدًا، بعد %@", h) : L("اليوم، بعد %@", h) }
        return rail ? L("ينطلق بعد %@ دقيقة", digits(max(1, m))) : L("تقلع بعد %@ دقيقة", digits(max(1, m)))
    }
}

struct Airport: Hashable {
    let code: String
    let lat: Double
    let lon: Double
    let tz: TimeZone
    let home: String            // كما كتبناه: العربي للمعروف، واللاتيني لغيره
    let latin: String?
    var city: String { Lingo.arabic ? home : latin ?? home }
    /// مكتوبة بالعربية عندنا، فهي من المطارات التي نثق أن رمزها ليس كلمة عادية
    var known: Bool { home.unicodeScalars.contains { (0x0600...0x06FF).contains(Int($0.value)) } }
}

enum Airports {
    private static let table: (tz: [TimeZone], rows: [String: [Any]]) = {
        guard let u = Bundle.main.url(forResource: "airports", withExtension: "json"), let d = try? Data(contentsOf: u),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let z = j["tz"] as? [String], let a = j["a"] as? [String: [Any]] else { return ([], [:]) }
        return (z.map { TimeZone(identifier: $0) ?? .gmt }, a)
    }()
    static func get(_ code: String) -> Airport? {
        if code.hasPrefix(Stations.mark) { return Stations.get(code) }
        guard code.count == 3, let r = table.rows[code.uppercased()], r.count >= 4,
              let lat = r[0] as? Double, let lon = r[1] as? Double, let t = r[2] as? Int, let c = r[3] as? String else { return nil }
        return Airport(code: code.uppercased(), lat: lat, lon: lon, tz: table.tz[t], home: c, latin: r.count > 4 ? r[4] as? String : nil)
    }
    static var everywhere: [Airport] { table.rows.keys.compactMap(get) }
    static func search(_ q: String) -> [Airport] {
        let q = q.trimmingCharacters(in: .whitespaces)
        let all = table.rows.keys.compactMap(get)
        if q.isEmpty { return all.filter(\.known).sorted { $0.city < $1.city } }
        let f = Find.fold(q)
        return Array(all.filter { $0.code.lowercased().hasPrefix(f) || Find.fold($0.home).contains(f) || Find.fold($0.city).contains(f) }
            .sorted { ($0.known ? 0 : 1, $0.city) < ($1.known ? 0 : 1, $1.city) }.prefix(60))
    }
}

enum Airlines {
    private static let names = [
        "BJ": "نوفلير", "TU": "الخطوط التونسية", "UG": "تونس إكسبرس", "AH": "الجوية الجزائرية", "SF": "طاسيلي", "AT": "الملكية المغربية", "3O": "العربية للطيران", "LN": "الليبية",
        "AZ": "إيتا", "NO": "نيوس", "FR": "رايان إير", "RK": "رايان إير", "U2": "إيزي جت", "EC": "إيزي جت", "DS": "إيزي جت", "W6": "ويز إير", "W4": "ويز إير", "W9": "ويز إير", "VY": "فويلينغ", "V7": "فولوتيا",
        "AF": "الخطوط الفرنسية", "TO": "ترانسافيا", "HV": "ترانسافيا", "SS": "كورسير", "LH": "لوفتهانزا", "EN": "دولوميتي", "EW": "يورو وينغز", "DE": "كوندور", "X3": "توي", "OS": "الخطوط النمساوية", "LX": "الخطوط السويسرية", "WK": "إديلفايس",
        "KL": "الخطوط الهولندية", "SN": "بروكسل", "LG": "لوكس إير", "BA": "الخطوط البريطانية", "EI": "إير لينغوس", "IB": "إيبيريا", "UX": "إير أوروبا", "TP": "الخطوط البرتغالية", "SK": "ساس", "DY": "نورويجيان", "AY": "فين إير", "LO": "الخطوط البولندية",
        "A3": "إيجه", "KM": "مالطا", "JU": "إير صربيا", "RO": "تاروم", "TK": "الخطوط التركية", "PC": "بيغاسوس", "XQ": "صن إكسبرس", "MS": "مصر للطيران", "RJ": "الملكية الأردنية", "ME": "طيران الشرق الأوسط",
        "SV": "السعودية", "XY": "طيران ناس", "F3": "طيران أديل", "EK": "طيران الإمارات", "FZ": "فلاي دبي", "EY": "الاتحاد", "G9": "العربية للطيران", "QR": "القطرية", "KU": "الكويتية", "GF": "طيران الخليج", "WY": "الطيران العُماني",
        "ET": "الإثيوبية", "DL": "دلتا", "UA": "يونايتد", "AA": "أمريكان", "AC": "طيران كندا"
    ]
    private static let latin = [
        "BJ": "Nouvelair", "TU": "Tunisair", "UG": "Tunisair Express", "AH": "Air Algérie", "SF": "Tassili Airlines", "AT": "Royal Air Maroc", "3O": "Air Arabia Maroc", "LN": "Libyan Airlines",
        "AZ": "ITA Airways", "NO": "Neos", "FR": "Ryanair", "RK": "Ryanair", "U2": "easyJet", "EC": "easyJet", "DS": "easyJet", "W6": "Wizz Air", "W4": "Wizz Air", "W9": "Wizz Air", "VY": "Vueling", "V7": "Volotea",
        "AF": "Air France", "TO": "Transavia", "HV": "Transavia", "SS": "Corsair", "LH": "Lufthansa", "EN": "Air Dolomiti", "EW": "Eurowings", "DE": "Condor", "X3": "TUI fly", "OS": "Austrian Airlines", "LX": "SWISS", "WK": "Edelweiss",
        "KL": "KLM", "SN": "Brussels Airlines", "LG": "Luxair", "BA": "British Airways", "EI": "Aer Lingus", "IB": "Iberia", "UX": "Air Europa", "TP": "TAP Air Portugal", "SK": "SAS", "DY": "Norwegian", "AY": "Finnair", "LO": "LOT",
        "A3": "Aegean", "KM": "KM Malta Airlines", "JU": "Air Serbia", "RO": "TAROM", "TK": "Turkish Airlines", "PC": "Pegasus", "XQ": "SunExpress", "MS": "EgyptAir", "RJ": "Royal Jordanian", "ME": "Middle East Airlines",
        "SV": "Saudia", "XY": "flynas", "F3": "flyadeal", "EK": "Emirates", "FZ": "flydubai", "EY": "Etihad Airways", "G9": "Air Arabia", "QR": "Qatar Airways", "KU": "Kuwait Airways", "GF": "Gulf Air", "WY": "Oman Air",
        "ET": "Ethiopian Airlines", "DL": "Delta", "UA": "United", "AA": "American Airlines", "AC": "Air Canada"
    ]
    static func name(_ number: String) -> String { (Lingo.arabic ? names : latin)[String(number.prefix(2)).uppercased()] ?? "" }
    static func has(_ code: String) -> Bool { names[code] != nil }
}

// MARK: قراءة التذكرة

/// رمز بطاقة الصعود الموحّد بين شركات الطيران
enum BoardingCode {
    struct Read: Equatable { var flights: [Flight]; var holder: String; var booking: String }

    static func parse(_ s: String, now: Date = Date()) -> Read? {
        let c = Array(s)
        guard c.count >= 58, c[0] == "M", let legs = c[1].wholeNumberValue, (1...4).contains(legs) else { return nil }
        func t(_ a: Int, _ n: Int) -> String { a + n <= c.count ? String(c[a..<(a + n)]).trimmingCharacters(in: .whitespaces) : "" }
        var out = Read(flights: [], holder: person(t(2, 20)), booking: t(23, 7))
        var at = 30                                     // بعد الاسم ورقم الحجز
        for i in 0..<legs {
            let from = t(at, 3), to = t(at + 3, 3), air = t(at + 6, 3), no = t(at + 9, 5), day = Int(t(at + 14, 3))
            guard Airports.get(from) != nil, Airports.get(to) != nil else { break }
            var f = Flight(from: from, to: to, number: air + " " + String(no.drop { $0 == "0" }))
            f.seat = String(t(at + 18, 4).drop { $0 == "0" })
            if let day, (1...366).contains(day) { f.depart = date(day, now, f.start?.tz) }
            out.flights.append(f)
            guard i + 1 < legs, let extra = Int(t(at + 28, 2), radix: 16) else { break }
            at += 30 + extra + 7                        // ما أضافته الشركة، ثم رقم حجز الرحلة التالية
        }
        return out.flights.isEmpty ? nil : out
    }

    /// رقم اليوم في السنة، والسنة هي الأقرب إلى اليوم. الساعة غير موجودة في الرمز
    private static func date(_ n: Int, _ now: Date, _ tz: TimeZone?) -> Date? {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz ?? .gmt
        let y = c.component(.year, from: now)
        return [y - 1, y, y + 1].compactMap { c.date(from: DateComponents(year: $0, month: 1, day: n, hour: 0)) }
            .min { abs($0.timeIntervalSince(now)) < abs($1.timeIntervalSince(now)) }
    }

    /// ERIKSSON/ANNA MRS ← Anna Eriksson
    static func person(_ s: String) -> String {
        let p = s.split(separator: "/", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        guard p.count == 2 else { return s.capitalized }
        let first = p[1].replacing(#/\s?(MR|MRS|MS|MISS|MSTR|MME|MLLE)$/#, with: "")
        return (first + " " + p[0]).capitalized
    }
}

/// نص التذكرة أو رسالة الحجز، سطرًا سطرًا من اليسار إلى اليمين
enum TicketText {
    struct Read: Equatable { var flights: [Flight] = []; var holder = ""; var booking = "" }
    private struct Clock { var h: Int; var m: Int; var arabic: Bool }
    private struct Row { var codes: [String] = []; var strong: [String] = []; var clocks: [Clock] = []; var days: [DateComponents] = []; var numbers: [String] = [] }

    static func parse(_ raw: [String], now: Date = Date()) -> Read {
        let rows = raw.map { String($0.map { c in c.wholeNumberValue.map { Character(String($0)) } ?? c }) }
        let seen = rows.map(look)
        var out = Read()
        out.booking = booking(rows)
        out.holder = holder(rows)

        // كل رحلة تبدأ من مطارين: في السطر نفسه، أو متتاليين
        var pairs: [(String, String, Int, Int)] = []
        var open: (String, Int)?
        for (i, r) in seen.enumerated() {
            let l = r.codes.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            if l.count >= 2 { pairs.append((l[0], l[1], i, i)); open = nil }
            else if let c = r.strong.first ?? (l.count == 1 && rows[i].count < 28 ? l[0] : nil) {
                if let o = open, o.0 != c, i - o.1 <= 9 { pairs.append((o.0, c, o.1, i)); open = nil }
                else if let o = open, o.0 == c, i - o.1 <= 4 { continue }      // المطار نفسه مرتين: رمزه ثم اسمه
                else if pairs.last.map({ ($0.0 != c && $0.1 != c) || i - $0.3 > 6 }) ?? true { open = (c, i) }
            }
        }
        let numbers = seen.enumerated().flatMap { i, r in r.numbers.map { (i, $0) } }
        for (k, p) in pairs.enumerated() {
            let low = k == 0 ? 0 : pairs[k - 1].3 + 1, high = k + 1 < pairs.count ? pairs[k + 1].2 - 1 : rows.count - 1
            var f = Flight(from: p.0, to: p.1)
            f.number = numbers.filter { $0.0 >= p.2 - 6 && $0.0 <= high }.min { abs($0.0 - p.3) < abs($1.0 - p.3) }?.1
                ?? numbers.min { abs($0.0 - p.3) < abs($1.0 - p.3) }?.1 ?? ""
            let near = seen.indices.flatMap { i in seen[i].days.map { (i, $0) } }.min { abs($0.0 - p.2) < abs($1.0 - p.2) }?.1
            // الوقتان: في سطر واحد قريب من المطارين، أو كل وقت بجانب مطاره
            var two: [Clock] = []
            if let i = (max(low, p.2 - 2)...max(p.2 - 2, min(high, p.3 + 5))).filter({ seen.indices.contains($0) && seen[$0].clocks.count >= 2 })
                .min(by: { ($0 < p.2 ? 2 * (p.2 - $0) : $0 - p.3) < ($1 < p.2 ? 2 * (p.2 - $1) : $1 - p.3) }) { two = Array(seen[i].clocks.prefix(2)) }
            else { two = (p.2...max(p.2, min(high, p.3 + 4))).filter(seen.indices.contains).flatMap { seen[$0].clocks }.prefix(2).map { $0 } }
            if let d = near.flatMap({ Days.year($0, now) }) {
                f.depart = two.first.flatMap { at(d, $0, f.start?.tz) } ?? at(d, Clock(h: 0, m: 0, arabic: false), f.start?.tz)
                f.arrive = two.count > 1 ? at(d, two[1], f.end?.tz) : nil
                // شاشة عربية تُقرأ من اليمين، فينعكس الترتيب
                if two.count > 1, two.contains(where: \.arabic), let a = f.arrive, let b = f.depart, a < b {
                    swap(&f.from, &f.to)
                    f.depart = at(d, two[1], f.start?.tz)
                    f.arrive = at(d, two[0], f.end?.tz)
                }
                if let a = f.arrive, let b = f.depart, a <= b { f.arrive = a.addingTimeInterval(86400) }
            }
            if !out.flights.contains(where: { $0.from == f.from && $0.to == f.to && ($0.depart == f.depart || f.depart == nil) }) { out.flights.append(f) }
        }
        // المقعد والبوابة ووقت الصعود، إذا كُتبت بجانب اسمها
        if out.flights.count == 1 {
            let all = rows.joined(separator: "\n")
            if let m = all.firstMatch(of: #/(?:seat|si[eè]ge|posto|sitz|المقعد)[\s:]*(\d{1,2}[A-K])\b/#.ignoresCase()) { out.flights[0].seat = String(m.1).uppercased() }
            if let m = all.firstMatch(of: #/(?:gate|porte|uscita|البوابة)[\s:]*([A-Z]?\d{1,3}[A-Z]?)\b/#.ignoresCase()) { out.flights[0].gate = String(m.1).uppercased() }
            if let m = all.firstMatch(of: #/(?:boarding(?: time)?|embarquement|imbarco|الصعود)[\s:]*(\d{1,2})[:hH](\d{2})/#.ignoresCase()), let d = out.flights[0].depart {
                var c = Calendar(identifier: .gregorian)
                c.timeZone = out.flights[0].start?.tz ?? .current
                if let b = c.date(bySettingHour: Int(m.1)!, minute: Int(m.2)!, second: 0, of: d), b < d, d.timeIntervalSince(b) < 3 * 3600 { out.flights[0].boarding = b }
            }
        }
        // بلا رقم رحلة ولا وقت، فهي غالبًا ليست تذكرة
        if out.flights.allSatisfy({ $0.number.isEmpty }) { out.flights = [] }
        return out
    }

    private static func look(_ s: String) -> Row {
        var r = Row()
        r.strong = s.matches(of: #/\(([A-Z]{3})\)/#).map { String($0.1) }.filter { Airports.get($0) != nil }
        r.codes = s.matches(of: #/\b[A-Z]{3}\b/#).map { String($0.0) }.filter { Airports.get($0)?.known == true || r.strong.contains($0) }
        for m in s.matches(of: #/\b(\d{1,2})[:hH](\d{2})\b\s?(AM|PM|am|pm|ص|م(?!\p{L}))?/#) {
            guard var h = Int(m.1), let mi = Int(m.2), h < 24, mi < 60 else { continue }
            let mark = m.3.map(String.init)?.lowercased() ?? ""
            if ["pm", "م"].contains(mark), h < 12 { h += 12 }
            if ["am", "ص"].contains(mark), h == 12 { h = 0 }
            r.clocks.append(Clock(h: h, m: mi, arabic: ["ص", "م"].contains(mark)))
        }
        for m in s.matches(of: #/\b([A-Z]{2}|[A-Z]\d|\d[A-Z])\s?-?(\d{2,4})\b/#) where Airlines.has(String(m.1)) { r.numbers.append("\(m.1) \(m.2)") }
        r.days = Days.find(s)
        return r
    }
    private static func at(_ d: DateComponents, _ t: Clock, _ tz: TimeZone?) -> Date? {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz ?? .current
        return c.date(from: DateComponents(year: d.year, month: d.month, day: d.day, hour: t.h, minute: t.m))
    }

    static func booking(_ rows: [String]) -> String {
        let label = #/pnr|reservation|réservation|booking|prenotazione|buchung|confirmation|record locator|تأكيد|رقم الحجز/#.ignoresCase()
        for (i, r) in rows.enumerated() where r.firstMatch(of: label) != nil {
            for s in [r, i + 1 < rows.count ? rows[i + 1] : ""] {
                let l = s.matches(of: #/\b[A-Z0-9]{5,7}\b/#).map { String($0.0) }.filter { v in
                    v.contains(where: \.isLetter) && !(Airlines.has(String(v.prefix(2))) && v.dropFirst(2).allSatisfy(\.isNumber))
                }
                if let v = l.first(where: { $0.contains(where: \.isNumber) }) { return v }
                // ستة حروف بلا أرقام: فقط إذا جاءت بعد النقطتين
                if let m = s.firstMatch(of: #/:\s*([A-Z]{6})\b/#) { return String(m.1) }
            }
        }
        return ""
    }
    static func holder(_ rows: [String]) -> String {
        for r in rows {
            if let m = r.firstMatch(of: #/\b(?:MR|MRS|MS|MISS|MSTR|MME|MLLE|SIG|HERR|FRAU|Mr|Mrs|Ms|Mme|Sig)\.?\s+([A-Z][A-Z'\-]+(?:\s[A-Z][A-Z'\-]+){1,4})\s*$/#) { return String(m.1).capitalized }
            if let m = r.firstMatch(of: #/\b[A-Z][A-Z' \-]{1,24}\/[A-Z][A-Z' \-]{1,30}/#) { return BoardingCode.person(String(m.0)) }
        }
        // «Dear Anna Rossi,» في أول الرسالة
        let no: Set = ["customer", "client", "cliente", "guest", "passenger", "passeggero", "passager", "traveler", "traveller", "viaggiatore", "sir", "madam", "member", "user", "utente", "ospite", "عميلنا", "زبون"]
        for r in rows.prefix(25) {
            guard let m = r.firstMatch(of: #/^(?:Dear|Gentile|Caro|Cara|Bonjour|Cher|Ch[eè]re|Hello|Hi|Ciao|Hallo|عزيزي|عزيزتي|مرحبًا|مرحبا)\s+(?:(?:Mr|Mrs|Ms|Sig|Mme|M)\.?\s+)?(\p{L}[\p{L}'\-]+(?:\s+\p{L}[\p{L}'\-]+){1,4})\s*[,!:]?$/#.ignoresCase()) else { continue }
            let w = m.1.split(separator: " ").map(String.init)
            if !w.contains(where: { no.contains($0.lowercased()) }) { let s = w.joined(separator: " "); return s == s.uppercased() ? s.capitalized : s }
        }
        return ""
    }
}
