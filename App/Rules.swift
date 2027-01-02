import Foundation

/// ما قرأناه من صورة الوثيقة. كل حقل فارغ إذا لم نتأكد منه
struct Reading: Equatable {
    var kind: DocKind?
    var holder = ""
    var number = ""
    var country = ""
    var expiry: Date?
    var codes: [DocCode] = []
    var flights: [Flight] = []
    var rail: Rail?
    var title = ""
    var start: Date?            // الدخول إلى الفندق، أو انطلاق القطار
    var place = ""
    var stamped = false         // بلد الجواز من سطوره المقروءة، لا من التخمين
    var isEmpty: Bool { holder.isEmpty && number.isEmpty && expiry == nil && flights.isEmpty && rail == nil }
}

/// رمز مطبوع على الوثيقة نفسها
struct DocCode: Codable, Hashable {
    enum Shape: String, Codable { case qr, aztec, pdf417, bars }
    var shape: Shape
    var text: String
}

/// قواعد القراءة: من سطور النص إلى حقول الوثيقة
extension DocReader {
    /// كلمات الصورة سطرًا سطرًا: ما كان على ارتفاع واحد يُجمع في سطر، من اليسار إلى اليمين
    static func rows(_ l: [(String, CGRect)]) -> [String] {
        var out: [[(String, CGRect)]] = []
        for w in l.sorted(by: { $0.1.midY > $1.1.midY }) {
            if let last = out.last?.first, abs(last.1.midY - w.1.midY) < min(last.1.height, w.1.height) * 0.5 { out[out.count - 1].append(w) } else { out.append([w]) }
        }
        return out.map { $0.sorted { $0.1.minX < $1.1.minX }.map(\.0).joined(separator: "   ") }
    }

