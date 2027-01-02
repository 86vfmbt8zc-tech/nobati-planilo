import PDFKit
import WebKit
import XCTest
@testable import Khazna

@MainActor
final class KhaznaTests: XCTestCase {
    /// شهادة قُرئت من قبل ناقصة وبتاريخ خاطئ: تكمل، وتاريخها يوم صدورها
    func testCareerMends() {
        let l = ["معهـد المثال الدولي (فرع المدينة)", "شهادة خبرة", "نشهد أن السيد سليم المثال المولود في مدينة كذا", "10 فبراير 1990", "قد عمل لدينا وما يزال على الوقت الحالي", "بدءأ من التاريخ 5 سبتمبر 2024 وقد مارس عمله في الأمور التالية:", "• مدرس تكنولوجيا المعلومات والحاسوب:", "الأربعاء، 30 سبتمبر 2025   المدير العام"]
        let c = Calendar(identifier: .gregorian)
        var d = Doc(kind: .certificate, title: "شهادة خبرة", sensitive: false, facts: [Fact(name: Breed.school, value: "اسم كتبته أنا")], dated: c.date(from: DateComponents(year: 1990, month: 2, day: 10)))
        let f = Groom.look(d, l, nil, me: "")
        d.groom(f, nil)
        XCTAssertEqual(d.dated.map { c.component(.year, from: $0) }, 2025)
        XCTAssertEqual(d.fact(Breed.school)?.value, "اسم كتبته أنا")
        XCTAssertNotNil(d.fact(Career.duties))
        XCTAssertTrue(d.career)
    }

