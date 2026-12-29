import Foundation

/// ما تحت الطائرة وعلى جانبيها. الأسماء كلها داخل التطبيق
struct Mark: Equatable {
    enum Kind: Character { case city = "c", island = "i", sea = "s", hills = "m", cape = "p" }
    let home: String
    let latin: String
    let spot: Airway.Spot
    let kind: Kind
    /// نقول «فوقها» إذا كنا أقرب من هذا، بالكيلومتر
    let under: Double
    /// ونقول «على يمينك» إذا كنا أقرب من هذا. صفر: لا نذكرها من بعيد
    let see: Double
    var name: String { Lingo.arabic ? home : latin }
}

enum Below {
    /// الاسم | باللاتيني | خط العرض | خط الطول | النوع | فوقها | نراها من
    private static let text = """
    بولونيا|Bologna|44.49|11.34|c|25|40
    جبال الأبنين|Apennines|44.10|11.05|m|32|0
    فلورنسا|Florence|43.77|11.25|c|28|90
    سيينا|Siena|43.32|11.33|c|24|40
    بيزا|Pisa|43.72|10.40|c|22|70
    ليفورنو|Livorno|43.55|10.31|c|20|0
    غروسيتو|Grosseto|42.76|11.11|c|22|0
    جزيرة إلبا|Elba|42.78|10.28|i|18|90
    جزيرة جيليو|Giglio|42.36|10.90|i|12|0
    جزيرة مونتكريستو|Montecristo|42.33|10.31|i|10|0
    كورسيكا|Corsica|42.15|9.10|i|70|190
    روما|Rome|41.90|12.50|c|38|170
    سردينيا|Sardinia|40.10|9.10|i|100|230
    كالياري|Cagliari|39.22|9.12|c|28|0
    نابولي|Naples|40.85|14.27|c|32|150
    بركان فيزوف|Vesuvius|40.82|14.43|m|12|0
    صقلية|Sicily|37.60|14.10|i|110|360
    باليرمو|Palermo|38.12|13.36|c|26|110
    جبل إتنا|Mount Etna|37.75|15.00|m|22|150
    كاتانيا|Catania|37.50|15.09|c|22|60
    تراباني|Trapani|38.02|12.51|c|20|0
    جزيرة أوستيكا|Ustica|38.71|13.18|i|10|0
    جزر إيغادي|Egadi Islands|37.95|12.20|i|18|80
    جزيرة بانتيليريا|Pantelleria|36.78|11.99|i|12|90
    جزيرة لامبيدوزا|Lampedusa|35.50|12.60|i|10|90
    مالطا|Malta|35.90|14.45|i|22|140
    جزر جالطة|Galite Islands|37.53|8.93|i|12|0
    بنزرت|Bizerte|37.27|9.87|c|24|60
    الرأس الطيب|Cap Bon|37.08|11.04|p|18|80
    غار الملح|Ghar el Melh|37.17|10.19|p|12|0
    تونس|Tunis|36.80|10.18|c|26|80
    نابل|Nabeul|36.45|10.73|c|18|0
    الحمامات|Hammamet|36.40|10.62|c|14|0
    سوسة|Sousse|35.83|10.64|c|22|60
    المنستير|Monastir|35.77|10.83|c|14|0
    القيروان|Kairouan|35.68|10.10|c|22|50
    صفاقس|Sfax|34.74|10.76|c|24|70
    قرقنة|Kerkennah|34.71|11.20|i|18|50
    قابس|Gabès|33.88|10.10|c|22|50
    جزيرة جربة|Djerba|33.80|10.88|i|22|90
    قفصة|Gafsa|34.42|8.78|c|24|60
    توزر|Tozeur|33.92|8.13|c|22|60
    شط الجريد|Chott el Djerid|33.70|8.40|p|36|90
    طبرقة|Tabarka|36.95|8.76|c|18|0
    عنابة|Annaba|36.90|7.77|c|24|60
    قسنطينة|Constantine|36.37|6.61|c|26|60
    بجاية|Béjaïa|36.75|5.06|c|22|50
    الجزائر|Algiers|36.75|3.06|c|34|110
    وهران|Oran|35.70|-0.63|c|28|80
    طرابلس|Tripoli|32.89|13.19|c|30|110
    جبال الألب|The Alps|46.40|10.40|m|95|0
    جبال الدولوميت|Dolomites|46.45|11.85|m|40|0
    بولزانو|Bolzano|46.50|11.35|c|20|0
    ترينتو|Trento|46.07|11.12|c|18|0
    بحيرة غاردا|Lake Garda|45.65|10.68|p|24|60
    فيرونا|Verona|45.44|10.99|c|22|50
    البندقية|Venice|45.44|12.33|c|24|80
    ميلانو|Milan|45.46|9.19|c|32|100
    تورينو|Turin|45.07|7.69|c|28|70
    جنوة|Genoa|44.41|8.93|c|26|80
    نيس|Nice|43.70|7.27|c|24|70
    مرسيليا|Marseille|43.30|5.37|c|28|90
    ليون|Lyon|45.76|4.84|c|28|70
    باريس|Paris|48.86|2.35|c|38|130
    جبل مون بلان|Mont Blanc|45.83|6.87|m|24|110
    جنيف|Geneva|46.20|6.14|c|22|60
    زيورخ|Zurich|47.38|8.54|c|24|60
    ميونخ|Munich|48.14|11.58|c|28|90
    إنسبروك|Innsbruck|47.27|11.39|c|18|0
    فيينا|Vienna|48.21|16.37|c|30|90
    فرانكفورت|Frankfurt|50.11|8.68|c|28|70
    برلين|Berlin|52.52|13.40|c|34|110
    بروكسل|Brussels|50.85|4.35|c|26|70
    أمستردام|Amsterdam|52.37|4.90|c|28|80
    لندن|London|51.51|-0.13|c|40|130
    برشلونة|Barcelona|41.39|2.17|c|30|110
    مدريد|Madrid|40.42|-3.70|c|36|120
    فالنسيا|Valencia|39.47|-0.38|c|26|70
    جزيرة مايوركا|Mallorca|39.62|2.98|i|45|140
    جزيرة مينوركا|Menorca|39.97|4.08|i|24|90
    لشبونة|Lisbon|38.72|-9.14|c|32|100
    جبل طارق|Gibraltar|36.14|-5.35|p|22|100
    سبليت|Split|43.51|16.44|c|22|60
    زغرب|Zagreb|45.81|15.98|c|24|60
    بلغراد|Belgrade|44.79|20.45|c|26|70
    تيرانا|Tirana|41.33|19.82|c|22|60
    باري|Bari|41.12|16.87|c|24|70
    أثينا|Athens|37.98|23.73|c|32|120
    جزيرة كريت|Crete|35.25|24.90|i|75|200
    إسطنبول|Istanbul|41.01|28.98|c|42|140
    إزمير|Izmir|38.42|27.14|c|26|70
    جزيرة قبرص|Cyprus|35.05|33.20|i|70|190
    الإسكندرية|Alexandria|31.20|29.92|c|28|90
    القاهرة|Cairo|30.04|31.24|c|38|120
    أهرامات الجيزة|Giza Pyramids|29.98|31.13|p|8|0
    قناة السويس|Suez Canal|30.60|32.30|p|35|80
    المدينة المنورة|Medina|24.47|39.61|c|32|120
    مكة المكرمة|Mecca|21.42|39.83|c|34|150
    جدة|Jeddah|21.49|39.19|c|30|80
    الرياض|Riyadh|24.71|46.68|c|38|100
    الدوحة|Doha|25.29|51.53|c|28|80
    دبي|Dubai|25.20|55.27|c|32|110
    مضيق صقلية|Strait of Sicily|37.15|11.60|s|75|0
    خليج تونس|Gulf of Tunis|37.02|10.55|s|38|0
    خليج الحمامات|Gulf of Hammamet|36.10|11.00|s|55|0
    خليج قابس|Gulf of Gabès|34.10|10.80|s|80|0
    البحر الليغوري|Ligurian Sea|43.50|9.00|s|120|0
    البحر التيراني|Tyrrhenian Sea|40.00|12.00|s|290|0
    البحر الأدرياتيكي|Adriatic Sea|43.00|15.20|s|330|0
    البحر الأيوني|Ionian Sea|38.20|18.60|s|330|0
    بحر إيجه|Aegean Sea|38.30|25.20|s|300|0
    خليج ليون|Gulf of Lion|42.80|4.10|s|140|0
    البحر الأحمر|Red Sea|22.50|37.50|s|900|0
    الخليج العربي|Persian Gulf|26.80|51.50|s|420|0
    البحر الأسود|Black Sea|43.20|34.50|s|560|0
    البحر المتوسط|Mediterranean Sea|36.50|16.00|s|2300|0
    """

