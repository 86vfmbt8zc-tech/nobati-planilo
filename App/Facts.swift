import Foundation

/// معلومة من الوثيقة نفسها: اسم الشركة، عدد الأسهم، الوظيفة. نقرؤها وحدنا، وتزيد عليها أو تعدّلها أنت
struct Fact: Codable, Hashable {
    var name: String
    var value: String
    var day: Date?              // قيمتها تاريخ
    var code: String?           // قيمتها مبلغ: رمز العملة

    /// كما تُكتب على الشاشة
    var shown: String {
        if let day { return dateText(day) }
        guard let code else { return digits(value) }
        return digits(value) + " " + (Locale(identifier: Lingo.code).localizedString(forCurrencyCode: code) ?? code)
    }
    /// رقم نعدّه: عدد الأسهم مثلًا
    var count: Int? { day == nil && code == nil && value.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == "," || $0 == ".") }) && value.count < 12 && !value.contains(#/\.\d{1,2}$/#) ? Int(value.filter(\.isNumber)) : nil }
}

/// يستخرج المعلومات من نص الورقة. لا يأخذ إلا ما كُتب فيها، بعد كلمة نعرفها
enum Facts {
    static let company = "الشركة", shares = "عدد الأسهم", sort = "فئة الأسهم", all = "كل أسهم الفئة", mine = "حصتك من الفئة", worth = "القيمة الاسمية للسهم", role = "الوظيفة"

