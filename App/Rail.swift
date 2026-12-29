import Foundation
import MapKit

/// قطار أو حافلة: من محطة إلى محطة. تذكرته تُعرض كتذكرة الطائرة، وتُربط بها إذا كانتا في السفرة نفسها
struct Rail: Codable, Hashable {
    var from = ""               // رمز المحطة عندنا، ويبدأ بعلامة المحطات
    var to = ""
    var number = ""             // مثل EC 85
    var depart: Date?
    var arrive: Date?
    var coach = ""
    var seat = ""
    var via: [String] = []      // محطات التبديل كما كُتبت
    var bus = false

    var start: Airport? { Stations.get(from) }
    var end: Airport? { Stations.get(to) }
    var fromCity: String { start?.city ?? "" }
    var toCity: String { end?.city ?? "" }
    var land: Date? { arrive ?? depart?.addingTimeInterval(3 * 3600) }
    /// بصورة رحلة، فتعمل معها خريطة التذكرة وعدّها كما هي
    var flight: Flight { Flight(from: from, to: to, number: number, depart: depart, arrive: arrive, gate: coach, seat: seat) }
    var name: String { bus ? L("حافلة من %1$@ إلى %2$@", fromCity, toCity) : L("قطار من %1$@ إلى %2$@", fromCity, toCity) }
}

enum Stations {
    static let mark = "S-"

