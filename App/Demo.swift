import UIKit

/// وثائق نموذجية للتصوير في المحاكي. لا أثر لها في التطبيق على الهاتف
@MainActor
enum Demo {
    #if DEBUG && targetEnvironment(simulator)
    static let on = ProcessInfo.processInfo.arguments.contains("-demo")
    /// العلامات ساكنة في التجارب، إلا حين نصوّر حركتها
    static let still = on && !ProcessInfo.processInfo.arguments.contains("-moving")
    /// تبطيء الحركة عند التصوير، لأن المحاكي يفوّت لقطات
    static let pace: Double = ProcessInfo.processInfo.arguments.contains("-slow") ? 4 : 1
    /// زر محفظة أبل في التصوير: بطاقة صعود حقيقية تحتاج توقيع شركة
    static let pass = on && ProcessInfo.processInfo.arguments.contains("-pass")
    /// يعدّ الصور في الثانية والتطبيق يُمرَّر، ويكتبها كل ثانية: العدد، ثم أطول توقف بالملّي ثانية
    static let meter: Void = {
        guard ProcessInfo.processInfo.arguments.contains("-meter") else { return }
        final class Count: NSObject {
            var last = 0.0, start = 0.0, n = 0, worst = 0.0
            @objc func tick(_ l: CADisplayLink) {
                if last == 0 { last = l.timestamp; start = last; return }
                n += 1
                worst = max(worst, l.timestamp - last)
                last = l.timestamp
                guard last - start >= 1 else { return }
                let line = "\(Int((Double(n) / (last - start)).rounded())) \(Int(worst * 1000))\n"
                if let h = FileHandle(forWritingAtPath: "/tmp/kz-fps.txt") { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() } else { try? line.write(toFile: "/tmp/kz-fps.txt", atomically: false, encoding: .utf8) }
                (start, n, worst) = (last, 0, 0)
            }
        }
        let c = Count(), l = CADisplayLink(target: c, selector: #selector(Count.tick))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
    }()
    static let query = ProcessInfo.processInfo.arguments.contains("-find") ? "preavviso" : ""
    static let sway = ProcessInfo.processInfo.arguments.contains("-sway")
    static let dark = ProcessInfo.processInfo.arguments.contains("-dark")
    /// باب التطبيق في التجارب: مقفل فقط حين نجرّبه هو
    static let door = on && ProcessInfo.processInfo.arguments.contains("-door")
    /// أول بصمة لا تنجح، لتصوير العلامة الحمراء
    static var stranger = ProcessInfo.processInfo.arguments.contains("-stranger")
    static let wire: (() async throws -> Wire)? = on ? { DemoMail() } : nil
    /// مجلد النسخ التلقائي في التجارب، بدل شاشة الملفات
    static let folder: URL? = on ? {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("نسخ خزنة", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }() : nil
    /// كأن هاتفًا وُجّه إلى الشاشة
    static let watched: Eye.Lens? = !on ? nil : ProcessInfo.processInfo.arguments.contains("-watched") ? .phone : ProcessInfo.processInfo.arguments.contains("-peek") ? .person : nil
    /// منع اللقطة يعمل في التجارب حين نطلبه، وإلا خرجت صورها فارغة
    static let guarded = on && ProcessInfo.processInfo.arguments.contains("-guard")
    /// كأن التطبيق أُغلق والهاتف في وضع التسليم
    static let handed = on && ProcessInfo.processInfo.arguments.contains("-handed")
    /// شريحة تُقرأ في التجارب بلا بطاقة
    static let chip = on && ProcessInfo.processInfo.arguments.contains("-chip")
    /// ميل ثابت للتصوير، لأن المحاكي لا يميل: ‎-tilt=0.3,-0.1
    static let tilt: CGVector? = ProcessInfo.processInfo.arguments.first { $0.hasPrefix("-tilt=") }.map { a in
        let v = a.dropFirst(6).split(separator: ",").compactMap { Double($0) }
        return CGVector(dx: v.first ?? 0, dy: v.last ?? 0)
    }
    /// يوم السفر: gate رحلة تقترب، soon تبدأ بطاقتها بعد لحظات، air في الجو
    static let day = ProcessInfo.processInfo.arguments.first { $0.hasPrefix("-day-") }.map { String($0.dropFirst(5)) }
    static var live: Live? {
        if trip { return Live(leave: train?.addingTimeInterval(-65 * 60), guided: true) }
        guard let day else { return nil }
        if day == "soon" || day == "air" { return Live(guided: true) }
        return Live(row: Board.Row(gate: "21", desks: "A15-17"), at: Date(), here: true, guided: true)
    }
    /// سفرة كاملة: قطار ثم طائرة، ووقت الانطلاق معروف. كلها مخترعة
    static let trip = on && ProcessInfo.processInfo.arguments.contains("-trip")
    /// رحلة وصلت، لتصوير الختم
    static let landed = on && ProcessInfo.processInfo.arguments.contains("-landed")
    private static func hour(_ days: Int, _ h: Int, _ m: Int) -> Date { Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: Calendar.current.date(byAdding: .day, value: days, to: Date())!)! }
    private static var train: Date? { trip ? hour(9, 6, 10) : nil }
    private static func soon() -> Flight? {
        guard let day else { return nil }
        let wait: [String: Double] = ["gate": 70 * 60 + 45, "early": 95 * 60, "soon": 6 * 3600 + 45]
        let go = Date().addingTimeInterval(wait[day] ?? -25 * 60)
        return Flight(from: "BLQ", to: "DJE", number: "BJ 000", depart: go, arrive: go.addingTimeInterval(100 * 60), seat: "14A")
    }
    private static var empty: Bool { ProcessInfo.processInfo.arguments.contains("-empty") }

    static func fill(_ v: Vault) async {
        for d in [v.privateDir, v.filesDir] {
            for f in (try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) }
        }
        v.load()
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-files") || args.contains("-read") {
            // رسالة حجز نموذجية، لتجربة فتح الملفات والقراءة
            let l = ["RESERVATION NUMBER (PNR): 21XXXX", "FLIGHT", "14 FEBRUARY 2027", "FROM            TO", "VRN            TUN", "10:20            12:05", "FLIGHT NUMBER", "BJ 123", "PASSENGERS", "Mr. MARIO ROSSI"]
            let d = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { c in
                for _ in 0..<(args.contains("-read") ? 3 : 1) {
                    c.beginPage()
                    for (i, t) in l.enumerated() { (t as NSString).draw(at: CGPoint(x: 60, y: 60 + CGFloat(i) * 42), withAttributes: [.font: UIFont.systemFont(ofSize: 22)]) }
                }
            }
            let u = (args.contains("-read") ? FileManager.default.temporaryDirectory : v.filesDir).appendingPathComponent("مثال حجز.pdf")
            try? d.write(to: u)
            if args.contains("-read") { Router.shared.target = .file(u) }
        }
        guard !empty else { return }
        if args.contains("-cards") {
            // وثائق عادية بأشكالها. النص والأرقام والشعار كلها مخترعة
            func paper(_ l: [String], _ c: UIColor?) -> Data {
                UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { x in
                    x.beginPage()
                    if let c { c.setFill(); UIBezierPath(ovalIn: CGRect(x: 60, y: 48, width: 62, height: 62)).fill() }
                    for (i, t) in l.enumerated() {
                        if i > 0, i % 4 == 0 { UIColor.black.setFill(); x.fill(CGRect(x: 60, y: 118 + CGFloat(i) * 40, width: 475, height: 20)) }
                        (t as NSString).draw(at: CGPoint(x: i == 0 ? 140 : 60, y: i == 0 ? 62 : 140 + CGFloat(i) * 40), withAttributes: [.font: UIFont.systemFont(ofSize: i == 0 ? 25 : 14, weight: i == 0 ? .bold : .regular)])
                    }
                }
            }
            let form = ["SPECIMEN INCIDENT REPORT", "Employee ID: SP-ANM-00254", "Date: 14 / 02 / 2026", "Department: Anomalous Materials", "Research Laboratory, Building 0", "Overall effects: none, this page is an example.", "Laboratory materials were not used.", "Location: Research Laboratory", "Witness: none", "Any concerns: none"]
            // حُفظت جوازًا لأنها تذكر رقمه: يصححها التطبيق وحده
            v.put(Doc(kind: .passport, number: "9900001"), pdf: paper(["SPECIMEN Share Certificate", "Share Certificate No. 9900001   Number of Shares: 240", "Share Class: Ordinary   Total # of Shares in Class: 1,200,000", "EXAMPLE TRADING LIMITED", "Registration Number 11111", "Date of Incorporation Mar 3, 2024", "THIS IS TO CERTIFY that Mario Rossi, with Passport Number X000000, is the owner of 240", "Ordinary shares with a nominal value of EUR 2.50 each in this example company", "17 June 2024", "Director"], nil), cover: nil)
            v.put(Doc(kind: .certificate, title: "شهادة دراسية", holder: "أمين الظاهري", sensitive: false), pdf: paper(["SPECIMEN DIPLOMA", "Example school, 2 / 06 / 2024"], nil), cover: nil)
            v.put(Doc(kind: .contract, title: "عقد العمل", holder: "أمين الظاهري"), pdf: paper(["CONTRATTO (ESEMPIO)", "Data: 10 / 09 / 2025"], nil), cover: nil)
            v.put(Doc(kind: .other, title: "Specimen_Report A 2026", holder: "أمين الظاهري", number: ""), pdf: paper(form, UIColor(red: 1, green: 0.46, blue: 0.06, alpha: 1)), cover: nil)
            return
        }
        if args.contains("-sealed") {
            // ملف مشفّر وصل من هاتف آخر، رمزه معروف في التجربة
            let u = FileManager.default.temporaryDirectory.appendingPathComponent("نسخة." + Sealed.ext)
            if let m = try? Sealed.make(Paper.pdf([page("جواز سفر", CGSize(width: 1250, height: 880))]), name: "جواز سفر", life: .day, code: "1234123412341234"), (try? m.file.write(to: u)) != nil { Router.shared.target = .file(u) }
        }
        if args.contains("-transit") {
            var d = Doc(kind: .transit, holder: "سليم المثال", number: "0000 0000 0000", expiry: day(210), sensitive: false)
            d.ride.drawn = true
            v.put(d, pdf: TransitBack.page(d), cover: nil)
        }
        if args.contains("-dressed") {
            // حُفظت «وثيقة» مقفلة، ولبست غلاف المواصلات بعد ذلك
            var d = Doc(kind: .other, title: "وثيقة", number: "0000 0000 0000")
            d.guise = Guise.transit.rawValue
            v.put(d, pdf: TransitBack.page(d), cover: nil)
        }
        if args.contains("-career") {
            let who = "سليم المثال"
            let f = [Fact(name: Breed.school, value: "معهد المثال الدولي"), Fact(name: Career.branch, value: "المدينة"), Fact(name: "البداية", value: "", day: day(-480)), Fact(name: Career.issued, value: "", day: day(-90)), Fact(name: Career.now, value: "1"),
                     Fact(name: Career.place, value: "المدينة، البلد"), Fact(name: Career.signer, value: "مدير المثال"), Fact(name: Career.duties, value: "مدرس تقنية المعلومات والحاسوب • مسؤول إداري هندسة الشبكات • مبرمج تطبيقات تعليمية • مدرس لشهادة صيانة الحاسوب • مدرب معتمد لرخصة الحاسوب"),
                     Fact(name: Career.phone, value: "+390000000"), Fact(name: Career.mail, value: "info@example.com"), Fact(name: Career.site, value: "www.example.com")]
            if !args.contains("-code") { v.put(Doc(kind: .certificate, title: "شهادة خبرة", holder: who, sensitive: false, facts: f, dated: day(-90), groomed: 99), pdf: Paper.pdf([page("شهادة خبرة", CGSize(width: 1000, height: 1414))]), cover: nil) }
            var d = Doc(kind: .certificate, title: "هندسة البرمجيات", holder: who, sensitive: false, facts: f, dated: day(-90), groomed: 99)
            d.guise = args.compactMap { $0.hasPrefix("-guise=") ? Int($0.dropFirst(7)) : nil }.first ?? Guise.code.rawValue
            v.put(d, pdf: Paper.pdf([page("شهادة خبرة", CGSize(width: 1000, height: 1414))]), cover: nil)
            return
        }
        if args.contains("-home") {
            // عائلة مخترعة: لكل واحد وثائقه
            let me = "سليم المثال", her = "ليلى النموذج", boy = "آدم المثال"
            let small = CGSize(width: 1200, height: 757), tall = CGSize(width: 1000, height: 1414)
            if args.contains("-secrets") {
                v.put(Doc(kind: .passport, holder: me, number: "X1234567", country: "تونس", expiry: day(900), groomed: 99), pdf: Paper.pdf([specimen()]), cover: nil)
                return
            }
            v.put(Doc(kind: .certificate, title: "شهادة الميلاد", holder: boy, sensitive: false, groomed: 99), pdf: Paper.pdf([page("شهادة ميلاد", tall)]), cover: nil)
            v.put(Doc(kind: .insurance, title: "البطاقة الصحية", holder: her, number: "IT0000001", expiry: day(500), groomed: 99), pdf: Paper.pdf([page("البطاقة الصحية", small)]), cover: nil)
            v.put(Doc(kind: .identity, holder: her, number: "A0000001", country: "تونس", expiry: day(1200)), pdf: Paper.pdf([page("بطاقة هوية", small)]), cover: nil)
            v.put(Doc(kind: .residence, holder: me, number: "I00000000", country: "إيطاليا", expiry: day(400)), pdf: Paper.pdf([page("بطاقة إقامة", small)]), cover: nil)
            v.put(Doc(kind: .passport, holder: me, number: "X000000", country: "تونس", expiry: day(900)), pdf: Paper.pdf([page("جواز سفر", CGSize(width: 1250, height: 880))]), cover: nil)
            return
        }
        if args.contains("-papers") {
            // أوراق مربوطة بأشياء من الحياة. الأسماء والمبالغ والعناوين مخترعة
            let who = "سليم المثال", blank = { (t: String) in Paper.pdf([page(t, CGSize(width: 1000, height: 1414))]) }
            func back(_ n: Int) -> Date { Calendar.current.date(byAdding: .month, value: -n, to: Date()) ?? Date() }
            for (i, v0) in ["1,410.00", "1,395.50", "1,480.00"].enumerated() {
                v.put(Doc(kind: .other, title: "كشف الراتب", holder: who, sensitive: false, facts: [Fact(name: Breed.employer, value: "شركة المثال"), Fact(name: Breed.net, value: v0, code: "EUR")], dated: back(3 - i), groomed: 99), pdf: blank("كشف الراتب"), cover: nil)
            }
            v.put(Doc(kind: .other, title: "فاتورة", holder: who, number: "F-000118", sensitive: false, facts: [Fact(name: Facts.company, value: "محل المثال"), Fact(name: Breed.amount, value: "249.00", code: "EUR"), Fact(name: Breed.bought, value: "", day: back(9))], dated: back(9), groomed: 99), pdf: blank("فاتورة"), cover: nil)
            v.put(Doc(kind: .contract, title: "عقد إيجار", holder: who, expiry: day(250), sensitive: false, facts: [Fact(name: Breed.owner, value: "مالك المثال"), Fact(name: Breed.rentPay, value: "620.00", code: "EUR"), Fact(name: Breed.payday, value: "5"), Fact(name: Breed.address, value: "Piazza Maggiore, Bologna")], dated: back(4), groomed: 99), pdf: blank("عقد إيجار"), cover: nil)
            v.put(Doc(kind: .car, holder: who, sensitive: false, parked: Parked(lat: 44.4949, lon: 11.3426, at: Date().addingTimeInterval(-5400)), facts: [Fact(name: Breed.check, value: "", day: day(38)), Fact(name: Breed.plate, value: "ZZ000ZZ")], groomed: 99), pdf: blank("أوراق السيارة"), cover: nil)
            v.put(Doc(kind: .insurance, title: "البطاقة الصحية", holder: who, number: "IT0000000", expiry: day(400), sensitive: false, groomed: 99), pdf: blank("البطاقة الصحية"), cover: nil)
            v.put(Doc(kind: .passport, holder: who, number: "X000000", expiry: day(900), sensitive: false), pdf: blank("جواز سفر"), cover: nil)
            v.put(Doc(kind: .residence, holder: who, number: "I00000000", country: "إيطاليا", expiry: day(80), sensitive: false), pdf: Paper.pdf([page("بطاقة إقامة", CGSize(width: 1200, height: 757))]), cover: nil)
            return
        }
        if args.contains("-nations") {
            func card(_ l: [String]) -> Data {
                Paper.pdf([UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 757)).image { c in
                    UIColor(red: 0.93, green: 0.92, blue: 0.95, alpha: 1).setFill()
                    c.fill(CGRect(x: 0, y: 0, width: 1200, height: 757))
                    for (i, t) in l.enumerated() { (t as NSString).draw(at: CGPoint(x: 90, y: 70 + CGFloat(i) * 105), withAttributes: [.font: UIFont.systemFont(ofSize: 54, weight: .medium), .foregroundColor: UIColor.black]) }
                }])
            }
            let later = Calendar.current.date(byAdding: .day, value: 1400, to: Date())!
            // جوازات من بلدان مختلفة: كل واحد بغلاف بلده
            if let l = args.first(where: { $0.hasPrefix("-pass=") })?.dropFirst(6) {
                for (i, c) in l.split(separator: ",").enumerated() { v.put(Doc(kind: .passport, holder: ["ليلى المثالية", "سليم المثال", "نور المثالية"][i % 3], country: Nation.all.first { $0.id == c }?.name ?? "", expiry: later), pdf: card(["SPECIMEN"]), cover: nil) }
                return
            }
            if args.contains("-blank") {                    // وثيقة لا يظهر بلدها
                v.put(Doc(kind: .residence, holder: "أمين الظاهري", country: "إيطاليا", expiry: later), pdf: card(["SPECIMEN"]), cover: nil)
                v.put(Doc(kind: .license, holder: "أمين الظاهري", expiry: later), pdf: card(["SPECIMEN"]), cover: nil)
                return
            }
            v.put(Doc(kind: .license, holder: "أمين الظاهري", number: "00/000000", expiry: later), pdf: card(["PATENTE DI GUIDA", "REPUBBLICA ITALIANA", "SPECIMEN"]), cover: nil)
            v.put(Doc(kind: .identity, holder: "أمين الظاهري", number: "00000000"), pdf: card(["الجمهورية التونسية", "بطاقة التعريف الوطنية", "نموذج"]), cover: nil)
            v.put(Doc(kind: .identity, holder: "أمين الظاهري", number: "000000000", expiry: later), pdf: card(["الجمهورية الجزائرية الديمقراطية الشعبية", "بطاقة التعريف الوطنية", "نموذج"]), cover: nil)
            v.put(Doc(kind: .identity, holder: "أمين الظاهري", number: "CA00000AA", expiry: later), pdf: card(["REPUBBLICA ITALIANA", "CARTA DI IDENTITA", "SPECIMEN"]), cover: nil)
            v.put(Doc(kind: .residence, holder: "أمين الظاهري", number: "I0000000", expiry: later), pdf: card(["PERMESSO DI SOGGIORNO", "REPUBBLICA ITALIANA", "SPECIMEN"]), cover: nil)
            v.put(Doc(kind: .passport, holder: "أمين الظاهري", number: "X000000", country: "تونس", expiry: later), pdf: card(["SPECIMEN"]), cover: nil)
            if args.contains("-lands") {                    // غلاف لكل منظر
                for c in ["مصر", "السعودية", "المغرب", "النمسا", "فرنسا", "ألمانيا", "تركيا", "البرتغال"] { v.put(Doc(kind: .identity, holder: "أمين الظاهري", country: c, expiry: later), pdf: card(["SPECIMEN"]), cover: nil) }
                return
            }
            if args.contains("-more") {
                v.put(Doc(kind: .residence, holder: "ليلى المثالية", country: "إيطاليا", expiry: later), pdf: card(["SPECIMEN"]), cover: nil)
                v.put(Doc(kind: .license, holder: "ليلى المثالية", country: "ألمانيا", expiry: later), pdf: card(["SPECIMEN"]), cover: nil)
                v.put(Doc(kind: .passport, holder: "ليلى المثالية", country: "الجزائر", expiry: later), pdf: card(["SPECIMEN"]), cover: nil)
                v.put(Doc(kind: .car, country: "إيطاليا", expiry: Calendar.current.date(byAdding: .day, value: 40, to: Date())!, sensitive: false), pdf: card(["SPECIMEN"]), cover: nil)
            }
            return
        }
        func day(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: n, to: Date())! }
        let me = "أمين الظاهري"
        v.put(Doc(kind: .passport, holder: me, number: "X000000", country: "تونس", expiry: day(1500), contactName: "القنصلية التونسية", contactPhone: "+39000000000", codes: nil), pdf: args.contains("-photo") ? Paper.pdf([Sheet(image: photo(), mm: Straighten.passport)]) : Paper.pdf([page("جواز سفر", CGSize(width: 1250, height: 880))]), cover: nil)
        v.put(Doc(kind: .residence, holder: me, number: "I0000000", country: "إيطاليا", expiry: day(62)), pdf: Paper.pdf([page("بطاقة إقامة", CGSize(width: 1200, height: 757)), page("الظهر", CGSize(width: 1200, height: 757))]), cover: nil)
        if !args.contains("-few") { v.put(Doc(kind: .license, holder: me, number: "00/000000", expiry: day(2100)), pdf: Paper.pdf([page("رخصة سياقة", CGSize(width: 1200, height: 757))]), cover: nil) }
        // تذكرة نموذجية: الأسماء والأرقام مخترعة
        func fly(_ days: Int, _ h: Int, _ m: Int, _ z: String) -> Date {
            var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: z)!
            return c.date(bySettingHour: h, minute: m, second: 0, of: day(days))!
        }
        if landed {
            let f = Flight(from: "BLQ", to: "DJE", number: "BJ 000", depart: Date().addingTimeInterval(-3 * 3600), arrive: Date().addingTimeInterval(-80 * 60), seat: "14A")
            v.put(Doc(kind: .ticket, holder: me, number: "XX0000", sensitive: false, flights: [f]), pdf: Paper.pdf([page("تذكرة سفر", CGSize(width: 1000, height: 1414))]), cover: nil)
            return
        }
        if trip, let t = train {
            let r = Rail(from: "S-Trento", to: "S-Bologna", number: "FA 0000", depart: t, arrive: t.addingTimeInterval(150 * 60), coach: "5", seat: "12D")
            // ومعك مسافرة أخرى في القطار نفسه: تذكرتها وحدها، ولا تُربط برحلتك
            var her = r; her.seat = "11D"
            v.put(Doc(kind: .ticket, holder: "ليلى المثال", number: "YY0001", sensitive: false, codes: [DocCode(shape: .aztec, text: "SPECIMEN 000001")], rail: her, start: t), pdf: Paper.pdf([page("تذكرة قطار", CGSize(width: 1000, height: 1414))]), cover: nil)
            v.put(Doc(kind: .ticket, holder: me, number: "YY0000", sensitive: false, codes: [DocCode(shape: .aztec, text: "SPECIMEN 000000")], rail: r, start: t), pdf: Paper.pdf([page("تذكرة قطار", CGSize(width: 1000, height: 1414))]), cover: nil)
        }
        let out = soon() ?? (trip ? Flight(from: "BLQ", to: "DJE", number: "BJ 000", depart: hour(9, 11, 40), arrive: hour(9, 13, 20), seat: "14A") : nil) ?? Flight(from: "FCO", to: "DJE", number: "BJ 000", depart: fly(24, 9, 30, "Europe/Rome"), arrive: fly(24, 11, 10, "Africa/Tunis"))
        let home = Flight(from: "DJE", to: "FCO", number: "BJ 001", depart: fly(38, 18, 40, "Africa/Tunis"), arrive: fly(38, 20, 25, "Europe/Rome"), boarding: fly(38, 18, 0, "Africa/Tunis"), gate: "7", seat: "14A")
        var plane = Doc(kind: .ticket, holder: me, number: "XX0000", sensitive: false, codes: [DocCode(shape: .aztec, text: bcbp)], flights: [out, home], packing: Packing.start.enumerated().map { PackItem(title: $1, done: $0 < 3) })
        plane.form = args.compactMap { $0.hasPrefix("-air=") ? Int($0.dropFirst(5)) : nil }.first
        v.put(plane, pdf: Paper.pdf([page("تذكرة سفر", CGSize(width: 1000, height: 1414))]), cover: nil)
        guard !args.contains("-few") else { return }
        v.put(Doc(kind: .contract, title: "عقد العمل", sensitive: false), pdf: UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { c in
            c.beginPage()
            ("CONTRATTO DI LAVORO (ESEMPIO)\n\nIl lavoratore ha diritto a un preavviso di 30 giorni.\nLa sede di lavoro e indicata nel presente contratto." as NSString).draw(in: CGRect(x: 60, y: 80, width: 475, height: 600), withAttributes: [.font: UIFont.systemFont(ofSize: 18)])
        }, cover: nil)
        v.put(Doc(kind: .car, expiry: day(210), sensitive: false), pdf: Paper.pdf([page("أوراق السيارة", CGSize(width: 1000, height: 1414))]), cover: nil)
        v.put(Doc(kind: .insurance, holder: me, number: "POL-000000", expiry: day(140), sensitive: false, codes: [DocCode(shape: .qr, text: "SPECIMEN 000000")]), pdf: Paper.pdf([page("تأمين", CGSize(width: 1000, height: 1414))]), cover: nil)
    }

    /// رمز نموذجي بالصيغة الموحّدة، لرحلة العودة
    static let bcbp = "M1SPECIMEN/TEST       EXX0000 DJEFCOBJ 0001 033Y014A0001 100"
    static let portrait: UIImage? = UIGraphicsImageRenderer(size: CGSize(width: 175, height: 225)).image { c in
        UIColor(red: 0.82, green: 0.84, blue: 0.80, alpha: 1).setFill()
        c.fill(CGRect(x: 0, y: 0, width: 175, height: 225))
        UIColor(red: 0.50, green: 0.55, blue: 0.51, alpha: 1).setFill()
        UIBezierPath(ovalIn: CGRect(x: 50, y: 45, width: 75, height: 92)).fill()
        UIBezierPath(ovalIn: CGRect(x: 14, y: 155, width: 147, height: 150)).fill()
    }

    /// صفحة نموذجية كأنها مصوّرة تحت مصباح أصفر: باهتة وفيها ظل. الاسم والأرقام مخترعة
    /// finger: كم يدخل الإصبع إلى الصفحة من أسفل، بالنسبة إلى ارتفاعها
    static func photo(finger: CGFloat = 0.035) -> UIImage {
        let s = CGSize(width: 2500, height: 1760), f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: s, format: f).image { c in
            UIColor(red: 0.97, green: 0.97, blue: 0.96, alpha: 1).setFill()
            c.fill(CGRect(origin: .zero, size: s))
            UIColor(red: 0.80, green: 0.88, blue: 0.82, alpha: 1).setStroke()
            for i in 0..<34 {
                let b = UIBezierPath(), y = 260 + CGFloat(i) * 30
                b.move(to: CGPoint(x: 700, y: y))
                for k in 1...18 { b.addQuadCurve(to: CGPoint(x: 700 + CGFloat(k) * 100, y: y), controlPoint: CGPoint(x: 650 + CGFloat(k) * 100, y: y + (k % 2 == 0 ? 34 : -34))) }
                b.lineWidth = 3
                b.stroke()
            }
            portrait?.draw(in: CGRect(x: 100, y: 440, width: 600, height: 770))
            let ink = UIColor(red: 0.16, green: 0.17, blue: 0.20, alpha: 1), green = UIColor(red: 0.20, green: 0.42, blue: 0.32, alpha: 1)
            func put(_ t: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: UIColor, mono: Bool = false) {
                (t as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: [.font: mono ? UIFont.monospacedSystemFont(ofSize: size, weight: .medium) : UIFont.systemFont(ofSize: size, weight: .semibold), .foregroundColor: color])
            }
            put("SPECIMEN", 110, 90, 92, ink)
            put("نموذج", 2100, 80, 100, ink)
            for (i, l) in [("Surname", "SPECIMEN"), ("Given names", "ANNA MARIA"), ("Date of birth", "12-08-1974"), ("Place", "ZENITH"), ("Date of expiry", "15-04-2032")].enumerated() {
                put(l.0, 770, 400 + CGFloat(i) * 165, 34, green)
                put(l.1, 770, 440 + CGFloat(i) * 165, 66, ink, mono: true)
            }
            put("P<UTOSPECIMEN<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", 120, 1420, 85, ink, mono: true)
            put("X000000<<0UTO7408122F3204159<<<<<<<<<<<<<<00", 120, 1580, 85, ink, mono: true)
            // ضوء أصفر من اليسار، وظل اليد في الزاوية
            c.cgContext.setBlendMode(.multiply)
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(red: 0.93, green: 0.86, blue: 0.72, alpha: 1).cgColor, UIColor(red: 0.62, green: 0.56, blue: 0.45, alpha: 1).cgColor] as CFArray, locations: [0, 1])!
            c.cgContext.drawLinearGradient(g, start: CGPoint(x: 200, y: 0), end: CGPoint(x: 2500, y: 1760), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            // الصورة الباهتة: السواد رماديّ
            c.cgContext.setBlendMode(.normal)
            UIColor(red: 0.78, green: 0.72, blue: 0.62, alpha: 0.30).setFill()
            c.fill(CGRect(origin: .zero, size: s), blendMode: .normal)
            // الطاولة حول الصفحة، والإصبع الذي يمسكها
            UIColor(red: 0.10, green: 0.09, blue: 0.09, alpha: 1).setStroke()
            let rim = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: s.width, height: s.height), cornerRadius: 50)
            rim.lineWidth = 26
            rim.stroke()
            UIColor(red: 0.74, green: 0.50, blue: 0.38, alpha: 1).setFill()
            UIBezierPath(ovalIn: CGRect(x: 1180, y: s.height * (1 - finger), width: 230, height: 420)).fill()
        }
    }

    /// صفحة جواز مخترعة فيها كل ما قد يُغطى. الاسم والأرقام ليست لأحد
    static func specimen() -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 1500, height: 1050), format: f).image { x in
            UIColor(red: 0.95, green: 0.93, blue: 0.87, alpha: 1).setFill()
            x.fill(CGRect(x: 0, y: 0, width: 1500, height: 1050))
            let ink = UIColor(red: 0.10, green: 0.13, blue: 0.22, alpha: 1)
            func t(_ s: String, _ px: CGFloat, _ py: CGFloat, _ z: CGFloat = 40, _ m: Bool = false) {
                (s as NSString).draw(at: CGPoint(x: px, y: py), withAttributes: [.font: m ? UIFont.monospacedSystemFont(ofSize: z, weight: .medium) : UIFont.systemFont(ofSize: z), .foregroundColor: ink])
            }
            ink.withAlphaComponent(0.16).setFill()
            UIBezierPath(roundedRect: CGRect(x: 80, y: 180, width: 350, height: 450), cornerRadius: 16).fill()
            t("SPECIMEN PASSPORT", 80, 60); t("X1234567", 1000, 60)
            t("Name", 500, 170, 30); t("ROSSI MARIO", 500, 210)
            t("Date of birth", 500, 320, 30); t("03-03-1990", 500, 360); t("Date of expiry", 900, 320, 30); t("01-02-2031", 900, 360)
            t("Identity No 44556677", 500, 490); t("Signature", 1000, 490, 30)
            t("P<UTOROSSI<<MARIO<<<<<<<<<<<<<<<<<<<<<<<<<<<", 60, 860, 38, true); t("X1234567<8UTO9003039M3102011<<<<<<<<<<<<<<04", 60, 940, 38, true)
        }
    }
    private static func page(_ t: String, _ s: CGSize) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: s, format: f).image { c in
            UIColor(red: 0.95, green: 0.93, blue: 0.87, alpha: 1).setFill()
            c.fill(CGRect(origin: .zero, size: s))
            let ink = UIColor(red: 0.16, green: 0.24, blue: 0.22, alpha: 1)
            ink.withAlphaComponent(0.16).setFill()
            UIBezierPath(roundedRect: CGRect(x: s.width * 0.07, y: s.height * 0.2, width: s.width * 0.26, height: s.width * 0.33), cornerRadius: 14).fill()
            for i in 0..<5 {
                UIBezierPath(roundedRect: CGRect(x: s.width * 0.39, y: s.height * 0.2 + CGFloat(i) * s.width * 0.068, width: s.width * (i % 2 == 0 ? 0.52 : 0.36), height: 24), cornerRadius: 12).fill()
            }
            let p = NSMutableParagraphStyle()
            p.alignment = .center
            ("نموذج — " + t as NSString).draw(in: CGRect(x: 0, y: s.height * 0.06, width: s.width, height: 90), withAttributes: [.font: UIFont.systemFont(ofSize: 56, weight: .semibold), .foregroundColor: ink, .paragraphStyle: p])
        }
    }
    #else
    static let on = false
    static let still = false
    static let door = false
    static let pace = 1.0
    static let dark = false
    static let sway = false
    static var stranger = false
    static let pass = false
    static let query = ""
    static let meter: Void = ()
    static let wire: (() async throws -> Wire)? = nil
    static let folder: URL? = nil
    static let watched: Eye.Lens? = nil
    static let guarded = false
    static let handed = false
    static let chip = false
    static let portrait: UIImage? = nil
    static let live: Live? = nil
    static let trip = false
    static let landed = false
    static let tilt: CGVector? = nil
    static func fill(_ v: Vault) async {}
    #endif
}