    static func parse(_ raw: [String], hint: DocKind?) -> Reading {
        let lines = raw.map { String($0.map { c in c.wholeNumberValue.map { Character(String($0)) } ?? c }).trimmingCharacters(in: .whitespaces) }
        let text = lines.joined(separator: "\n")
        var r = Reading()
        r.kind = kind(text)
        let k = hint ?? r.kind
        if hint == nil, let (t, sure) = title(text) {
            r.title = t
            if let sure { r.kind = sure }
        }
        // البطاقة الصحية الإيطالية: الرقم الجبائي هو رقمها
        if let m = text.uppercased().firstMatch(of: #/\b[A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z]\b/#), r.title == "البطاقة الصحية" || r.title == "الرقم الجبائي" {
            r.number = String(m.0)
            r.expiry = expiry(lines)
            return r
        }

        if let n = cardNumber(text), k == nil || k == .bank {
            r.kind = r.kind ?? .bank
            r.number = n
            if let m = text.firstMatch(of: #/\b(0[1-9]|1[0-2])\s?\/\s?(\d{2})\b/#), let mo = Int(m.1), let y = Int(m.2) { r.expiry = endOfMonth(2000 + y, mo) }
            return r
        }
        if k == .license {                              // حقول الرخصة الأوروبية مرقّمة
            var family = "", first = ""
            for l in lines {
                if let m = l.wholeMatch(of: #/1\s?[.,]\s*([^\d.,]{2,})/#) { family = String(m.1) }
                if let m = l.wholeMatch(of: #/2\s?[.,]\s*([^\d.,]{2,})/#) { first = String(m.1) }
                if let m = l.firstMatch(of: #/4\s?b\s?[.,]?\s*(.+)/#.ignoresCase()) { r.expiry = dates(String(m.1)).first }
                if let m = l.firstMatch(of: #/^5\s?[.,]\s*([A-Z0-9\/ -]{5,})/#) { r.number = String(m.1).replacingOccurrences(of: " ", with: "") }
            }
            r.holder = [first, family].map { $0.trimmingCharacters(in: .whitespaces).capitalized }.filter { !$0.isEmpty }.joined(separator: " ")
        }
        if k == .identity {                             // بطاقة التعريف التونسية: الاسم واللقب بجانب كلمتيهما، ولا تاريخ انتهاء فيها
            // الجزائرية تحمل الكلمات نفسها، ويفرّق بينهما اسم الدولة وطول الرقم
            if tunisian(lines) {
                let n = Origin.nation(lines)
                r.country = n?.name ?? "تونس"
                r.holder = [value("الاسم", lines), value("اللقب", lines)].filter { !$0.isEmpty }.joined(separator: " ")
                r.number = (n?.id == "DZ" ? text.firstMatch(of: #/\b\d{18}\b/#) ?? text.firstMatch(of: #/\b\d{9}\b/#) : text.firstMatch(of: #/\b\d{8}\b/#)).map { String($0.0) } ?? ""
                if n?.id == "DZ" { r.expiry = expiry(lines) }
                return r
            }
        }
        if r.expiry == nil { r.expiry = expiry(lines) }
        if r.number.isEmpty {
            // الرقم بعد كلمة تدل عليه، في السطر نفسه أو الذي يليه
            let label = #/(?:\bn[°ºo](?![a-z])\.?|\bnr\.?|num[eé]ro|numero|number|polizza|police|رقم|عدد)[\s:.]*/#.ignoresCase()
            for (i, l) in lines.enumerated() {
                guard let m = l.firstMatch(of: label) else { continue }
                let here = String(l[m.range.upperBound...])
                if let n = code(here) ?? (i + 1 < lines.count ? code(lines[i + 1]) : nil), !(k == .transit && taxed(n)) { r.number = n; break }
            }
        }
        if r.number.isEmpty, k == .transit, let m = text.matches(of: #/(?:^|[^\d.\/])(\d[\d ]{6,18}\d)(?![\d.\/])/#).first(where: { !taxed(String($0.1), after: text[..<$0.range.lowerBound]) }) { r.number = String(m.1) }
        if r.number.isEmpty, k == .identity, let m = text.firstMatch(of: #/\b\d{8}\b/#) { r.number = String(m.0) }
        return r
    }

    /// عنوان البطاقة، أو رقمها بثمانية أرقام مع كلمة الاسم أو اللقب. حرف واحد خطأ لا يهم
    static func tunisian(_ lines: [String]) -> Bool {
        func any(_ w: String) -> Bool { lines.contains { Find.has($0, w) } }
        if any("التعريف"), any("الوطنية") || any("التونسية") || any("بطاقة") { return true }
        let eight = #/\b\d{8}\b/#
        guard lines.contains(where: { $0.contains(eight) }) else { return false }
        return any("اللقب") || any("الاسم")
    }
    /// كلمات تسبق خانة في البطاقات العربية، فلا تكون جزءًا من اسم أحد
    private static let slots = Set(["اللقب", "الاسم", "اسم", "مكان", "مكانها", "تاريخ", "الميلاد", "الولادة", "الجنس", "الجنسية", "الرقم", "رقم", "الإصدار", "الصدور", "الانتهاء", "الصلاحية", "السلطة", "العنوان", "المهنة", "زمرة"].map(Find.fold))
    private static func slot(_ s: String) -> Bool { slots.contains(Find.fold(s)) }
    /// ما كُتب بجانب الكلمة، إلى أن تبدأ خانة أخرى في السطر نفسه. أجزاء السطر عندنا من اليسار، والعربية تُقرأ من اليمين
    private static func value(_ w: String, _ lines: [String]) -> String {
        func split(_ s: String) -> [String] { String(s.map { $0.isLetter || $0 == "-" ? $0 : " " }).split(separator: " ").map(String.init).filter { Find.arabic($0) > 1 } }
        func same(_ s: String) -> Bool { Find.fold(s) == Find.fold(w) }
        let rows = lines.map { $0.components(separatedBy: "   ").reversed().flatMap(split) }
        // الكلمة كما هي أولًا، ثم بخطأ في حرف: «القاسم» اسم وليس «الاسم»
        guard let i = rows.firstIndex(where: { $0.contains(where: same) }) ?? rows.firstIndex(where: { $0.contains { Find.near($0, w) } }) else { return "" }
        let row = rows[i], at = row.firstIndex(where: same) ?? row.firstIndex { Find.near($0, w) } ?? 0
        let after = row[(at + 1)...].prefix { !slot($0) }, before = row[..<at].reversed().prefix { !slot($0) }.reversed()
        // القيم قبل كلماتها في هذا السطر كله
        let flipped = !slot(row[0]) && slot(row[row.count - 1])
        let here = after.isEmpty || (flipped && !before.isEmpty) ? Array(before) : Array(after)
        if !here.isEmpty { return here.joined(separator: " ") }
        // القيمة في السطر التالي إذا لم يكن سطر كلمة أخرى
        guard i + 1 < rows.count, !rows[i + 1].contains(where: slot) else { return "" }
        return rows[i + 1].joined(separator: " ")
    }
    /// اسم حُفظ بنسخة سابقة ومعه خانات من البطاقة: نأخذ منه الاسم واللقب فقط
    static func tidy(_ h: String) -> String {
        guard h.split(separator: " ").contains(where: { ["اللقب", "الاسم", "الميلاد", "الولادة"].map(Find.fold).contains(Find.fold(String($0))) }) else { return h }
        let first = value("الاسم", [h]).split(separator: " "), family = value("اللقب", [h]).split(separator: " ")
        let name = (first + family.filter { !first.contains($0) }).joined(separator: " ")
        return name.isEmpty ? h : name
    }

    /// أوراق معروفة بعنوانها، والأنواع العامة لا تكفي لتسميتها
    static func title(_ t: String) -> (String, DocKind?)? {
        let s = Find.fold(t)
        let l: [([String], String, DocKind?)] = [
            (["tessera sanitaria"], "البطاقة الصحية", .insurance), (["codice fiscale", "agenzia delle entrate"], "الرقم الجبائي", .certificate),
            (["busta paga", "cedolino", "libro unico del lavoro", "fiche de paie", "bulletin de paie", "lohnabrechnung", "payslip"], "كشف راتب", .other),
            (["certificazione unica"], "الشهادة الضريبية", .certificate), (["contratto di lavoro", "contrat de travail", "arbeitsvertrag"], "عقد العمل", .contract),
            (["contratto di locazione", "contratto di affitto", "contrat de location", "mietvertrag"], "عقد الكراء", .contract), (["certificato di residenza"], "شهادة السكن", .certificate),
            (["estratto conto", "releve de compte", "kontoauszug"], "كشف حساب", .other), (["visura camerale", "registro imprese"], "السجل التجاري", .certificate),
            (["fattura", "facture", "rechnung", "invoice"], "فاتورة", .other), (["ricevuta", "receipt", "recu de"], "وصل", .other)
        ]
        for (w, n, k) in l where n == "الرقم الجبائي" ? w.allSatisfy(s.contains) : w.contains(where: s.contains) { return (n, k) }
        return nil
    }

    /// كلام قليل كما على البطاقات، لا ورقة كاملة
    static func brief(_ t: String) -> Bool { t.split { $0.isWhitespace }.count < 110 }
    /// الرقم الضريبي للشركة مطبوع على البطاقة أيضًا، وليس رقمها: أحد عشر رقمًا، فيها رمز المقاطعة، وآخرها رقم تحقق
    static func taxed(_ n: String, after: Substring = "") -> Bool {
        let near = after.suffix(26).lowercased()
        if ["iva", "mwst", "vat", "c.f.", "cod. fisc", "steuer"].contains(where: near.contains) { return true }
        let d = n.compactMap(\.wholeNumberValue)
        guard d.count == 11, 1...121 ~= d[7] * 100 + d[8] * 10 + d[9] else { return false }
        return d.enumerated().reduce(0) { s, e in let v = e.offset % 2 == 1 ? e.element * 2 : e.element; return s + (v > 9 ? v - 9 : v) } % 10 == 0
    }
    /// ما يصلح اسمًا لوثيقة: ورقة تقول «with passport number …» في جملة، أو فيها خانة «رقم الجواز»، ليست جوازًا.
    /// field: نقبل الخانة أيضًا، لبطاقة لم يُقرأ منها إلا هي
    static func names(_ t: String, field: Bool = false) -> String {
        let long = t.split { $0.isWhitespace }.count > 40
        return t.components(separatedBy: "\n").flatMap { $0.components(separatedBy: "   ") }.filter { p in
            !(long && p.split { $0.isWhitespace }.count > 9) && (field || p.firstMatch(of: mention) == nil)
        }.joined(separator: "\n")
    }
    private nonisolated(unsafe) static let mention = #/(?:passaporto|passeport|passport|identity card|carta (?:di|d.) ?identit.?.?|carte (?:nationale )?d.identit.|personalausweis|soggiorno|s.jour|residence permit|patente di guida|driving licen[cs]e|permis de conduire|f.hrerschein)\s*(?:no\b|n[°º.:]|n\s*[°º:]|nr\b|num|#|:)|رقم\s+(?:ال)?(?:جواز|بطاقة|رخصة)|(?:number|numero|numéro|nummer) (?:of|del|di|du|de|des) .{0,8}(?:passaporto|passeport|passport)/#.ignoresCase()

    static func kind(_ t: String) -> DocKind? {
        let s = t.lowercased()
        if Find.arabic(t) > 8, tunisian(t.components(separatedBy: "\n")) { return .identity }
        if s.contains("check-in") || s.contains("check in") || s.contains("arrivo"), s.contains("check-out") || s.contains("check out") || s.contains("partenza"), ["booking", "hotel", "nott", "night", "nuit", "airbnb"].contains(where: s.contains) { return .hotel }
        let words: [(DocKind, [String])] = [
            (.transit, ["südtirol pass", "sudtirol pass", "suedtirol pass", "alto adige pass", "altoadige pass", "südtirolmobil", "suedtirolmobil", "sudtirolmobil", "altoadigemobilit", "alto adige mobilit", "flex pass", "بطاقة مواصلات"]),
            (.passport, ["passaporto", "passeport", "passport", "جواز"]),
            (.residence, ["permesso di soggiorno", "titre de séjour", "carte de séjour", "residence permit", "بطاقة إقامة"]),
            (.license, ["patente di guida", "permis de conduire", "driving licence", "führerschein", "رخصة سياقة", "رخصة السياقة"]),
            (.car, ["carta di circolazione", "certificat d'immatriculation", "carte grise", "libretto", "documento unico di circolazione", "شهادة تسجيل"]),
            (.insurance, ["assicura", "assurance", "insurance", "polizza", "versicherung", "تأمين"]),
            (.identity, ["carta d'identit", "carte d'identit", "carte nationale d'identit", "identity card", "personalausweis", "بطاقة التعريف", "بطاقة تعريف"]),
            (.contract, ["contratto", "contrat", "contract", "vertrag", "عقد"]),
            (.certificate, ["diploma", "diplôme", "attestato", "certificato", "certificat", "certificate", "certify that", "si certifica", "شهادة"])
        ]
        let ids: Set<DocKind> = [.passport, .residence, .license, .identity]
        func first(_ all: String, _ own: String) -> DocKind? { words.first { w in w.1.contains { (ids.contains(w.0) ? own : all).contains($0) } }?.0 }
        // عنوانها في أعلاها: شهادة أو عقد، مهما ذكرت بعده من وثائق
        let top = t.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.prefix(4).joined(separator: "\n")
        if let k = first(top.lowercased(), names(top).lowercased()), k == .contract || k == .certificate { return k }
        if let k = first(s, names(t).lowercased()) { return k }
        return brief(t) ? first("", names(t, field: true).lowercased()) : nil
    }

    private static func code(_ s: String) -> String? {
        for m in s.uppercased().matches(of: #/[A-Z0-9][A-Z0-9\/\-.]{4,24}/#) {
            let v = String(m.0).trimmingCharacters(in: CharacterSet(charactersIn: ".-/"))
            if v.filter(\.isNumber).count >= 4, dates(v).isEmpty { return v }
        }
        return nil
    }

    private static func cardNumber(_ t: String) -> String? {
        for m in t.matches(of: #/\b\d(?:[ \-]?\d){14,18}\b/#) {
            let d = m.0.compactMap(\.wholeNumberValue)
            let sum = d.reversed().enumerated().reduce(0) { s, p in
                let v = p.offset % 2 == 1 ? p.element * 2 : p.element
                return s + (v > 9 ? v - 9 : v)
            }
            if (15...16).contains(d.count), sum % 10 == 0, [3, 4, 5, 6].contains(d[0]) { return d.map(String.init).joined() }
        }
        return nil
    }

    /// كل تاريخ مكتوب بسنته، بالأرقام أو باسم الشهر
    static func dates(_ s: String) -> [Date] {
        let c = Calendar(identifier: .gregorian)
        return Days.find(s).filter { $0.year != nil }.compactMap { c.date(from: DateComponents(year: $0.year, month: $0.month, day: $0.day, hour: 12)) }
    }

    /// تاريخ بعد كلمة تدل على الانتهاء. وإلا فأبعد تاريخ في المستقبل القريب
    private static func expiry(_ lines: [String]) -> Date? {
        let word = #/scad|expir|valid|fino al|jusqu|gültig|انتهاء|صالح/#.ignoresCase()
        for (i, l) in lines.enumerated() where l.firstMatch(of: word) != nil {
            let near = dates(l) + (i + 1 < lines.count ? dates(lines[i + 1]) : [])
            if let d = near.max() { return d }
        }
        let limit = Date().addingTimeInterval(15 * 365.25 * 86400)
        return lines.flatMap(dates).filter { $0 > Date() && $0 < limit }.max()
    }
    private static func endOfMonth(_ y: Int, _ m: Int) -> Date? {
        let c = Calendar(identifier: .gregorian)
        return c.date(from: DateComponents(year: y, month: m + 1, day: 0, hour: 12))
    }
}

/// التواريخ كما تُكتب بالعربية والإيطالية والفرنسية والألمانية والإنجليزية
enum Days {
    static func find(_ s: String) -> [DateComponents] {
        func ok(_ y: Int?, _ m: Int, _ d: Int) -> DateComponents? { (1...12).contains(m) && (1...31).contains(d) && (y.map { (1900...2100).contains($0) } ?? true) ? DateComponents(year: y, month: m, day: d) : nil }
        func year(_ t: Substring?) -> Int? { t.flatMap { Int($0) }.map { $0 < 100 ? 2000 + $0 : $0 } }
        var out = s.matches(of: #/\b(\d{1,2})\s?[\/.\- ]\s?(\d{1,2})\s?[\/.\- ]\s?(\d{4})\b/#).compactMap { ok(Int($0.3), Int($0.2)!, Int($0.1)!) }
        out += s.matches(of: #/\b(\d{4})[\/.\-](\d{1,2})[\/.\-](\d{1,2})\b/#).compactMap { ok(Int($0.1), Int($0.2)!, Int($0.3)!) }
        var used: [Range<String.Index>] = []
        // January 15, 2027
        for m in s.matches(of: #/\b(\p{L}{3,10})\.?\s(\d{1,2})(?:st|nd|rd|th)?,?\s(\d{4})\b/#) {
            guard let mo = month(String(m.1)), let d = ok(Int(m.3), mo, Int(m.2)!) else { continue }
            out.append(d); used.append(m.range)
        }
        for m in s.matches(of: #/\b(\d{1,2})(?:er|st|nd|rd|th)?[\s.\-]{0,2}(?:de\s)?(\p{L}{3,10})\.?[\s,.\-]{0,2}(\d{4}|\d{2}(?!:|\d))?/#) {
            guard !used.contains(where: { $0.overlaps(m.range) }), let mo = month(String(m.2)), let d = ok(year(m.3), mo, Int(m.1)!) else { continue }
            out.append(d); used.append(m.range)
        }
        // Fri, Jan 15 — الإنجليزية وحدها تضع الشهر أولًا
        for m in s.matches(of: #/\b(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|June?|July?|Aug(?:ust)?|Sept?(?:ember)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\.?\s(\d{1,2})\b(?![:\d])/#) {
            guard !used.contains(where: { $0.overlaps(m.range) }), let mo = month(String(m.1)), let d = ok(nil, mo, Int(m.2)!) else { continue }
            out.append(d)
        }
        return out
    }

    static func month(_ w: String) -> Int? {
        let s = Find.fold(w)
        let list: [(Int, [String])] = [
            (1, ["jan", "gen", "يناير", "جانفي"]), (2, ["feb", "fev", "فبراير", "فيفري"]), (3, ["mar", "mae", "مارس"]), (4, ["apr", "avr", "ابريل", "افريل"]),
            (5, ["may", "mai", "mag", "مايو", "ماي"]), (6, ["jun", "juin", "giu", "يونيو", "جوان"]), (7, ["jul", "juil", "lug", "يوليو", "جويليه"]), (8, ["aug", "aou", "ago", "اغسطس", "اوت"]),
            (9, ["sep", "set", "سبتمبر"]), (10, ["oct", "ott", "okt", "اكتوبر"]), (11, ["nov", "نوفمبر"]), (12, ["dec", "dic", "dez", "ديسمبر"])
        ]
        return list.first { $0.1.contains { s.hasPrefix($0) } }?.0
    }
    /// تاريخ بلا سنة: أقرب مرة قادمة
    static func year(_ d: DateComponents, _ now: Date) -> DateComponents? {
        if d.year != nil { return d }
        let c = Calendar(identifier: .gregorian), y = c.component(.year, from: now)
        var o = d
        for k in [y, y + 1] { o.year = k; if let t = c.date(from: o), t > now.addingTimeInterval(-2 * 86400) { return o } }
        return nil
    }
    /// يوم كامل عند الظهر، والسنة الناقصة هي الأقرب
    static func noon(_ d: DateComponents, _ now: Date) -> Date? {
        year(d, now).flatMap { Calendar(identifier: .gregorian).date(from: DateComponents(year: $0.year, month: $0.month, day: $0.day, hour: 12)) }
    }
}