    /// الاسم | باللاتيني | كما يُكتب على التذاكر | خط العرض | خط الطول | المنطقة الزمنية إذا لم تكن إيطاليا
    private static let text = """
    بولزانو|Bolzano|bolzano,bozen|46.4967|11.3585
    ميرانو|Merano|merano,meran|46.6737|11.1497
    مالس|Malles|malles,mals|46.6876|10.5480
    سبوندينيا|Spondigna|spondigna,spondinig|46.6357|10.6080
    سيلاندرو|Silandro|silandro,schlanders|46.6265|10.7740
    لاتشيس|Laces|laces,latsch|46.6190|10.8620
    بريسانوني|Bressanone|bressanone,brixen|46.7100|11.6500
    فورتيتسا|Fortezza|fortezza,franzensfeste|46.7880|11.6100
    برينيرو|Brennero|brennero,brenner|47.0027|11.5055
    ترينتو|Trento|trento,trient|46.0723|11.1197
    روفيريتو|Rovereto|rovereto|45.8910|11.0337
    فيرونا|Verona|verona porta nuova,verona p nuova,verona p n,verona pn,verona|45.4288|10.9823
    بولونيا|Bologna|bologna centrale,bologna c le,bologna c,bologna|44.5058|11.3428
    مودينا|Modena|modena|44.6546|10.9300
    ريجيو إميليا|Reggio Emilia|reggio emilia|44.7247|10.6530
    بارما|Parma|parma|44.8103|10.3283
    بياتشنسا|Piacenza|piacenza|45.0515|9.7058
    فلورنسا|Florence|firenze s m n,firenze santa maria novella,firenze smn,firenze,florence|43.7766|11.2480
    روما|Rome|roma termini,roma tiburtina,roma,rome|41.9010|12.5018
    مطار فيوميتشينو|Fiumicino Airport|fiumicino aeroporto|41.7935|12.2520
    ميلانو|Milan|milano centrale,milano porta garibaldi,milano p garibaldi,milano rogoredo,milano,milan|45.4862|9.2042
    مطار مالبينسا|Malpensa Airport|malpensa aeroporto|45.6270|8.7110
    تورينو|Turin|torino porta nuova,torino porta susa,torino|45.0622|7.6785
    البندقية|Venice|venezia santa lucia,venezia s lucia,venezia mestre,venezia,venice|45.4411|12.3210
    بادوفا|Padua|padova|45.4176|11.8807
    فيتشنزا|Vicenza|vicenza|45.5410|11.5400
    بريشيا|Brescia|brescia|45.5328|10.2130
    بيرغامو|Bergamo|bergamo|45.6904|9.6752
    جنوة|Genoa|genova piazza principe,genova p principe,genova brignole,genova|44.4173|8.9210
    نابولي|Naples|napoli centrale,napoli afragola,napoli|40.8528|14.2723
    ساليرنو|Salerno|salerno|40.6753|14.7726
    باري|Bari|bari centrale,bari|41.1178|16.8699
    أنكونا|Ancona|ancona|43.6076|13.4977
    ريميني|Rimini|rimini|44.0640|12.5740
    بيزا|Pisa|pisa centrale,pisa|43.7083|10.3985
    ليفورنو|Livorno|livorno centrale,livorno|43.5540|10.3350
    تشيفيتافيكيا|Civitavecchia|civitavecchia|42.0890|11.8070
    باليرمو|Palermo|palermo centrale,palermo|38.1097|13.3672
    كاتانيا|Catania|catania centrale,catania|37.5067|15.1000
    تريستي|Trieste|trieste centrale,trieste|45.6577|13.7720
    أوديني|Udine|udine|46.0560|13.2420
    إنسبروك|Innsbruck|innsbruck hbf,innsbruck|47.2632|11.4010|Europe/Vienna
    لانديك|Landeck|landeck zams,landeck|47.1480|10.5660|Europe/Vienna
    سالزبورغ|Salzburg|salzburg hbf,salzburg|47.8130|13.0457|Europe/Vienna
    فيينا|Vienna|wien hbf,wien,vienna|48.1853|16.3761|Europe/Vienna
    ميونخ|Munich|munchen hbf,muenchen hbf,munchen,monaco di baviera,munich|48.1402|11.5586|Europe/Berlin
    زيورخ|Zurich|zurich hb,zurich,zurigo|47.3782|8.5402|Europe/Zurich
    باريس|Paris|paris gare de lyon,paris nord,paris est,paris,parigi|48.8443|2.3744|Europe/Paris
    ليون|Lyon|lyon part dieu,lyon|45.7606|4.8596|Europe/Paris
    مرسيليا|Marseille|marseille st charles,marseille|43.3027|5.3804|Europe/Paris
    محطة تونس|Tunis|gare de tunis,tunis ville,tunis|36.7953|10.1805|Africa/Tunis
    سوسة|Sousse|sousse|35.8290|10.6370|Africa/Tunis
    صفاقس|Sfax|sfax|34.7346|10.7660|Africa/Tunis
    قفصة|Gafsa|gafsa|34.4180|8.7930|Africa/Tunis
    """

    struct Station { let at: Airport; let names: [String] }
    static let all: [Station] = text.split(separator: "\n").compactMap { l in
        let p = l.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        guard p.count >= 5, let la = Double(p[3]), let lo = Double(p[4]) else { return nil }
        let z = TimeZone(identifier: p.count > 5 ? p[5] : "Europe/Rome") ?? .current
        return Station(at: Airport(code: mark + p[1], lat: la, lon: lo, tz: z, home: p[0], latin: p[1]), names: p[2].split(separator: ",").map(String.init) + [plain(p[0])])
    }
    private static let table = Dictionary(uniqueKeysWithValues: all.map { ($0.at.code, $0.at) })

