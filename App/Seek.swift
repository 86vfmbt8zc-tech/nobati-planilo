import Foundation

/// تبحث في بريدك بكلمتك أنت، عربية كانت أو غيرها، فيجد الرسائل باللغة التي كُتبت بها.
/// «رحلة قطار» تصير: كل ما أرسلته شركات القطار، وكل عنوان فيه treno أو train أو zug
enum Seek {
    /// كلماتك | ما نبحث عنه في جيميل. الموضوع أدق من النص، والمرسل أدق منهما
    private static let text = """
    قطار,قطارات,ترينو,تران,ترام,سكه,القطار,train,treno,zug,tram|from:trenitalia,from:italotreno,from:oebb,from:bahn,from:sbb,from:thetrainline,from:omio,subject:treno,subject:train,subject:zug,frecciarossa,frecciargento,frecciabianca,intercity,eurocity,railjet
    حافله,حافلات,باص,كار,اوتوبيس,bus,autobus,pullman|from:flixbus,from:itabus,from:nomago,from:busradar,subject:bus,subject:autobus,subject:pullman,subject:حافله
    طائره,طائرات,طياره,طيران,تياره,جويه,flight,volo,vol,flug,plane,aereo|"boarding pass","carta d'imbarco","carte d'embarquement",subject:flight,subject:volo,subject:vol,subject:flug,subject:"e-ticket",from:nouvelair,from:tunisair,from:ryanair,from:wizzair,from:ita-airways,from:airalgerie,from:easyjet,from:transavia,from:lufthansa,from:volotea
    فندق,فنادق,نزل,اوتيل,مبيت,hotel,albergo|from:booking.com,from:airbnb,from:hotels.com,from:agoda,from:expedia,subject:hotel,subject:albergo,"check-in"
    تذكره,تذاكر,تيكي,بطاقه سفر,ticket,biglietto,billet|subject:ticket,subject:biglietto,subject:biglietti,subject:billet,subject:fahrkarte,subject:"e-ticket",subject:tickets,"boarding pass"
    حجز,حجوزات,حجوز,رزرفاسيون,booking,prenotazione,reservation|category:reservations,subject:booking,subject:prenotazione,subject:reservation,subject:buchung,subject:reservierung
    تامين,insurance,assicurazione,versicherung,assurance|assicurazione,insurance,versicherung,assurance,polizza,تأمين
    عقد,عقود,كونترا,contract,contratto,vertrag,contrat|contratto,contract,vertrag,arbeitsvertrag,contrat,عقد
    راتب,رواتب,شهريه,خلاص,اجر,salary,stipendio,gehalt,lohn|"busta paga",cedolino,stipendio,payslip,salary,lohnzettel,lohnabrechnung,gehalt,"fiche de paie",راتب
    فاتوره,فواتير,invoice,fattura,rechnung,facture|fattura,invoice,rechnung,facture,فاتورة
    ايصال,وصل,وصولات,receipt,ricevuta|ricevuta,receipt,quittung,beleg,"payment confirmation","conferma di pagamento"
    طلبيه,طلب,طلبات,طرد,توصيل,شحنه,كولي,باكو,order,ordine,pacco,delivery|subject:ordine,subject:order,subject:bestellung,subject:commande,subject:spedizione,subject:consegna,subject:delivery,subject:shipped,from:dhl,from:ups,from:gls,from:brt,from:sda
    بنك,بانكا,حساب,كشف,bank,banca|"estratto conto","bank statement",kontoauszug,subject:banca,subject:bank,subject:bonifico
    موعد,مواعيد,رنديفو,appointment,appuntamento,termin|appuntamento,appointment,termin,"rendez-vous",موعد
    طبيب,صحه,تحاليل,مستشفى,doctor,medico,arzt|subject:medico,subject:visita,subject:referto,subject:arzt,subject:doctor,sanitario,ospedale
    اقامه,تجديد,كيستورا,permesso,soggiorno|"permesso di soggiorno",questura,soggiorno,aufenthaltstitel,"residence permit"
    جواز,باسبور,passport,passaporto,reisepass|passaporto,passport,reisepass,passeport,consolato,جواز
    تاشيره,فيزا,visa,visto,visum|subject:visa,subject:visto,subject:visum,visa
    كراء,ايجار,سكن,rent,affitto,miete|affitto,locazione,rent,miete,loyer
    سياره,كرهبه,car,auto,macchina|subject:auto,subject:car,noleggio,"rent a car","bollo auto",targa,subject:macchina
    ضريبه,ضرائب,اداءات,tax,tasse,steuer|"agenzia delle entrate","certificazione unica",subject:730,f24,subject:tax,subject:tasse,steuerbescheid
    شهاده,شهادات,دبلوم,certificate,certificato,diploma|certificato,certificate,attestato,diploma,zeugnis,شهادة
    يناير,جانفي,january,gennaio,januar,janvier|january,gennaio,januar,janvier,يناير
    فبراير,فيفري,february,febbraio|february,febbraio,februar,février,فبراير
    مارس,march,marzo|march,marzo,märz,mars,مارس
    ابريل,افريل,april,aprile|april,aprile,avril,أبريل
    مايو,ماي,maggio|may,maggio,mai,مايو
    يونيو,جوان,june,giugno|june,giugno,juni,juin,يونيو
    يوليو,جويليه,july,luglio|july,luglio,juli,juillet,يوليو
    اغسطس,اوت,august,agosto|august,agosto,août,أغسطس
    سبتمبر,september,settembre|september,settembre,septembre,سبتمبر
    اكتوبر,october,ottobre|october,ottobre,oktober,octobre,أكتوبر
    نوفمبر,november|november,novembre,نوفمبر
    ديسمبر,december,dicembre|december,dicembre,dezember,décembre,ديسمبر
    """
    private struct Idea { let mine: [String]; let theirs: [String] }
    private static let ideas: [Idea] = text.split(separator: "\n").compactMap { l in
        let p = l.split(separator: "|", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        return p.count == 2 ? Idea(mine: p[0].split(separator: ",").map { Find.fold(String($0)) }, theirs: p[1].split(separator: ",").map(String.init)) : nil
    }
    /// كلمات تصف الطلب ولا تصف الرسالة
    private static let idle: Set<String> = Set(["في", "عن", "من", "الي", "على", "علي", "كل", "متاع", "تاع", "بتاع", "حق", "رساله", "رسائل", "رسايل", "ايميل", "ايمايل", "بريد", "ابحث", "لوج", "وين", "اين", "the", "of", "for", "my", "il", "la", "di", "email", "mail"].map(Find.fold))
    /// كلمة عامة: «رحلة قطار» هي القطار، و«رحلة» وحدها هي أي سفر
    private static let wide: Set<String> = Set(["رحله", "رحلات", "سفر", "سفره", "سفريه", "تذكره", "تذاكر", "حجز", "حجوزات", "trip", "viaggio", "ticket", "biglietto", "booking"].map(Find.fold))

    /// ما يُرسل إلى جيميل، من الأدق إلى الأوسع. نأخذ أول ما يجيب
    static func queries(_ q: String) -> [String] {
        let raw = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return [] }
        // من يعرف لغة البحث في جيميل يكتبها كما هي
        if raw.contains(":") || raw.contains("\"") { return [raw] }
        let words = Find.fold(raw).split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "." || $0 == "@" || $0 == "-") }).map(String.init).filter { !idle.contains($0) }
        guard !words.isEmpty else { return [raw] }
        let sharp = words.filter { !wide.contains(bare($0)) }
        var groups: [String] = []
        for w in sharp.isEmpty ? words : sharp { let g = group(w); if !groups.contains(g) { groups.append(g) } }
        if sharp.isEmpty, words.contains(where: { bare($0).hasPrefix("رحل") || bare($0).hasPrefix("سفر") || $0 == "trip" || $0 == "viaggio" }) {
            groups = [any(["category:reservations"] + theirs("طائره") + theirs("قطار"))]
        }
        let all = groups.joined(separator: " ")
        var out = [all + " -category:promotions", all]
        if groups.count > 1 { out.append("{" + groups.map { $0.hasPrefix("{") ? String($0.dropFirst().dropLast()) : $0 }.joined(separator: " ") + "} -category:promotions") }
        // كما كتبتها أنت، فقد تكون الكلمة في الرسالة بالعربية
        if !out.contains(raw) { out.append(raw) }
        return out
    }

    private static func theirs(_ key: String) -> [String] { ideas.first { $0.mine.contains(key) }?.theirs ?? [] }
    private static func any(_ l: [String]) -> String { l.count == 1 ? l[0] : "{" + l.joined(separator: " ") + "}" }
    /// بلا «ال» و«وال» و«بال» و«لل»
    static func bare(_ w: String) -> String {
        for p in ["وال", "بال", "فال", "كال", "ال", "لل"] where w.hasPrefix(p) && w.count - p.count >= 3 { return String(w.dropFirst(p.count)) }
        return w
    }
    private static func group(_ w: String) -> String {
        let b = bare(w)
        if let i = ideas.first(where: { $0.mine.contains(b) || $0.mine.contains(w) }) ?? ideas.first(where: { i in i.mine.contains { $0.count >= 4 && (b.hasPrefix($0) || Find.near(b, $0)) } }) { return any(i.theirs) }
        // مدينة: كما تُكتب على التذاكر
        var cities = Set<String>()
        for x in Stations.all where x.names.contains(b) || x.names.contains(w) {
            for n in x.names where Find.arabic(n) == 0 { cities.insert(n.split(separator: " ").first.map(String.init) ?? n) }
        }
        for a in Airports.everywhere {
            let home = Find.fold(a.home)
            if home == b || home == w { cities.insert((a.latin ?? a.home).lowercased()) }
        }
        cities = cities.filter { Find.arabic($0) == 0 }
        if !cities.isEmpty { return any(cities.sorted().map { $0.contains(" ") ? "\"\($0)\"" : $0 }) }
        return w
    }

    /// بطاقات صعود وتذاكر وصلت كرابط لا كمرفق: زر «أضف إلى محفظة أبل» داخل الرسالة
    static func passes(_ html: String) -> [URL] {
        var out: [URL] = []
        for m in html.matches(of: #/<a\b[^>]*?href\s*=\s*(?:"([^"]+)"|'([^']+)')[^>]*>(.{0,900}?)<\/a>/#.ignoresCase().dotMatchesNewlines()) {
            let u = String(m.1 ?? m.2 ?? "").replacingOccurrences(of: "&amp;", with: "&"), inside = m.3.lowercased(), l = u.lowercased()
            let named = inside.contains("apple") && (inside.contains("wallet") || inside.contains("badge") || inside.contains("pass"))
            guard l.hasPrefix("https://"), l.contains(".pkpass") || l.contains("wallet/apple") || l.contains("apple-wallet") || l.contains("applewallet") || l.contains("passbook") || named,
                  !l.contains("google"), !l.contains("support.apple.com"), !l.contains("apps.apple.com"), !l.contains("itunes.apple.com"), let x = URL(string: u), !out.contains(x) else { continue }
            out.append(x)
        }
        return out
    }
}
