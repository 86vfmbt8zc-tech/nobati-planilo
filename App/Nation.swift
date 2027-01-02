import Foundation
import UIKit

/// بلد يصدر وثائق: اسمه ونسبته وعلمه، وما يُكتب على وثائقه.
/// الأعلام من مشروع flag-icons المفتوح، والحدود من بيانات نيتشرل إيرث المفتوحة
struct Nation: Decodable, Identifiable, Hashable {
    let id: String              // TN
    let iso: String             // TUN، كما في سطور الجواز
    let name: String            // تونس
    let he: String              // تونسي
    let en: String
    let state: String           // الاسم الرسمي كما على الوثيقة
    let say: [String]           // اسم الدولة بلغات وثائقها
    let docs: [String]          // عناوين لا تكتبها إلا هي
    let maybe: [String]         // عناوين تشترك فيها دول
    let deep: [Double]
    let eu: Bool                // رخصتها وجوازها على الشكل الأوروبي
    let green: Bool             // جوازها أخضر
    let shapes: [String]        // أشكال لمعتها الأربعة: زهرتها أو شجرتها أو نقشتها
    let short: String           // اسمها بلغتها، يدور حول الختم
    let tones: [[Double]]       // لونا علمها
    let scene: String           // منظرها على الغلاف: معالمها وأرضها
    let tile: String            // نقشة بلاطها خلفه
    let skin: [Double]?         // لون قماش جوازها. له غلاف مرسوم

    /// اسم البلد كما يُعرض. والمحفوظ في الوثيقة يبقى اسمه العربي
    var label: String { Lingo.arabic ? name : Lingo.locale.localizedString(forRegionCode: id) ?? en }
    var she: String { he + "ة" }
    var flag: String { "Nations/flag-" + id }
    var map: String { "Nations/map-" + id }
    var pattern: String { "Tiles/" + tile }
    /// غلاف جوازها
    var jacket: String? { skin == nil ? nil : "Passports/" + id }
    /// المنظر يتبدّل مع الوثيقة: طريق للرخصة وأوراق السيارة، ومدينة للإقامة، ومعالم البلد لغيرها
    func view(_ k: DocKind) -> String {
        "Scenes/" + ([.license, .car].contains(k) ? scene + "-road" : k == .residence && scene == "roma" ? "firenze" : scene)
    }
    /// الاسم الرسمي مكتوب بالعربية
    var arabic: Bool { Find.arabic(state) > 3 }

    static func == (a: Nation, b: Nation) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    // MARK: القائمة

    static let all: [Nation] = {
        guard let u = Bundle.main.url(forResource: "nations", withExtension: "json"), let d = try? Data(contentsOf: u) else { return [] }
        return (try? JSONDecoder().decode([Nation].self, from: d)) ?? []
    }()
    /// بكل ما قد يُكتب في خانة الدولة: تونس، TUN، Tunisia، تونسي
    private static let index: [String: Nation] = {
        var o: [String: Nation] = [:]
        for n in all { for k in [n.name, n.iso, n.id, n.en, n.he, n.she] + n.say { let f = Find.fold(k); if o[f] == nil { o[f] = n } } }
        for (k, i) in [("d", "DE"), ("italia", "IT"), ("tunisie", "TN"), ("tunisia", "TN"), ("algerie", "DZ"), ("algeria", "DZ"), ("maroc", "MA"), ("deutschland", "DE"), ("osterreich", "AT"), ("allemagne", "DE"), ("italie", "IT"), ("المملكه المتحده", "GB"), ("انجلترا", "GB"), ("الولايات المتحده", "US")] { o[k] = all.first { $0.id == i } }
        return o
    }()
    static func named(_ s: String) -> Nation? {
        guard !s.isEmpty else { return nil }
        return index[Find.fold(s.trimmingCharacters(in: .whitespacesAndNewlines))]
    }

    /// الأنواع التي تصدرها دولة
    static let kinds: Set<DocKind> = [.passport, .identity, .residence, .license, .car]
}

/// يعرف البلد والنوع من نص الوثيقة نفسها
enum Origin {
    /// زِدها حين تتحسّن المعرفة، فتُراجع الوثائق من جديد
    static let version = 4
    /// اخترت البلد بيدك: لا نراجعه أبدًا
    static let hand = 1000

    /// سطر مقسّم إلى كلمات موحّدة الحروف
    typealias Line = [[Character]]
    static func split(_ s: String) -> Line { Find.fold(s).split { !$0.isLetter && !$0.isNumber }.map(Array.init) }
    private static func key(_ phrase: String) -> Line { split(phrase).filter { $0.count > 3 || Find.arabic(String($0)) > 2 } }