    static func get(_ code: String) -> Airport? {
        if let a = table[code] { return a }
        // محطة ليست في القائمة: الاسم كما كُتب، ومكانها إذا عرفناه
        let p = code.dropFirst(mark.count).split(separator: ";", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        guard code.hasPrefix(mark), p.count == 3, let la = Double(p[0]), let lo = Double(p[1]), !p[2].isEmpty else { return nil }
        return Airport(code: code, lat: la, lon: lo, tz: TimeZone(identifier: "Europe/Rome") ?? .current, home: p[2], latin: p[2])
    }
    static func code(_ name: String, _ lat: Double, _ lon: Double) -> String { "\(mark)\(lat);\(lon);\(name)" }

    /// حروف صغيرة بلا نقاط ولا علامات، وكلمة واحدة بين كل كلمتين
    static func plain(_ s: String) -> String { String(Find.fold(s).map { $0.isLetter || $0.isNumber ? $0 : " " }).split(separator: " ").joined(separator: " ") }

    /// المحطات المكتوبة في سطر، بترتيب كتابتها
    static func find(_ line: String) -> [Airport] {
        let s = " " + plain(line) + " "
        var hits: [(Int, Int, Airport)] = []
        for x in all {
            for n in x.names {
                guard let r = s.range(of: " " + n + " ") else { continue }
                hits.append((s.distance(from: s.startIndex, to: r.lowerBound), n.count, x.at))
                break
            }
        }
        return hits.sorted { $0.0 < $1.0 }.reduce(into: [Airport]()) { l, h in if l.last?.code != h.2.code { l.append(h.2) } }
    }
    static func named(_ s: String) -> Airport? { find(s).first }

    /// محطة ليست في قائمتنا: نسأل خرائط أبل عن مكانها مرة واحدة، ونحفظه مع التذكرة
    static func locate(_ name: String) async -> String? {
        if let a = named(name) { return a.code }
        let q = MKLocalSearch.Request()
        q.naturalLanguageQuery = name + " station"
        q.resultTypes = .pointOfInterest
        q.pointOfInterestFilter = MKPointOfInterestFilter(including: [.publicTransport])
        guard let m = try? await MKLocalSearch(request: q).start().mapItems.first else { return nil }
        let c = m.placemark.coordinate
        return code(name.replacingOccurrences(of: ";", with: " ").trimmingCharacters(in: .whitespaces), c.latitude, c.longitude)
    }
}

/// نص تذكرة القطار أو رسالة حجزها. سطرًا سطرًا، بأي لغة من لغات البلد
enum RailText {
    private struct Clock { var h: Int; var m: Int }

    /// كلمة واحدة من الأولى تكفي، ومن الثانية اثنتان: «قطار» في عنوان فندق لا تجعله تذكرة
    private static let sure = ["treno", "trenitalia", "italo ", "binario", "carrozza", "frecciarossa", "frecciargento", "frecciabianca", "treno regionale", "regionale veloce", "eurocity", "railjet", "nightjet", "flixbus", "قطار من", "رقم القطار"]
    private static let maybe = ["stazione", "regionale", "intercity", "zug", "bahn", "wagen", "train", "gare ", "voiture", "coach", "autobus", "obb", "platz", "قطار", "محطه", "عربه", "حافله"]

    typealias Ticket = (rail: Rail, holder: String, booking: String)

    /// كل التذاكر في رسالة واحدة: مسافران في القطار نفسه، أو ذهاب وعودة. كل تذكرة تبدأ بسطر فيه المحطتان
    static func all(_ raw: [String], now: Date = Date()) -> [Ticket] {
        guard let whole = parse(raw, now: now) else { return [] }
        let heads = raw.indices.filter { Set(Stations.find(raw[$0]).map(\.code)).count >= 2 }
        guard heads.count > 1 else { return [whole] }
        var out: [Ticket] = []
        for (k, i) in heads.enumerated() {
            // رقم القطار وتاريخه قد يُكتبان قبل المحطتين بسطر أو سطرين
            let from = k == 0 ? 0 : max(heads[k - 1] + 1, i - 2), to = k + 1 < heads.count ? max(i + 1, heads[k + 1] - 2) : raw.count
            guard var t = parse(Array(raw[from..<to]), now: now, sure: true), t.rail.depart != nil else { continue }
            if t.holder.isEmpty { t.holder = whole.holder }
            if t.booking.isEmpty { t.booking = whole.booking }
            if out.contains(where: { $0.rail.from == t.rail.from && $0.rail.depart == t.rail.depart && $0.holder == t.holder }) { continue }
            // قطار يكمل القطار الذي قبله: سفرة واحدة فيها تبديل
            if let l = out.last, l.rail.to == t.rail.from, l.holder == t.holder, let a = l.rail.land, let b = t.rail.depart, b > a.addingTimeInterval(-60), b.timeIntervalSince(a) < 4 * 3600 {
                out[out.count - 1].rail.via.append(l.rail.to)
                out[out.count - 1].rail.to = t.rail.to
                out[out.count - 1].rail.arrive = t.rail.arrive
                continue
            }
            out.append(t)
        }
        return out.isEmpty ? [whole] : out
    }

