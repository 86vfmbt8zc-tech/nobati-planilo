import Foundation

/// بطاقة صعود بصيغة محفظة أبل. أدق مصدر: الشركة نفسها تكتب فيها البوابة والمقعد والوقت
enum Pass {
    static func read(_ d: Data) -> Reading? {
        guard let f = Zip.file("pass.json", in: d) else { return nil }
        let raw = (try? JSONSerialization.jsonObject(with: f)) ?? String(data: f, encoding: .utf16).flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) }
        guard let j = raw as? [String: Any] else { return nil }
        return read(j)
    }

    /// رقم البطاقة عند الشركة: به نعرف أن هذه نسخة أحدث من تلك
    static func serial(_ d: Data) -> String? {
        guard let f = Zip.file("pass.json", in: d), let j = try? JSONSerialization.jsonObject(with: f) as? [String: Any], let n = j["serialNumber"] as? String else { return nil }
        return (j["passTypeIdentifier"] as? String ?? "") + "/" + n
    }

    static func read(_ j: [String: Any]) -> Reading? {
        var r = Reading()
        let bars = (j["barcodes"] as? [[String: Any]] ?? []) + ((j["barcode"] as? [String: Any]).map { [$0] } ?? [])
        for b in bars {
            guard let m = b["message"] as? String, !m.isEmpty else { continue }
            let k: DocCode.Shape? = ["PKBarcodeFormatQR": .qr, "PKBarcodeFormatAztec": .aztec, "PKBarcodeFormatPDF417": .pdf417, "PKBarcodeFormatCode128": .bars][b["format"] as? String ?? ""]
            if let k, !r.codes.contains(where: { $0.text == m }) { r.codes.append(DocCode(shape: k, text: m)) }
        }
        let when = Booking.stamp(j["relevantDate"], nil) ?? (j["relevantDates"] as? [[String: Any]])?.lazy.compactMap { Booking.stamp($0["date"] ?? $0["startDate"], nil) }.first
        guard let p = j["boardingPass"] as? [String: Any] else {
            // تذكرة حفل أو قطار أو بطاقة عضوية: نحفظها برمزها
            guard !r.codes.isEmpty else { return nil }
            r.kind = j["eventTicket"] != nil ? .ticket : .other
            r.title = (j["description"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? j["organizationName"] as? String ?? ""
            r.start = when
            return r
        }
        r.kind = .ticket
        if let t = train(j, p) {
            r.rail = t.rail; r.holder = t.holder; r.number = t.booking; r.start = t.rail.depart
            return r
        }
        let code = r.codes.lazy.compactMap { BoardingCode.parse($0.text) }.first
        let s = j["semantics"] as? [String: Any] ?? [:]
        func t(_ k: String) -> String { (s[k] as? String) ?? (s[k] as? NSNumber)?.stringValue ?? "" }
        let all = ["headerFields", "primaryFields", "secondaryFields", "auxiliaryFields", "backFields"].flatMap { p[$0] as? [[String: Any]] ?? [] }
        func field(_ rx: some RegexComponent) -> String {
            for f in all { let name = (f["key"] as? String ?? "") + " " + (f["label"] as? String ?? ""); if name.lowercased().firstMatch(of: rx) != nil { return (f["value"] as? String) ?? (f["value"] as? NSNumber)?.stringValue ?? "" } }
            return ""
        }
        var f = code?.flights.first ?? Flight()
        let ends = (p["primaryFields"] as? [[String: Any]] ?? []).compactMap { $0["value"] as? String }.map { $0.uppercased() }.filter { Airports.get($0) != nil }
        if f.from.isEmpty { f.from = Airports.get(t("departureAirportCode")) != nil ? t("departureAirportCode") : ends.first ?? "" }
        if f.to.isEmpty { f.to = Airports.get(t("destinationAirportCode")) != nil ? t("destinationAirportCode") : ends.dropFirst().first ?? "" }
        guard !f.from.isEmpty, !f.to.isEmpty else { r.title = j["organizationName"] as? String ?? ""; r.start = when; return r }
        if f.number.isEmpty { f.number = !t("airlineCode").isEmpty ? t("airlineCode") + " " + t("flightNumber") : t("flightCode") }
        f.gate = [t("departureGate"), field(#/gate|porta|uscita|porte|بوابة/#)].first { !$0.isEmpty && $0.count < 6 } ?? ""
        let seat = (s["seats"] as? [[String: Any]])?.first?["seatNumber"] as? String ?? field(#/seat|posto|si[eè]ge|مقعد/#)
        if !seat.isEmpty, seat.count < 6 { f.seat = seat }
        f.boarding = Booking.stamp(s["currentBoardingDate"] ?? s["originalBoardingDate"], f.start?.tz)
        let go = Booking.stamp(s["currentDepartureDate"] ?? s["originalDepartureDate"], f.start?.tz)
        f.arrive = Booking.stamp(s["currentArrivalDate"] ?? s["originalArrivalDate"], f.end?.tz)
        // التاريخ الذي تظهر فيه البطاقة وحدها هو غالبًا وقت الصعود أو الإقلاع
        if let go { f.depart = go } else if f.midnight, let when { f.depart = when }
        r.flights = [f] + (code.map { Array($0.flights.dropFirst()) } ?? [])
        let n = s["passengerName"] as? [String: Any]
        r.holder = code?.holder ?? [n?["givenName"] as? String, n?["familyName"] as? String].compactMap { $0 }.joined(separator: " ")
        r.number = code?.booking ?? t("confirmationNumber")
        return r
    }
}

extension Pass {
    /// تذكرة قطار: خاناتها كلمات وقيم، يقرؤها قارئ تذاكر القطار نفسه
    private static func train(_ j: [String: Any], _ p: [String: Any]) -> RailText.Ticket? {
        guard p["transitType"] as? String == "PKTransitTypeTrain" || p["transitType"] as? String == "PKTransitTypeBus" else { return nil }
        let l = lines(p)
        let when = Booking.stamp(j["relevantDate"], nil)
        var t = RailText.parse(l + (when.map { [day($0)] } ?? []), sure: true)
        if t?.rail.depart == nil, let when { t?.rail.depart = when }
        return t
    }
    private static func lines(_ p: [String: Any]) -> [String] {
        ["headerFields", "primaryFields", "secondaryFields", "auxiliaryFields", "backFields"].flatMap { p[$0] as? [[String: Any]] ?? [] }.map { f in
            let v = f["value"], s = (v as? String) ?? (v as? NSNumber)?.stringValue ?? ""
            return (f["label"] as? String ?? "") + " " + s
        }
    }
    private static func day(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "dd/MM/yyyy"; return f.string(from: d) }

    /// اسم المسافر مكتوب فيها
    static func names(_ d: Data, _ holder: String) -> Bool {
        guard let f = Zip.file("pass.json", in: d), let j = try? JSONSerialization.jsonObject(with: f) as? [String: Any] else { return false }
        let kinds = ["boardingPass", "eventTicket", "generic", "storeCard", "coupon"].compactMap { j[$0] as? [String: Any] }
        return People.inside(holder, kinds.flatMap(lines).joined(separator: " ") + " " + (j["description"] as? String ?? ""))
    }

    /// ملف واحد فيه بطاقة، أو حزمة فيها بطاقة لكل مسافر
    static func split(_ d: Data) -> [Data] {
        guard d.starts(with: [0x50, 0x4B, 3, 4]) else { return [] }
        if Zip.file("pass.json", in: d) != nil { return [d] }
        return Zip.names(d).filter { $0.lowercased().hasSuffix(".pkpass") }.prefix(12).compactMap { Zip.file($0, in: d) }
    }

    /// زر «أضف إلى محفظة أبل» داخل الرسالة رابط إلى موقع الشركة: نجلب منه البطاقة الموقّعة نفسها
    static func fetch(_ links: [URL]) async -> [Data] {
        var out: [Data] = []
        for u in links.prefix(6) {
            var q = URLRequest(url: u, timeoutInterval: 20)
            q.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
            q.setValue("application/vnd.apple.pkpass, application/vnd.apple.pkpasses, */*", forHTTPHeaderField: "Accept")
            guard let (d, r) = try? await URLSession.shared.data(for: q), (r as? HTTPURLResponse)?.statusCode == 200, d.count < 12_000_000 else { continue }
            for p in split(d) where !out.contains(p) { out.append(p) }
        }
        return out
    }
}

/// ملف مضغوط: يكفينا إخراج ملف واحد منه
enum Zip {
    /// أسماء ما في داخله
    static func names(_ d: Data) -> [String] {
        let b = [UInt8](d)
        func u16(_ i: Int) -> Int { i + 1 < b.count ? Int(b[i]) | Int(b[i + 1]) << 8 : 0 }
        guard b.count > 22, let e = (max(0, b.count - 66_000)...(b.count - 22)).last(where: { b[$0] == 0x50 && b[$0 + 1] == 0x4B && b[$0 + 2] == 5 && b[$0 + 3] == 6 }) else { return [] }
        var at = u16(e + 16) | u16(e + 18) << 16, out: [String] = []
        for _ in 0..<u16(e + 10) {
            guard at + 46 <= b.count, b[at] == 0x50, b[at + 1] == 0x4B else { break }
            let ln = u16(at + 28)
            guard at + 46 + ln <= b.count else { break }
            out.append(String(decoding: b[(at + 46)..<(at + 46 + ln)], as: UTF8.self))
            at += 46 + ln + u16(at + 30) + u16(at + 32)
        }
        return out
    }
    static func file(_ name: String, in d: Data) -> Data? {
        let b = [UInt8](d)
        func u16(_ i: Int) -> Int { i + 1 < b.count ? Int(b[i]) | Int(b[i + 1]) << 8 : 0 }
        func u32(_ i: Int) -> Int { u16(i) | u16(i + 2) << 16 }
        guard b.count > 22, var e = (max(0, b.count - 66_000)...(b.count - 22)).last(where: { b[$0] == 0x50 && b[$0 + 1] == 0x4B && b[$0 + 2] == 5 && b[$0 + 3] == 6 }) else { return nil }
        let n = u16(e + 10)
        e = u32(e + 16)
        for _ in 0..<n {
            guard e + 46 <= b.count, u32(e) == 0x0201_4B50 else { return nil }
            let how = u16(e + 10), size = u32(e + 20), full = u32(e + 24), ln = u16(e + 28), at = u32(e + 42)
            guard e + 46 + ln <= b.count else { return nil }
            if String(decoding: b[(e + 46)..<(e + 46 + ln)], as: UTF8.self) == name {
                let from = at + 30 + u16(at + 26) + u16(at + 28)
                guard from + size <= b.count, full < 5_000_000 else { return nil }
                let raw = Data(b[from..<(from + size)])
                if how == 0 { return raw }
                #if canImport(Darwin)
                return try? (raw as NSData).decompressed(using: .zlib) as Data
                #else
                return nil
                #endif
            }
            e += 46 + ln + u16(e + 30) + u16(e + 32)
        }
        return nil
    }
}
