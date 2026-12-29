import Foundation

/// من رسالة أو صفحة إلى حجوزات. البيانات المخفية أولًا لأنها أدق، ثم النص كما يُرى
enum Booking {
    static func read(_ h: Html, subject: String = "", now: Date = Date()) -> [Reading] {
        if dead(subject, h.lines) { return [] }
        let hidden = join(h.data.flatMap(schema))
        if !hidden.isEmpty { return hidden }
        if let r = text(h.lines, subject: subject, now: now) {
            // رسالة واحدة لمسافرين اثنين، أو للذهاب والعودة
            if r.rail != nil { return RailText.all(h.lines, now: now).map(train) }
            return [r]
        }
        return []
    }

    static func text(_ lines: [String], subject: String = "", now: Date = Date()) -> Reading? {
        let t = TicketText.parse(lines, now: now)
        if !t.flights.isEmpty {
            var r = Reading()
            r.kind = .ticket; r.flights = t.flights; r.holder = t.holder; r.number = t.booking
            return r
        }
        return hotel(lines, subject, now) ?? train(lines, now)
    }
    static func train(_ lines: [String], _ now: Date = Date()) -> Reading? {
        RailText.parse(lines, now: now).map(train)
    }
    private static func train(_ t: RailText.Ticket) -> Reading {
        var r = Reading()
        r.kind = .ticket; r.rail = t.rail; r.holder = t.holder; r.number = t.booking
        return r
    }