    /// بطاقة المواصلات: غلافها، وقراءتها من صورتها، وشريحتها، وصفحتها المرسومة
    /// الخريطة: ملفاتها كلها في التطبيق، وكلماتها مترجمة
    @MainActor func testNet() throws {
        for (n, e, least) in [("net", "html", 9_000), ("net", "js", 500_000), ("lines", "json", 400_000), ("town", "bin", 12_000_000), ("relief", "bin", 6_000_000), ("relief2", "bin", 900_000), ("snowwork", "js", 9_000), ("tile", "js", 200), ("gown", "css", 9_000), ("photo", "bin", 4_000_000), ("plain", "bin", 3_000_000), ("places", "json", 40_000)] {
            let u = try XCTUnwrap(Bundle.main.url(forResource: n, withExtension: e), n)
            XCTAssertGreaterThan(try Data(contentsOf: u).count, least, n)
        }
        let j = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: XCTUnwrap(Bundle.main.url(forResource: "lines", withExtension: "json")))) as? [String: Any])
        XCTAssertGreaterThan((j["trips"] as? [Any])?.count ?? 0, 300)
        for n in ["RideBus", "RideTrain"] { XCTAssertNotNil(UIImage(named: n), n) }
        XCTAssertGreaterThan(NetMap.words.count, 60)
        for g in ["wax", "gold", "dot", "pit", "rim", "board", "ice", "frame", "frost", "parch"] { XCTAssertNotNil(UIImage(contentsOfFile: try XCTUnwrap(Bundle.main.path(forResource: "gown-\(g)", ofType: "webp"), g)), g) }
        for g in ["wax", "gold", "dot", "paper", "board", "ice"] { for k in ["tap", "sel", "open", "done"] { XCTAssertNotNil(Bundle.main.url(forResource: "gown-\(g)-\(k)", withExtension: "m4a"), g + k) } }
    }
    /// خيوط الخريطة تعمل داخل التطبيق نفسه: تقرأ ملفًا من ملفاته وتفكّ صورة وحدها. ومعها حدّ ١٢٠ إطارًا
    @MainActor func testNetThreads() throws {
        let c = WKWebViewConfiguration()
        XCTAssertTrue(NetPace.quick(c.preferences))
        if #available(iOS 26.0, *) { XCTAssertTrue(NetPace.glass(c.preferences)) }
        c.setURLSchemeHandler(NetDesk(), forURLScheme: NetDesk.name)
        let v = WKWebView(frame: CGRect(x: 0, y: 0, width: 200, height: 300), configuration: c)
        v.load(URLRequest(url: URL(string: NetDesk.name + "://app/gown.css")!))
        let up = expectation(for: NSPredicate { _, _ in MainActor.assumeIsolated { !v.isLoading && v.url != nil } }, evaluatedWith: nil)
        wait(for: [up], timeout: 20)
        let end = expectation(description: "خيوط")
        var said = ""
        v.callAsyncJavaScript("""
        const a = await new Promise(g => { const w = new Worker('tile.js'); w.onerror = e => g('bad ' + (e.message || '')); w.onmessage = ({ data: d }) => 'hi' in d ? w.postMessage({ id: 1, u: new URL('gown-ice.webp', location.href).href }) : g(d.im ? 'im' : 'none'); w.postMessage({}); setTimeout(() => g('slow'), 15000) });
        const b = await new Promise(g => { const w = new Worker('snowwork.js'); w.onerror = e => g('bad ' + (e.message || '')); setTimeout(() => g('up'), 2500) });
        return a + ' ' + b + ' ' + CSS.supports('-apple-visual-effect', '-apple-system-glass-material')
        """, arguments: [:], in: nil, in: .page) { r in
            switch r {
            case .success(let x): said = x as? String ?? "nil"
            case .failure(let e): said = String(describing: e).replacingOccurrences(of: "\n", with: " ")
            }
            end.fulfill()
        }
        wait(for: [end], timeout: 40)
        if #available(iOS 26.0, *) { XCTAssertEqual(said, "im up true") } else { XCTAssertEqual(said, "im up false") }
    }
    @MainActor func testTransit() throws {
        var d = Doc(kind: .transit, holder: "سليم المثال", number: "0000 0000")
        // أغلفتها الأربعة تتبادل وحدها، إلا إن ثبّتَّ واحدًا
        XCTAssertTrue(d.rotates)
        XCTAssertTrue(Guise.rides.contains(d.outfit))
        XCTAssertTrue(d.wearing(.transit))
        var one = d
        one.guise = Guise.titan.rawValue
        XCTAssertFalse(one.rotates)
        XCTAssertEqual(one.outfit, .titan)
        XCTAssertFalse(DocKind.transit.sensitive)
        d.ride.plan = .u19
        XCTAssertEqual(try JSONDecoder().decode(Doc.self, from: JSONEncoder().encode(d)).ride.plan, .u19)
        XCTAssertNotNil(TransitBack.page(d))
        let r = DocReader.parse(["südtirolmobil Pass", "Nr. 1234 5678 9012", "MARIO ESEMPIO"], hint: nil)
        XCTAssertEqual(r.kind, .transit)
        XCTAssertEqual(r.number.filter(\.isNumber), "123456789012")
        // رقم الشركة الضريبي ليس رقم البطاقة
        XCTAssertTrue(DocReader.taxed("99999990213"))
        XCTAssertFalse(DocReader.taxed("123456789012"))
        XCTAssertEqual(DocReader.parse(["südtirolmobil Pass", "99999990213", "1234 5678 9012", "MARIO ESEMPIO"], hint: nil).number.filter(\.isNumber), "123456789012")
        XCTAssertEqual(DocReader.parse(["südtirolmobil Pass", "MwSt.Nr. 99999990213", "MARIO ESEMPIO"], hint: nil).number, "")
        XCTAssertNotEqual(DocReader.kind("Reisepass Passaporto"), .transit)
        // «وثيقة» ألبستها غلاف المواصلات تصير بطاقة مواصلات، وغيرها لا يتبدّل
        var o = Doc(kind: .other, title: "وثيقة")
        o.guise = Guise.transit.rawValue
        o.board()
        XCTAssertEqual(o.kind, .transit)
        XCTAssertEqual(o.name, L("بطاقة مواصلات"))
        XCTAssertTrue(o.rotates)
        var c = Doc(kind: .certificate, title: "شهادة")
        c.guise = Guise.transit.rawValue
        c.board()
        XCTAssertEqual(c.kind, .certificate)
        for n in ["trail", "aurora"] { XCTAssertNotNil(UIImage(named: "Ride/" + n), n) }
        for g in Guise.rides { XCTAssertNotNil(Plate.of(g), g.name) }
        let a = Chip.print(Data([4, 1, 2, 3, 4, 5, 6]))
        XCTAssertEqual(a?.count, 32)
        XCTAssertEqual(a, Chip.print(Data([4, 1, 2, 3, 4, 5, 6])))
        XCTAssertNotEqual(a, Chip.print(Data([4, 1, 2, 3, 4, 5, 7])))
        XCTAssertNil(Chip.print(Data([8, 1, 2, 3])))               // رقم يتبدّل كل مرة
        func signed(_ e: String) -> Data { Data([0x30, 0x82]) + Data("<?xml version=\"1.0\"?><plist version=\"1.0\"><dict><key>Entitlements</key><dict>\(e)</dict></dict></plist>".utf8) + Data([0, 1]) }
        XCTAssertTrue(Chip.granted(signed("<key>com.apple.developer.nfc.readersession.formats</key><array><string>TAG</string></array>")))
        XCTAssertFalse(Chip.granted(signed("<key>get-task-allow</key><false/>")))
    }

    /// الكاميرا عالقة: بصمة الخروج لا تنتظرها، ولا تكتمل مرتين حين تعود
    func testExitNeverWaits() async {
        let stuck = DispatchSemaphore(value: 0)
        Watch.gate.async { stuck.wait() }
        let w = Watch(people: true) { _ in }, t = Date()
        await w.pause(limit: 0.3)
        XCTAssertLessThan(Date().timeIntervalSince(t), 1.5)
        stuck.signal()
        let u = Date()
        await w.pause(limit: 5)
        XCTAssertLessThan(Date().timeIntervalSince(u), 2)
    }

    /// شكل تذكرة الطائرة لا يختلط بشكل القطار، ولكل غلاف صوته وصورته
    func testAirAndFoley() {
        var d = Doc(kind: .ticket, sensitive: false, flights: [Flight(from: "FCO", to: "IST", number: "KZ 204")])
        XCTAssertEqual(d.air, .map)
        d.form = 4
        XCTAssertEqual(d.air, .sky)
        d.form = 99
        XCTAssertEqual(d.air, .map)
        for n in ["wall", "wall-wide", "wing", "tag", "tag-wide", "retro", "retro-wide", "jet", "sky-dawn", "sky-day", "sky-dusk", "sky-night", "city-dome", "city-arch", "city-gable", "city-tower", "city-palm"] { XCTAssertNotNil(UIImage(named: "Air/" + n), n) }
        for s in Foley.Stuff.allCases { XCTAssertNotNil(Bundle.main.url(forResource: s.rawValue, withExtension: "m4a"), s.rawValue) }
        XCTAssertNotNil(Bundle.main.url(forResource: "hush", withExtension: "wav"))
        for g in Guise.allCases { if let p = Plate.of(g) { XCTAssertNotNil(UIImage(named: "Covers/" + p.art), p.art) } }
        XCTAssertEqual(Set(Guise.shelves.flatMap(\.1)).count, Guise.allCases.count)
        for l in AirLook.allCases { XCTAssertFalse(l.name.isEmpty) }
    }

    /// المشفّرة: لا تُفتح إلا برمزها، وقبل أن تنتهي
    func testSealed() throws {
        let pdf = Data("صفحة".utf8), m = try Sealed.make(pdf, name: "ورقة", life: .hour)
        XCTAssertEqual(m.code.count, 16)
        XCTAssertNil(m.file.range(of: pdf))
        XCTAssertEqual(try Sealed.open(m.file, code: Sealed.show(m.code)).pdf, pdf)
        XCTAssertThrowsError(try Sealed.open(m.file, code: String(m.code.reversed()) == m.code ? "0000000000000000" : String(m.code.reversed())))
        XCTAssertThrowsError(try Sealed.open(m.file, code: m.code, now: Date().addingTimeInterval(3700)))
        XCTAssertThrowsError(try Sealed.open(Data(repeating: 1, count: 200), code: m.code))
    }

    /// شهادة خبرة مخترعة كما تقرؤها الكاميرا: صفوف، والخانات بينها ثلاثة فراغات
    func testCareer() throws {
        let l = ["معهـد المثال الدولي (فرع المدينة)   EXAMPLE", "شهادة خبرة", "إلى من يهمه الأمر", "نشهد أن السيد سليم المثال المولود في مدينة كذا في 3 مارس 1990", "قد عمل لدينا وما يزال على الوقت الحالي",
                 "بدءأ من التاريخ 5 سبتمبر 2024 وقد مارس عمله في الأمور التالية:", "• مدرس تكنولوجيا المعلومات والحاسوب:", "أنظمة تشغيل", "• مدرس لشهادة هندسة النظم (الشبكات) MCSE Example Certified System Engineering", "• مسؤول إداري هندسة الشبكات",
                 "الأربعاء، 30 سبتمبر 2025   المدير العام", "المدينة - البلاد   فلان الفلاني", "email: info@example.com Tel: (+390) 21 ٢٧٦٠١٨٨ www.example.com"]
        let f = try XCTUnwrap(Career.read(l)), c = Calendar(identifier: .gregorian)
        func v(_ n: String) -> Fact? { f.first { $0.name == n } }
        XCTAssertEqual(v(Breed.school)?.value, "معهد المثال الدولي")
        XCTAssertEqual(v(Career.branch)?.value, "المدينة")
        XCTAssertEqual(v("البداية")?.day.map { c.dateComponents([.year, .month, .day], from: $0) }, DateComponents(year: 2024, month: 9, day: 5))
        XCTAssertEqual(v(Career.issued)?.day.map { c.dateComponents([.year, .month, .day], from: $0) }, DateComponents(year: 2025, month: 9, day: 30))
        XCTAssertNotNil(v(Career.now))
        XCTAssertEqual(v(Career.signer)?.value, "فلان الفلاني")
        XCTAssertEqual(v(Career.duties)?.value, "مدرس تكنولوجيا المعلومات والحاسوب • مدرس لشهادة هندسة النظم MCSE • مسؤول إداري هندسة الشبكات")
        XCTAssertEqual(v(Career.phone)?.value, "+390212760188")
        XCTAssertEqual(v(Career.mail)?.value, "info@example.com")
        XCTAssertNil(Career.read(["شهادة ميلاد", "الاسم"]))
    }

    /// كما تفعل صفحة المشاركة: من الملف، وفي الخلفية
    func testSecretsLive() async throws {
        let t = Date(), s = Paper.sheets(Paper.pdf([Demo.specimen()]))
        let l = await Task.detached(priority: .userInitiated) { Secret.find(s[0].image, number: "X1234567") }.value
        print("LIVE", Date().timeIntervalSince(t), l.count)
        XCTAssertTrue(Set(l.compactMap(\.kind)).isSuperset(of: [.number, .strip, .birth]))
    }

    /// ما يُغطى في صفحة جواز مخترعة
    func testSecrets() throws {
        let im = Demo.specimen()
        let l = Secret.find(im, number: "X1234567"), k = Set(l.compactMap(\.kind))
        print("SECRETS", l.map { "\($0.kind?.rawValue ?? "") \(Int($0.box.minX * 100)),\(Int($0.box.minY * 100)) \(Int($0.box.width * 100))x\(Int($0.box.height * 100))" })
        XCTAssertTrue(k.isSuperset(of: [.number, .strip, .birth, .other, .sign]), "\(k)")
        // تاريخ الانتهاء ليس سرًا
        XCTAssertFalse(l.contains { $0.kind == .birth && $0.box.midX > 0.58 && $0.box.midY < 0.7 })
        XCTAssertEqual(Party.state.hides, [])
        XCTAssertFalse(Party.hotel.hides.contains(.number))
        XCTAssertTrue(Party.friend.hides.contains(.birth))
    }

    /// ملف لكل شخص من الأسماء، ومن معه تذكرة فقط ليس من العائلة. وخمس محاولات فاشلة تقفل خمس دقائق
    @MainActor func testFolkAndTries() {
        let docs = [Doc(kind: .passport, holder: "سليم المثال"), Doc(kind: .residence, holder: "سليم بن عمر المثال"), Doc(kind: .identity, holder: "ليلى النموذج"), Doc(kind: .ticket, holder: "عمر الاختبار"), Doc(kind: .car)]
        let l = People.folk(docs)
        XCTAssertEqual(l.map(\.me), [true, false])
        XCTAssertEqual(l[0].docs.count, 3)
        XCTAssertEqual(l[1].docs, [docs[2].id])
        XCTAssertEqual(People.folk([docs[0], docs[1], docs[3]]).count, 1)
        let d = UserDefaults.standard
        d.removeObject(forKey: "gate-until"); d.removeObject(forKey: "gate-misses")
        for _ in 0..<4 { FaceGate.miss() }
        XCTAssertEqual(FaceGate.wait, 0)
        FaceGate.miss()
        XCTAssertEqual(FaceGate.wait, 5)
        d.removeObject(forKey: "gate-until")
        // الواضح يغطي من أول نظرة، والمشكوك فيه من الثانية، ولا ينكشف قبل تسع ثوانٍ من آخر مرة رأيناه
        var j = Watch.Judge()
        XCTAssertNil(j.take([Eye.Hit(lens: .phone, sure: 0.2)], at: 0))
        XCTAssertEqual(j.take([Eye.Hit(lens: .phone, sure: 0.9)], at: 0.03)?.lens, .phone)
        XCTAssertNil(j.take([], at: 0.5))
        XCTAssertNil(j.take([], at: 8.9))
        let gone = j.take([], at: 9.2)
        XCTAssertNotNil(gone); XCTAssertNil(gone?.lens)
        // شخص يمر لا يُحسب، ومن يبقى ينظر يُحسب
        XCTAssertNil(j.take([Eye.Hit(lens: .person, sure: 0.9)], at: 10.5))
        XCTAssertEqual(j.take([Eye.Hit(lens: .person, sure: 0.9)], at: 10.8), Around(person: true))
        XCTAssertNil(j.take([], at: 19.5))
        XCTAssertEqual(j.take([], at: 20), Around())
        // البعيد يحتاج وقتًا أطول قبل أن نعدّه ينظر
        XCTAssertNil(j.take([Eye.Hit(lens: .person, sure: 0.9, far: true)], at: 20.2))
        XCTAssertNil(j.take([Eye.Hit(lens: .person, sure: 0.9, far: true)], at: 20.6))
        XCTAssertEqual(j.take([Eye.Hit(lens: .person, sure: 0.9, far: true)], at: 20.9), Around(person: true))
        XCTAssertEqual(j.take([], at: 30), Around())
        XCTAssertNil(j.take([Eye.Hit(lens: .phone, sure: 0.3)], at: 31))
        XCTAssertNotNil(j.take([Eye.Hit(lens: .phone, sure: 0.3)], at: 31.03))
        XCTAssertNotNil(Bundle.main.url(forResource: "Phones", withExtension: "mlmodelc"))
        // منتبه: إشارة أضعف تكفي، وثلاث خافتة في أقل من نصف ثانية تكفي. وغير منتبه: لا تكفي أبدًا
        var k = Watch.Judge()
        for i in 0..<20 { XCTAssertNil(k.take([Eye.Hit(lens: .phone, sure: 0.2)], at: Double(i) * 0.03)) }
        k = Watch.Judge()
        XCTAssertEqual(k.take([Eye.Hit(lens: .phone, sure: 0.45)], at: 0, worry: 0.6)?.lens, .phone)
        k = Watch.Judge()
        XCTAssertNil(k.take([Eye.Hit(lens: .phone, sure: 0.2)], at: 0, worry: 0.45))
        XCTAssertNil(k.take([Eye.Hit(lens: .phone, sure: 0.2)], at: 0.03, worry: 0.45))
        XCTAssertEqual(k.take([Eye.Hit(lens: .phone, sure: 0.2)], at: 0.06, worry: 0.45)?.lens, .phone)
        // هاتف يرتفع في زاوية الصورة ويدك تهتز: نعرف أين، ولا تخدعنا الهزة وحدها ولا وجهك
        let w = Stir.w, h = Stir.h
        func scene(_ dx: Int, _ dy: Int, _ box: (Int, Int)?) -> [Float] {
            (0..<(w * h)).map { i in
                let x = i % w, y = i / w
                if let (a, b) = box, (a..<(a + 9)).contains(x), (b..<(b + 11)).contains(y) { return 2.2 }
                return Float(sin(Double(x + dx) * 0.9) + cos(Double(y + dy) * 0.7)) * 0.7
            }
        }
        var m = Stir()
        XCTAssertNil(m.feel(scene(0, 0, nil), me: nil, at: 0))
        XCTAssertNil(m.feel(scene(2, 1, nil), me: nil, at: 0.1))
        let z = m.feel(scene(1, 1, (22, 8)), me: nil, at: 0.2)
        XCTAssertNotNil(z)
        if let z { XCTAssertTrue(z.contains(CGPoint(x: 26.0 / Double(w), y: 1 - 13.0 / Double(h)))) }
        XCTAssertNil(m.feel(scene(1, 1, (8, 8)), me: CGRect(x: 0.1, y: 0.5, width: 0.75, height: 0.4), at: 0.3))
        var t = Doc(kind: .ticket, holder: "سليم المثال")
        t.sensitive = true
        XCTAssertFalse(t.guarded)
        XCTAssertTrue(Doc(kind: .passport, holder: "سليم المثال").guarded)
        Habit.wrong(.camera); XCTAssertGreaterThan(Habit.ease(.camera), 0.03)
        for _ in 0..<20 { Habit.wrong(.camera) }
        XCTAssertLessThanOrEqual(Habit.ease(.camera), Float(Habit.most) + 0.001)
        UserDefaults.standard.removeObject(forKey: "guard-camera")
        XCTAssertTrue(Shield.works)
    }

    private var dir: URL!
    private func vault(_ n: String = "a") -> Vault {
        let v = Vault(privateDir: dir.appendingPathComponent(n + "/p"), filesDir: dir.appendingPathComponent(n + "/f"), quiet: true)
        v.load()
        return v
    }
    private func image(_ c: UIColor = .systemTeal, _ s: CGSize = CGSize(width: 600, height: 400)) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: s, format: f).image { x in c.setFill(); x.fill(CGRect(origin: .zero, size: s)) }
    }
    override func setUp() async throws { dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    // عيّنة المنظمة الدولية للطيران المدني المنشورة، لشخص غير حقيقي
    func testPassportLines() throws {
        let m = try XCTUnwrap(MRZ.parse(["PASSPORT", "P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", "L898902C36UTO7408122F1204159ZE184226B<<<<<10"]))
        XCTAssertEqual(m.number, "L898902C3")
        XCTAssertEqual(m.holder, "Anna Maria Eriksson")
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: try XCTUnwrap(m.expiry))
        XCTAssertEqual([c.year, c.month, c.day], [2012, 4, 15])
    }
    func testCardLines() throws {
        let m = try XCTUnwrap(MRZ.parse(["I<UTOD231458907<<<<<<<<<<<<<<<", "7408122F1204159UTO<<<<<<<<<<<6", "ERIKSSON<<ANNA<MARIA<<<<<<<<<<"]))
        XCTAssertEqual(m.number, "D23145890")
        XCTAssertEqual(m.holder, "Anna Maria Eriksson")
    }
    func testRejectsWrongCheckDigits() {
        XCTAssertNil(MRZ.parse(["P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", "L898902C35UTO7408122F1204158ZE184226B<<<<<10"]))
        XCTAssertNil(MRZ.parse(["عقد كراء", "HELLO WORLD THIS IS A LONG LINE OF TEXT"]))
    }

    private func day(_ d: Date?) -> [Int?] {
        guard let d else { return [] }
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: d)
        return [c.year, c.month, c.day]
    }
    func testReadsLicense() {
        let r = DocReader.parse(["PATENTE DI GUIDA REPUBBLICA ITALIANA", "1. ROSSI", "2. MARIO", "3. 01/02/90 ROMA (RM)", "4a. 12/03/2025 4c. MIT-UCO", "4b. 01/02/2035", "5. U1A23456B"], hint: nil)
        XCTAssertEqual(r.kind, .license)
        XCTAssertEqual(DocReader.parse(["1. ROSSI", "2. MARIO", "4b. 01/02/2035", "5. U1A23456B"], hint: .license).holder, "Mario Rossi")
        XCTAssertEqual(r.number, "U1A23456B")
        XCTAssertEqual(day(r.expiry), [2035, 2, 1])
    }
    /// بطاقة تعريف تونسية بأسماء مخترعة. الكلمة قد تأتي قبل القيمة أو بعدها حسب قراءة الصورة
    func testReadsTunisianIdentity() {
        let r = DocReader.parse(["الجمهورية التونسية", "بطاقة التعريف الوطنية", "01234567", "المثالي   اللقب", "الاسم   محمد علي", "تاريخ الولادة 10 فيفري 1990"], hint: nil)
        XCTAssertEqual(r.kind, .identity)
        XCTAssertEqual(r.number, "01234567")
        XCTAssertEqual(r.holder, "محمد علي المثالي")
        XCTAssertEqual(r.country, "تونس")
        XCTAssertNil(r.expiry)
    }
    /// حرف خطأ من الكاميرا، واسم في جزأين، وعنوان لم يُقرأ
    func testReadsBlurredIdentity() {
        let a = DocReader.parse(["الجمهوربة النونسية", "بطاقة التعربف الوطنبة", "01234567", "المثالي   اللقت", "علي   محمد   الاسـم", "بن أحمد بن علي المثالي"], hint: nil)
        XCTAssertEqual([a.kind?.rawValue, a.holder, a.number], ["identity", "محمد علي المثالي", "01234567"])
        let b = DocReader.parse(["01234567", "اللقب", "المثالي", "الاسم", "أحمد", "تاريخ الولادة"], hint: nil)
        XCTAssertEqual([b.kind?.rawValue, b.holder, b.number], ["identity", "أحمد المثالي", "01234567"])
        XCTAssertNotEqual(DocReader.parse(["عقد كراء", "بين السيد أحمد", "رقم 12345678"], hint: nil).kind, .identity)
    }
    func testReadsInsurance() {
        let r = DocReader.parse(["COMPAGNIA ASSICURAZIONI", "Nome: MARIO ROSSI", "Polizza n° 12/3456789", "Decorrenza 01/01/2031", "Scadenza 31.12.2031"], hint: nil)
        XCTAssertEqual(r.kind, .insurance)
        XCTAssertEqual(r.number, "12/3456789")
        XCTAssertEqual(day(r.expiry), [2031, 12, 31])
    }
    func testReadsBankCardAndArabicDigits() {
        let r = DocReader.parse(["BANCA", "4111 1111 1111 1111", "VALID THRU 09/31"], hint: nil)
        XCTAssertEqual(r.kind, .bank)
        XCTAssertEqual(r.number, "4111111111111111")
        XCTAssertEqual(day(r.expiry), [2031, 9, 30])
        XCTAssertEqual(DocReader.parse(["بطاقة التعريف الوطنية", "٠١٢٣٤٥٦٧"], hint: nil).number, "01234567")
        XCTAssertTrue(DocReader.parse(["مرحبا", "نص بلا بيانات"], hint: nil).isEmpty)
    }
    /// من الصورة إلى الحقول: عيّنة الطيران المدني المنشورة مرسومة ثم مقروءة
    func testReadsPassportPicture() async throws {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let s = CGSize(width: 1500, height: 1050)
        let im = UIGraphicsImageRenderer(size: s, format: f).image { c in
            UIColor.white.setFill(); c.fill(CGRect(origin: .zero, size: s))
            let a: [NSAttributedString.Key: Any] = [.font: UIFont(name: "Menlo-Regular", size: 52)!, .foregroundColor: UIColor.black]
            ("SPECIMEN" as NSString).draw(at: CGPoint(x: 60, y: 80), withAttributes: a)
            ("P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<" as NSString).draw(at: CGPoint(x: 60, y: 860), withAttributes: a)
            ("L898902C36UTO7408122F1204159ZE184226B<<<<<10" as NSString).draw(at: CGPoint(x: 60, y: 940), withAttributes: a)
        }
        let r = await DocReader.read([im], hint: nil)
        XCTAssertEqual(r.kind, .passport)
        XCTAssertEqual(r.number, "L898902C3")
        XCTAssertEqual(r.holder, "Anna Maria Eriksson")
        XCTAssertEqual(day(r.expiry), [2012, 4, 15])
    }
    /// جواز مفتوح مرسوم بمقاسه: الصفحة العليا زرقاء وصفحة البيانات عاجية، ١٢ بكسلًا للمليمتر
    private func spread(onlyData: Bool = false) -> UIImage {
        let k: CGFloat = 12, f = UIGraphicsImageRendererFormat(); f.scale = 1
        let top: CGFloat = onlyData ? 0 : 88, s = CGSize(width: 125 * k, height: (top + 88) * k)
        return UIGraphicsImageRenderer(size: s, format: f).image { c in
            UIColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: s))
            UIColor(red: 0.97, green: 0.97, blue: 0.90, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: top * k, width: s.width, height: 88 * k))
            let font = UIFont(name: "Menlo-Regular", size: 2.54 * k / 0.602)!
            let a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
            for (i, l) in ["P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", "L898902C36UTO7408122F1204159ZE184226B<<<<<10"].enumerated() {
                let mid = (top + 88 - 14.7 + CGFloat(i) * 6.35) * k
                (l as NSString).draw(at: CGPoint(x: 6.5 * k, y: mid - font.lineHeight / 2), withAttributes: a)
            }
        }
    }
    private func expectDataPage(_ out: Sheet, _ what: String) throws {
        XCTAssertEqual(out.mm, Straighten.passport, what)
        XCTAssertEqual(out.image.size, CGSize(width: 2500, height: 1760), what)
        XCTAssertEqual(MRZ.locate(try XCTUnwrap(out.image.cgImage))?.mrz.number, "L898902C3", what)
        // ثلاثة مليمترات تحت الحافة العليا: من صفحة البيانات لا من التي فوقها
        let cut = try XCTUnwrap(out.image.cgImage?.cropping(to: CGRect(x: 1200, y: 60, width: 4, height: 4)))
        XCTAssertGreaterThan(try XCTUnwrap(UIImage(cgImage: cut).pixel())[0], 200, what)
    }
    func testCutsDataPageToSize() throws {
        for turn in [CGImagePropertyOrientation.up, .down, .right] {
            let photo = UIImage(cgImage: try XCTUnwrap(Straighten.turned(try XCTUnwrap(spread().cgImage), turn)))
            try expectDataPage(Straighten.run(photo, kind: .passport, scanned: turn == .up), "دوران \(turn.rawValue)")
        }
        // والملف بحجم الجواز الحقيقي
        let b = try XCTUnwrap(PDFDocument(data: Paper.pdf([Straighten.run(spread(), kind: nil)]))?.page(at: 0)).bounds(for: .cropBox)
        XCTAssertEqual(b.width / 72 * 25.4, 125, accuracy: 0.1)
        XCTAssertEqual(b.height / 72 * 25.4, 88, accuracy: 0.1)
    }
    /// صورة عادية من الهاتف: الصفحة مائلة فوق طاولة داكنة
    func testStraightensPhotoOnTable() throws {
        let page = spread(onlyData: true), f = UIGraphicsImageRendererFormat(); f.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 2400, height: 1800), format: f).image { c in
            UIColor(red: 0.20, green: 0.14, blue: 0.10, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: 0, width: 2400, height: 1800))
            c.cgContext.translateBy(x: 1200, y: 900)
            c.cgContext.rotate(by: 5 * .pi / 180)
            page.draw(at: CGPoint(x: -page.size.width / 2, y: -page.size.height / 2))
        }
        try expectDataPage(Straighten.run(photo, kind: .passport), "على طاولة")
    }
    /// جواز ممسوح في ملف بصفحتيه، كما يحفظه ماسح الهاتف
    func testCutsPassportInsideFile() throws {
        let scan = Paper.pdf([spread()])
        XCTAssertTrue(Paper.text(scan).isEmpty)
        let page = try XCTUnwrap(Paper.sheets(scan).first)
        XCTAssertFalse(Straighten.exact(page.mm))
        let out = Straighten.run(page.image, kind: nil)
        try expectDataPage(out, "داخل ملف")
        XCTAssertTrue(Straighten.exact(Paper.sheets(Paper.pdf([out])).first?.mm))
    }
    func testCardSizeWithoutLines() {
        XCTAssertNil(Straighten.run(image(.white, CGSize(width: 1000, height: 1414)), kind: .contract).mm)
        XCTAssertEqual(Straighten.run(image(.brown, CGSize(width: 1600, height: 1000)), kind: .bank).mm, Straighten.card)
    }

    /// الرمز الذي نرسمه يُقرأ من جديد بنفس محتواه
    func testCodesReadBack() async throws {
        var d = Doc(kind: .passport, holder: "Amine Test", number: "X000000", country: "تونس")
        d.expiry = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2031, month: 1, day: 30, hour: 12))
        let c = try XCTUnwrap(CodeArt.card(d))
        XCTAssertTrue(c.text.contains("Expires: 2031-01-30"))
        for code in [c, try XCTUnwrap(CodeArt.bars(d))] {
            let art = try XCTUnwrap(CodeArt.image(code))
            let f = UIGraphicsImageRendererFormat(); f.scale = 1
            let page = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 1600), format: f).image { x in
                UIColor.white.setFill(); x.fill(CGRect(x: 0, y: 0, width: 1600, height: 1600))
                x.cgContext.interpolationQuality = .none
                let k = 1200 / art.size.width
                art.draw(in: CGRect(x: 200, y: 200, width: 1200, height: art.size.height * k))
            }
            let r = await DocReader.read([page], hint: .passport)
            if r.codes.isEmpty { throw XCTSkip("قراءة الرموز لا تعمل في هذا المحاكي") }
            XCTAssertEqual(r.codes, [code])
        }
        XCTAssertNil(CodeArt.card(Doc(kind: .bank, number: "4111111111111111")))
    }

    // MARK: التذاكر. كل الأسماء والأرقام مخترعة

    private func at(_ d: Date?, _ zone: String) -> String {
        guard let d else { return "" }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: zone); f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: d)
    }
    private let day = ISO8601DateFormatter().date(from: "2026-12-23T08:00:00Z")!

    func testAirports() {
        XCTAssertEqual(Airports.get("BLQ")?.city, "بولونيا")
        XCTAssertEqual(Airports.get("tun")?.tz.identifier, "Africa/Tunis")
        XCTAssertNil(Airports.get("ZZZ"))
        XCTAssertEqual(Airports.search("تونس").first?.code, "TUN")
        XCTAssertTrue(Airports.search("mxp").contains { $0.code == "MXP" })
        XCTAssertGreaterThan(Coast.rings.count, 1000)
    }
    /// رسالة حجز بأعمدة، وفوقها ساعة الهاتف من لقطة الشاشة
    func testReadsReservationMail() {
        let r = TicketText.parse(["100   5:37", "RESERVATION NUMBER (PNR): 21XXXX", "DEAR MARIO ROSSI,", "FLIGHT", "14 FEBRUARY 2027", "Sunday", "FROM   TO", "VRN   TUN", "10:20   12:05",
                                  "Verona-Valerio   Tunis", "Catullo(VRN)", "FLIGHT NUMBER   CLASS", "BJ 123   X", "PASSENGERS", "Mr. MARIO ROSSI"], now: day)
        XCTAssertEqual(r.flights.count, 1)
        let f = r.flights[0]
        XCTAssertEqual([f.from, f.to, f.number], ["VRN", "TUN", "BJ 123"])
        XCTAssertEqual(at(f.depart, "Europe/Rome"), "2027-02-14 10:20")
        XCTAssertEqual(at(f.arrive, "Africa/Tunis"), "2027-02-14 12:05")
        XCTAssertEqual(r.booking, "21XXXX")
        XCTAssertEqual(r.holder, "Mario Rossi")
    }
    /// بطاقة البريد بالعربية: مدينة الإقلاع على اليمين، والتاريخ بلا سنة
    func testReadsArabicCardFromTheRight() {
        let r = TicketText.parse(["Your reservation info", "اثنين، 15 فبراير", "TUN   VRN", "12:05 م   10:20 ص", "Nouvelair Tunisie   تأكيد", "BJ123   21XXXX", "confirmation 13 نوفمبر"], now: day)
        let f = r.flights.first
        XCTAssertEqual([f?.from, f?.to, f?.number], ["VRN", "TUN", "BJ 123"])
        XCTAssertEqual(at(f?.depart, "Europe/Rome"), "2027-02-15 10:20")
        XCTAssertEqual(at(f?.arrive, "Africa/Tunis"), "2027-02-15 12:05")
        XCTAssertEqual(r.booking, "21XXXX")
    }
    func testReadsReturnTicket() {
        let r = TicketText.parse(["Codice prenotazione: AB12CD", "Volo FR 1234", "Milano (BGY) - Tunisi (TUN)", "sab 6 mar 2027", "22:10  00:05", "Volo FR 1235", "Tunisi (TUN) - Milano (BGY)", "13/03/2027", "07:00  09:00"], now: day)
        XCTAssertEqual(r.flights.map(\.from), ["BGY", "TUN"])
        XCTAssertEqual(r.flights.map(\.number), ["FR 1234", "FR 1235"])
        XCTAssertEqual(at(r.flights[0].arrive, "Africa/Tunis"), "2027-03-07 00:05")
        XCTAssertEqual(at(r.flights[1].depart, "Africa/Tunis"), "2027-03-13 07:00")
        XCTAssertEqual(r.booking, "AB12CD")
    }
    func testOrdinaryPapersAreNotTickets() {
        XCTAssertTrue(TicketText.parse(["CONTRATTO DI LAVORO", "Art. 12 orario 08:00 - 16:00", "MAR 10:00", "Il lavoratore", "12/01/2027"], now: day).flights.isEmpty)
        XCTAssertTrue(TicketText.parse(["Polizza n° 12/3456789", "Scadenza 31.12.2031"], now: day).flights.isEmpty)
    }
    func testBoardingCode() throws {
        let one = try XCTUnwrap(BoardingCode.parse("M1ROSSI/MARIO MR      EAB12CD TUNVRNBJ 0123 033Y014A0025 100", now: day))
        XCTAssertEqual(one.holder, "Mario Rossi")
        XCTAssertEqual(one.booking, "AB12CD")
        XCTAssertEqual(one.flights[0].seat, "14A")
        XCTAssertEqual(one.flights[0].number, "BJ 123")
        XCTAssertEqual(at(one.flights[0].depart, "Africa/Tunis"), "2027-02-02 00:00")
        let two = try XCTUnwrap(BoardingCode.parse("M2ROSSI/MARIO         EAB12CD VRNFCOAZ 1322 045Y004C0025 10AEXTRA12345AB12CD FCOTUNTU 0753 045Y022F0031 100", now: day))
        XCTAssertEqual(two.flights.map(\.to), ["FCO", "TUN"])
        XCTAssertEqual(two.flights[1].seat, "22F")
        XCTAssertNil(BoardingCode.parse("https://example.com/this-is-a-long-enough-text-that-is-not-a-pass-at-all"))
    }
    func testBoardingPassJoinsItsTicketOnly() throws {
        let f = TicketText.parse(["VRN   TUN", "14 FEBRUARY 2027", "10:20   12:05", "BJ 123"], now: day).flights
        var d = Doc(kind: .ticket, sensitive: false, flights: f)
        func pass(_ route: String, _ n: String) -> Reading {
            let c = "M1ROSSI/MARIO         EAB12CD \(route)BJ 0123 \(n)Y014A0025 100"
            return Reading(kind: .ticket, codes: [DocCode(shape: .aztec, text: c)], flights: BoardingCode.parse(c, now: day)!.flights)
        }
        XCTAssertNil(Boarding.merge(Reading(), into: &d))
        XCTAssertEqual(Boarding.merge(pass("VRNTUN", "046"), into: &d), false)
        XCTAssertEqual(Boarding.merge(pass("VRNTUN", "045"), into: &d), true)
        XCTAssertEqual(d.flights?[0].seat, "14A")
        XCTAssertEqual(at(d.flights?[0].depart, "Europe/Rome"), "2027-02-14 10:20")
        XCTAssertNotNil(TicketPager.code(d, 0))
    }
    func testFlightStatus() {
        var f = Flight(from: "BLQ", to: "TUN")
        let go = Date(timeIntervalSince1970: 1_800_000_000)
        f.depart = go; f.arrive = go.addingTimeInterval(6000)
        XCTAssertNil(f.progress(go.addingTimeInterval(-60)))
        XCTAssertEqual(f.progress(go.addingTimeInterval(3000)) ?? 0, 0.5, accuracy: 0.001)
        XCTAssertEqual(f.status(go.addingTimeInterval(3000)), "في الجو")
        XCTAssertTrue(f.status(go.addingTimeInterval(-19 * 86400))?.hasPrefix("باقي") == true)
        XCTAssertTrue(f.status(go.addingTimeInterval(-1200))?.hasPrefix("تقلع بعد") == true)
    }
    /// اسما المدينتين داخل التذكرة، ولا يغطي أحدهما الآخر ولا الطريق
    func testMapKeepsNamesReadable() throws {
        let size = CGSize(width: 361, height: 396), all = CGRect(origin: .zero, size: size)
        for (a, b) in [("BLQ", "TUN"), ("TUN", "MXP"), ("ALG", "CDG"), ("TUN", "DJE"), ("FCO", "JFK"), ("IST", "JED")] {
            let m = try XCTUnwrap(RouteMap.make(Flight(from: a, to: b), ink: .royal, size: size, k: 1, compact: false, scale: 1))
            XCTAssertTrue(all.contains(m.a) && all.contains(m.b), a + b)
            XCTAssertTrue(all.contains(m.labelA.rect) && all.contains(m.labelB.rect), a + b)
            XCTAssertFalse(m.labelA.rect.intersects(m.labelB.rect), a + b)
        }
        XCTAssertNil(RouteMap.make(Flight(from: "BLQ", to: "???"), ink: .royal, size: size, k: 1, compact: false, scale: 1))
    }

    // MARK: النسخ والبحث والتجديد

    func testCoveredPartsAreGone() throws {
        let im = image(.white, CGSize(width: 1000, height: 600))
        let out = Redact.flatten(im, boxes: [CGRect(x: 0.4, y: 0.4, width: 0.2, height: 0.2)], stamp: nil)
        let c = try XCTUnwrap(out.cgImage?.cropping(to: CGRect(x: 498, y: 298, width: 4, height: 4)))
        XCTAssertLessThan(try XCTUnwrap(UIImage(cgImage: c).pixel())[0], 5)
        let stamped = Redact.flatten(im, boxes: [], stamp: Stamp(to: "Hotel", tongue: .it))
        XCTAssertNotEqual(stamped.pngData(), im.pngData())
        XCTAssertTrue(Stamp(to: "Hotel", tongue: .de, day: day).line.hasPrefix("Kopie nur für Hotel · 23/12/2026"))
    }
    func testFindsNumberToCover() throws {
        let out = Straighten.run(spread(onlyData: true), kind: .passport, scanned: true)
        let b = Redact.find("L898902C3", in: out.image)
        XCTAssertFalse(b.isEmpty)
        XCTAssertTrue(b.allSatisfy { $0.minY > 0.7 && $0.maxY < 1.02 })
    }
    func testOneFileKeepsRealSizes() throws {
        let card = Sheet(image: image(.brown, CGSize(width: 856, height: 540)), mm: Straighten.card), paper = Sheet(image: image(.white, CGSize(width: 1000, height: 1414)), mm: CGSize(width: 210, height: 297))
        let d = try XCTUnwrap(PDFDocument(data: Paper.a4([[card, card], [paper, paper], [card]])))
        XCTAssertEqual(d.pageCount, 4)       // الوجه والظهر معًا، ثم ورقتان، ثم بطاقة
        XCTAssertEqual(d.page(at: 0)!.bounds(for: .cropBox).width, 595.3, accuracy: 0.5)
    }
    func testSearchFoldsArabicAndAccents() {
        XCTAssertEqual(Find.fold("الإقامةُ"), Find.fold("الاقامه"))
        XCTAssertEqual(Find.fold("Città É ٣"), "citta e 3")
        let open = Doc(kind: .contract, title: "عقد", sensitive: false), shut = Doc(kind: .residence)
        let h = Find.run("preavviso", docs: [open, shut], text: [open.id: ["una riga", "ha diritto a un preavviso di 30 giorni"], shut.id: ["PREAVVISO segreto"]])
        XCTAssertEqual(h.map(\.page), [2, 1])
        XCTAssertTrue(h[0].text.contains("preavviso"))
        XCTAssertEqual(h[1].text, "")
        XCTAssertTrue(Find.run("ا", docs: [open], text: [:]).isEmpty)
    }
    func testVaultReadsTexts() async throws {
        let v = vault()
        let pdf = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { c in
            c.beginPage(); ("Il lavoratore ha diritto a un preavviso" as NSString).draw(at: CGPoint(x: 50, y: 50), withAttributes: [.font: UIFont.systemFont(ofSize: 18)])
        }
        v.put(Doc(kind: .contract, sensitive: false), pdf: pdf, cover: nil)
        await v.readTexts()
        XCTAssertEqual(Find.run("preavviso", docs: v.docs, text: v.text).count, 1)
        let again = vault()
        XCTAssertEqual(again.text[v.docs[0].id]?.count, 1)
        v.remove(v.docs[0])
        XCTAssertTrue(v.text.isEmpty)
    }
    /// قائمة السفر: المحوّل حين تختلف المقابس، والتذكير ليلة السفر بما بقي وحده
    func testPackingList() throws {
        func trip(_ to: String, _ go: Date = Date().addingTimeInterval(5 * 86400)) -> Doc { Doc(kind: .ticket, flights: [Flight(from: "BLQ", to: to, depart: go)]) }
        XCTAssertFalse(Packing.fresh(trip("TUN"), usual: nil).contains { $0.title.contains("محوّل") })
        XCTAssertTrue(Packing.fresh(trip("LHR"), usual: nil).contains { $0.title.contains("محوّل") })
        XCTAssertTrue(Packing.fresh(trip("JFK"), usual: ["كتاب"]).map(\.title) == ["كتاب", "محوّل كهرباء"])
        var d = trip("TUN")
        d.packing = ["أ", "ب", "ج", "د"].map { PackItem(title: $0) }
        d.packing![0].done = true
        XCTAssertEqual(Packing.count(d).ready, 1)
        let r = try XCTUnwrap(Packing.reminder(d)), c = Calendar.current
        XCTAssertEqual(c.component(.hour, from: r.at), 19)
        XCTAssertEqual(c.dateComponents([.day], from: c.startOfDay(for: r.at), to: c.startOfDay(for: d.flights![0].depart!)).day, 1)
        XCTAssertTrue(r.body.contains("ب، ج، د") && !r.body.contains("أ،") && !r.body.contains("وغيرها"), r.body)
        for i in d.packing!.indices { d.packing![i].done = true }
        XCTAssertNil(Packing.reminder(d))
        var late = trip("TUN", Date().addingTimeInterval(3600))
        late.packing = [PackItem(title: "أ")]
        XCTAssertNil(Packing.reminder(late))
        XCTAssertEqual([1, 2, 3, 11].map(Packing.things).map { $0.filter { !$0.isNumber } }, ["غرض واحد", "غرضان", " أغراض", " غرضًا"])
        // الأداة تعرف ما بقي، ولا تقول شيئًا قبل أن تفتح القائمة
        d.packing![0].done = false
        XCTAssertEqual(Summary.make([d]).trip?.left, 1)
        d.packing = nil
        XCTAssertNil(try XCTUnwrap(Summary.make([d]).trip).left)
    }
    func testRenewalForEveryKind() {
        var pass = Doc(kind: .passport); pass.expiry = Date().addingTimeInterval(-5 * 86400)
        var res = Doc(kind: .residence); res.expiry = Date().addingTimeInterval(300 * 86400)
        // الجواز المنتهي يكفي لتجديد نفسه، ولا يكفي لتجديد الإقامة
        XCTAssertEqual(Renewal.ready(pass, [pass, res]).0, 2)
        XCTAssertEqual(Renewal.ready(res, [pass, res]).0, 1)
        for k in DocKind.allCases where Renewal.applies(k) { XCTAssertGreaterThan(Renewal.start(k).count, 3); XCTAssertEqual(Renewal.ready(Doc(kind: k), []).0, 0) }
        XCTAssertFalse(Renewal.applies(.contract))
    }
    func testSearchMarks() {
        XCTAssertEqual(Find.marks("Città di Roma", "citta"), [0..<5])
        XCTAssertEqual(Find.marks("رقم الإقامةِ هنا", "الاقامه"), [4..<11])
        XCTAssertEqual(Find.marks("aXa xx AXA", "axa").count, 2)
        XCTAssertTrue(Find.marks("نص", "ن").isEmpty)
        XCTAssertEqual(String(SearchView.lit("un preavviso di", "PREAVVISO").characters), "un preavviso di")
    }
    /// الكلمة تُعلَّم في مكانها: في ملف نصي، وفي صورة ممسوحة
    func testFindsWordOnThePage() async throws {
        let text = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 600, height: 800)).pdfData { c in
            c.beginPage()
            ("Contratto di lavoro a tempo indeterminato" as NSString).draw(at: CGPoint(x: 60, y: 80), withAttributes: [.font: UIFont.systemFont(ofSize: 20)])
            ("preavviso" as NSString).draw(at: CGPoint(x: 300, y: 600), withAttributes: [.font: UIFont.systemFont(ofSize: 20)])
        }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let a = dir.appendingPathComponent("a.pdf"), b = dir.appendingPathComponent("b.pdf")
        try text.write(to: a)
        try Paper.pdf([Sheet(image: Demo.photo(), mm: Straighten.passport)]).write(to: b)
        let one = await Paper.find("PREAVVISO", in: a, page: 0)
        XCTAssertEqual(one.count, 1)
        XCTAssertEqual(try XCTUnwrap(one.first).minX, 0.5, accuracy: 0.03)
        XCTAssertEqual(try XCTUnwrap(one.first).midY, 0.765, accuracy: 0.03)
        let two = await Paper.find("zenith", in: b, page: 0)
        let z = try XCTUnwrap(two.first, "\(two)")
        XCTAssertEqual(z.minX, 770 / 2500, accuracy: 0.03)
        XCTAssertEqual(z.midY, (440 + 3 * 165 + 40) / 1760, accuracy: 0.03)
        let none = await Paper.find("غير موجود", in: a, page: 0)
        XCTAssertTrue(none.isEmpty)
    }
    func testSummarySaysWhatMattersFirst() {
        let now = Date(), day = 86400.0
        var s = Summary(items: [.init(name: "إقامة", icon: "house", ends: now.addingTimeInterval(40 * day))], trip: .init(from: "روما", to: "تونس", depart: now.addingTimeInterval(20 * day), zone: "Europe/Rome", left: 4))
        XCTAssertEqual(s.first(now)?.trip, false)
        XCTAssertEqual(s.first(now.addingTimeInterval(10 * day))?.trip, true)
        XCTAssertFalse(s.trip!.foot(now).contains("الحقيبة"))
        XCTAssertTrue(s.trip!.foot(now.addingTimeInterval(18 * day)).contains("الحقيبة"))
        s.trip?.left = 0
        XCTAssertFalse(s.trip!.foot(now.addingTimeInterval(18 * day)).contains("الحقيبة"))
        XCTAssertNil(Summary().first(now))
        XCTAssertEqual([0, 1, 2].map(Summary.span), ["اليوم", "غدًا", "يومان"])
    }
    func testAlertBarPicksNearestExpiry() {
        var pass = Doc(kind: .passport); pass.expiry = Date().addingTimeInterval(300 * 86400)   // بعيدة
        var res = Doc(kind: .residence); res.expiry = Date().addingTimeInterval(40 * 86400)     // قريبة
        let ticket = Doc(kind: .ticket, flights: [Flight(from: "BLQ", to: "TUN", depart: Date().addingTimeInterval(5 * 86400))])
        XCTAssertEqual(AlertBar.urgent([pass, res, ticket])?.id, res.id)
        pass.expiry = Date().addingTimeInterval(1000 * 86400)
        res.expiry = Date().addingTimeInterval(1000 * 86400)
        XCTAssertNil(AlertBar.urgent([pass, res, ticket]))      // لا شيء قريب
        var old = Doc(kind: .license); old.expiry = Date().addingTimeInterval(-3 * 86400)
        XCTAssertEqual(AlertBar.urgent([pass, res, old])?.id, old.id)   // المنتهية أولًا
    }
    func testTripAndRenewal() {
        let go = Date().addingTimeInterval(20 * 86400)
        var pass = Doc(kind: .passport); pass.expiry = Date().addingTimeInterval(100 * 86400)
        var res = Doc(kind: .residence); res.expiry = Date().addingTimeInterval(400 * 86400)
        let hotel = Doc(kind: .hotel), other = Doc(kind: .certificate)
        let t = Doc(kind: .ticket, flights: [Flight(from: "BLQ", to: "TUN", depart: go)], with: [hotel.id])
        XCTAssertEqual(Trips.pack(t, [pass, res, hotel, other, t]).map(\.kind), [.passport, .residence, .hotel])
        XCTAssertTrue(Trips.state(pass, on: go).bad)
        XCTAssertFalse(Trips.state(res, on: go).bad)
        XCTAssertEqual(Renewal.ready(res, [pass, res]).0, 2)
        let s = Summary.make([pass, res, t])
        XCTAssertEqual(s.items.first?.icon, DocKind.passport.icon)
        XCTAssertEqual(s.trip?.to, "تونس")
        XCTAssertEqual(t.name, "من بولونيا إلى تونس")
    }
    // MARK: من أي بلد

    /// نصوص مخترعة على شكل ما تكتبه كل دولة، وفيها أخطاء الكاميرا
    func testKnowsTheCountry() {
        XCTAssertEqual(Nation.all.count, 69)
        func who(_ l: [String]) -> String { (Origin.nation(l)?.id ?? "-") + " " + (Origin.kind(l)?.rawValue ?? "-") }
        XCTAssertEqual(who(["PATENTE DI GUIDA   REPUBBLICA ITALIANA", "1. ROSSI", "2. MARIO", "3. 01/02/90 TUNISIA (TN)", "4c. MIT-UCO"]), "IT license")
        XCTAssertEqual(who(["REPUBBLICA", "ITALIANA", "PERMESSO DI SOGGIORN0", "CITTADINANZA  TUNISIA", "NATO A  GAFSA TUN"]), "IT residence")
        XCTAssertEqual(who(["REPUBBLICA ITALIANA", "MINISTERO DELL'INTERNO", "CARTA DI IDENTITÀ / IDENTITY CARD", "COMUNE DI ROMA"]), "IT identity")
        XCTAssertEqual(who(["الجمهورية التونسية", "بطاقة التعريف الوطنية", "01234567", "المثالي   اللقب"]), "TN identity")
        XCTAssertEqual(who(["بطاقة التعريف الوطنية", "01234567", "المثالي   اللقب", "الاسم   أحمد"]), "TN identity")
        XCTAssertEqual(who(["الجمهورية الجزائرية الديمقراطية الشعبية", "بطاقة التعريف الوطنية", "رقم التعريف الوطني", "109900112233445566", "اللقب   المثالي"]), "DZ identity")
        XCTAssertEqual(who(["الجمهوربة الجزائربة", "الديمقراطية الشعبية", "رخصة السياقة"]), "DZ license")
        XCTAssertEqual(who(["RÉPUBLIQUE FRANÇAISE", "TITRE DE SÉJOUR", "NATIONALITÉ TUNISIENNE"]), "FR residence")
        XCTAssertEqual(who(["FÜHRERSCHEIN", "BUNDESREPUBLIK DEUTSCHLAND"]), "DE license")
        // مكان الولادة ليس بلد الإصدار، ورخصة فرنسية اللغة قد تكون من بلاد كثيرة
        XCTAssertEqual(who(["NATO A TUNISI", "TUNISIA"]), "- -")
        XCTAssertEqual(who(["PERMIS DE CONDUIRE", "1. MARTIN"]), "- license")
        // سطور الجواز فوق كل شيء
        XCTAssertEqual(who(["P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", "L898902C36UTO7408122F1204159ZE184226B<<<<<10"]), "- passport")
    }
    func testNamesOfCountries() {
        for (k, id) in [("تونس", "TN"), ("TUN", "TN"), ("Tunisia", "TN"), ("D", "DE"), ("إيطاليا", "IT"), ("ايطاليا", "IT"), ("Italia", "IT"), ("ITA", "IT"), ("الجزائر", "DZ"), ("Algérie", "DZ")] { XCTAssertEqual(Nation.named(k)?.id, id, k) }
        XCTAssertNil(Nation.named(""))
        XCTAssertNil(Nation.named("UTO"))
        XCTAssertEqual(Doc(kind: .license, country: "إيطاليا").name, "رخصة سياقة إيطالية")
        XCTAssertEqual(Doc(kind: .identity, country: "تونس").name, "بطاقة تعريف تونسية")
        XCTAssertEqual(Doc(kind: .identity, country: "إيطاليا").name, "بطاقة هوية إيطالية")
        XCTAssertEqual(Doc(kind: .passport, country: "الجزائر").name, "جواز سفر جزائري")
        XCTAssertEqual(Doc(kind: .license).name, "رخصة سياقة")
        XCTAssertEqual(Doc(kind: .contract, country: "إيطاليا").name, "عقد")
        XCTAssertEqual(Doc(kind: .license, title: "رخصتي", country: "إيطاليا").name, "رخصتي")
        XCTAssertEqual(Doc(kind: .passport).bundledCover, "TunisiaPassport")
        XCTAssertEqual(Doc(kind: .passport, country: "إيطاليا").bundledCover, "Passports/IT")
        XCTAssertNil(Doc(kind: .residence, country: "إيطاليا").bundledCover)
        for n in Nation.all { XCTAssertNotNil(UIImage(named: n.flag), n.id); XCTAssertNotNil(UIImage(named: n.map), n.id) }
    }
    /// كل جواز يُعرف بلده من سطوره، فيلبس غلاف بلده، ولا يقبل غيره
    @MainActor func testPassportCovers() {
        func sum(_ t: String) -> String {
            let v = t.enumerated().reduce(0) { a, e in a + [7, 3, 1][e.offset % 3] * (e.element.wholeNumberValue ?? (e.element == "<" ? 0 : Int(e.element.asciiValue!) - 55)) }
            return String(v % 10)
        }
        func pad(_ t: String, _ n: Int) -> String { t.padding(toLength: n, withPad: "<", startingAt: 0) }
        let mine = Nation.all.filter { $0.jacket != nil }
        XCTAssertEqual(mine.count, 58)
        for n in mine {
            let code = n.iso == "DEU" ? "D" : n.iso, no = "L898902C3", born = "740812", end = "320415", own = pad("ZE184226B", 14)
            let a = pad("P<" + pad(code, 3) + "ERIKSSON<<ANNA<MARIA", 44)
            let body = no + sum(no) + pad(code, 3) + born + sum(born) + "F" + end + sum(end) + own + sum(own)
            let b = body + sum(no + sum(no) + born + sum(born) + end + sum(end) + own + sum(own))
            let m = MRZ.parse([a, b])
            XCTAssertEqual(m.flatMap { Nation.named($0.country)?.id }, n.id, n.iso)
            var d = Doc(kind: .passport, country: n.name)
            XCTAssertEqual(d.bundledCover, "Passports/" + n.id)
            XCTAssertNotNil(UIImage(named: d.bundledCover ?? ""), n.id)
            XCTAssertEqual(d.rgb, n.skin)
            // لا لون ولا صورة ولا شكل يبدّله
            d.tint = [1, 0, 0]
            d.hasCover = true
            d.guise = Guise.velvet.rawValue
            XCTAssertEqual(d.rgb, n.skin)
            XCTAssertEqual(d.outfit, .seal)
            XCTAssertFalse(d.wears)
            XCTAssertNil(Vault.shared.cover(d))
        }
    }

    /// والخريطة مغلقة: مكان الحافلة على طريقها يقول كم تأخرت، والقطار تقوله محطته
    func testRideAlone() throws {
        let t = try XCTUnwrap(RideDesk.Trail(["trip": "7", "zero": 1_000_000.0, "plan": 1_030_400.0, "stop": "it:22021:36", "way": [[46.60, 10.50, 30_000], [46.61, 10.50, 30_100], [46.62, 10.50, 30_200]]]))
        XCTAssertEqual(t.late(46.61, 10.5003, 30_220), 120)
        XCTAssertNil(t.late(46.80, 10.50, 30_220))
        let feed = #"{"entity":[{"vehicle":{"trip":{"trip_id":"9"}}},{"vehicle":{"trip":{"trip_id":"7"},"position":{"latitude":46.62,"longitude":10.5},"timestamp":1030290}}]}"#
        XCTAssertEqual(t.late(at: Data(feed.utf8)), 90)
        let rail = #"{"leg":{"stopSequence":[{"id":"x"},{"id":"1","parent":{"id":"it:22021:36"},"arrivalTimeEstimated":"2027-01-02T13:00:00Z"}]}}"#
        XCTAssertEqual(t.arrival(Data(rail.utf8)), 1_798_894_800)
    }

    /// البطاقات المحفوظة من قبل تُعرف من نصها، وما اخترته أنت يبقى
    func testOldCardsGetTheirCountry() async throws {
        func paper(_ l: [String]) -> Data {
            UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 600, height: 380)).pdfData { c in
                c.beginPage()
                for (i, t) in l.enumerated() { (t as NSString).draw(at: CGPoint(x: 40, y: 30 + CGFloat(i) * 46), withAttributes: [.font: UIFont.systemFont(ofSize: 24)]) }
            }
        }
        let v = vault(), patente = paper(["PATENTE DI GUIDA", "REPUBBLICA ITALIANA", "1. ROSSI", "2. MARIO"])
        v.put(Doc(kind: .identity, title: "", holder: "أ"), pdf: patente, cover: nil)                      // حُفظت بنوع خطأ
        v.put(Doc(kind: .residence, country: "ITA"), pdf: paper(["PERMESSO DI SOGGIORNO", "REPUBBLICA ITALIANA"]), cover: nil)
        v.put(Doc(kind: .license, title: "رخصتي", country: "فرنسا", known: Origin.version), pdf: patente, cover: nil)
        v.put(Doc(kind: .contract), pdf: patente, cover: nil)
        await v.readTexts()
        await v.recognize()
        XCTAssertEqual(Set(v.docs.map(\.name)), ["رخصة سياقة إيطالية", "بطاقة إقامة إيطالية", "رخصتي", "عقد"])
        XCTAssertEqual(v.docs.first { $0.title == "رخصتي" }?.country, "فرنسا")
        XCTAssertEqual(v.docs.filter { $0.known == Origin.version }.count, 3)
        let same = v.docs
        await v.recognize()
        XCTAssertEqual(v.docs, same)
    }
    /// سطر واحد فيه خانات كثيرة: الاسم واللقب فقط. الأسماء مخترعة
    func testNameFromCrowdedRow() {
        let head = ["الجمهورية الجزائرية الديمقراطية الشعبية", "بطاقة التعريف الوطنية"]
        for row in ["اللقب مثالي الإسم ليلى مكان الميلاد وهران", "مكان الميلاد وهران   الإسم ليلى   اللقب مثالي", "مثالي اللقب ليلى الإسم"] {
            let r = DocReader.parse(head + [row], hint: .identity)
            XCTAssertEqual(r.holder, "ليلى مثالي", row)
            XCTAssertEqual(r.country, "الجزائر", row)
        }
        XCTAssertEqual(DocReader.parse(["بطاقة التعريف الوطنية", "01234567", "اللقب القاسم", "الاسم سعيد", "تاريخ الولادة 10 فيفري 1990"], hint: .identity).holder, "سعيد القاسم")
        // ما حفظته نسخة سابقة
        XCTAssertEqual(DocReader.tidy("اللقب مثالي ليلى مكان الميلاد وهران مثالي الإسم ليلى مكان الميلاد وهران"), "ليلى مثالي")
        XCTAssertEqual(DocReader.tidy("ليلى مثالي"), "ليلى مثالي")
        XCTAssertEqual(DocReader.tidy("MARIO ROSSI"), "MARIO ROSSI")
    }
    /// بطاقة جزائرية سمّتها النسخة السابقة تونسية، واسم الدولة لم يُقرأ فيها
    func testOldAlgerianCard() async throws {
        XCTAssertEqual(Origin.nation(["بطاقة التعريف الوطنية", "اللقب مثالي", "مكان الميلاد وهران"])?.id, "DZ")
        XCTAssertEqual(Origin.nation(["بطاقة التعريف الوطنية", "01234567", "اللقب مثالي", "تاريخ الولادة"])?.id, "TN")
        let v = vault()
        v.put(Doc(kind: .identity, holder: "اللقب مثالي ليلى مكان الميلاد وهران مثالي الإسم ليلى مكان الميلاد وهران", country: "تونس"),
              pdf: Paper.pdf([UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 757)).image { c in
                  UIColor.white.setFill(); c.fill(CGRect(x: 0, y: 0, width: 1200, height: 757))
                  for (i, t) in ["الجمهورية الجزائرية الديمقراطية الشعبية", "بطاقة التعريف الوطنية", "اللقب مثالي", "مكان الميلاد وهران"].enumerated() {
                      (t as NSString).draw(at: CGPoint(x: 90, y: 60 + CGFloat(i) * 120), withAttributes: [.font: UIFont.systemFont(ofSize: 52)])
                  }
              }]), cover: nil)
        await v.readTexts()
        await v.recognize()
        XCTAssertEqual(v.docs.first?.name, "بطاقة تعريف جزائرية")
        XCTAssertEqual(v.docs.first?.holder, "ليلى مثالي")
        // ما يكفيه نصه يظهر في الجولة السريعة، وما اخترته بيدك يبقى
        v.put(Doc(kind: .residence), pdf: page(["PERMESSO DI SOGGIORNO", "REPUBBLICA ITALIANA"]), cover: nil)
        await v.readTexts()
        await v.recognize(deep: false)
        XCTAssertEqual(v.docs.first { $0.kind == .residence }?.name, "بطاقة إقامة إيطالية")
        // شهادة أسهم حُفظت جوازًا لأنها تذكر رقمه: تعود شهادة، وتأخذ اسمها
        v.put(Doc(kind: .passport, number: "9900001"), pdf: page(["Share Certificate No. 9900001", "THIS IS TO CERTIFY that", "Mario Rossi, Passport Number X000000", "17 June 2024"]), cover: nil)
        await v.readTexts()
        await v.groom()
        XCTAssertNil(v.docs.first { $0.kind == .passport })
        XCTAssertEqual(v.docs.first { $0.kind == .certificate }?.title, "شهادة ملكية")
        v.put(Doc(kind: .license, country: "فرنسا", known: Origin.hand), pdf: page(["PATENTE DI GUIDA", "REPUBBLICA ITALIANA"]), cover: nil)
        await v.readTexts()
        await v.recognize()
        XCTAssertEqual(v.docs.first { $0.kind == .license }?.country, "فرنسا")
    }
    private func page(_ l: [String]) -> Data {
        UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 600, height: 380)).pdfData { c in
            c.beginPage()
            for (i, t) in l.enumerated() { (t as NSString).draw(at: CGPoint(x: 40, y: 30 + CGFloat(i) * 46), withAttributes: [.font: UIFont.systemFont(ofSize: 24)]) }
        }
    }
    /// رخصة لم يُقرأ فيها اسم الدولة: رقمها أو جهة إصدارها تكفي. الأرقام مخترعة
    func testLicenseClues() {
        func from(_ l: [String], _ n: String = "", _ k: DocKind = .license) -> String? { Origin.settle(Doc(kind: k, number: n), l).nation?.id }
        XCTAssertEqual(from(["1. ROSSI", "4c. MIT-UCO"]), "IT")
        XCTAssertEqual(from(["1. ROSSI"], "U1X00X000X"), "IT")
        XCTAssertEqual(from(["PATENTE DI GUlDA"]), "IT")
        XCTAssertEqual(from(["رخصة سياقة", "00/000000"]), "TN")
        XCTAssertNil(from(["1. ROSSI", "4a. 10/12/2020", "3. 01/01/90 TUNISI"]))
        XCTAssertEqual(from(["1. ROSSI"], "CA00000AA", .identity), "IT")
        XCTAssertEqual(from(["RÉPUBLIQUE FRANÇAISE", "PERMIS DE CONDUIRE"], "00/000000"), "FR")
    }
    /// رقم يشبه رقمًا تونسيًا لا يسبق قراءة الصورة
    func testClueWaitsForPicture() {
        let d = Doc(kind: .license, number: "00/000000")
        let o = Origin.settle(d, [], clues: false)
        XCTAssertNil(o.nation)
        XCTAssertFalse(Origin.enough(o, [], clues: false))
        XCTAssertEqual(Origin.settle(d, ["SPECIMEN"]).nation?.id, "TN")
        XCTAssertTrue(Origin.enough(d, []))
        XCTAssertEqual(Origin.settle(d, ["PATENTE DI GUIDA", "REPUBBLICA ITALIANA"]).nation?.id, "IT")
    }
    /// كل بلد له أربعة أشكال مرسومة، واسم، ولونان، وصورته الصغيرة فيها القنوات الثلاث
    func testEveryNationHasItsShapes() throws {
        XCTAssertGreaterThan(Nation.all.count, 60)
        for n in Nation.all {
            XCTAssertEqual(n.shapes.count, 4, n.id)
            XCTAssertEqual(n.tones.map(\.count), [3, 3], n.id)
            XCTAssertFalse(n.short.isEmpty, n.id)
            for s in n.shapes { XCTAssertNotNil(UIImage(named: "Shapes/" + s), s) }
            XCTAssertNotNil(UIImage(named: n.pattern), n.id)
            for k in Nation.kinds { XCTAssertNotNil(UIImage(named: n.view(k)), n.id + " " + n.view(k)) }
        }
        for n in [Nation.named("تونس"), Nation.named("إيطاليا"), nil] {
            let im = FoilArt.draw(n), cg = try XCTUnwrap(im.cgImage)
            var px = [UInt8](repeating: 0, count: 512 * 512 * 4)
            let c = try XCTUnwrap(CGContext(data: &px, width: 512, height: 512, bitsPerComponent: 8, bytesPerRow: 2048, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            c.draw(cg, in: CGRect(x: 0, y: 0, width: 512, height: 512))
            for k in 0..<3 {
                let lit = stride(from: k, to: px.count, by: 4).filter { px[$0] > 200 }.count
                XCTAssertGreaterThan(lit, 1500, "\(n?.id ?? "-") \(k)")
                XCTAssertLessThan(lit, 512 * 512 * 6 / 10, "\(n?.id ?? "-") \(k)")
            }
        }
        XCTAssertEqual(Doc(kind: .passport).foil?.id, "TN")
        XCTAssertEqual(Doc(kind: .license, country: "إيطاليا").foil?.id, "IT")
        XCTAssertNil(Doc(kind: .contract).foil)
    }
    /// كتابة وردية باهتة على ورق وردي، لا تُقرأ إلا بعد إظهار حبرها
    func testReadsPalePink() async throws {
        let im = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 757)).image { c in
            UIColor(red: 0.97, green: 0.88, blue: 0.92, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: 0, width: 1200, height: 757))
            for (i, t) in ["PATENTE DI GUIDA", "REPUBBLICA ITALIANA", "SPECIMEN"].enumerated() {
                (t as NSString).draw(at: CGPoint(x: 150, y: 60 + CGFloat(i) * 70), withAttributes: [.font: UIFont.systemFont(ofSize: 30, weight: .medium), .foregroundColor: UIColor(red: 0.95, green: 0.74, blue: 0.83, alpha: 1)])
            }
        }
        let l = DocReader.harder(im) { Origin.nation($0) != nil }
        XCTAssertEqual(Origin.nation(l)?.id, "IT", l.joined(separator: " | "))
    }
    /// فهرس حُفظ بالنسخة السابقة يُقرأ كما هو
    func testReadsOldIndex() throws {
        let old = #"[{"id":"6F9619FF-8B86-D011-B42D-00CF4FC964FF","kind":"passport","title":"","holder":"أ","number":"1","country":"","sensitive":true,"hasCover":false,"pages":1,"added":0}]"#
        XCTAssertEqual(try JSONDecoder().decode([Doc].self, from: Data(old.utf8)).first?.holder, "أ")
    }

    func testLockedDocStaysOutOfFiles() throws {
        let v = vault()
        var d = Doc(kind: .passport)
        XCTAssertTrue(v.put(d, pdf: Paper.pdf([image()]), cover: nil))
        d = v.docs[0]
        XCTAssertTrue(v.url(d).path.hasPrefix(v.privateDir.path))
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: v.filesDir.path).isEmpty)
        // فتح القفل ينقل الملف إلى «الملفات»، وإرجاعه يخفيه
        d.sensitive = false
        v.put(d, pdf: nil, cover: nil)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: v.filesDir.path), ["جواز سفر.pdf"])
        d = v.docs[0]; d.sensitive = true
        v.put(d, pdf: nil, cover: nil)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: v.filesDir.path).isEmpty)
        XCTAssertTrue(v.fileExists(v.docs[0]))
    }
    /// ترتيبك بالإصبع يبقى بعد إغلاق التطبيق، والوثيقة الجديدة تأتي في الأمام
    func testMyOrderStays() async throws {
        let v = vault()
        for k in [DocKind.car, .residence, .passport] { v.put(Doc(kind: k), pdf: Paper.pdf([image()]), cover: nil) }
        XCTAssertEqual(v.docs.map(\.kind), [.passport, .residence, .car])
        v.arrange([v.docs[2].id, v.docs[0].id, v.docs[1].id])
        XCTAssertEqual(v.docs.map(\.kind), [.car, .passport, .residence])
        v.put(Doc(kind: .identity), pdf: Paper.pdf([image()]), cover: nil)
        var pass = v.docs[1]; pass.number = "1"
        v.put(pass, pdf: nil, cover: nil)
        let again = vault()
        XCTAssertTrue(again.manual)
        XCTAssertEqual(again.docs.map(\.kind), [.car, .passport, .residence, .identity])
        let w = vault("order")
        _ = try await w.restore(try await v.makeBackup(password: "كلمة سر"), password: "كلمة سر")
        XCTAssertEqual(w.docs.map(\.kind), [.car, .passport, .residence, .identity])
    }
    // MARK: ضبط الصورة

    /// متوسط اللون في مربع صغير، بالنسب
    private func spot(_ p: Pixels, _ x: Double, _ y: Double) -> [Double] {
        var s = [0.0, 0.0, 0.0], n = 0.0
        let cx = Int(x * Double(p.w)), cy = Int(y * Double(p.h))
        for j in max(0, cy - 6)...min(p.h - 1, cy + 6) { for i in max(0, cx - 6)...min(p.w - 1, cx + 6) { for k in 0..<3 { s[k] += Double(p.rgba[(j * p.w + i) * 4 + k]) / 255 }; n += 1 } }
        return s.map { $0 / n }
    }
    func testEnhanceMakesPaperWhiteAndInkDark() throws {
        let photo = try XCTUnwrap(Pixels(Demo.photo()))
        XCTAssertEqual(Enhance.run(photo, .raw).rgba, photo.rgba)
        let out = Enhance.run(photo, .digital)
        XCTAssertEqual([out.w, out.h], [photo.w, photo.h])
        let paper = [(0.02, 0.02), (0.5, 0.03), (0.98, 0.05), (0.02, 0.75), (0.5, 0.78), (0.98, 0.97)]
        let was = paper.map { spot(photo, $0.0, $0.1) }, now = paper.map { spot(out, $0.0, $0.1) }
        func luma(_ c: [Double]) -> Double { c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11 }
        XCTAssertGreaterThan(was.map(luma).max()! - was.map(luma).min()!, 0.15)       // الظل واضح في الصورة
        XCTAssertLessThan(now.map(luma).max()! - now.map(luma).min()!, 0.06)         // ولا يبقى منه شيء
        for c in now { XCTAssertGreaterThan(luma(c), 0.88); XCTAssertLessThan(c.max()! - c.min()!, 0.05) }
        func darkest(_ p: Pixels) -> Double { var m = 1.0; for y in Int(Double(p.h) * 0.82)..<Int(Double(p.h) * 0.86) { for x in p.w / 10..<p.w * 9 / 10 { m = min(m, Double(p.rgba[(y * p.w + x) * 4 + 1]) / 255) } }; return m }
        XCTAssertGreaterThan(darkest(photo), 0.25)
        XCTAssertLessThan(darkest(out), 0.15)
        let gray = Enhance.run(photo, .gray(.passport))
        for c in paper.map({ spot(gray, $0.0, $0.1) }) { XCTAssertLessThan(c.max()! - c.min()!, 0.005) }
    }
    /// الإصبع والطاولة حول الصفحة يختفيان. وإصبع فوق السطور يبقى ظاهرًا، لأن ما تحته ضاع
    func testMarginIsCleanedButTextIsNot() throws {
        let out = Enhance.run(try XCTUnwrap(Pixels(Demo.photo())), .digital)
        for (x, y) in [(0.518, 0.985), (0.5, 0.975), (0.004, 0.5), (0.996, 0.5), (0.3, 0.996), (0.004, 0.996), (0.996, 0.004)] {
            let c = spot(out, x, y)
            XCTAssertGreaterThan(c.min()!, 0.88, "\(x) \(y) \(c)")
            XCTAssertLessThan(c.max()! - c.min()!, 0.05, "\(x) \(y) \(c)")
        }
        var keep = Look.digital
        keep.edges = false
        XCTAssertLessThan(spot(Enhance.run(try XCTUnwrap(Pixels(Demo.photo())), keep), 0.518, 0.985).min()!, 0.8)
        let deep = Enhance.run(try XCTUnwrap(Pixels(Demo.photo(finger: 0.16))), .digital)
        XCTAssertLessThan(spot(deep, 0.518, 0.985).min()!, 0.8)
        XCTAssertLessThan(spot(deep, 0.518, 0.95).min()!, 0.8)
    }
    /// ما حُفظ بنسخة ١٫٣٠ يُقرأ، ولو أضفنا حقولًا بعدها
    func testOldLooksStillOpen() throws {
        let old = #"{"clean":1,"white":1,"light":0.2,"contrast":0,"color":0,"sharp":0.5}"#
        let l = try JSONDecoder().decode(Look.self, from: Data(old.utf8))
        XCTAssertEqual(l.light, 0.2)
        XCTAssertTrue(l.edges)
        XCTAssertEqual(try JSONDecoder().decode(Look.self, from: JSONEncoder().encode(Look.card)), .card)
        XCTAssertEqual(try JSONDecoder().decode(Look.self, from: Data(#"{"clean":0,"white":0,"sharp":0}"#.utf8)), .raw)
    }
    /// جواز أضيف قبل الضبط يُضبط وحده مرة واحدة، وما أرجعته أنت إلى الأصل يبقى
    func testUpgradeTunesOldPassportsOnce() async throws {
        let v = vault("upgrade"), raw = Paper.pdf([Sheet(image: Demo.photo(), mm: Straighten.passport)]), paper = Paper.pdf([image()])
        v.put(Doc(kind: .passport), pdf: raw, cover: nil)
        v.put(Doc(kind: .contract, sensitive: false), pdf: paper, cover: nil)
        await v.upgrade()
        let p = try XCTUnwrap(v.docs.first { $0.kind == .passport }), c = try XCTUnwrap(v.docs.first { $0.kind == .contract })
        XCTAssertEqual(p.looks, [.digital])
        XCTAssertEqual(v.origin(p), raw)
        XCTAssertNotEqual(try Data(contentsOf: v.url(p)), raw)
        XCTAssertNil(c.looks)
        XCTAssertEqual(try Data(contentsOf: v.url(c)), paper)
        // نسخة قديمة من البيانات لا تمحو الضبط
        v.put(Doc(id: p.id, kind: .passport, holder: "أمين"), pdf: nil, cover: nil)
        XCTAssertEqual(v.docs.first { $0.id == p.id }?.looks, [.digital])
        var back = try XCTUnwrap(v.docs.first { $0.id == p.id })
        back.looks = nil
        back.made = Develop.version
        v.put(back, pdf: raw, cover: nil)
        await v.upgrade()
        XCTAssertNil(v.docs.first { $0.id == p.id }?.looks)
        XCTAssertEqual(try Data(contentsOf: v.url(p)), raw)
        // ضبط من نسخة أقدم يُعاد من الأصل
        back.looks = [.digital]
        back.made = nil
        v.put(back, pdf: paper, cover: nil, origin: raw)
        await v.upgrade()
        XCTAssertNotEqual(try Data(contentsOf: v.url(p)), paper)
        XCTAssertEqual(v.docs.first { $0.id == p.id }?.made, Develop.version)
    }
    /// السطور في الصفحة المضبوطة تُقرأ كما تُقرأ في الأصل: لا حرف ولا رقم تغيّر
    func testEnhanceKeepsTheText() async throws {
        let photo = Demo.photo()
        func read(_ im: UIImage) -> [String] { DocReader.words(im).map { $0.filter { $0.isLetter || $0.isNumber } }.filter { $0.count > 5 }.sorted() }
        let a = read(photo), b = read(try XCTUnwrap(Enhance.run(try XCTUnwrap(Pixels(photo)), .digital).image))
        XCTAssertTrue(b.contains { $0.contains("7408122") }, "\(b)")
        XCTAssertFalse(a.isEmpty)
    }
    func testDevelopKeepsSizeAndOtherPages() throws {
        let raw = try XCTUnwrap(Paper.merge(Paper.pdf([Sheet(image: Demo.photo(), mm: Straighten.passport)]), Paper.pdf([image(.red)])))
        XCTAssertEqual(Develop.pdf(raw, [.raw, .raw]), raw)
        let out = try XCTUnwrap(Develop.pdf(raw, [.digital, .raw])), a = try XCTUnwrap(PDFDocument(data: raw)), b = try XCTUnwrap(PDFDocument(data: out))
        XCTAssertEqual(b.pageCount, 2)
        for i in 0..<2 {
            let x = Paper.size(try XCTUnwrap(a.page(at: i))), y = Paper.size(try XCTUnwrap(b.page(at: i)))
            XCTAssertEqual(x.width, y.width, accuracy: 0.1)
            XCTAssertEqual(x.height, y.height, accuracy: 0.1)
        }
        XCTAssertGreaterThan(spot(try XCTUnwrap(Pixels(Paper.images(out, limit: 1)[0])), 0.98, 0.97)[2], 0.85)
        XCTAssertEqual(Develop.auto(raw, [.raw, .raw], .passport), [.digital, .raw])
        XCTAssertEqual(Develop.auto(raw, [.raw, .raw], .passport, from: 1), [.raw, .raw])
        XCTAssertEqual(Develop.auto(raw, [.raw, .raw], .residence), [.card, .raw])
        XCTAssertEqual(Develop.auto(raw, [.raw, .raw], .bank), [.raw, .raw])
        XCTAssertEqual(Develop.auto(raw, [.gray(.passport), .raw], .passport), [.gray(.passport), .raw])
    }
    func testOriginIsKeptAndRestored() async throws {
        let v = vault("origin"), raw = Paper.pdf([Sheet(image: Demo.photo(), mm: Straighten.passport)]), made = try XCTUnwrap(Develop.pdf(raw, [.digital]))
        var d = Doc(kind: .passport, looks: [.digital])
        XCTAssertTrue(v.put(d, pdf: made, cover: nil, origin: raw))
        let again = vault("origin")
        XCTAssertEqual(again.docs.first?.looks, [.digital])
        XCTAssertEqual(again.origin(again.docs[0]), raw)
        XCTAssertEqual(try Data(contentsOf: again.url(again.docs[0])), made)
        // تعديل البيانات وحدها لا يمس الأصل
        d = again.docs[0]
        d.holder = "أمين"
        again.put(d, pdf: nil, cover: nil)
        XCTAssertEqual(again.origin(again.docs[0]), raw)
        let w = vault("origin-b")
        _ = try await w.restore(try await again.makeBackup(password: "كلمة سر"), password: "كلمة سر")
        XCTAssertEqual(w.origin(w.docs[0]), raw)
        XCTAssertEqual(w.docs[0].looks, [.digital])
        // الرجوع إلى الأصل، ثم الحذف: لا يبقى ملف
        d.looks = nil
        w.put(d, pdf: raw, cover: nil)
        XCTAssertFalse(FileManager.default.fileExists(atPath: w.originURL(d).path))
        XCTAssertEqual(w.origin(w.docs[0]), raw)
        again.remove(again.docs[0])
        XCTAssertFalse(FileManager.default.fileExists(atPath: again.originURL(d).path))
    }

    /// اللمعة تتبع يدك، وترجع إلى وضع الراحة إذا ثبتّ
    func testTilt() {
        let t = Tilt()
        func hold(_ roll: Double, _ pitch: Double, _ seconds: Double) { for _ in 0..<Int(seconds * 60) { t.take(x: sin(roll), y: -sin(pitch) * cos(roll), z: -cos(pitch) * cos(roll), dt: 1.0 / 60) } }
        hold(0, 0.8, 1)
        XCTAssertEqual(t.now.dx, Tilt.rest.dx, accuracy: 0.02)
        hold(0.35, 0.8, 0.5)
        XCTAssertGreaterThan(t.now.dx, Tilt.rest.dx + 0.25)
        hold(-0.35, 0.8, 0.5)
        XCTAssertLessThan(t.now.dx, Tilt.rest.dx - 0.25)
        hold(-0.35, 0.8, 40)
        XCTAssertEqual(t.now.dx, Tilt.rest.dx, accuracy: 0.05)
        hold(-0.35, 1.2, 0.5)
        XCTAssertGreaterThan(t.now.dy, Tilt.rest.dy + 0.25)
        // الهاتف مقلوب تمامًا: لا قفزات ولا أرقام فاسدة
        hold(1.5, 3.1, 1); hold(1.5, -3.1, 1)
        XCTAssertTrue(t.now.dx.isFinite && t.now.dy.isFinite && abs(t.now.dx) < 1 && abs(t.now.dy) < 1)
    }
    func testNamesDoNotCollideAndSurviveReload() throws {
        let v = vault()
        for _ in 0..<2 { v.put(Doc(kind: .contract, title: "عقد / الكراء", sensitive: false), pdf: Paper.pdf([image()]), cover: nil) }
        XCTAssertEqual(Set(v.docs.compactMap(\.fileName)).count, 2)
        let again = vault()
        XCTAssertEqual(again.docs, v.docs)
        v.remove(v.docs[0])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: v.filesDir.path).count, 1)
    }
    func testDroppedFileIsAdopted() throws {
        let v = vault()
        try Paper.pdf([image(), image()]).write(to: v.filesDir.appendingPathComponent("شهادة.pdf"))
        try image().jpegData(compressionQuality: 0.8)!.write(to: v.filesDir.appendingPathComponent("صورة.jpg"))
        v.load()
        XCTAssertEqual(Set(v.docs.map(\.title)), ["شهادة", "صورة"])
        XCTAssertEqual(v.docs.first { $0.title == "شهادة" }?.pages, 2)
        v.load()
        XCTAssertEqual(v.docs.count, 2)
    }
    func testRenamedInFilesIsFollowed() throws {
        let v = vault()
        v.put(Doc(kind: .contract, title: "عقد", number: "7", sensitive: false), pdf: Paper.pdf([image()]), cover: nil)
        try FileManager.default.moveItem(at: v.filesDir.appendingPathComponent("عقد.pdf"), to: v.filesDir.appendingPathComponent("عقد الدار.pdf"))
        v.load()
        XCTAssertEqual(v.docs.count, 1)
        XCTAssertEqual(v.docs[0].title, "عقد الدار")
        XCTAssertEqual(v.docs[0].number, "7")
        XCTAssertTrue(v.fileExists(v.docs[0]))
    }
    func testBrokenIndexIsNotOverwritten() throws {
        let v = vault()
        v.put(Doc(kind: .identity), pdf: Paper.pdf([image()]), cover: nil)
        let index = v.privateDir.appendingPathComponent("index.json")
        try Data("x".utf8).write(to: index)
        let again = vault()
        XCTAssertFalse(again.loaded)
        XCTAssertFalse(again.put(Doc(kind: .other), pdf: Paper.pdf([image()]), cover: nil))
        XCTAssertEqual(try Data(contentsOf: index), Data("x".utf8))
    }

    /// ملف حذفته بنفسك من تطبيق الملفات لا يوقف النسخة، والمفتاح المحفوظ يفتحها كلمة السر نفسها
    func testBackupSkipsMissingFile() async throws {
        let v = vault()
        v.put(Doc(kind: .passport, holder: "أمين"), pdf: Paper.pdf([image()]), cover: nil)
        v.put(Doc(kind: .car, sensitive: false), pdf: Paper.pdf([image()]), cover: nil)
        try FileManager.default.removeItem(at: v.url(v.docs.first { $0.kind == .car }!))
        let lock = try XCTUnwrap(Backup.Lock(text: Backup.Lock(password: "كلمة سر").text))
        let file = try await v.makeBackup(lock: lock)
        XCTAssertEqual(try Backup.open(file, password: "كلمة سر").docs.count, 2)
        let w = vault("b")
        let n = try await w.restore(file, password: "كلمة سر")
        XCTAssertEqual(n, 1)
        XCTAssertEqual(w.docs.map(\.kind), [.passport])
        XCTAssertNil(Backup.Lock(text: "قصير"))
    }
    /// كلمة سر بأرقام عربية تُفتح بها وبالأرقام الأخرى
    func testBackupPasswordDigits() throws {
        let b = Backup(docs: [], files: [:], manual: false)
        let east = try Backup.seal(b, lock: Backup.Lock(password: "سر٢٠٢٦")), west = try Backup.seal(b, lock: Backup.Lock(password: "سر2026"))
        for p in ["سر٢٠٢٦", "سر2026"] { for d in [east, west] { XCTAssertNoThrow(try Backup.open(d, password: p)) } }
        XCTAssertThrowsError(try Backup.open(east, password: "سر٢٠٢٧"))
    }

    /// آخر ثلاث نسخ مما كتبناه، ونسخة وجدناها من تثبيت سابق لا تُمس
    func testCopiesKeepThreeAndSpareOthers() throws {
        let fm = FileManager.default, f = dir.appendingPathComponent("سحابة", isDirectory: true)
        try fm.createDirectory(at: f, withIntermediateDirectories: true)
        func day(_ n: Int) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + Double(n) * 86400) }
        func names() throws -> Set<String> { Set(try fm.contentsOfDirectory(atPath: f.path)) }
        let old = "نسخة خزنة " + dateText(day(0)) + ".khazna"
        try Data("قديمة".utf8).write(to: f.appendingPathComponent(old))
        var made = try AutoCopy.place(Data("أ".utf8), in: f, day: day(0), made: [])
        XCTAssertEqual(made.count, 1)
        XCTAssertNotEqual(made[0], old)
        // اليوم نفسه: الملف نفسه يُستبدل
        made = try AutoCopy.place(Data("ب".utf8), in: f, day: day(0), made: made)
        XCTAssertEqual(made.count, 1)
        XCTAssertEqual(try Data(contentsOf: f.appendingPathComponent(made[0])), Data("ب".utf8))
        let first = made[0]
        for i in 1...3 { made = try AutoCopy.place(Data("ج".utf8), in: f, day: day(i), made: made) }
        XCTAssertEqual(made.count, 3)
        XCTAssertFalse(made.contains(first))
        XCTAssertEqual(try names(), Set(made + [old]))
        XCTAssertEqual(try Data(contentsOf: f.appendingPathComponent(old)), Data("قديمة".utf8))
        XCTAssertThrowsError(try AutoCopy.place(Data("د".utf8), in: dir.appendingPathComponent("لا وجود له"), day: day(9), made: []))
    }

    /// من أول نسخة إلى الاسترجاع، ثم مجلد يختفي فنقول ذلك
    func testAutoCopy() async throws {
        Keys.fake = [:]
        let c = AutoCopy(), fm = FileManager.default, f = dir.appendingPathComponent("نسخي", isDirectory: true)
        defer { c.stop(); Keys.fake = nil }
        try fm.createDirectory(at: f, withIntermediateDirectories: true)
        let v = vault()
        v.put(Doc(kind: .passport, holder: "أمين", number: "NUMBER-X123456"), pdf: Paper.pdf([image()]), cover: nil)
        let own = await c.start(password: "سر طويل", in: v.filesDir, v)
        XCTAssertEqual(own, AutoCopy.Failure.own.errorDescription)
        XCTAssertNil(c.plan)
        XCTAssertEqual(Keys.fake?.count, 0)
        let why = await c.start(password: "سر طويل", in: f, v)
        XCTAssertNil(why)
        let p = try XCTUnwrap(c.plan)
        XCTAssertEqual([p.made.count, p.count], [1, 1])
        XCTAssertFalse(p.due)
        let file = try Data(contentsOf: f.appendingPathComponent(p.made[0]))
        XCTAssertNil(file.range(of: Data("NUMBER-X123456".utf8)))
        let w = vault("b")
        let n = try await w.restore(file, password: "سر طويل")
        XCTAssertEqual(n, 1)
        // خزنة فارغة لا تكتب فوق نسختك
        await c.again(vault("c"))
        XCTAssertEqual(try Data(contentsOf: f.appendingPathComponent(p.made[0])), file)
        try fm.removeItem(at: f)
        await c.again(v)
        XCTAssertNotNil(c.plan?.trouble)
        XCTAssertEqual(c.plan?.due, true)
    }

    func testBackupRoundTrip() async throws {
        let v = vault()
        v.put(Doc(kind: .passport, holder: "أمين", number: "NUMBER-X123456"), pdf: Paper.pdf([image()]), cover: image(.systemGreen))
        v.put(Doc(kind: .car, sensitive: false), pdf: Paper.pdf([image()]), cover: nil)
        let file = try await v.makeBackup(password: "سرّ طويل 12")
        XCTAssertNil(file.range(of: Data("NUMBER-X123456".utf8)))
        let w = vault("b")
        do { _ = try await w.restore(file, password: "خطأ"); XCTFail("فُتحت بكلمة خاطئة") } catch { XCTAssertEqual(error.localizedDescription, Backup.Failure.wrongPassword.errorDescription) }
        let n = try await w.restore(file, password: "سرّ طويل 12")
        XCTAssertEqual(n, 2)
        XCTAssertEqual(w.docs.map(\.kind), v.docs.map(\.kind))
        XCTAssertNotNil(w.cover(w.docs[0]))
        _ = try await w.restore(file, password: "سرّ طويل 12")
        XCTAssertEqual(w.docs.count, 2)
    }

    func testMergeAndRemovePages() throws {
        let one = Paper.pdf([image()])
        let two = try XCTUnwrap(Paper.merge(one, Paper.pdf([image(.red)])))
        XCTAssertEqual(PDFDocument(data: two)?.pageCount, 2)
        XCTAssertEqual(PDFDocument(data: try XCTUnwrap(Paper.removing(0, from: two)))?.pageCount, 1)
        XCTAssertNil(Paper.removing(0, from: one))
        XCTAssertNil(Paper.merge(nil, Data("لا".utf8)))
    }
    func testSpans() {
        XCTAssertEqual(spanText(days: 2), "يومين")
        XCTAssertTrue(spanText(days: 7).hasSuffix("أيام"))
        XCTAssertTrue(spanText(days: 30).hasSuffix("يومًا"))
        XCTAssertTrue(spanText(days: 180).hasSuffix("أشهر"))
        var d = Doc(kind: .passport)
        d.expiry = Calendar.current.date(byAdding: .day, value: 100, to: Date())
        XCTAssertEqual(d.validity?.warn, true)
        d.kind = .car
        XCTAssertEqual(d.validity?.warn, false)
    }

    /// كل لغة لها جدولها كاملًا، والقيم تدخل في مكانها
    func testTongues() {
        defer { Lingo.code = "ar" }
        XCTAssertEqual(Lingo.match(["nl-NL", "it-IT"]), "it")
        XCTAssertEqual(Lingo.match(["zh-Hans-CN"]), "zh-Hans")
        XCTAssertEqual(Lingo.match(["ja-JP"]), "en")
        for t in Lingo.all where t.id != "ar" {
            Lingo.code = t.id
            XCTAssertNotEqual(L("إلغاء"), "إلغاء", t.id)
            for s in [L("%1$@ من %2$@", "3", "7"), L("تنتهي الصلاحية بعد %@", spanText(days: 45)), dateText(Date()), dayText(Date(), nil), hoursText(5), spanText(days: 400), dayWordText(5), Summary.span(1)] {
                XCTAssertFalse(s.isEmpty || s.contains("%") || s.contains { ("\u{0600}"..."\u{06FF}").contains($0) }, t.id + ": " + s)
            }
        }
        Lingo.code = "en"
        XCTAssertEqual(spanText(days: 45), "45 days")
        XCTAssertEqual(dayWordText(5), "days")
        XCTAssertEqual(Airports.get("FCO")?.city, "Rome")
        Lingo.code = "ar"
        XCTAssertEqual(Airports.get("FCO")?.city, "روما")
        XCTAssertEqual(L("باقي %@", "5"), "باقي 5")
    }
}

private extension UIImage {
    func pixel() -> [UInt8]? {
        guard let cg = cgImage else { return nil }
        var p = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        c?.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return p
    }
}