    static let all: [Mark] = text.split(separator: "\n").compactMap { l in
        let p = l.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        guard p.count == 7, let la = Double(p[2]), let lo = Double(p[3]), let k = p[4].first.flatMap(Mark.Kind.init(rawValue:)), let u = Double(p[5]), let s = Double(p[6]) else { return nil }
        return Mark(home: p[0], latin: p[1], spot: .init(lat: la, lon: lo), kind: k, under: u, see: s)
    }

    /// أقرب مكان نقف فوقه: مدينة أو جزيرة أولًا، ثم البحر باسمه
    static func mark(_ s: Airway.Spot) -> Mark? {
        let near = all.map { ($0, Airway.km($0.spot, s)) }.filter { $0.1 <= $0.0.under }
        if let m = near.filter({ $0.0.kind != .sea && $0.0.kind != .hills }).min(by: { $0.1 / $0.0.under < $1.1 / $1.0.under }) {
            // جزيرة كبيرة قريبة لكننا فوق الماء: نذكر البحر
            if m.0.under < 45 || Coast.isLand(s) { return m.0 }
        }
        if Coast.isLand(s) { return near.first { $0.0.kind == .hills }?.0 }
        return near.filter { $0.0.kind == .sea }.min { $0.0.under < $1.0.under }?.0
    }