    /// sure: عرفنا من بقية الرسالة أنها تذكرة قطار
    static func parse(_ raw: [String], now: Date = Date(), sure known: Bool = false) -> Ticket? {
        let rows = raw.map { String($0.map { c in c.wholeNumberValue.map { Character(String($0)) } ?? c }) }
        let all = Find.fold(rows.joined(separator: "\n"))
        guard known || sure.contains(where: all.contains) || maybe.filter(all.contains).count >= 2 else { return nil }
        // كلمات المطار وحدها تعني تذكرة طائرة لم نفهمها
        if ["boarding pass", "carta d imbarco", "carte d embarquement"].contains(where: all.contains), !all.contains("carrozza"), !all.contains("treno") { return nil }
        let seen = rows.map(Stations.find), times = rows.map(clocks)

        guard let (a, i, b, j) = pair(rows, seen, times) else { return nil }
        var r = Rail(from: a.code, to: b.code)
        r.bus = !all.contains("treno") && !all.contains("zug") && ["flixbus", "autobus", "حافله"].contains(where: all.contains)
        guard let day = date(rows, i, now) else { return nil }
        let two = hours(times, seen, a, i, b, j)
        guard let go = two.0 else { return nil }
        r.depart = at(day, go, a.tz)
        if let t = two.1 {
            r.arrive = at(day, t, b.tz)
            if let x = r.arrive, let y = r.depart, x <= y { r.arrive = x.addingTimeInterval(86400) }
        }
        r.number = number(rows)
        let text = rows.joined(separator: "\n")
        // «Coach/Seat 10/4D»: العربة والمقعد معًا
        if let m = text.firstMatch(of: #/(?:coach|carrozza|wagen|voiture)\s*\/\s*(?:seat|posto|platz|place)s?[\s:]*(\d{1,3})\s*\/\s*(\d{1,3}\s?[A-Z]?)\b/#.ignoresCase()) {
            r.coach = String(m.1)
            r.seat = m.2.uppercased().replacingOccurrences(of: " ", with: "")
        }
        if r.coach.isEmpty, let m = text.firstMatch(of: #/(?:carrozz[ae]|carr\.|coach(?:es)?|wagen|voiture|عربة|العربة)(?:\s*\/\s*\p{L}+)*[\s:.]*(\d{1,3})\b/#.ignoresCase()) { r.coach = String(m.1) }
        if r.seat.isEmpty, let m = text.firstMatch(of: #/(?:post[oi]|seats?|sitz(?:platz)?|platz|place|si[eè]ge|المقعد|مقعد)(?:\s*\/\s*\p{L}+)*[\s:.]*(\d{1,3}\s?[A-Z]?)\b/#.ignoresCase()) { r.seat = m.1.uppercased().replacingOccurrences(of: " ", with: "") }
        r.via = between(seen, a, b)
        return (r, holder(rows), TicketText.booking(rows))
    }

    /// محطة الذهاب ومحطة الوصول: بجانب كلمتيهما، أو في سطر واحد، أو أول اثنتين
    private static func pair(_ rows: [String], _ seen: [[Airport]], _ times: [[Clock]]) -> (Airport, Int, Airport, Int)? {
        let go = #/partenza|departure|from|abfahrt|^\s*von\b|^\s*da\b|d[eé]part|^\s*من\b|الانطلاق|المغادرة/#.ignoresCase(), end = #/arrivo|arrival|\bto\b|ankunft|^\s*nach\b|^\s*a\s|arriv[eé]e|^\s*إلى|الوصول/#.ignoresCase()
        for (i, l) in seen.enumerated() where l.count >= 2 && l[0].code != l[1].code { return (l[0], i, l.count > 2 ? l[l.count - 1] : l[1], i) }
        func near(_ rx: some RegexComponent, _ not: String?) -> (Airport, Int)? {
            for (i, r) in rows.enumerated() where r.firstMatch(of: rx) != nil {
                for k in [i, i + 1] where seen.indices.contains(k) { if let s = seen[k].first, s.code != not { return (s, k) } }
            }
            return nil
        }
        if let a = near(go, nil), let b = near(end, a.0.code) { return (a.0, a.1, b.0, b.1) }
        let one = seen.enumerated().flatMap { i, l in l.map { ($0, i) } }
        // آخر محطة بجانبها ساعة هي الوصول، وما بينهما تبديل. عنوان الشركة في آخر الورقة بلا ساعة
        func timed(_ i: Int) -> Bool { [i, i + 1, i - 1].contains { times.indices.contains($0) && !times[$0].isEmpty } }
        guard let a = one.first(where: { timed($0.1) }) ?? one.first, let b = one.last(where: { $0.0.code != a.0.code && timed($0.1) }) ?? one.first(where: { $0.0.code != a.0.code }) else { return nil }
        return (a.0, a.1, b.0, b.1)
    }

    private static func clocks(_ s: String) -> [Clock] {
        s.matches(of: #/\b(\d{1,2})[:.hH](\d{2})\b(?![.\/]\d)/#).compactMap { m in
            // 14.02.2027 تاريخ لا ساعة
            if m.range.lowerBound > s.startIndex, ["/", ".", "€", "-"].contains(s[s.index(before: m.range.lowerBound)]) { return nil }
            // 12.50 يورو سعر لا ساعة
            if m.0.contains("."), s.contains("€") || s.lowercased().contains("eur") { return nil }
            guard let h = Int(m.1), let mi = Int(m.2), h < 24, mi < 60 else { return nil }
            return Clock(h: h, m: mi)
        }
    }
    /// ساعتان في سطر واحد قريب، أو كل ساعة بجانب محطتها
    private static func hours(_ t: [[Clock]], _ seen: [[Airport]], _ a: Airport, _ i: Int, _ b: Airport, _ j: Int) -> (Clock?, Clock?) {
        func own(_ l: [Int], _ other: String) -> Int? { l.first { n in t.indices.contains(n) && t[n].count == 1 && !seen[n].contains { $0.code == other } } }
        if i != j {
            // جدول فيه تبديل: أول ساعة لمحطة الذهاب وآخر ساعة لمحطة الوصول
            let last = seen.indices.last { n in n >= j && seen[n].contains { $0.code == b.code } } ?? j
            if let x = own([i, i + 1, i - 1, i + 2], b.code), let y = own([last, last + 1, last - 1, last + 2], a.code) {
                if x != y { return (t[x][0], t[y][0]) }
                // الساعة مكتوبة فوق محطتها لا تحتها
                if let z = own([i - 1, i - 2], b.code) { return (t[z][0], t[y][0]) }
            }
        }
        let low = max(0, min(i, j) - 2), high = min(t.count - 1, max(i, j) + 8)
        if low <= high, let k = (low...high).filter({ t[$0].count >= 2 }).min(by: { abs($0 - max(i, j)) < abs($1 - max(i, j)) }) { return (t[k].first, t[k].last) }
        // المحطتان في سطر، ثم تفصيل تحتهما
        let later = t.indices.filter { $0 > max(i, j) && !t[$0].isEmpty }
        if let x = later.first { return (t[x].first, later.dropFirst().last(where: { n in seen[n].contains { $0.code == b.code } }).flatMap { t[$0].last } ?? later.dropFirst().first.flatMap { t[$0].first }) }
        let one = (low...max(low, high)).flatMap { t.indices.contains($0) ? t[$0] : [] }
        return (one.first, one.dropFirst().first)
    }
    private static func date(_ rows: [String], _ i: Int, _ now: Date) -> DateComponents? {
        // تاريخ الشراء قد يُكتب قبل تاريخ السفر، والسفر هو الأبعد
        let l: [(Int, DateComponents)] = rows.enumerated().flatMap { n, r in Days.find(r).compactMap { Days.year($0, now) }.map { (n, $0) } }
        let c = Calendar(identifier: .gregorian), today = c.startOfDay(for: now)
        let next = l.filter { c.date(from: $0.1).map { $0 >= today } ?? false }
        return (next.isEmpty ? l : next).min { abs($0.0 - i) < abs($1.0 - i) }?.1
    }
    private static func at(_ d: DateComponents, _ t: Clock, _ z: TimeZone) -> Date? {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = z
        return c.date(from: DateComponents(year: d.year, month: d.month, day: d.day, hour: t.h, minute: t.m))
    }

    private static let kinds: [(String, String)] = [("frecciarossa", "FR"), ("frecciargento", "FA"), ("frecciabianca", "FB"), ("intercity notte", "ICN"), ("intercity", "IC"), ("eurocity", "EC"), ("euronight", "EN"), ("nightjet", "NJ"), ("railjet xpress", "RJX"), ("railjet", "RJ"), ("regionale veloce", "RV"), ("regionale", "R"), ("italo", "ITALO")]
    private static func number(_ rows: [String]) -> String {
        for r in rows {
            let f = Find.fold(r)
            for (w, s) in kinds where f.contains(w) {
                if let m = f.firstMatch(of: try! Regex(w + #"[^0-9\n]{0,12}([0-9]{2,5})\b"#)), let n = m.output[1].substring { return s + " " + n }
            }
        }
        for r in rows {
            if let m = r.firstMatch(of: #/\b(FR|FA|FB|ICN|IC|EC|EN|NJ|RJX|RJ|RV|REG|RE|ES|AV)\s?-?(\d{2,5})\b/#) { return "\(m.1) \(m.2)" }
            if let m = r.firstMatch(of: #/(?:treno|train|zug|القطار|قطار)(?:\s*\/\s*\p{L}+)*[\s:.nN°rR]*(\d{2,5})\b/#.ignoresCase()) { return String(m.1) }
        }
        return ""
    }
    static func service(_ n: String) -> String {
        let l = ["FR": "Frecciarossa", "FA": "Frecciargento", "FB": "Frecciabianca", "IC": "Intercity", "ICN": "Intercity Notte", "EC": "Eurocity", "EN": "Euronight", "NJ": "Nightjet", "RJ": "Railjet", "RJX": "Railjet", "RV": "Regionale Veloce", "R": "Regionale", "REG": "Regionale", "ITALO": "Italo"]
        return n.split(separator: " ").first.flatMap { l[String($0)] } ?? ""
    }
    /// محطات بين الاثنتين تتكرر: وصول ثم انطلاق، فهناك التبديل
    private static func between(_ seen: [[Airport]], _ a: Airport, _ b: Airport) -> [String] {
        var n: [String: Int] = [:], order: [String] = []
        for s in seen.flatMap({ $0 }) where s.code != a.code && s.code != b.code { if n[s.code] == nil { order.append(s.code) }; n[s.code, default: 0] += 1 }
        return order.filter { n[$0]! >= 2 }
    }
    private static func holder(_ rows: [String]) -> String {
        for (i, r) in rows.enumerated() {
            guard let m = r.firstMatch(of: #/(?:nome passeggero|passeggero|passenger(?: name)?|reisender?|passager|المسافر)(?:\s*\([^)]*\))?(?:\s*\/\s*\p{L}[\p{L} ]*)?[\s:]*(.*)$/#.ignoresCase()) else { continue }
            for s in [String(m.1), i + 1 < rows.count ? rows[i + 1] : ""] {
                let w = s.trimmingCharacters(in: .whitespaces)
                if w.wholeMatch(of: #/\p{L}[\p{L}'\-]+(?:\s+\p{L}[\p{L}'\-]+){1,4}/#) != nil, Stations.find(w).isEmpty { return w == w.uppercased() ? w.capitalized : w }
            }
        }
        return TicketText.holder(rows)
    }
}

extension Trips {
    /// القطار الذي يوصلك إلى هذه الرحلة: يصل قبل إقلاعها بأقل من يوم. الأقرب إليها أولى
    /// who: صاحب تذكرة الطائرة، فنأخذ قطاره هو لا قطار من معه
    static func feeder(_ f: Flight, _ docs: [Doc], not apart: [UUID] = [], who: String = "") -> Doc? {
        guard let go = f.depart, !f.rail else { return nil }
        return own(who, docs, docs.filter { d in
            guard let r = d.rail, !apart.contains(d.id), let t = r.depart, let end = r.land, t < go, end <= go, go.timeIntervalSince(end) < 24 * 3600 else { return false }
            // قطار ينتهي بعيدًا عن المطار ليس له
            guard let a = r.end, let p = f.start else { return true }
            return Airway.km(.init(lat: a.lat, lon: a.lon), .init(lat: p.lat, lon: p.lon)) < 90
        }).max { ($0.rail?.land ?? .distantPast) < ($1.rail?.land ?? .distantPast) }
    }
    /// وقطار بعد الوصول، بالطريقة نفسها
    static func onward(_ f: Flight, _ docs: [Doc], not apart: [UUID] = [], who: String = "") -> Doc? {
        guard let end = f.arrive ?? f.depart, !f.rail else { return nil }
        return own(who, docs, docs.filter { d in
            guard let r = d.rail, !apart.contains(d.id), let t = r.depart, t >= end, t.timeIntervalSince(end) < 24 * 3600 else { return false }
            guard let a = r.start, let p = f.end else { return true }
            return Airway.km(.init(lat: a.lat, lon: a.lon), .init(lat: p.lat, lon: p.lon)) < 90
        }).min { ($0.rail?.depart ?? .distantFuture) < ($1.rail?.depart ?? .distantFuture) }
    }

    /// ما يخص هذا المسافر من القائمة. الاسم الأقرب أولًا، ثم تذكرة بلا اسم إذا كانت وحدها. وتذكرة غيره لا تُربط به أبدًا
    private static func own(_ who: String, _ docs: [Doc], _ l: [Doc]) -> [Doc] {
        let name = who.isEmpty ? People.me(docs) : who, s = l.map { ($0, People.score($0.holder, name)) }, best = s.compactMap(\.1).max() ?? 0
        if best > 0 { return s.filter { $0.1 == best }.map(\.0) }
        let open = s.filter { $0.1 == nil }.map(\.0)
        return Set(open.map { Find.fold($0.holder) }).count > 1 ? [] : open
    }
    /// تذكرة لغير صاحب المحفظة: أضفتها أنت، لكنك لست المسافر
    static func other(_ d: Doc, _ docs: [Doc]) -> Bool { People.differ(d.holder, People.me(docs)) }
    /// من معك: تذكرة أخرى للقطار نفسه أو للرحلة نفسها، باسم آخر
    static func mates(_ d: Doc, _ docs: [Doc]) -> [Doc] {
        docs.filter { o in
            guard o.id != d.id, People.differ(o.holder, d.holder) else { return false }
            if let a = d.rail, let b = o.rail { return a.from == b.from && a.to == b.to && a.depart == b.depart }
            return (d.flights ?? []).contains { f in o.flights?.contains { $0.sameTrip(as: f) } ?? false }
        }
    }
    /// جزء هذه الوثيقة نفسها من السفرة: القادم منه، وإلا أوله
    static func own(_ d: Doc, _ l: [Leg]) -> Int { l.firstIndex { $0.doc.id == d.id && !$0.flight.over } ?? l.firstIndex { $0.doc.id == d.id } ?? 0 }
    /// «المقعد 4D» وحده، حيث لا يتسع السطر
    static func chair(_ d: Doc) -> String { let s = d.rail?.seat ?? d.flights?.first { !$0.over }?.seat ?? ""; return s.isEmpty ? "" : L("المقعد %@", ltr(digits(s))) }
    /// «القطار، العربة 10، المقعد 4D»
    static func seat(_ d: Doc) -> String {
        if let r = d.rail { return [r.bus ? L("الحافلة") : L("القطار"), r.coach.isEmpty ? "" : L("العربة %@", ltr(digits(r.coach))), r.seat.isEmpty ? "" : L("المقعد %@", ltr(digits(r.seat)))].filter { !$0.isEmpty }.joined(separator: L("، ")) }
        let s = d.flights?.first { !$0.over }?.seat ?? ""
        return [L("الطائرة"), s.isEmpty ? "" : L("المقعد %@", ltr(digits(s)))].filter { !$0.isEmpty }.joined(separator: L("، "))
    }
    /// ومن معك في كل أجزاء السفرة، كل واحد مرة
    static func crew(_ t: Doc, _ docs: [Doc]) -> [Doc] {
        var out: [Doc] = []
        for d in [t] + legs(t, docs).map(\.doc) { for o in mates(d, docs) where !out.contains(where: { $0.id == o.id || !People.differ($0.holder, o.holder) }) { out.append(o) } }
        return out
    }

    /// جزء من السفرة: وثيقته، ومكانه فيها، ورحلته
    struct Leg: Identifiable, Equatable {
        var doc: Doc
        var n: Int
        var flight: Flight
        var id: String { doc.id.uuidString + "-\(n)" }
    }
    /// السفرة كلها بالترتيب: القطار ثم الطائرة، والعودة مثلها
    static func legs(_ t: Doc, _ docs: [Doc]) -> [Leg] {
        if let r = t.rail { return [Leg(doc: t, n: 0, flight: r.flight)] }
        let l = t.flights ?? [], apart = t.apart ?? []
        var out: [Leg] = [], used: Set<UUID> = []
        for (i, f) in l.enumerated() {
            if let d = feeder(f, docs, not: apart, who: t.holder), used.insert(d.id).inserted, let r = d.rail { out.append(Leg(doc: d, n: 0, flight: r.flight)) }
            out.append(Leg(doc: t, n: i, flight: f))
            if let d = onward(f, docs, not: apart, who: t.holder), used.insert(d.id).inserted, let r = d.rail { out.append(Leg(doc: d, n: 0, flight: r.flight)) }
        }
        return out
    }
    /// الرحلة التي يخدمها هذا القطار
    static func host(_ d: Doc, _ docs: [Doc]) -> (doc: Doc, flight: Flight)? {
        guard d.rail != nil else { return nil }
        for t in docs where t.flights?.isEmpty == false {
            for f in t.flights ?? [] { if feeder(f, docs, not: t.apart ?? [], who: t.holder)?.id == d.id || onward(f, docs, not: t.apart ?? [], who: t.holder)?.id == d.id { return (t, f) } }
        }
        return nil
    }
}

extension Doc {
    /// صورتها الصغيرة في القوائم: القطار قطار، لا طائرة
    var symbol: String { rail.map { $0.bus == true ? "bus.fill" : "tram.fill" } ?? kind.icon }
}