    /// اسم شركة كما طُبع: ينتهي بشكلها القانوني
    static func firm(_ lines: [String]) -> String? {
        guard let r = try? NSRegularExpression(pattern: #"(?<![\p{L}\d])((?:[\p{Lu}\d][\p{L}\d&.'’\-]*\s){1,6}(?:LIMITED|Limited|LTD\.?|Ltd\.?|LLC|L\.L\.C\.|INC\.?|Inc\.?|PLC|Plc|CORP\.?|Corporation|G[Mm][Bb]H|AG|S\.? ?[Rr]\.? ?[Ll]\.?(?: ?[Ss]\.?)?|S\.? ?[Pp]\.? ?[Aa]\.?|S\.?A\.?R\.?L\.?|SARL|SUARL|S\.?A\.?S\.?))(?![\p{L}\d])"#) else { return nil }
        for l in lines {
            for p in l.components(separatedBy: "   ") where p.split(separator: " ").count < 12 {
                guard let m = r.firstMatch(in: p, range: NSRange(p.startIndex..., in: p)), let k = Range(m.range(at: 1), in: p) else { continue }
                let s = p[k].trimmingCharacters(in: .whitespaces)
                if (5...46).contains(s.count) { return s }
            }
        }
        return nil
    }

    private enum Sort { case words, number, id, day, money }
    /// الكلمة المطبوعة، واسمها عندنا، وما يأتي بعدها. الترتيب هنا هو ترتيبها على الشاشة
    private static let known: [(String, String, Sort)] = [
        (#"(?:number|no\.?|nr\.?) of shares|numero (?:di )?azioni|nombre d.actions|anzahl (?:der )?aktien"#, shares, .number),
        (#"(?:share class|class of shares?|categoria (?:di )?azioni|cat[eé]gorie d.actions|aktiengattung)"#, sort, .words),
        (#"(?:nominal|par) value(?: of)?|valore nominale(?: di)?|valeur nominale(?: de)?|nennwert(?: von)?"#, worth, .money),
        (#"total\s*(?:#|no\.?|number)?\s*of shares(?: in class)?"#, all, .number),
        (#"job title|position held|qualifica|mansione|fonction|emploi occup[eé]|berufsbezeichnung|t[aä]tigkeit"#, role, .words),
        (#"employer|datore di lavoro|employeur|arbeitgeber"#, "صاحب العمل", .words),
        (#"netto (?:in busta|da pagare|del mese)|totale netto|net [aà] payer|net pay|auszahlungsbetrag"#, Breed.net, .money),
        (#"canone (?:mensile|di locazione)|loyer mensuel|monthly rent|kaltmiete"#, Breed.rentPay, .money),
        (#"locatore|landlord|bailleur|vermieter"#, Breed.owner, .words),
        (#"medico curante|prescribing doctor|m[eé]decin traitant|behandelnder arzt"#, Breed.doctor, .words),
        (#"preavviso di|notice period(?: of)?|pr[eé]avis de|k[uü]ndigungsfrist"#, Breed.notice, .number),
        (#"prossima revisione|revisione entro|next inspection|prochain contr[oô]le|n[aä]chste hu"#, Breed.check, .day),
        (#"garanzia fino al|warranty until|garantie jusqu.au|garantie bis"#, Breed.covered, .day),
        (#"data (?:di )?acquisto|date of purchase|date d.achat|kaufdatum"#, Breed.bought, .day),
        (#"handler|supervisor|supervisore|responsabile|vorgesetzter"#, "المشرف", .words),
        (#"(?:amount due|total amount|grand total|totale (?:da pagare|fattura|documento)|importo totale|montant total|total ttc|gesamtbetrag|rechnungsbetrag)"#, "المبلغ", .money),
        (#"due date|payment due|scadenza (?:pagamento|fattura)|da pagare entro|date d.[eé]ch[eé]ance|f[aä]llig (?:am|bis)"#, "آخر أجل للدفع", .day),
        (#"start date|commencement date|data (?:di )?(?:inizio|assunzione|decorrenza)|date (?:de d[eé]but|d.embauche)|beginn(?:t am)?|eintrittsdatum"#, "البداية", .day),
        (#"end date|data (?:di )?(?:fine|termine|cessazione)|date de fin|endet am|vertragsende"#, "النهاية", .day),
        (#"(?:company )?registration (?:number|no\.?)|numero rea|n\.? rea|handelsregisternummer|hrb"#, "رقم تسجيل الشركة", .id),
        (#"date of incorporation|data (?:di )?costituzione|date de constitution|gr[uü]ndungsdatum"#, "تأسست في", .day),
        (#"vat (?:number|no\.?|id)|partita iva|p\. ?iva|n[°o]? ?tva|ust-?id(?:nr)?\.?"#, "الرقم الضريبي", .id)
    ]
    /// قيم تتكرر في الأوراق، بالعربية
    private static let say: [String: String] = [
        "ordinary": "عادية", "common": "عادية", "ordinarie": "عادية", "ordinaires": "عادية", "preferred": "ممتازة", "preference": "ممتازة",
        "research associate": "باحث مشارك", "researcher": "باحث", "manager": "مدير", "director": "مدير", "employee": "موظف", "impiegato": "موظف", "operaio": "عامل", "worker": "عامل", "intern": "متدرب", "tirocinante": "متدرب",
        "cook": "طباخ", "cuoco": "طباخ", "koch": "طباخ", "waiter": "نادل", "cameriere": "نادل", "kellner": "نادل", "engineer": "مهندس", "ingegnere": "مهندس", "driver": "سائق", "autista": "سائق", "consultant": "مستشار"
    ]

    static func find(_ lines: [String], kind: DocKind) -> [Fact] {
        var out: [Fact] = []
        if let f = firm(lines) { out.append(Fact(name: company, value: f)) }
        let text = lines.flatMap { $0.components(separatedBy: "   ") }
        for (word, name, sort) in known {
            guard !out.contains(where: { $0.name == name }), let r = try? NSRegularExpression(pattern: #"(?i)(?<![\p{L}#])(?:"# + word + #")(?![\p{L}])\s*[:：.]?[\s_]*(.*)$"#) else { continue }
            for (i, l) in text.enumerated() {
                guard let m = r.firstMatch(in: l, range: NSRange(l.startIndex..., in: l)), let k = Range(m.range(at: 1), in: l) else { continue }
                // عدد أسهمك غير عددها كلها: «‎Total # of Shares» لا تُحسب «‎Number of Shares»
                if name == shares, l.range(of: "total", options: .caseInsensitive) != nil { continue }
                var rest = String(l[k]).trimmingCharacters(in: .whitespaces)
                // القيمة في الخانة التي بعدها
                if rest.isEmpty, i + 1 < text.count, !text[i + 1].contains(":") { rest = text[i + 1].trimmingCharacters(in: .whitespaces) }
                if let f = take(rest, name, sort) { out.append(f); break }
            }
        }
        // الشركة نفسها مكتوبة صاحب عمل: مرة واحدة تكفي
        if let c = out.first(where: { $0.name == company })?.value { out.removeAll { $0.name == "صاحب العمل" && c.lowercased().contains($0.value.lowercased()) } }
        // حصتك: أسهمك من كل أسهم فئتها
        if let a = out.first(where: { $0.name == shares })?.count, let b = out.first(where: { $0.name == all })?.count, a > 0, b > a {
            let p = Double(a) / Double(b) * 100
            out.append(Fact(name: mine, value: String(format: p < 0.1 ? "%.4f" : p < 10 ? "%.2f" : "%.1f", p) + "%"))
        }
        // كلمة واحدة لا تكفي لورقة عادية: قد تكون جملة عابرة
        return kind == .certificate || kind == .contract || out.count > 1 ? out : []
    }

    private static func take(_ s: String, _ name: String, _ sort: Sort) -> Fact? {
        switch sort {
        case .words:
            guard let m = s.firstMatch(of: #/^\p{L}[\p{L}.'’&\-]*(?: [\p{L}.'’&\-]+){0,4}/#) else { return nil }
            // «‎Mario Rossi Department: …»: آخر كلمة عنوان خانة أخرى
            var w = String(m.0).split(separator: " ")
            // نص الملف يلصق الخانات: «‎Ordinary Total # of Shares». نقف عند أول كلمة تبدأ خانة أخرى
            if let k = w.dropFirst().firstIndex(where: { ["total", "number", "no", "date", "registration", "share", "shares", "class", "of", "and", "with", "employee", "job", "handler", "manager"].contains($0.lowercased()) }) { w = Array(w[..<k]) }
            if s.dropFirst(m.0.count).drop(while: { $0 == " " }).first == ":" { w.removeLast() }
            let v = w.joined(separator: " ")
            guard (3...40).contains(v.count) else { return nil }
            return Fact(name: name, value: Lingo.arabic ? say[v.lowercased()] ?? v : v)
        case .number:
            guard let m = s.firstMatch(of: #/^\d[\d,.' ]*/#) else { return nil }
            let v = String(m.0).trimmingCharacters(in: CharacterSet(charactersIn: " .,"))
            return v.isEmpty ? nil : Fact(name: name, value: v)
        case .id:
            guard let m = s.uppercased().firstMatch(of: #/^[A-Z]{0,4}[ \-]?\d[A-Z0-9\/\-]{2,16}/#) else { return nil }
            return Fact(name: name, value: String(m.0))
        case .day:
            guard let d = DocReader.dates(String(s.prefix(40))).first else { return nil }
            return Fact(name: name, value: "", day: d)
        case .money:
            let sign = ["€": "EUR", "$": "USD", "£": "GBP"]
            guard let m = s.firstMatch(of: #/^\D{0,12}?(?<a>EUR|USD|GBP|AED|CHF|TND|SAR|QAR|€|\$|£)?\s?(?<n>\d[\d.,']*\d|\d)\s?(?<b>EUR|USD|GBP|AED|CHF|TND|SAR|QAR|€|\$|£)?/#), let c = (m.a ?? m.b).map(String.init) else { return nil }
            return Fact(name: name, value: String(m.n), code: sign[c] ?? c)
        }
    }
}

extension Doc {
    func fact(_ name: String) -> Fact? { facts?.first { $0.name == name } }
    /// اسم السطر الذي تحت عنوانها: قسم، أو شركة، أو جهة
    var lineName: String { unit == true ? "القسم" : line.map { l in fact(Facts.company)?.value == l || Facts.firm([l]) != nil } == true ? Facts.company : "الجهة" }
}
