import UIKit

/// يلبس الوثيقة ثوبها وحده: اسم قصير، ورمز، ولون صفحتها، ومن صاحبها. كله داخل الهاتف، ومرة واحدة لكل وثيقة
enum Groom {
    /// زِدها حين تتحسّن، فتُراجع الوثائق من جديد
    static let version = 1
    static let kinds: Set<DocKind> = [.other, .certificate, .contract, .insurance, .car, .hotel]

    struct Found { var title: String?; var sign: String?; var number: String?; var dated: Date?; var hue: [Double]?; var holder: String? }

    /// كلمات بحروف موحّدة، بينها فراغ واحد
    static func flat(_ s: String) -> String { " " + Find.fold(s).split { !$0.isLetter && !$0.isNumber }.joined(separator: " ") + " " }

    /// ما تقوله الوثيقة عن نفسها بلغات أوروبا، وما نسمّيه نحن. الأدق أولًا
    private static let words: [(String, String)] = [
        ("incident report|rapporto di incidente|rapport d incident|unfallbericht|denuncia di infortunio", "تقرير حادثة"),
        ("medical report|referto|certificato medico|arztbericht|compte rendu medical", "تقرير طبي"),
        ("prescription|ricetta medica|ricetta|ordonnance|rezept", "وصفة طبية"),
        ("payslip|busta paga|cedolino|fiche de paie|bulletin de paie|lohnabrechnung|gehaltsabrechnung|lohnstreifen", "كشف الراتب"),
        ("bank statement|estratto conto|releve de compte|kontoauszug", "كشف الحساب"),
        ("invoice|fattura|facture|rechnung|bolletta", "فاتورة"),
        ("receipt|ricevuta|scontrino|quittung", "وصل"),
        ("power of attorney|procura|delega|procuration|vollmacht", "توكيل"),
        ("birth certificate|atto di nascita|certificato di nascita|acte de naissance|geburtsurkunde", "شهادة ميلاد"),
        ("marriage certificate|certificato di matrimonio|atto di matrimonio|acte de mariage|heiratsurkunde", "عقد زواج"),
        ("certificato di residenza|certificate of residence|certificat de residence|meldebescheinigung", "شهادة إقامة"),
        ("stato di famiglia", "شهادة عائلية"),
        ("visura camerale|visura|registro delle imprese|registro imprese|handelsregister|kbis", "السجل التجاري"),
        ("atto costitutivo|articles of association|gesellschaftsvertrag", "عقد التأسيس"),
        ("curriculum vitae|curriculum|lebenslauf|resume", "سيرة ذاتية"),
        ("diploma|diplome|laurea", "شهادة دراسية"),
        ("lease|contratto di locazione|locazione|contrat de location|mietvertrag", "عقد إيجار"),
        ("certificazione unica|dichiarazione dei redditi|tax return|steuerbescheid|avis d impot", "وثيقة ضريبية"),
        ("warranty|garanzia|garantie", "ضمان"),
        ("authorization|authorisation|autorizzazione|autorisation|genehmigung", "ترخيص"),
        ("declaration|dichiarazione|autocertificazione|erklarung", "تصريح"),
        ("minutes of|verbale|proces verbal|protokoll", "محضر"),
        ("invitation|invito|einladung", "دعوة"),
        ("contract|contratto|contrat|vertrag", "عقد"),
        ("certificate|certificato|attestato|certificat|attestation|bescheinigung|zertifikat", "شهادة"),
        ("report|relazione|rapporto|rapport|bericht", "تقرير"),
        ("application form|report form|modulo|formulaire|formular", "استمارة"),
        ("letter|lettera|lettre", "رسالة")
    ]
    /// عنوان الوثيقة في أعلاها. وإلا أقرب كلمة تدل عليه في سطورها الأولى
    static func title(_ lines: [String], _ own: String) -> String? {
        for zone in [[own] + lines.prefix(4), Array(lines.prefix(18))] {
            let t = flat(zone.joined(separator: " "))
            if let w = words.first(where: { $0.0.split(separator: "|").contains { t.contains(" \($0) ") } }) { return w.1 }
        }
        return nil
    }

    private static let signs: [(String, [String])] = [
        ("atom", ["laborator", "lab ", "research", "ricerca", "physic", "fisica", "scien", "material", "chimic", "chemi", "anomal", "experiment"]),
        ("cross.case.fill", ["medic", "hospital", "ospedal", "salute", "health", "clinic", "paziente", "patient", "arzt"]),
        ("graduationcap.fill", ["universit", "school", "scuola", "student", "diplom", "laurea", "corso ", "course ", "ecole"]),
        ("building.columns.fill", ["iban", "bank", "banca", "banque", "conto corrente"]),
        ("house.fill", ["affitto", "locazione", "appartament", "immobil", "rent ", "miete", "wohnung", "residenza"]),
        ("bolt.fill", ["energia", "elettric", "electric", "kwh", "strom", "gas "]),
        ("building.2.fill", ["s r l", "srl", "camera di commercio", "registro imprese", "partita iva", "gmbh", "company"]),
        ("scalemass.fill", ["tribunale", "avvocato", "court ", "lawyer", "legge ", "giudice"]),
        ("briefcase.fill", ["employee", "lavorator", "dipendente", "employe", "arbeit", "stipendio", "salary"]),
        ("wifi", ["internet", "fibra", "telefon", "mobile ", "sim "])
    ]
    /// الرمز الذي تتكرر كلماته أكثر من غيره
    static func sign(_ lines: [String]) -> String? {
        let t = flat(lines.joined(separator: " "))
        let l = signs.map { s in (s.0, s.1.reduce(0) { $0 + t.components(separatedBy: " " + $1).count - 1 }) }
        guard let top = l.max(by: { $0.1 < $1.1 }), top.1 > 1 else { return nil }
        return l.first { $0.1 == top.1 }?.0
    }