    /// «فوق البحر التيراني»، «قرب ليون»، «فوق البحر»
    static func line(_ s: Airway.Spot) -> String {
        if let m = mark(s) { return L("فوق %@", m.name) }
        if !Coast.isLand(s) { return L("فوق البحر") }
        if let c = city(s) { return L("قرب %@", c) }
        return L("فوق اليابسة")
    }
    private static let ports: [Airport] = Airports.everywhere
    private static func city(_ s: Airway.Spot) -> String? {
        ports.lazy.filter { abs($0.lat - s.lat) < 1.4 && abs($0.lon - s.lon) < 2.4 }
            .map { ($0, Airway.km(.init(lat: $0.lat, lon: $0.lon), s)) }.filter { $0.1 < 110 }.min { $0.1 < $1.1 }?.0.city
    }

    // MARK: ما ستمر به

    struct Sight: Equatable, Identifiable {
        enum Where: Equatable { case under, right, left }
        var mark: Mark
        var at: Where
        var done: Double            // أين على الطريق
        var minute: Double          // بعد كم دقيقة من الإقلاع
        var id: String { mark.latin }
        var place: String {
            switch at {
            case .under: return L("تحتك")
            case .right: return L("على يمينك")
            case .left: return L("على يسارك")
            }
        }
    }

    /// ما يستحق النظر إليه من النافذة، بترتيب المرور به
    static func sights(_ w: Airway) -> [Sight] {
        var l: [Sight] = []
        for m in all where m.kind != .sea && m.kind != .hills || m.see > 0 {
            let f = w.along(m.spot), x = w.side(m.spot)
            guard f > 0.05, f < 0.97 else { continue }
            if abs(x) <= m.under { l.append(Sight(mark: m, at: .under, done: f, minute: w.minutes(f))) }
            else if abs(x) <= m.see { l.append(Sight(mark: m, at: x > 0 ? .right : .left, done: f, minute: w.minutes(f))) }
        }
        // اثنان في اللحظة نفسها: يبقى الأكبر
        var out: [Sight] = []
        for s in l.sorted(by: { $0.mark.see > $1.mark.see }) where !out.contains(where: { $0.at == s.at && abs($0.minute - s.minute) < 3.5 }) { out.append(s) }
        return Array(out.sorted { $0.done < $1.done })
    }

    /// مقعدك يمينًا أو يسارًا. مقاعد الوسط لا نافذة لها
    static func seat(_ s: String) -> Sight.Where? {
        guard let c = s.uppercased().last(where: \.isLetter) else { return nil }
        return "ABC".contains(c) ? .left : "DEFHJK".contains(c) ? .right : nil
    }
}