    /// حجز لم يكتمل أو أُلغي
    static func dead(_ subject: String, _ lines: [String]) -> Bool {
        let s = Find.fold(subject)
        if ["complete your booking", "cancel", "annul", "stornier", "الغاء", "ملغ", "refund", "rimborso", "rembours"].contains(where: s.contains) { return true }
        let t = Find.fold(lines.prefix(40).joined(separator: " "))
        return ["was not completed", "was not confirmed", "was not finalized", "has been cancelled", "has been canceled", "e stato annullato", "e stata annullata", "e stata cancellata", "a ete annule"].contains(where: t.contains)
            || t.contains(#/reservation reference : \w+ .{0,160}was not/#)
    }

    // MARK: schema.org

    private static func schema(_ d: [String: Any]) -> [Reading] {
        let type = (d["@type"] as? String ?? (d["@type"] as? [String])?.first ?? "").split(separator: "/").last.map(String.init) ?? ""
        guard type.hasSuffix("Reservation") else {
            return (d["mainEntity"] as? [String: Any]).map(schema) ?? []
        }
        if (string(d["reservationStatus"]) ?? "").lowercased().contains("cancel") { return [] }
        var r = Reading()
        r.number = string(d["reservationNumber"]) ?? string(d["reservationId"]) ?? ""
        r.holder = person(d["underName"])
        let f = dict(d["reservationFor"])
        if let c = code(string(d["ticketToken"]) ?? string(dict(d["reservedTicket"])["ticketToken"])) { r.codes = [c] }
        switch type {
        case "FlightReservation":
            var x = Flight(from: airport(f["departureAirport"]), to: airport(f["arrivalAirport"]))
            guard !x.from.isEmpty, !x.to.isEmpty else { return [] }
            let line = dict(f["airline"] ?? f["provider"] ?? f["carrier"])
            let no = (string(f["flightNumber"]) ?? "").replacingOccurrences(of: " ", with: "").uppercased()
            let air = (string(line["iataCode"]) ?? "").uppercased()
            if let m = no.wholeMatch(of: #/([A-Z]{2}|[A-Z]\d|\d[A-Z])(\d{1,4})/#), air.isEmpty || air == m.1 { x.number = "\(m.1) \(m.2)" }
            else { x.number = [air, no].filter { !$0.isEmpty }.joined(separator: " ") }
            x.depart = stamp(f["departureTime"], x.start?.tz)
            x.arrive = stamp(f["arrivalTime"], x.end?.tz)
            x.boarding = stamp(f["boardingTime"], x.start?.tz)
            x.gate = string(f["departureGate"]) ?? ""
            x.seat = string(d["airplaneSeat"]) ?? string(dict(dict(d["reservedTicket"])["ticketedSeat"])["seatNumber"]) ?? ""
            r.kind = .ticket
            r.flights = [x]
        case "LodgingReservation":
            r.kind = .hotel
            r.title = string(f["name"]) ?? ""
            r.place = address(f["address"])
            r.start = stamp(d["checkinTime"] ?? d["checkinDate"] ?? d["checkinDateTime"], nil)
            r.expiry = stamp(d["checkoutTime"] ?? d["checkoutDate"] ?? d["checkoutDateTime"], nil)
            guard r.start != nil || !r.title.isEmpty else { return [] }
        case "TrainReservation", "BusReservation":
            let a = string(dict(f["departureStation"] ?? f["departureBusStop"])["name"]) ?? "", b = string(dict(f["arrivalStation"] ?? f["arrivalBusStop"])["name"]) ?? ""
            guard !a.isEmpty, !b.isEmpty else { return [] }
            r.kind = .ticket
            r.title = type == "TrainReservation" ? L("قطار من %1$@ إلى %2$@", a, b) : L("حافلة من %1$@ إلى %2$@", a, b)
            r.start = stamp(f["departureTime"], nil)
            r.expiry = stamp(f["arrivalTime"], nil)
            if let x = Stations.named(a), let y = Stations.named(b), let go = r.start {
                let t = dict(dict(d["reservedTicket"])["ticketedSeat"]), no = string(f["trainNumber"]) ?? string(f["busNumber"]) ?? "", line = string(f["trainName"]) ?? ""
                r.rail = Rail(from: x.code, to: y.code, number: [line.count < 8 ? line : "", no].filter { !$0.isEmpty }.joined(separator: " "), depart: go, arrive: r.expiry,
                              coach: string(t["seatSection"]) ?? "", seat: string(t["seatNumber"]) ?? "", bus: type == "BusReservation")
                r.title = ""
                r.expiry = nil
            }
        case "EventReservation":
            r.kind = .ticket
            r.title = string(f["name"]) ?? ""
            r.place = [string(dict(f["location"])["name"]) ?? "", address(dict(f["location"])["address"])].filter { !$0.isEmpty }.joined(separator: L("، "))
            r.start = stamp(f["startDate"], nil)
            guard !r.title.isEmpty else { return [] }
        default: return []
        }
        return [r]
    }

    /// رحلات الحجز الواحد للمسافر نفسه في تذكرة واحدة
    private static func join(_ l: [Reading]) -> [Reading] {
        var out: [Reading] = []
        for r in l {
            if r.kind == .ticket, !r.flights.isEmpty, let i = out.firstIndex(where: { !$0.flights.isEmpty && $0.number == r.number && People.same($0.holder, r.holder) }) {
                for f in r.flights where !out[i].flights.contains(where: { $0.from == f.from && $0.to == f.to && $0.depart == f.depart }) { out[i].flights.append(f) }
                out[i].codes += r.codes.filter { !out[i].codes.contains($0) }
            } else if !out.contains(r) { out.append(r) }
        }
        for i in out.indices { out[i].flights.sort { ($0.depart ?? .distantFuture) < ($1.depart ?? .distantFuture) } }
        return out
    }

    private static func dict(_ a: Any?) -> [String: Any] { a as? [String: Any] ?? (a as? [[String: Any]])?.first ?? [:] }
    private static func string(_ a: Any?) -> String? {
        if let s = a as? String { let t = s.trimmingCharacters(in: .whitespacesAndNewlines); return t.isEmpty ? nil : t }
        if let n = a as? NSNumber { return n.stringValue }
        return (a as? [Any])?.first.flatMap(string) ?? (a as? [String: Any]).flatMap { string($0["@value"]) }
    }
    private static func person(_ a: Any?) -> String {
        if let s = a as? String { return tidy(s) }
        let d = dict(a)
        return tidy(string(d["name"]) ?? [string(d["givenName"]), string(d["familyName"])].compactMap { $0 }.joined(separator: " "))
    }
    private static func tidy(_ s: String) -> String { s.contains("/") ? BoardingCode.person(s.uppercased()) : s == s.uppercased() ? s.capitalized : s }
    private static func airport(_ a: Any?) -> String {
        let d = dict(a)
        for s in [string(d["iataCode"]), string(d["name"]), string(a)].compactMap({ $0 }) {
            if Airports.get(s) != nil { return s.uppercased() }
            if let m = s.firstMatch(of: #/\b([A-Z]{3})\b/#), Airports.get(String(m.1)) != nil { return String(m.1) }
        }
        return ""
    }
    private static func address(_ a: Any?) -> String {
        if let s = a as? String { return s }
        let d = dict(a)
        return ["streetAddress", "postalCode", "addressLocality", "addressCountry"].compactMap { string(d[$0]) ?? string(dict(d[$0])["name"]) }.joined(separator: " ")
    }
    private static func code(_ s: String?) -> DocCode? {
        guard let s, let i = s.firstIndex(of: ":") else { return nil }
        let v = String(s[s.index(after: i)...])
        guard !v.isEmpty else { return nil }
        switch s[..<i].lowercased() {
        case "qrcode": return DocCode(shape: .qr, text: v)
        case "azteccode", "aztec": return DocCode(shape: .aztec, text: v)
        case "barcode128", "barcode": return DocCode(shape: .bars, text: v)
        case "pdf417", "barcodepdf417": return DocCode(shape: .pdf417, text: v)
        default: return nil
        }
    }
    /// 2027-02-14T10:20:00+01:00. بلا منطقة زمنية: وقت المطار نفسه
    static func stamp(_ a: Any?, _ tz: TimeZone?) -> Date? {
        guard let s = string(a), let m = s.firstMatch(of: #/^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::\d{2}(?:\.\d+)?)?\s?(Z|[+\-]\d{2}:?\d{2})?)?/#) else { return nil }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz ?? .current
        if let z = m.6 {
            let d = z.filter(\.isNumber)
            c.timeZone = z == "Z" ? .gmt : TimeZone(secondsFromGMT: (z.hasPrefix("-") ? -1 : 1) * ((Int(d.prefix(2)) ?? 0) * 3600 + (Int(d.suffix(2)) ?? 0) * 60)) ?? c.timeZone
        }
        return c.date(from: DateComponents(year: Int(m.1), month: Int(m.2), day: Int(m.3), hour: m.4.flatMap { Int($0) } ?? 12, minute: m.5.flatMap { Int($0) } ?? 0))
    }

    // MARK: فندق من النص

    private static func hotel(_ lines: [String], _ subject: String, _ now: Date) -> Reading? {
        let text = Find.fold(lines.joined(separator: "\n"))
        guard ["booking.com", "hotel", "airbnb", "nott", "night", "nuit", "ubernacht", "فندق", "ليله", "ليال"].contains(where: text.contains) else { return nil }
        let ins = #/check[\s\-]?in|arrivo|arriv[eé]e|anreise|تسجيل الوصول|الوصول/#.ignoresCase(), outs = #/check[\s\-]?out|partenza|d[eé]part\b|abreise|المغادرة/#.ignoresCase()
        func near(_ i: Int, _ k: Int) -> Date? {
            for j in i..<min(lines.count, i + 3) { let l = Days.find(lines[j]).compactMap { Days.noon($0, now) }; if l.count > k { return l[k] }; if let f = l.first, k == 0 { return f } }
            return nil
        }
        var a: Date?, b: Date?, hour: Date?
        for (i, l) in lines.enumerated() {
            let x = l.firstMatch(of: ins) != nil, y = l.firstMatch(of: outs) != nil
            if x, y { a = a ?? near(i, 0); b = b ?? near(i, 1) } else if x { a = a ?? near(i, 0) } else if y { b = b ?? near(i, 0) }
            if x, hour == nil, let d = a, let m = lines[i..<min(lines.count, i + 3)].joined(separator: " ").firstMatch(of: #/\b(\d{1,2})[:.](\d{2})\s?(AM|PM|am|pm)?/#), var h = Int(m.1), h < 24 {
                if m.3?.lowercased() == "pm", h < 12 { h += 12 }
                hour = Calendar(identifier: .gregorian).date(bySettingHour: h, minute: Int(m.2) ?? 0, second: 0, of: d)
            }
        }
        guard let a, let b, b > a, b.timeIntervalSince(a) < 120 * 86400 else { return nil }
        var r = Reading()
        r.kind = .hotel
        r.start = hour ?? a
        r.expiry = b
        let label = #/(?:booking|confirmation|reservation|prenotazione|conferma|r[eé]servation|buchung)[^\d\n]{0,28}?[\s:#]((?=[A-Z.\-]*\d)[A-Z0-9][A-Z0-9.\-]{5,14})\b/#.ignoresCase()
        for l in lines { if let m = l.firstMatch(of: label), m.1.filter(\.isNumber).count >= 4 { r.number = String(m.1).uppercased(); break } }
        if let m = subject.firstMatch(of: #/(?:confirmed at|confirmation for|confermata presso|confermata a|confirm[eé]e [aà]|chez|booking at|في)\s+(.{3,60}?)\s*(?:[!|.]|$)/#.ignoresCase()) { r.title = String(m.1) }
        r.holder = TicketText.holder(lines)
        return r
    }
}

/// الاسم نفسه ولو تغيّر ترتيبه أو حروفه الكبيرة
enum People {
    static func same(_ a: String, _ b: String) -> Bool {
        func parts(_ s: String) -> Set<String> { Set(Find.fold(s).split { !$0.isLetter }.map(String.init).filter { $0.count > 1 }) }
        let x = parts(a), y = parts(b)
        if x.isEmpty || y.isEmpty { return true }
        return x.isSubset(of: y) || y.isSubset(of: x) || x.intersection(y).count >= 2
    }
    /// كم يتشابه الاسمان: صفر لشخصين، وأكثر كلما اقتربا. فارغ: لا نعرف، فأحدهما ناقص أو مكتوب بحروف لغة أخرى
    static func score(_ a: String, _ b: String) -> Int? {
        func parts(_ s: String) -> Set<String> { Set(Find.fold(s).split { !$0.isLetter }.map(String.init).filter { $0.count > 1 }) }
        func arabic(_ s: Set<String>) -> Bool { s.contains { $0.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) } } }
        let x = parts(a), y = parts(b)
        guard !x.isEmpty, !y.isEmpty, arabic(x) == arabic(y) else { return nil }
        return same(a, b) ? x.intersection(y).count * 10 - abs(x.count - y.count) + 5 : 0
    }
    static func differ(_ a: String, _ b: String) -> Bool { score(a, b) == 0 }

    /// صاحب المحفظة: الاسم الذي على أكثر وثائقها، والجواز والإقامة والرخصة أثقل من التذاكر
    static func me(_ docs: [Doc]) -> String {
        var h = Hasher()
        for d in docs { h.combine(d.holder); h.combine(d.kind) }
        let key = h.finalize()
        lock.lock(); defer { lock.unlock() }
        if key == kept.key { return kept.name }
        let named = docs.filter { !$0.holder.isEmpty }
        func weight(_ d: Doc) -> Int { [.passport, .residence, .identity, .license].contains(d.kind) ? 4 : d.kind.travels ? 1 : 2 }
        var best = (name: "", sum: 0)
        for d in named {
            let sum = named.reduce(0) { $0 + ((score($1.holder, d.holder) ?? 0) > 0 ? weight($1) : 0) }
            if sum > best.sum { best = (d.holder, sum) }
        }
        kept = (key, best.name)
        return best.name
    }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var kept = (key: 0, name: "")

    /// كل كلمات الاسم موجودة في هذا النص
    static func inside(_ name: String, _ text: String) -> Bool {
        let w = Find.fold(name).split { !$0.isLetter }.map(String.init).filter { $0.count > 1 }, t = Set(Find.fold(text).split { !$0.isLetter }.map(String.init))
        return w.count > 1 && w.allSatisfy(t.contains)
    }
}

extension Doc {
    /// وثيقة جاهزة مما فهمناه
    init(_ r: Reading) {
        self.init(kind: r.kind ?? .other, title: r.title, holder: r.holder, number: r.number, country: r.country, expiry: r.expiry)
        sensitive = r.kind?.sensitive ?? true
        codes = r.codes.isEmpty ? nil : r.codes
        flights = r.flights.isEmpty ? nil : r.flights
        rail = r.rail
        start = r.rail?.depart ?? r.start
        place = r.place.isEmpty ? nil : r.place
    }

    /// التذكرة نفسها أو الحجز نفسه، وصل مرتين
    func same(as o: Doc) -> Bool {
        guard kind == o.kind, id != o.id else { return false }
        if kind == .ticket, let a = flights, let b = o.flights, !a.isEmpty, !b.isEmpty {
            guard a.contains(where: { f in b.contains { $0.sameTrip(as: f) } }), People.same(holder, o.holder) else { return false }
            return number.isEmpty || o.number.isEmpty || number.uppercased() == o.number.uppercased()
        }
        if let a = rail, let b = o.rail { return a.from == b.from && a.to == b.to && a.depart == b.depart && People.same(holder, o.holder) }
        if (rail == nil) != (o.rail == nil) { return false }
        if !number.isEmpty { return number.uppercased() == o.number.uppercased() }
        return kind == .hotel && start != nil && start == o.start
    }

    /// لمن هذا المرفق من بين مسافري الرسالة نفسها: بالاسم، ثم بالمقعد، ثم باسم الملف
    static func owner(of d: Doc, file: String = "", in docs: [Doc]) -> Int? {
        func trip(_ x: Doc) -> Bool {
            if let a = x.rail, let b = d.rail { return a.from == b.from && a.to == b.to && a.depart == b.depart }
            return x.same(as: d)
        }
        let l = docs.indices.filter { trip(docs[$0]) }
        if !d.holder.isEmpty { return l.first { People.same(docs[$0].holder, d.holder) } }
        if l.count < 2 { return l.first }
        if let s = d.rail?.seat, !s.isEmpty, let i = l.first(where: { docs[$0].rail?.seat == s && docs[$0].rail?.coach == d.rail?.coach }) { return i }
        return l.first { People.inside(docs[$0].holder, file) }
    }

    /// بطاقة صعود وصلت بعد التذكرة: فيها رمز أو مقعد أو بوابة ليست في هذه
    func adds(to d: Doc) -> Bool {
        if (codes ?? []).contains(where: { !(d.codes ?? []).contains($0) }) { return true }
        return (flights ?? []).contains { f in d.flights?.contains { $0.sameTrip(as: f) && ((!f.seat.isEmpty && $0.seat.isEmpty) || (!f.gate.isEmpty && $0.gate.isEmpty)) } ?? false }
    }

    /// يأخذ من النسخة الثانية ما ينقص هذه فقط، وما هو أحدث: المقعد والبوابة والرمز
    mutating func absorb(_ o: Doc) {
        if holder.split(separator: " ").count < o.holder.split(separator: " ").count { holder = o.holder }
        if number.isEmpty { number = o.number }
        if title.isEmpty { title = o.title }
        if expiry == nil { expiry = o.expiry }
        if start == nil { start = o.start }
        if let r = o.rail {
            if rail == nil { rail = r }
            if rail?.coach.isEmpty == true { rail?.coach = r.coach }
            if rail?.seat.isEmpty == true { rail?.seat = r.seat }
        }
        if place == nil { place = o.place }
        for f in o.flights ?? [] {
            guard let i = flights?.firstIndex(where: { $0.sameTrip(as: f) }) else { flights = (flights ?? []) + [f]; continue }
            var x = flights![i]
            if !f.gate.isEmpty { x.gate = f.gate }
            if !f.seat.isEmpty { x.seat = f.seat }
            if x.number.isEmpty { x.number = f.number }
            x.boarding = f.boarding ?? x.boarding
            x.arrive = x.arrive ?? f.arrive
            // رمز بطاقة الصعود فيه اليوم بلا ساعة
            if x.depart == nil || (x.midnight && !f.midnight) { x.depart = f.depart ?? x.depart }
            flights![i] = x
        }
        flights?.sort { ($0.depart ?? .distantFuture) < ($1.depart ?? .distantFuture) }
        let new = (o.codes ?? []).filter { !(codes ?? []).contains($0) }
        if !new.isEmpty { codes = (codes ?? []) + new }
    }
}

extension Flight {
    var midnight: Bool {
        guard let depart else { return true }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = start?.tz ?? .current
        return c.component(.hour, from: depart) == 0 && c.component(.minute, from: depart) == 0
    }
    /// المطاران نفساهما في اليوم نفسه بتوقيت مطار الإقلاع. ما لا نعرف تاريخه نقبله
    func sameTrip(as o: Flight) -> Bool {
        guard from == o.from, to == o.to else { return false }
        guard let a = depart, let b = o.depart else { return true }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = start?.tz ?? .current
        return c.isDate(a, inSameDayAs: b)
    }
}