    /// الكلمة نفسها ولو أخطأت الكاميرا في حرف منها
    private static func close(_ a: [Character], _ b: [Character]) -> Bool {
        if a == b { return true }
        guard b.count >= 5, abs(a.count - b.count) <= 1 else { return false }
        var i = 0
        while i < min(a.count, b.count), a[i] == b[i] { i += 1 }
        var j = 0
        while j < min(a.count, b.count) - i, a[a.count - 1 - j] == b[b.count - 1 - j] { j += 1 }
        return max(a.count, b.count) - i - j <= 1
    }
    /// كلمات العبارة كلها في سطر واحد، أو في سطرين متتاليين لاسم الدولة الطويل
    private static func says(_ lines: [Line], _ want: Line, wrap: Bool = false) -> Bool {
        guard !want.isEmpty else { return false }
        return lines.indices.contains { i in
            let here = lines[i] + (wrap && want.count > 1 && i + 1 < lines.count ? lines[i + 1] : [])
            return want.allSatisfy { w in here.contains { close($0, w) } }
        }
    }
    private static let keys: [(nation: Nation, say: [Line], docs: [Line], maybe: [Line])] = Nation.all.map { ($0, $0.say.map(key), $0.docs.map(key), $0.maybe.map(key)) }

    /// اسم الدولة الرسمي أقوى دليل بعد سطور الجواز. اسم البلد وحده لا يكفي، فقد يكون مكان الولادة
    static func nation(_ raw: [String]) -> Nation? {
        if let m = MRZ.parse(raw), let n = Nation.named(m.country) { return n }
        let lines = raw.map(split).filter { !$0.isEmpty }
        guard !lines.isEmpty else { return nil }
        var score: [(Nation, Int)] = []
        for k in keys {
            var s = k.say.filter { says(lines, $0, wrap: true) }.map { $0.count > 1 ? 6 : 2 }.max() ?? 0
            s += min(2, k.docs.filter { says(lines, $0) }.count) * 4
            if k.maybe.contains(where: { says(lines, $0) }) { s += 1 }
            if s > 0 { score.append((k.nation, s)) }
        }
        // لم يُقرأ اسم الدولة، فنفرّق بالكلمات: التونسية «الولادة» وثمانية أرقام، والجزائرية «الميلاد» ورقم من ثمانية عشر
        if DocReader.tunisian(raw) {
            let far = raw.contains { $0.contains(#/\b\d{18}\b/#) || Find.has($0, "الميلاد") }
            if let t = Nation.named(far ? "الجزائر" : "تونس") {
                if let i = score.firstIndex(where: { $0.0 == t }) { score[i].1 += 3 } else { score.append((t, 3)) }
            }
        }
        let best = score.sorted { $0.1 > $1.1 }
        guard let top = best.first, top.1 >= 3, best.count == 1 || top.1 > best[1].1 else { return nil }
        return top.0
    }

    /// اسم الدولة لم يُقرأ، لكن شكل الرقم أو كلمة واحدة تدل على بلدها
    static func clue(_ d: Doc, _ lines: [String]) -> Nation? {
        let all = lines + [d.number], t = all.joined(separator: "\n").uppercased()
        func word(_ w: String) -> Bool { all.contains { Find.has($0, w) } }
        switch d.kind {
        case .license:
            // الرخص الإيطالية: رقمها يبدأ بـU1، ومصدرها MIT-UCO أو MC ورمز المحافظة
            if word("patente") || word("italiana") || t.contains(#/\bU[1IL][0-9A-Z]{7}[A-Z]\b/#) || t.contains(#/\bMIT\s?-?\s?UCO\b/#) || t.contains(#/\bM(?:C|CTC)\s?-\s?[A-Z]{2}\b/#) { return Nation.named("إيطاليا") }
            if t.contains(#/\b\d{2}\s?\/\s?\d{6}\b/#) { return Nation.named("تونس") }
        case .identity:
            if t.contains(#/\bC[A-Z]\d{5}[A-Z]{2}\b/#) { return Nation.named("إيطاليا") }
        default: break
        }
        return nil
    }

    private static let titles: [(DocKind, [Line])] = ([
        (.license, ["patente di guida", "permis de conduire", "driving licence", "driver license", "fuhrerschein", "fuhrerausweis", "permiso de conduccion", "carta de conducao", "rijbewijs", "رخصة السياقة", "رخصة سياقة", "رخصة القيادة"]),
        (.residence, ["permesso di soggiorno", "titre de sejour", "carte de sejour", "aufenthaltstitel", "residence permit", "permiso de residencia", "بطاقة الإقامة", "بطاقة إقامة"]),
        (.identity, ["carta di identita", "carta d identita", "carte nationale d identite", "personalausweis", "identity card", "documento nacional de identidad", "بطاقة التعريف", "بطاقة الهوية", "البطاقة الوطنية"]),
        (.car, ["carta di circolazione", "documento unico di circolazione", "certificat d immatriculation"])
    ] as [(DocKind, [String])]).map { ($0.0, $0.1.map(key)) }
    /// النوع حين يكون عنوانه مكتوبًا، وعنوان واحد فقط
    static func kind(_ raw: [String]) -> DocKind? {
        if let m = MRZ.parse(raw), m.kind == .passport { return .passport }
        // جملة تذكر بطاقة الهوية، أو خانة رقمها في ورقة طويلة، ليست عنوانًا
        let t = raw.joined(separator: "\n"), lines = DocReader.names(t, field: DocReader.brief(t)).components(separatedBy: "\n").map(split).filter { !$0.isEmpty }
        let hit = titles.filter { $0.1.contains { says(lines, $0) } }.map(\.0)
        return hit.count == 1 ? hit[0] : nil
    }
    static func health(_ raw: [String]) -> Bool { says(raw.map(split), key("tessera sanitaria")) }

    /// حُفظت جوازًا أو بطاقة وهي ورقة تذكر رقمهما فقط: ما هي حقًا؟ ما قرأنا بلده أو اخترته بيدك لا يُراجع
    static func mistaken(_ d: Doc, _ lines: [String]) -> DocKind? {
        guard Nation.kinds.contains(d.kind), d.known != hand, d.country.isEmpty, MRZ.parse(lines) == nil, nation(lines) == nil else { return nil }
        let t = lines.joined(separator: "\n")
        guard let k = DocReader.kind(t) else { return DocReader.brief(t) ? nil : .other }
        return Nation.kinds.contains(k) ? nil : k
    }

    /// ما نعرفه من النص عن وثيقة محفوظة. لا يغيّر اسمًا كتبته أنت
    static func settle(_ d: Doc, _ lines: [String], nation seen: Nation? = nil, kind saw: DocKind? = nil, clues: Bool = true) -> Doc {
        var o = d
        o.holder = DocReader.tidy(d.holder)
        let card: Set<DocKind> = [.identity, .residence, .license]
        if health(lines) { if o.title.isEmpty, o.kind != .passport { o.title = "البطاقة الصحية" } }
        else if let k = kind(lines) ?? saw, k != o.kind, card.union([.other]).contains(o.kind), card.union([.passport, .car]).contains(k) { o.kind = k }
        if let n = nation(lines) ?? (clues ? clue(o, lines) : nil) ?? seen { o.country = n.name }
        else if let n = Nation.named(o.country) { o.country = n.name }      // TUN تصير تونس
        return o
    }
    /// clues: شكل الرقم يكفي، بعد أن قرأنا الصورة ولم نجد اسم الدولة. قبلها لا، فرخصة إيطالية قد يشبه رقمها رقمًا تونسيًا
    /// يكفيه نصه، أو بلده مكتوب من قبل. وكانت النسخ السابقة تكتب «تونس» على كل بطاقة تعريف عربية، فلا نصدّقها وحدها
    static func enough(_ o: Doc, _ lines: [String], clues: Bool = true) -> Bool {
        nation(lines) != nil || (clues && clue(o, lines) != nil) || (o.nation != nil && !(o.kind == .identity && o.nation?.id == "TN" && o.known == nil))
    }
}

extension Doc {
    /// البلد الذي أصدرها، إن كانت مما تصدره دولة
    var nation: Nation? { Nation.kinds.contains(kind) || title == "البطاقة الصحية" ? Nation.named(country) : nil }

    /// اسمها كما يُقال: «رخصة سياقة إيطالية»، «بطاقة تعريف تونسية»
    var formal: String {
        guard Nation.kinds.contains(kind), let n = Nation.named(country) else { return kind.name }
        guard Lingo.arabic else { return kind.name + " · " + n.label }
        switch kind {
        case .passport: return kind.name + " " + n.he
        case .identity: return (["TN", "DZ", "MA"].contains(n.id) ? L("بطاقة تعريف") : kind.name) + " " + n.she
        case .car: return L("أوراق سيارة %@", n.she)
        default: return kind.name + " " + n.she
        }
    }

    /// لون الغلاف من نوعها وبلدها
    var tone: [Double] {
        guard let n = nation else { return kind.rgb }
        func mix(_ a: [Double], _ b: [Double], _ k: Double) -> [Double] { zip(a, b).map { $0 * (1 - k) + $1 * k } }
        switch kind {
        case .passport: return n.skin ?? (n.green ? kind.rgb : n.eu ? [0.36, 0.07, 0.13] : [0.07, 0.11, 0.27])
        case .license: return n.eu ? [0.44, 0.15, 0.26] : mix(kind.rgb, n.deep, 0.45)
        case .residence: return mix(kind.rgb, n.deep, 0.25)
        case .car: return mix(kind.rgb, n.deep, 0.40)
        default: return n.deep
        }
    }
}
