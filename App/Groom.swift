import UIKit

/// يلبس الوثيقة ثوبها وحده: اسم قصير، ورمز، ولون صفحتها، ومن صاحبها. كله داخل الهاتف، ومرة واحدة لكل وثيقة
enum Groom {
    /// زِدها حين تتحسّن، فتُراجع الوثائق من جديد
    static let version = 5
    static let kinds: Set<DocKind> = [.other, .certificate, .contract, .insurance, .car, .hotel]

    struct Found { var facts: [Fact] = []; var title: String?; var unit: String?; var sign: String?; var number: String?; var dated: Date?; var hue: [Double]?; var holder: String? }

    /// كلمات بحروف موحّدة، بينها فراغ واحد
    static func flat(_ s: String) -> String { " " + Find.fold(s).split { !$0.isLetter && !$0.isNumber }.joined(separator: " ") + " " }

    /// ما تقوله الوثيقة عن نفسها بلغات أوروبا، وما نسمّيه نحن. الأدق أولًا
    private static let words: [(String, String)] = [
        ("incident report|rapporto di incidente|rapport d incident|unfallbericht|denuncia di infortunio", "تقرير حادثة"),
        ("share certificate|stock certificate|certificate of shares|certificato azionario|aktienurkunde", "شهادة ملكية"),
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
        ("work experience|certificate of employment|attestato di servizio|certificato di servizio|attestation de travail|arbeitszeugnis|شهاده خبره", "شهادة خبرة"),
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
        ("chart.pie.fill", ["shares ", "share certificate", "share class", "shareholder", "azioni ", "azionist", "aktie"]),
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

    /// أقسام الشركات والمستشفيات والمختبرات كما تُكتب بلغات أوروبا، وأسماؤها عندنا
    private static let units: [(String, String)] = [
        ("anomalous materials", "المواد الشاذة"),
        ("theoretical physics|fisica teorica|theoretische physik|physique theorique", "الفيزياء النظرية"),
        ("research and development|research development|ricerca e sviluppo|forschung und entwicklung|recherche et developpement", "البحث والتطوير"),
        ("human resources|hr|risorse umane|ressources humaines|personalabteilung|personnel|personale", "الموارد البشرية"),
        ("information technology|it|informatica|informatique|edv", "تقنية المعلومات"),
        ("customer service|customer support|servizio clienti|service client|kundendienst", "خدمة العملاء"),
        ("legal affairs|legal|affari legali|ufficio legale|rechtsabteilung", "الشؤون القانونية"),
        ("accounting|contabilita|comptabilite|buchhaltung", "المحاسبة"),
        ("administration|amministrazione|verwaltung", "الإدارة"),
        ("finance|finanza|finanze|finanzen|finances", "المالية"),
        ("marketing", "التسويق"),
        ("sales|vendite|ventes|verkauf|vertrieb", "المبيعات"),
        ("purchasing|acquisti|achats|einkauf", "المشتريات"),
        ("logistics|logistica|logistique|logistik", "الخدمات اللوجستية"),
        ("warehouse|magazzino|entrepot|lager", "المستودع"),
        ("production|produzione|produktion", "الإنتاج"),
        ("maintenance|manutenzione|wartung", "الصيانة"),
        ("engineering|ingegneria|ingenierie", "الهندسة"),
        ("security|sicurezza|securite|sicherheit", "الأمن"),
        ("kitchen|cucina|cuisine|kuche", "المطبخ"),
        ("restaurant|ristorante", "المطعم"),
        ("reception|front office|ricevimento|empfang|rezeption", "الاستقبال"),
        ("housekeeping|hauswirtschaft", "خدمة الغرف"),
        ("emergency|pronto soccorso|urgences|notaufnahme", "الطوارئ"),
        ("cardiology|cardiologia|cardiologie|kardiologie", "أمراض القلب"),
        ("radiology|radiologia|radiologie", "الأشعة"),
        ("surgery|chirurgia|chirurgie", "الجراحة"),
        ("pediatrics|paediatrics|pediatria|pediatrie|padiatrie", "طب الأطفال"),
        ("orthopedics|orthopaedics|ortopedia|orthopedie|orthopadie", "العظام"),
        ("physics|fisica|physik|physique", "الفيزياء"),
        ("chemistry|chimica|chemie|chimie", "الكيمياء"),
        ("biology|biologia|biologie", "الأحياء"),
        ("materials|materiali|materiaux", "المواد"),
        ("research|ricerca|forschung|recherche", "البحث")
    ]
    static func arabic(unit s: String) -> String? {
        let t = flat(s)
        return units.first { $0.0.split(separator: "|").contains { t == " \($0) " } }?.1 ?? units.first { $0.0.split(separator: "|").contains { $0.count > 3 && t.contains(" \($0) ") } }?.1
    }
    /// القسم المكتوب في الاستمارة. أولها في الصفحة هو قسم صاحبها، وما بعده للشهود
    static func unit(_ lines: [String]) -> String? {
        let s = lines.joined(separator: "\n")
        if let r = try? NSRegularExpression(pattern: #"(?i)(?<!\p{L})(?:department|dept|division|dipartimento|reparto|abteilung|d[eé]partement|departamento|القسم)(?!\p{L})\.?(?:[ \t]*[:：]|[ \t]{2,})[ \t_.:]*(\p{L}[\p{L}&'’\-]*(?: [\p{L}&'’\-]+){0,4})([ \t]*[:：])?"#) {
            for m in r.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
                guard let k = Range(m.range(at: 1), in: s) else { continue }
                var w = s[k].split(separator: " ")
                if m.range(at: 2).location != NSNotFound { w.removeLast() }     // هذه الكلمة عنوان الخانة التي بعدها
                let v = w.joined(separator: " ")
                if v.count > 1, v.count <= 34 { return v }
            }
        }
        // لم تُقرأ الخانة: اسم قسم نعرفه قبل كلمة مختبر أو قسم
        let t = flat(s)
        return units.flatMap { $0.0.split(separator: "|") }.compactMap { p in
            ["lab", "laboratory", "department", "division"].compactMap { t.range(of: " \(p) \($0) ")?.lowerBound }.min().map { (String(p), $0) }
        }
        .min { $0.1 < $1.1 }?.0.capitalized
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
        // تاريخ الميلاد أو تأسيس الشركة ليس تاريخ الورقة
        let not = ["birth", "born", "nascita", "nato ", "nata ", "naissance", "geboren", "geburt", "incorporation", "costituzione", "ميلاد", "مولود"]
        return lines.lazy.filter { l in !not.contains(where: Find.fold(l).contains) }.flatMap(DocReader.dates).first { $0 < Date().addingTimeInterval(86400) && c.component(.year, from: $0) > 1950 }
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
        if d.kind == .other || d.kind == .certificate { f.title = title(lines, d.title); f.number = number(lines) }
        f.unit = unit(lines).map { Lingo.arabic ? arabic(unit: $0) ?? $0 : $0 }
        let career = Career.read(lines)
        f.facts = career ?? Facts.find(lines, kind: d.kind)
        f.sign = sign(lines)
        f.dated = career?.first { $0.name == Career.issued }?.day ?? day(lines)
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
        if facts?.isEmpty != false, !f.facts.isEmpty { facts = f.facts }
        // شهادة خبرة قُرئت من قبل ناقصة: نضيف ما فاتنا، وما كتبته أنت يبقى. وتاريخها يوم صدورها، لا يوم ميلادك
        if f.facts.contains(where: { $0.name == Career.duties || $0.name == Career.issued }) {
            let have = Set((facts ?? []).map(\.name))
            facts = (facts ?? []) + f.facts.filter { !have.contains($0.name) }
            if let d = fact(Career.issued)?.day { dated = d }
            else if let d = dated, let a = fact("البداية")?.day, d < a { dated = nil }
        }
        if holder.isEmpty, let h = f.holder { holder = h }
        if number.isEmpty, let n = f.number { number = n }
        if (line ?? "").isEmpty {
            if let u = f.unit { line = u; unit = true } else if let c = f.facts.first(where: { $0.name == Facts.company }) { line = c.value } else if let s = smart?.from, !s.isEmpty { line = s }
        }
        // ما اقترحناه من قبل يبقى، ومنه اسم الملف الأول
        var l = ([f.title, smart?.title] + (ideas ?? []) + [title, f.facts.first { $0.name == Facts.company }?.value]).compactMap { $0 }.filter { !$0.isEmpty }
        l = l.enumerated().filter { i, s in l.firstIndex(of: s) == i }.map(\.element)
        ideas = l.isEmpty ? nil : l
        // اسم جاء من اسم الملف: نضع مكانه اسمًا يُقرأ، والأول يبقى في الاقتراحات
        let plain = !title.contains { ("\u{0600}"..."\u{06FF}").contains($0) }
        // سمّيناها «شهادة أسهم» في نسخة سابقة
        if kind == .certificate, titled != true, title == "شهادة أسهم" { title = "" }
        if kind == .other || (kind == .certificate && title.isEmpty), titled != true, title.isEmpty || (Lingo.arabic && plain), let n = l.first, n != title { title = n }
    }
}
