import UIKit

/// وثائق نموذجية للتصوير في المحاكي. لا أثر لها في التطبيق على الهاتف
@MainActor
enum Demo {
    #if DEBUG && targetEnvironment(simulator)
    static let on = ProcessInfo.processInfo.arguments.contains("-demo")
    /// تبطيء الحركة عند التصوير، لأن المحاكي يفوّت لقطات
    static let pace: Double = ProcessInfo.processInfo.arguments.contains("-slow") ? 4 : 1
    static let query = ProcessInfo.processInfo.arguments.contains("-find") ? "preavviso" : ""
    static let dark = ProcessInfo.processInfo.arguments.contains("-dark")
    static let wire: (() async throws -> Wire)? = on ? { DemoMail() } : nil
    /// ميل ثابت للتصوير، لأن المحاكي لا يميل: ‎-tilt=0.3,-0.1
    static let tilt: CGVector? = ProcessInfo.processInfo.arguments.first { $0.hasPrefix("-tilt=") }.map { a in
        let v = a.dropFirst(6).split(separator: ",").compactMap { Double($0) }
        return CGVector(dx: v.first ?? 0, dy: v.last ?? 0)
    }
    /// يوم السفر: gate رحلة تقترب، soon تبدأ بطاقتها بعد لحظات، air في الجو
    static let day = ProcessInfo.processInfo.arguments.first { $0.hasPrefix("-day-") }.map { String($0.dropFirst(5)) }
    static var live: Live? { day.map { $0 == "gate" ? Live(row: Board.Row(gate: "21", desks: "A15-17"), at: Date()) : Live() } }
    private static func soon() -> Flight? {
        guard let day else { return nil }
        let go = Date().addingTimeInterval(day == "gate" ? 70 * 60 + 45 : day == "soon" ? 6 * 3600 + 45 : -25 * 60)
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
        func day(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: n, to: Date())! }
        let me = "أمين الظاهري"
        v.put(Doc(kind: .passport, holder: me, number: "X000000", country: "تونس", expiry: day(1500), contactName: "القنصلية التونسية", contactPhone: "+39000000000", codes: nil), pdf: Paper.pdf([page("جواز سفر", CGSize(width: 1250, height: 880))]), cover: nil)
        v.put(Doc(kind: .residence, holder: me, number: "I0000000", country: "إيطاليا", expiry: day(62)), pdf: Paper.pdf([page("بطاقة إقامة", CGSize(width: 1200, height: 757)), page("الظهر", CGSize(width: 1200, height: 757))]), cover: nil)
        if !args.contains("-few") { v.put(Doc(kind: .license, holder: me, number: "00/000000", expiry: day(2100)), pdf: Paper.pdf([page("رخصة سياقة", CGSize(width: 1200, height: 757))]), cover: nil) }
        // تذكرة نموذجية: الأسماء والأرقام مخترعة
        func fly(_ days: Int, _ h: Int, _ m: Int, _ z: String) -> Date {
            var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: z)!
            return c.date(bySettingHour: h, minute: m, second: 0, of: day(days))!
        }
        let out = soon() ?? Flight(from: "FCO", to: "DJE", number: "BJ 000", depart: fly(24, 9, 30, "Europe/Rome"), arrive: fly(24, 11, 10, "Africa/Tunis"))
        let home = Flight(from: "DJE", to: "FCO", number: "BJ 001", depart: fly(38, 18, 40, "Africa/Tunis"), arrive: fly(38, 20, 25, "Europe/Rome"), boarding: fly(38, 18, 0, "Africa/Tunis"), gate: "7", seat: "14A")
        v.put(Doc(kind: .ticket, holder: me, number: "XX0000", sensitive: false, codes: [DocCode(shape: .aztec, text: bcbp)], flights: [out, home]), pdf: Paper.pdf([page("تذكرة سفر", CGSize(width: 1000, height: 1414))]), cover: nil)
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
    static let pace = 1.0
    static let dark = false
    static let query = ""
    static let wire: (() async throws -> Wire)? = nil
    static let portrait: UIImage? = nil
    static let live: Live? = nil
    static let tilt: CGVector? = nil
    static func fill(_ v: Vault) async {}
    #endif
}
