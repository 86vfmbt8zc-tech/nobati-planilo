import PDFKit
import XCTest
@testable import Khazna

/// القارئ: رسائل، صفحات، بطاقات محفظة، وصور
@MainActor
final class ReadingTests: XCTestCase {
    private var dir: URL!
    override func setUp() async throws { dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }
    private func vault() -> Vault {
        let v = Vault(privateDir: dir.appendingPathComponent("p"), filesDir: dir.appendingPathComponent("f"), quiet: true)
        v.load()
        return v
    }
    private func time(_ d: Date?, _ z: String) -> String {
        guard let d else { return "" }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: z); f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: d)
    }

    func testPageRowsFollowTheEye() throws {
        let h = Html(DemoMail.ticket)
        XCTAssertTrue(h.lines.contains("VRN   TUN"))
        XCTAssertTrue(h.lines.contains("10:20   12:05"))
        let r = try XCTUnwrap(Booking.read(h).first)
        XCTAssertEqual(r.holder, "Mario Rossi")
        XCTAssertEqual(r.number, "21XXXX")
        XCTAssertEqual(r.flights.map { $0.from + $0.to + $0.number }, ["VRNTUNBJ 123"])
        XCTAssertTrue(time(r.flights[0].depart, "Europe/Rome").hasSuffix("10:20"))
        XCTAssertTrue(time(r.flights[0].arrive, "Africa/Tunis").hasSuffix("12:05"))
        // وسوم ناقصة ونص مخفي ورموز
        let b = Html("<table><tr><td>A &amp; B<td>C&nbsp;D<tr><td style='display: none'>x</td><td>caf&eacute; &#8364;</table><p>one<p>two<!-- no -->")
        XCTAssertEqual(b.lines, ["A & B   C D", "café €", "one", "two"])
    }

    func testHiddenReservationData() throws {
        let ld = """
        <script type="application/ld+json">[{"@type":"FlightReservation","reservationNumber":"RXJ34P","underName":{"name":"EVA GREEN"},"airplaneSeat":"9A","ticketToken":"aztecCode:M1X","reservationFor":{"@type":"Flight","flightNumber":"110","airline":{"iataCode":"UA"},"departureAirport":{"iataCode":"SFO"},"departureTime":"2027-03-04T20:15:00-08:00","departureGate":"11","arrivalAirport":{"iataCode":"JFK"},"arrivalTime":"2027-03-05T06:30:00-05:00"}},
        {"@type":"FlightReservation","reservationNumber":"RXJ34P","underName":{"name":"Green Eva"},"reservationFor":{"flightNumber":"UA 111","departureAirport":{"iataCode":"JFK"},"departureTime":"2027-03-10T08:00","arrivalAirport":{"iataCode":"SFO"}}}]</script>
        """
        let l = Booking.read(Html(ld))
        XCTAssertEqual(l.count, 1)
        XCTAssertEqual(l[0].flights.map(\.number), ["UA 110", "UA 111"])
        XCTAssertEqual(l[0].flights[0].seat, "9A")
        XCTAssertEqual(l[0].flights[0].gate, "11")
        XCTAssertEqual(time(l[0].flights[0].depart, "America/Los_Angeles"), "2027-03-04 20:15")
        XCTAssertEqual(time(l[0].flights[1].depart, "America/New_York"), "2027-03-10 08:00")
        XCTAssertEqual(l[0].codes, [DocCode(shape: .aztec, text: "M1X")])
        let hotel = Booking.read(Html("<table><tr><td>Confirmation number: <b>4012345678</b></td></tr><tr><td>Check-in</td><td>Friday, January 15, 2027 (from 3:00 PM)</td></tr><tr><td>Check-out</td><td>Sunday, January 17, 2027</td></tr><tr><td>2 nights</td></tr></table>"), subject: "Thanks! Your booking is confirmed at Hotel Aurora")
        XCTAssertEqual(hotel.first?.kind, .hotel)
        XCTAssertEqual(hotel.first?.title, "Hotel Aurora")
        XCTAssertEqual(hotel.first?.number, "4012345678")
        XCTAssertTrue(Booking.dead("Complete your booking", []))
    }

    func testMailParts() throws {
        let pdf = Paper.note(["ok"])
        let raw = "Subject: =?UTF-8?B?2KrYsNmD2LHYqSDYp9mE2LPZgdix?=\r\nFrom: \"Air, Test\" <a@b.c>\r\nDate: Fri, 13 Nov 2026 12:57:24 +0000 (UTC)\r\nContent-Type: multipart/mixed; boundary=\"B1\"\r\n\r\n--B1\r\nContent-Type: multipart/alternative; boundary=B2\r\n\r\n--B2\r\nContent-Type: text/plain; charset=iso-8859-1\r\nContent-Transfer-Encoding: quoted-printable\r\n\r\nR=E9servation=\r\n ok\r\n--B2\r\nContent-Type: text/html; charset=utf-8\r\n\r\n<p>مرحبا</p>\r\n--B2--\r\n--B1\r\nContent-Type: application/pdf\r\nContent-Transfer-Encoding: base64\r\nContent-Disposition: attachment; filename*=UTF-8''%D8%AA%D8%B0%D9%83%D8%B1%D8%A9.pdf\r\n\r\n\(pdf.base64EncodedString(options: .lineLength76Characters))\r\n--B1--\r\n"
        let m = Mail(raw: Data(raw.utf8))
        XCTAssertEqual(m.subject, "تذكرة السفر")
        XCTAssertEqual(m.sender, "Air, Test")
        XCTAssertEqual(m.plain, "Réservation ok")
        XCTAssertEqual(Html(m.html).lines, ["مرحبا"])
        XCTAssertEqual(m.files.map(\.name), ["تذكرة.pdf"])
        XCTAssertEqual(m.files.first?.data, pdf)
    }

    func testInboxFindsWhatIsComing() async throws {
        let v = vault()
        let box = Inbox(dir: v.privateDir, opener: { DemoMail() })
        Keys.fake = [:]
        defer { Keys.fake = nil }
        let bad = await box.link("mario", "wrong wrong wrong")
        XCTAssertFalse(bad)
        XCTAssertEqual(box.problem, Imap.Fail.password.errorDescription)
        let ok = await box.link("Mario", "abcd efgh ijkl mnop")
        XCTAssertTrue(ok)
        XCTAssertEqual(box.user, "mario@gmail.com")
        await box.scan(force: true)
        XCTAssertNil(box.problem)
        // رسالتا الرحلة الواحدة حجز واحد، والحجز الذي لم يكتمل لا يظهر
        XCTAssertEqual(box.found.map(\.doc.kind), [.hotel, .ticket, .ticket, .ticket])       // فندق، وتذكرتا قطار لمسافرين، وطائرة
        let t = try XCTUnwrap(box.found.last)
        XCTAssertEqual(t.doc.number, "21XXXX")
        XCTAssertEqual(t.uids.first, 11)
        XCTAssertNotNil(t.doc.flights?.first?.arrive)
        XCTAssertEqual(box.fresh(v.docs).count, 4)
        // إضافتها: الرسالة تصير بطاقة وملفًا
        let a = Agent()
        await a.run(.mail(try await box.messages(t.uids), t.doc), v)
        XCTAssertNil(a.problem)
        XCTAssertEqual(v.docs.map(\.kind), [.ticket])
        XCTAssertFalse(v.docs[0].sensitive)
        XCTAssertGreaterThan(PDFDocument(url: v.url(v.docs[0]))?.pageCount ?? 0, 0)
        XCTAssertTrue(PDFDocument(url: v.url(v.docs[0]))?.string?.contains("21XXXX") ?? false)
        XCTAssertEqual(box.fresh(v.docs).map(\.doc.kind), [.hotel, .ticket, .ticket])
        XCTAssertTrue(box.fresh(v.docs).dropFirst().allSatisfy { $0.doc.rail != nil })
        // مرة ثانية لا تتكرر
        let b = Agent()
        await b.run(.mail(try await box.messages(t.uids), t.doc), v)
        XCTAssertEqual(v.docs.count, 1)
        box.unlink()
        XCTAssertNil(box.user)
    }

    /// رسالة قطار فيها مسافران: تذكرتان، ولكل واحدة مقعدها وورقتها
    func testTrainMail() async throws {
        let v = vault(), box = Inbox(dir: v.privateDir, opener: { DemoMail([DemoMail.train]) })
        Keys.fake = [:]
        defer { Keys.fake = nil }
        let ok = await box.link("Mario", "abcd efgh ijkl mnop")
        XCTAssertTrue(ok)
        await box.scan(force: true)
        XCTAssertNil(box.problem)
        XCTAssertEqual(Set(box.found.map(\.doc.holder)), ["Mario Rossi", "Lucia Bianchi"])
        XCTAssertEqual(Set(box.found.compactMap { $0.doc.rail?.seat }), ["12D", "11D"])
        XCTAssertEqual(Set(box.found.compactMap { $0.doc.rail?.coach }), ["7"])
        let l = try await box.search("رحلة قطار")
        XCTAssertEqual(l.map(\.uid), [15])
        let mine = try XCTUnwrap(box.found.first { $0.doc.holder == "Mario Rossi" })
        let a = Agent()
        await a.run(.mail(try await box.messages(mine.uids), mine.doc), v)
        XCTAssertNil(a.problem)
        XCTAssertEqual(v.docs.map(\.holder), ["Mario Rossi"])
        XCTAssertEqual(box.fresh(v.docs).map(\.doc.holder), ["Lucia Bianchi"])
        // من نتيجة البحث: الاثنان معًا
        let b = Agent()
        await b.run(.mail(try await box.messages([15]), nil), v)
        XCTAssertEqual(Set(v.docs.map(\.holder)), ["Mario Rossi", "Lucia Bianchi"])
        XCTAssertEqual(v.docs.count, 2)
        box.unlink()
    }

    /// كلمتك بالعربية تصير ما يجده جيميل في رسائلك
    func testSeek() {
        let q = Seek.queries("رحلة قطار")
        XCTAssertTrue(q[0].contains("from:trenitalia") && q[0].contains("subject:treno") && q[0].allSatisfy(\.isASCII), q[0])
        XCTAssertEqual(q.last, "رحلة قطار")
        XCTAssertEqual(Seek.queries("القطار").first, q.first)
        XCTAssertTrue(Seek.queries("قطار بولزانو")[0].contains("bolzano"))
        XCTAssertTrue(Seek.queries("رحلة")[0].contains("category:reservations"))
        XCTAssertTrue(Seek.queries("تأمين")[0].contains("assicurazione"))
        XCTAssertEqual(Seek.queries("from:rossi"), ["from:rossi"])
        XCTAssertTrue(Seek.queries("Rossi")[0].hasPrefix("rossi"))
        XCTAssertTrue(Seek.queries("  ").isEmpty)
        let h = #"<a href="https://x.example/wallet/apple?a=1&amp;b=2"><img alt="Add to Apple Wallet"></a><a href="https://pay.google.com/x"><img alt="Google Wallet"></a><a href="http://x.example/a.pkpass">x</a>"#
        XCTAssertEqual(Seek.passes(h).map(\.absoluteString), ["https://x.example/wallet/apple?a=1&b=2"])
    }

    /// بطاقة قطار لمحفظة أبل: نقرؤها كما نقرأ تذكرته، ونعرف صاحبها
    func testTrainPass() throws {
        let j = #"{"formatVersion":1,"organizationName":"Treni","relevantDate":"2027-02-14T05:55:00+01:00","barcode":{"format":"PKBarcodeFormatAztec","message":"XYZ"},"boardingPass":{"transitType":"PKTransitTypeTrain","primaryFields":[{"key":"a","label":"05:55","value":"Bolzano Bozen"},{"key":"b","label":"08:32","value":"Bologna Centrale"}],"secondaryFields":[{"key":"p","label":"Passeggero","value":"Mario Rossi"},{"key":"t","label":"Treno","value":"Frecciarossa 9999"}],"auxiliaryFields":[{"key":"c","label":"Carrozza","value":"7"},{"key":"s","label":"Posto","value":"12D"}]}}"#
        let one = try zip("pass.json", Data(j.utf8), deflate: true)
        let r = try XCTUnwrap(Pass.read(one))
        XCTAssertEqual([r.rail?.from, r.rail?.to, r.rail?.coach, r.rail?.seat, r.holder], ["S-Bolzano", "S-Bologna", "7", "12D", "Mario Rossi"])
        XCTAssertEqual(time(r.rail?.depart, "Europe/Rome"), "2027-02-14 05:55")
        XCTAssertTrue(Pass.names(one, "Mario Rossi"))
        XCTAssertFalse(Pass.names(one, "Lucia Bianchi"))
        XCTAssertEqual(Pass.split(one), [one])
        XCTAssertEqual(Pass.split(try zip("1.pkpass", one, deflate: false)), [one])
        XCTAssertTrue(Pass.split(Data("<html>".utf8)).isEmpty)
    }

    /// ملف محفظة حقيقي البنية: مضغوط، وفيه pass.json
    private func zip(_ name: String, _ d: Data, deflate: Bool) throws -> Data {
        // أرقام صغيرة الطرف أولًا، كل رقم بعدد بايتاته
        func pack(_ l: [(Int, Int)]) -> Data {
            var o = Data()
            for (n, k) in l { for i in 0..<k { o.append(UInt8((n >> (8 * i)) & 255)) } }
            return o
        }
        let body: Data = deflate ? try (d as NSData).compressed(using: .zlib) as Data : d
        let how = deflate ? 8 : 0, n = Data(name.utf8)
        var out = pack([(0x04034B50, 4), (20, 2), (0, 2), (how, 2), (0, 8), (body.count, 4), (d.count, 4), (n.count, 2), (0, 2)])
        out.append(n)
        out.append(body)
        let start = out.count
        out.append(pack([(0x02014B50, 4), (20, 2), (20, 2), (0, 2), (how, 2), (0, 8), (body.count, 4), (d.count, 4), (n.count, 2), (0, 12), (0, 4)]))
        out.append(n)
        let size = out.count - start
        out.append(pack([(0x06054B50, 4), (0, 4), (1, 2), (1, 2), (size, 4), (start, 4), (0, 2)]))
        return out
    }
    func testWalletPass() async throws {
        let j = #"{"organizationName":"Air","relevantDate":"2027-02-14T09:40+01:00","barcode":{"format":"PKBarcodeFormatAztec","message":"M1ROSSI/MARIO         EXX0000 VRNTUNBJ 0123 045Y014A0001 100"},"boardingPass":{"transitType":"PKTransitTypeAir","primaryFields":[{"key":"origin","value":"VRN"},{"key":"destination","value":"TUN"}],"headerFields":[{"key":"gate","label":"GATE","value":"12"}],"auxiliaryFields":[{"key":"seat","label":"SEAT","value":"14A"}]}}"#
        for deflate in [false, true] {
            let r = try XCTUnwrap(Pass.read(try zip("pass.json", Data(j.utf8), deflate: deflate)))
            XCTAssertEqual(r.kind, .ticket)
            XCTAssertEqual(r.flights.first?.gate, "12")
            XCTAssertEqual(r.flights.first?.seat, "14A")
            XCTAssertEqual(r.holder, "Mario Rossi")
            XCTAssertEqual(r.codes.count, 1)
        }
        XCTAssertNil(Pass.read(Data("PK not a zip".utf8)))
        // تدخل على التذكرة نفسها فتضيف البوابة والمقعد والرمز
        let v = vault()
        var f = Flight(from: "VRN", to: "TUN", number: "BJ 123")
        f.depart = Booking.stamp("2027-02-14T10:20", TimeZone(identifier: "Europe/Rome"))
        v.put(Doc(kind: .ticket, holder: "Mario Rossi", number: "XX0000", sensitive: false, flights: [f]), pdf: Paper.note(["1"]), cover: nil)
        let a = Agent()
        let new = Doc(try XCTUnwrap(Pass.read(try zip("pass.json", Data(j.utf8), deflate: true))))
        XCTAssertTrue(new.same(as: v.docs[0]) && new.adds(to: v.docs[0]))
        await a.run(.file(try zip("pass.json", Data(j.utf8), deflate: true), "card.pkpass"), v)
        XCTAssertEqual(v.docs.count, 1)
        XCTAssertFalse(new.adds(to: v.docs[0]))
        XCTAssertEqual(v.docs[0].flights?.first?.gate, "12")
        XCTAssertEqual(time(v.docs[0].flights?.first?.depart, "Europe/Rome"), "2027-02-14 10:20")
        XCTAssertEqual(v.docs[0].codes?.count, 1)
        // البطاقة الأصلية محفوظة لمحفظة أبل: نسخة أحدث تأخذ مكانها، وتُحذف مع التذكرة
        XCTAssertEqual(v.passes(v.docs[0]).count, 1)
        func numbered(_ n: String, _ gate: String) throws -> Data { try zip("pass.json", Data(#"{"passTypeIdentifier":"pass.test","serialNumber":"\#(n)","gate":"\#(gate)"}"#.utf8), deflate: false) }
        let one = try numbered("1", "A"), newer = try numbered("1", "B"), two = try numbered("2", "A")
        XCTAssertEqual(Pass.serial(one), "pass.test/1")
        v.keep(passes: [one, two], of: v.docs[0])
        v.keep(passes: [newer], of: v.docs[0])
        XCTAssertEqual(v.passes(v.docs[0]).count, 3)
        XCTAssertTrue(v.passes(v.docs[0]).contains(newer))
        XCTAssertFalse(v.passes(v.docs[0]).contains(one))
        let d = v.docs[0]
        v.remove(d)
        XCTAssertTrue(v.passes(d).isEmpty)
    }

    /// صفحة حديثة بلا جداول: القراءة من أماكن الكلمات على الشاشة
    func testReadsLivePage() async throws {
        let w = WebPage(lasting: false)
        await w.show("""
        <meta name="viewport" content="width=390"><style>.r{display:flex;justify-content:space-between;font:20px Arial}</style>
        <h1>Booking 21XXXX</h1><div class="r"><div>VRN</div><div>TUN</div></div><div class="r"><div>10:20</div><div>12:05</div></div><p>14 February 2027</p><p>Flight BJ 123</p><p style="display:none">secret</p><p>Passenger: Mr MARIO ROSSI</p>
        """)
        let got = await w.read()
        let h = try XCTUnwrap(got)
        XCTAssertTrue(h.lines.contains("VRN   TUN"), h.lines.joined(separator: "|"))
        XCTAssertFalse(h.lines.contains("secret"))
        let r = try XCTUnwrap(Booking.read(h).first)
        XCTAssertEqual(time(r.flights.first?.depart, "Europe/Rome"), "2027-02-14 10:20")
        let pdf = try XCTUnwrap(w.pdf())
        XCTAssertTrue(PDFDocument(data: pdf)?.string?.contains("VRN") ?? false)
    }

    /// صورة بطاقة تعريف تونسية مرسومة، بأسماء مخترعة: هل تُقرأ العربية من الصورة
    private func identity(_ blur: Double) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let im = UIGraphicsImageRenderer(size: CGSize(width: 1712, height: 1080), format: f).image { c in
            UIColor(red: 0.93, green: 0.95, blue: 0.93, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: 0, width: 1712, height: 1080))
            UIColor(white: 0.75, alpha: 1).setFill(); c.fill(CGRect(x: 90, y: 330, width: 430, height: 560))
            func w(_ t: String, _ y: CGFloat, _ s: CGFloat, x: CGFloat = 1620, bold: Bool = false, center: Bool = false) {
                let a: [NSAttributedString.Key: Any] = [.font: UIFont(name: bold ? "GeezaPro-Bold" : "GeezaPro", size: s) ?? .systemFont(ofSize: s), .foregroundColor: UIColor(white: 0.12, alpha: 1)]
                let z = (t as NSString).size(withAttributes: a)
                (t as NSString).draw(at: CGPoint(x: center ? (1712 - z.width) / 2 : x - z.width, y: y), withAttributes: a)
            }
            w("الجمهورية التونسية", 40, 62, bold: true, center: true)
            w("بطاقة التعريف الوطنية", 130, 62, bold: true, center: true)
            w("01234567", 230, 84, x: 1180, bold: true)
            w("اللقب", 380, 46); w("المثالي", 372, 58, x: 1360, bold: true)
            w("الاسم", 480, 46); w("أحمد", 472, 58, x: 1360, bold: true)
            w("بن محمد بن علي المثالي", 580, 50)
            w("تاريخ الولادة", 690, 46); w("12 جانفي 1990", 684, 54, x: 1250, bold: true)
            w("مكانها", 790, 46); w("قفصة", 784, 54, x: 1360, bold: true)
        }
        guard blur > 0, let cg = im.cgImage else { return im }
        let o = CIImage(cgImage: cg).clampedToExtent().applyingFilter("CIGaussianBlur", parameters: ["inputRadius": blur]).cropped(to: CGRect(x: 0, y: 0, width: 1712, height: 1080))
        return UIImage(cgImage: CIContext().createCGImage(o, from: o.extent)!)
    }
    func testReadsIdentityPicture() async throws {
        var log = ["languages: " + DocReader.languages.joined(separator: " ")]
        for blur in [0.0, 2.2] {
            let p = await DocReader.look(identity(blur))
            log.append("blur \(blur)"); log += p.lines
            if let cg = identity(blur).cgImage {
                for (n, l, fix) in [("ar", ["ar-SA"], false), ("ar+en", ["ar-SA", "en-US"], false), ("ar fix", ["ar-SA"], true)] { log.append(n + ": " + DocReader.ask(cg, l, fix: fix).map { "\($0.text) (\($0.sure))" }.joined(separator: " | ")) }
            }
            let r = await DocReader.grasp([p], hint: nil)
            log.append("=> \(r.kind?.rawValue ?? "-") | \(r.holder) | \(r.number) | \(r.country)")
            if blur == 0 {
                XCTAssertEqual(r.kind, .identity)
                XCTAssertEqual(r.number, "01234567")
                XCTAssertEqual(r.holder, "أحمد المثالي")
            }
        }
        try? log.joined(separator: "\n").write(toFile: "/tmp/kz-identity.txt", atomically: true, encoding: .utf8)
    }

    /// جواز وتذكرة في اختيار واحد: وثيقتان. ووجه بطاقة وظهرها: وثيقة واحدة
    func testAgentSortsPictures() async throws {
        let v = vault()
        let a = Agent()
        await a.run(.images([identity(0), blank()], flat: true), v)
        XCTAssertNil(a.problem)
        XCTAssertEqual(v.docs.map(\.kind), [.identity])
        XCTAssertEqual(v.docs[0].pages, 2)
        XCTAssertTrue(v.docs[0].sensitive)
        XCTAssertNil(a.now)
        let b = Agent()
        await b.run(.images([paper(["Boarding pass", "VRN   TUN", "10:20   12:05", "14 FEB 2027", "BJ 123   Seat 14A", "Mr. MARIO ROSSI"]), identity(0)], flat: true), v)
        XCTAssertEqual(Set(b.made.map(\.kind)), [.ticket, .identity])
        XCTAssertEqual(v.docs.filter { $0.kind == .ticket }.count, 1)
        // نص بلا معنى لا يصير وثيقة
        let c = Agent()
        await c.run(.text("مرحبا كيف حالك اليوم"), v)
        XCTAssertNotNil(c.problem)
    }
    private func blank() -> UIImage { paper(["العنوان   قفصة", "المهنة   عامل"]) }
    private func paper(_ l: [String]) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 757), format: f).image { c in
            UIColor.white.setFill(); c.fill(CGRect(x: 0, y: 0, width: 1200, height: 757))
            for (i, t) in l.enumerated() { (t as NSString).draw(at: CGPoint(x: 90, y: 60 + CGFloat(i) * 105), withAttributes: [.font: UIFont.systemFont(ofSize: 56, weight: .medium)]) }
        }
    }

    func testFileNamesAsTitles() {
        XCTAssertEqual(Agent.tidy("عقد_الكراء"), "عقد الكراء")
        XCTAssertEqual(Agent.tidy("IMG_0733"), "")
        XCTAssertEqual(Agent.tidy("3f2b8c1d-77aa-4e0b-9a55-0a1b2c3d4e5f"), "")
    }

    /// خادم جيميل الحقيقي يرد بلغة نفهمها. بلا تسجيل دخول
    func testGmailServerAnswers() async throws {
        do {
            let w = try await SecureWire.open("imap.gmail.com")
            let hello = String(decoding: try await w.read(), as: UTF8.self)
            try await w.send(Data("a1 CAPABILITY\r\n".utf8))
            let can = String(decoding: try await w.read(), as: UTF8.self)
            w.close()
            try? (hello + can).write(toFile: "/tmp/kz-gmail.txt", atomically: true, encoding: .utf8)
            XCTAssertTrue(hello.hasPrefix("* OK"))
            XCTAssertTrue(can.contains("X-GM-EXT-1"))
        } catch { throw XCTSkip("لا إنترنت") }
    }
}