    /// رقم مكتوب بعد كلمة تدل عليه
    static func number(_ lines: [String]) -> String? {
        let s = lines.joined(separator: "\n")
        guard let r = try? NSRegularExpression(pattern: #"(?:\b(?:ID|Id|No|NO|Nr|NR|N|Nº|N°|Number|NUMBER|Numero|NUMERO|Nummer|Protocollo|PROTOCOLLO|Prot)\b|رقم)[^A-Za-z0-9]{1,4}([A-Z0-9][A-Z0-9/\-]{3,19})"#) else { return nil }
        for m in r.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
            guard let k = Range(m.range(at: 1), in: s) else { continue }
            let n = s[k].trimmingCharacters(in: CharacterSet(charactersIn: "-/"))
            if n.filter(\.isNumber).count >= 3 { return n }
        }
        return nil
    }

    static func day(_ lines: [String]) -> Date? {
        let c = Calendar(identifier: .gregorian)
        return lines.lazy.flatMap(DocReader.dates).first { $0 < Date().addingTimeInterval(86400) && c.component(.year, from: $0) > 1950 }
    }

    /// أقوى لون في الصفحة، ولو كان في شعار صغير. ورقة بيضاء وسوداء لا لون لها
    static func hue(_ im: UIImage) -> [Double]? {
        guard let cg = Paper.shrink(im, to: 240).cgImage else { return nil }
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        guard let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return hue(px)
    }
    static func hue(_ px: [UInt8]) -> [Double]? {
        var bins = [[(Double, [Double])]](repeating: [], count: 24)
        for i in stride(from: 0, to: px.count - 3, by: 4) {
            let r = Double(px[i]) / 255, g = Double(px[i + 1]) / 255, b = Double(px[i + 2]) / 255, top = max(r, g, b), d = top - min(r, g, b)
            guard top > 0.25, d / top > 0.35 else { continue }
            let a = top == r ? (g - b) / d : top == g ? 2 + (b - r) / d : 4 + (r - g) / d
            bins[Int((a < 0 ? a + 6 : a) * 4) % 24].append((d, [r, g, b]))
        }
        guard let best = bins.max(by: { $0.reduce(0) { $0 + $1.0 } < $1.reduce(0) { $0 + $1.0 } }), Double(best.count) / Double(px.count / 4) > 0.0008 else { return nil }
        // النصف الأنقى منه: الحواف ممزوجة بالورق
        let l = best.sorted { $0.0 > $1.0 }.prefix(max(1, best.count / 2))
        return (0..<3).map { k in (l.reduce(0) { $0 + $1.1[k] } / Double(l.count) * 1000).rounded() / 1000 }
    }

    /// كل ما نعرفه عنها من نصها وصورتها
    static func look(_ d: Doc, _ saved: [String], _ page: UIImage?, me: String) -> Found {
        // ملف نصه سطر واحد فوق صورة: نقرأ الصورة نفسها
        let lines = saved.count < 6 && page != nil ? saved + DocReader.words(page!) : saved
        var f = Found()
        if d.kind == .other { f.title = title(lines, d.title); f.number = number(lines) }
        f.sign = sign(lines)
        f.dated = day(lines)
        f.hue = page.flatMap { hue($0) }
        if d.holder.isEmpty, !me.isEmpty, People.inside(me, lines.joined(separator: " ") + " " + d.title) { f.holder = me }
        return f
    }
}

extension Doc {
    /// يأخذ ما وجدناه. ما كتبته أو اخترته أنت لا يُمس
    mutating func groom(_ f: Groom.Found, _ smart: (title: String, from: String)?) {
        groomed = Groom.version
        if mark == nil { mark = f.sign }
        if dated == nil { dated = f.dated }
        if hue == nil { hue = f.hue }
        if holder.isEmpty, let h = f.holder { holder = h }
        if number.isEmpty, let n = f.number { number = n }
        if (line ?? "").isEmpty, let s = smart?.from, !s.isEmpty { line = s }
        var l = [f.title, smart?.title, title].compactMap { $0 }.filter { !$0.isEmpty }
        l = l.enumerated().filter { i, s in l.firstIndex(of: s) == i }.map(\.element)
        ideas = l.isEmpty ? nil : l
        // اسم جاء من اسم الملف: نضع مكانه اسمًا يُقرأ، والأول يبقى في الاقتراحات
        let plain = !title.contains { ("\u{0600}"..."\u{06FF}").contains($0) }
        if kind == .other, titled != true, title.isEmpty || (Lingo.arabic && plain), let n = l.first, n != title { title = n }
    }
}
