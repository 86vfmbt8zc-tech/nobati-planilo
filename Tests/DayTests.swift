import ActivityKit
import SwiftUI
import XCTest
@testable import Khazna

/// يوم السفر: لوحة المطار، والمراحل، والتنبيهات. كل الرحلات هنا مخترعة
@MainActor
final class DayTests: XCTestCase {
    private func at(_ s: String, _ z: String = "Europe/Rome") -> Date { Booking.stamp(s, TimeZone(identifier: z))! }
    private var flight: Flight {
        var f = Flight(from: "BLQ", to: "TUN", number: "BJ 123")
        f.depart = at("2027-02-14T10:20")
        f.arrive = at("2027-02-14T12:05", "Africa/Tunis")
        return f
    }

    func testBoardPage() {
        let rows = [["ROME", "09:55", "", "AZ 1318", "Boarding", "Gate 7"], ["TUNIS", "10:20", "10:45", "BJ 123", "Check-in C 15→17", "Gate --"], ["PARIS", "10:30", "", "AF 1029", "Go to gate", "Gate 12"]]
        let list = "<ul>" + rows.map { "<li><div>" + $0.map { "<span><b>\($0)</b></span>" }.joined(separator: "</div><div>") + "</div></li>" }.joined() + "</ul>"
        let r = Board.page(list, flight)
        XCTAssertEqual(r?.time, at("2027-02-14T10:45"))
        XCTAssertEqual(r?.gate, "")
        XCTAssertEqual(r?.desks, "C15-17")
        XCTAssertEqual(r?.said, .desk)
        let gone = Board.page("<table><tr><td>TUNIS</td><td>10:20</td><td>BJ0123</td><td>Departed 10:31</td><td>Gate 10</td></tr><tr><td>X</td><td>FR 200</td><td>11:00</td></tr></table>", flight)
        XCTAssertEqual(gone?.said, .left)
        XCTAssertEqual(gone?.gate, "10")
        XCTAssertEqual(gone?.time, at("2027-02-14T10:31"))
        // رقم يشبه رقمنا ليس رحلتنا
        XCTAssertNil(Board.page("<table><tr><td>10:20</td><td>BJ 1234</td><td>Gate 10</td></tr></table>", flight))
    }

    /// بنية صفحة مطار بولونيا: قوائم مخفية، وأيام، وأرقام مشتركة بين الشركات
    func testBolognaPage() {
        func item(_ city: String, _ t: String, _ new: String, _ n: String, _ said: String, _ gate: String) -> String {
            "<li class=\"c-list-item\"><div><div><div>\(city)</div><div><p>\(t)</p>" + (new.isEmpty ? "" : "<span>\(new)</span>") + "</div></div><div><p>\(n)</p><div><div><p>\(said)</p></div><p>Gate <strong>\(gate)</strong></p></div></div></div></li>"
        }
        let html = "<html><body><ul style=\"display:none;\"><div><p>Saturday 13 February</p></div>" + item("TUNIS", "10:20", "", "Nouvelair BJ123", "Departed <strong>10:31</strong>", "4") + "<div><p>Sunday 14 February</p></div></ul>"
            + "<ul>" + item("ROMA FCO", "10:10", "", "ITA Airways AZ1318<br>AR7182<br>ET4076", "Gate closed", "19") + "</ul><ul style=\"display:none;\">" + item("TUNIS", "10:20", "11:05", "Nouvelair BJ123<br>TK9227", "Check-in <strong>A 15&rarr;17</strong>", "--") + item("KRAKOW", "23:00", "", "Ryanair FR5439", "Check-in A 01&rarr;07", "9") + "</ul></body></html>"
        let r = Board.page(html, flight)
        XCTAssertEqual(r?.time, at("2027-02-14T11:05"))
        XCTAssertEqual(r?.desks, "A15-17")
        XCTAssertEqual(r?.gate, "")
        XCTAssertEqual(r?.said, .desk)
        var az = flight
        az.number = "ET 4076"
        az.depart = at("2027-02-14T10:10")
        XCTAssertEqual(Board.page(html, az)?.gate, "19")
        XCTAssertEqual(Board.page(html, az)?.said, .closed)
        // المطار يكتب الشركة بثلاثة حروف
        XCTAssertEqual(Board.page(html.replacingOccurrences(of: "BJ123", with: "LBT123"), flight)?.desks, "A15-17")
    }

    /// شاشة مغادرة نموذجية نرسمها ثم نقرؤها كما تُقرأ صورة الكاميرا
    func testBoardPhoto() async {
        let cols: [CGFloat] = [60, 260, 520, 1000, 1240], rows = [["ORA", "VOLO", "DESTINAZIONE", "GATE", "STATO"], ["09:55", "AZ 1318", "ROMA", "7", "IMBARCO"], ["10:20", "BJ 123", "TUNISI", "B10", "ULTIMA CHIAMATA"], ["10:30", "AF 1029", "PARIGI", "12", ""]]
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let im = UIGraphicsImageRenderer(size: CGSize(width: 1800, height: 700), format: f).image { c in
            UIColor.black.setFill()
            c.fill(CGRect(x: 0, y: 0, width: 1800, height: 700))
            for (i, r) in rows.enumerated() { for (j, t) in r.enumerated() {
                (t as NSString).draw(at: CGPoint(x: cols[j], y: 80 + CGFloat(i) * 140), withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: 54, weight: .bold), .foregroundColor: i == 0 ? UIColor.white : .yellow])
            } }
        }
        let words = await DocReader.boxes(im), r = Board.photo(words, flight)
        XCTAssertEqual(r?.gate, "B10")
        XCTAssertEqual(r?.said, .last)
        XCTAssertEqual(r?.time, flight.depart)
        var other = flight
        other.number = "BJ 999"
        XCTAssertNil(Board.photo(words, other))
    }

    /// ماذا نقول لك في كل ساعة
    func testStages() {
        let u = Upcoming(doc: UUID(), flight: flight, go: flight.depart!), a = u.facts
        var l = Live()
        let s = l.state(u)
        func now(_ m: Double, _ s: FlightState) -> FlightNow { FlightNow(s, u.go.addingTimeInterval(m * 60)) }
        XCTAssertEqual([-300, -110, -60, -30, -10, 5, 200].map { now($0, s) }, [.early, .airport, .gate, .boarding, .closing, .air, .landed])
        XCTAssertEqual(now(-60, s).title(a, s), "امشِ الآن إلى بوابتك")
        // في المطار والبوابة معلنة: نقول رقمها، وكم بقي حتى تمشي إليها
        l.here = true
        l.guided = true
        l.row = Board.Row(gate: "10")
        let g = l.state(u)
        XCTAssertEqual(now(-170, g), .airport)
        XCTAssertTrue(now(-170, g).title(a, g).contains("10"))
        XCTAssertEqual(now(-170, g).goal(g), g.walk)
        XCTAssertEqual(g.stamp, true)
        XCTAssertTrue(now(-60, g).title(a, g).contains("امشِ الآن"))
        XCTAssertEqual([-60, -30, -10].map { now($0, g).goal(g) }, [g.board, g.shut, g.depart])
        // المطار يقول «اذهب إلى البوابة» قبل الموعد
        l.row = Board.Row(gate: "10", said: .gate)
        XCTAssertEqual(now(-100, l.state(u)), .gate)
        l.guided = nil
        l.row = Board.Row(gate: "10")
        // تأخرت ساعة: كل المواعيد تتحرك معها
        l.row = Board.Row(time: u.go.addingTimeInterval(3600), gate: "10")
        let d = l.state(u)
        XCTAssertEqual(d.depart, u.go.addingTimeInterval(3600))
        XCTAssertEqual(d.board, s.board.addingTimeInterval(3600))
        XCTAssertEqual(d.arrive, s.arrive.addingTimeInterval(3600))
        XCTAssertEqual(d.late, u.go)
        XCTAssertTrue(now(-50, d).line(a, d).contains("تغيّر الموعد"))
        // موعد من يوم آخر لا يعنينا
        l.row = Board.Row(time: u.go.addingTimeInterval(20 * 3600))
        XCTAssertEqual(l.state(u).depart, u.go)
        // التطبيق ليس معك: العدّ إلى الإقلاع ثم إلى الوصول، ولا يرجع إلى الصفر وأنت تنتظر
        XCTAssertEqual(now(-60, s).goal(s), s.depart)
        XCTAssertEqual(now(5, s).goal(s), s.arrive)
        XCTAssertNil(now(300, s).goal(s))
    }

    /// القطار ثم المطار: ماذا تقول البطاقة في كل مرحلة
    func testStagesWithTrain() {
        var u = Upcoming(doc: UUID(), flight: flight, go: flight.depart!)
        u.rail = Rail(from: "S-Bolzano", to: "S-Bologna", number: "EC 000", depart: at("2027-02-14T05:00"), arrive: at("2027-02-14T07:30"), coach: "5", seat: "12D")
        var l = Live()
        l.guided = true
        l.leave = at("2027-02-14T03:40")
        let s = l.state(u), a = u.facts
        func now(_ t: String) -> FlightNow { FlightNow(s, at("2027-02-14T" + t)) }
        XCTAssertEqual(["03:10", "03:50", "05:30", "07:50", "08:40", "09:15"].map(now), [.early, .station, .riding, .link, .link, .gate])
        XCTAssertTrue(now("03:10").title(a, s, at("2027-02-14T03:10")).contains("المحطة"))
        XCTAssertTrue(now("03:50").title(a, s).contains("بولونيا"))
        XCTAssertTrue(now("03:50").line(a, s).contains("5"))
        XCTAssertEqual(now("05:30").goal(s), at("2027-02-14T07:30"))
        XCTAssertTrue(now("05:30").line(a, s).contains("8"))
        XCTAssertEqual(now("03:10").steps(a, s).map(\.state), [1, 2, 2, 2, 2, 2])
        XCTAssertEqual(now("09:15").steps(a, s).map(\.state), [0, 0, 0, 1, 2, 2])
        // تبدأ قبل خروجك من البيت، ولا تزيد على ثماني ساعات قبل بطاقة البوابة
        XCTAssertEqual(Island.begin(s), at("2027-02-14T03:00"))
        XCTAssertEqual(Island.begin(Live().state(Upcoming(doc: UUID(), flight: flight, go: flight.depart!))), at("2027-02-14T04:20"))
    }

    // MARK: الطائرة في السماء

    /// بولونيا تونس: المدة كما تطير فعلًا، والطريق فوق فلورنسا، وسردينيا على اليمين وروما على اليسار
    func testAirway() throws {
        let w = try XCTUnwrap(flight.way)
        XCTAssertEqual(w.km, 859, accuracy: 6)
        XCTAssertEqual(w.air, 76, accuracy: 2)
        XCTAssertEqual(w.done(0), 0, accuracy: 1e-9)
        XCTAssertEqual(w.done(w.air), 1, accuracy: 1e-9)
        for m in stride(from: 1.0, to: w.air, by: 5) { XCTAssertGreaterThan(w.done(m), w.done(m - 1)); XCTAssertEqual(w.minutes(w.done(m)), m, accuracy: 0.01) }
        XCTAssertEqual(w.height(w.air / 2), w.top)
        XCTAssertEqual(w.speed(w.air / 2), 815, accuracy: 40)
        XCTAssertEqual(w.course(0.3), 186, accuracy: 6)
        let mid = w.spot(0.5, off: 40)
        XCTAssertEqual(w.side(mid), 40, accuracy: 0.5)
        XCTAssertEqual(w.along(mid), 0.5, accuracy: 0.002)
        XCTAssertLessThan(mid.lon, w.spot(0.5).lon)                 // متجهة جنوبًا، فيمينها الغرب
        let l = Below.sights(w)
        func one(_ n: String) -> Below.Sight? { l.first { $0.mark.home == n } }
        XCTAssertEqual(one("فلورنسا")?.at, .under)
        XCTAssertEqual(one("سردينيا")?.at, .right)
        XCTAssertEqual(one("روما")?.at, .left)
        XCTAssertEqual(one("صقلية")?.at, .left)
        XCTAssertTrue(l.contains { $0.mark.home == "بنزرت" })
        XCTAssertEqual(Below.line(w.spot(0.1)), "فوق فلورنسا")
        XCTAssertEqual(Below.line(w.spot(0.6)), "فوق البحر التيراني")
        XCTAssertEqual(Below.line(.init(lat: 40.1, lon: 9.0)), "فوق سردينيا")
        XCTAssertTrue(Coast.isLand(.init(lat: 43.4, lon: 11.3)))
        XCTAssertFalse(Coast.isLand(.init(lat: 39.8, lon: 11.5)))
        XCTAssertEqual([Below.seat("14A"), Below.seat("3F"), Below.seat("")], [.left, .right, nil])
    }

    /// بلا قمر نحسب بالوقت، وحين يأتي نصحّح، وحين ينقطع نكمل من آخر مكان
    func testPlace() throws {
        let w = try XCTUnwrap(flight.way), up = flight.depart!.addingTimeInterval(12 * 60)
        func t(_ m: Double) -> Date { up.addingTimeInterval(m * 60) }
        let p = w.place(t(30), up: up)
        XCTAssertFalse(p.real)
        XCTAssertEqual(p.done, w.done(30), accuracy: 1e-9)
        XCTAssertEqual(p.phase, .cruise)
        XCTAssertEqual(w.place(t(-5), up: up).phase, .ground)
        XCTAssertEqual(w.place(t(90), up: up).phase, .down)
        // الطائرة متأخرة عن حسابنا ست دقائق، وعلى يمين الطريق
        let x = w.spot(w.done(24), off: 30), fix = SkyFix(t: t(30), lat: x.lat, lon: x.lon, height: 9800, speed: 790, course: 185)
        let q = w.place(t(30), up: up, fix: fix)
        XCTAssertTrue(q.real)
        XCTAssertEqual(q.done, w.done(24), accuracy: 0.001)
        XCTAssertEqual(q.height, 9800)
        XCTAssertLessThan(Airway.km(q.spot, x), 1)
        XCTAssertEqual(q.lands.timeIntervalSince(p.lands), 360, accuracy: 3)
        let later = w.place(t(50), up: up, fix: fix)
        XCTAssertFalse(later.real)
        XCTAssertEqual(later.done, w.done(44), accuracy: 0.001)
        XCTAssertLessThan(w.side(later.spot), 30)
        XCTAssertGreaterThan(w.side(later.spot), 1)
        XCTAssertLessThan(Airway.km(w.place(t(90), up: up, fix: fix).spot, w.b), 0.5)
        // والحالة كلها: الوصول يتحرك مع المكان
        var l = Live()
        l.up = up
        l.fix = fix
        let u = Upcoming(doc: UUID(), flight: flight, go: flight.depart!), s = l.state(u)
        XCTAssertEqual(s.arrive.timeIntervalSince(q.lands), 0, accuracy: 31)
        XCTAssertEqual(l.sky(u, t(30))?.real, true)
        XCTAssertEqual(l.sky(u, t(30))?.line, "9800 متر، 790 كم في الساعة")
        l.down = t(80)
        XCTAssertEqual(FlightNow(l.state(u), t(81)), .landed)
        // تأخرت على المدرج بلا إنترنت: تبقى على الأرض في الخريطة، والوصول يتأخر معها
        var g = Live()
        g.ground = flight.depart!.addingTimeInterval(40 * 60)
        let late = flight.depart!.addingTimeInterval(41 * 60)
        XCTAssertEqual(g.place(u, late)?.phase, .ground)
        XCTAssertEqual(g.sky(u, late)?.name, "في الطائرة")
        XCTAssertGreaterThan(g.state(u).arrive, flight.arrive!)
    }

    /// ضغط المقصورة وحده يكفي لنعرف الإقلاع والنزول
    func testCabin() {
        var c = Cabin(), t0 = Date(timeIntervalSince1970: 0), out: [Cabin.News] = [], up = false
        func feed(_ from: Double, _ to: Double, _ min: Double) {
            for i in 0..<Int(min * 60) { if let n = c.read(from + (to - from) * Double(i) / (min * 60), t0, flying: up) { out.append(n); if case .up = n { up = true } }; t0 += 1 }
        }
        feed(101.2, 101.3, 10)      // على الأرض
        feed(101.3, 100.9, 1)       // درج أو باب
        feed(100.9, 101.3, 1)
        XCTAssertTrue(out.isEmpty)
        let left = t0
        feed(101.3, 80, 17)
        feed(80, 80, 35)
        XCTAssertEqual(out.count, 1)
        guard case .up(let a)? = out.first else { return XCTFail("لم نعرف الإقلاع") }
        XCTAssertEqual(a.timeIntervalSince(left), 0, accuracy: 60)
        let down = t0
        feed(80, 100.8, 21)
        XCTAssertEqual(out.count, 2)
        guard case .descent(let b)? = out.last else { return XCTFail("لم نعرف النزول") }
        XCTAssertEqual(b.timeIntervalSince(down), 0, accuracy: 90)
    }

    // MARK: صور الأرض

    /// الملف كله في التطبيق: كل مربع يخرج صورة، والطريق بين المدينتين بدقة عالية
    func testEarth() throws {
        let p = EarthPack.shared
        XCTAssertGreaterThan(p.count, 2500)
        XCTAssertEqual(p.keys.count, p.count * 4)
        for (z, x, y) in [(0, 0, 0), (7, 68, 46), (10, 544, 370), (13, 4352, 2961), (13, 4328, 3192)] {
            let im = try XCTUnwrap(p.tile(z, x, y).flatMap { UIImage(data: $0) }, "\(z) \(x) \(y)")
            XCTAssertEqual(im.size.width * im.scale, 256)
        }
        XCTAssertNil(p.tile(13, 1, 1))
        for n in ["earth", "terminal"] { XCTAssertNotNil(Bundle.main.url(forResource: n, withExtension: "html"), n) }
        let w = try XCTUnwrap(flight.way)
        let j = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(EarthPlan.setup(w, flight).utf8)) as? [String: Any])
        XCTAssertEqual((j["line"] as? [[Double]])?.count, 121)
        XCTAssertGreaterThan((j["places"] as? [Any])?.count ?? 0, 80)
        // لم يعرف الهاتف الإقلاع وحده: لمسة منك تكفي
        XCTAssertTrue(EarthPlan.now(w.place(Date(), up: Date()), clock: Date(), air: true).contains("air:true"))
    }

    // MARK: القطار

    private let trenitalia = ["TRENITALIA", "Biglietto", "Data acquisto 02/01/2027  € 34.90", "PNR: ABC123", "Frecciargento 8521", "Stazione di Partenza / Departure   Stazione di Arrivo / Arrival", "Bolzano/Bozen   Bologna C.le",
                              "Ore 05:55   Ore 08:32", "Data / Date 14/02/2027", "Carrozza / Coach 5   Posti / Seats 12D", "Nome Passeggero (Adulto)", "Mario Rossi"]

    func testRail() throws {
        let now = at("2027-01-05T10:00")
        let t = try XCTUnwrap(RailText.parse(trenitalia, now: now)), r = t.rail
        XCTAssertEqual([r.from, r.to, r.number, r.coach, r.seat], ["S-Bolzano", "S-Bologna", "FA 8521", "5", "12D"])
        XCTAssertEqual(r.depart, at("2027-02-14T05:55"))
        XCTAssertEqual(r.arrive, at("2027-02-14T08:32"))
        XCTAssertEqual(t.holder, "Mario Rossi")
        XCTAssertEqual(t.booking, "ABC123")
        // جدول فيه تبديل في فيرونا
        let two = try XCTUnwrap(RailText.parse(["Il tuo viaggio in treno", "domenica 14 febbraio 2027", "05:55 Bolzano/Bozen", "Regionale 2255", "07:58 Verona Porta Nuova", "Cambio", "08:12 Verona Porta Nuova", "Regionale Veloce 3465", "09:20 Bologna Centrale"], now: now)).rail
        XCTAssertEqual([two.from, two.to], ["S-Bolzano", "S-Bologna"])
        XCTAssertEqual(two.depart, at("2027-02-14T05:55"))
        XCTAssertEqual(two.arrive, at("2027-02-14T09:20"))
        XCTAssertEqual(two.via, ["S-Verona"])
        // ألماني، كل شيء في سطر وحده
        let de = try XCTUnwrap(RailText.parse(["ÖBB Ticket", "EC 85", "14.02.2027", "von", "Bozen", "05:55", "nach", "Bologna Centrale", "08:32", "Wagen 262  Platz 45"], now: now)).rail
        XCTAssertEqual([de.from, de.to, de.number, de.seat], ["S-Bolzano", "S-Bologna", "EC 85", "45"])
        XCTAssertEqual(de.arrive, at("2027-02-14T08:32"))
        // فندق في بولونيا قرب المحطة ليس تذكرة، ولا تذكرة الطائرة
        XCTAssertNil(RailText.parse(["Hotel Aurora", "Bologna", "Check-in 14/02/2027 15:00", "Roma office", "10 min from the train station"], now: now)?.rail)
        XCTAssertFalse(TicketText.parse(["BJ 123", "BLQ   TUN", "10:20   12:05", "14/02/2027"], now: now).flights.isEmpty)
    }

    /// تذكرتا قطار لمسافرين: رحلتك تأخذ قطارك أنت، وتذكرة من معك تبقى وحدها
    func testMates() {
        func rail(_ who: String, _ seat: String) -> Doc { let r = Rail(from: "S-Bolzano", to: "S-Bologna", number: "FR 9999", depart: at("2027-02-14T04:40"), arrive: at("2027-02-14T07:25"), coach: "7", seat: seat); return Doc(kind: .ticket, holder: who, rail: r, start: r.depart) }
        let lucia = rail("Lucia Verdi", "12D"), mario = rail("Rossi Mario Alberto", "11D"), plane = Doc(kind: .ticket, holder: "Mario Alberto Rossi", flights: [flight])
        let pass = Doc(kind: .passport, holder: "ROSSI MARIO ALBERTO"), hers = Doc(kind: .passport, holder: "Lucia Verdi")
        for all in [[lucia, mario, plane, pass], [plane, mario, lucia, pass], [pass, mario, plane, lucia, hers]] {
            XCTAssertEqual(Trips.legs(plane, all).map(\.doc.id), [mario.id, plane.id])
            XCTAssertEqual(Trips.host(mario, all)?.doc.id, plane.id)
            XCTAssertNil(Trips.host(lucia, all))
            XCTAssertEqual(Trips.crew(plane, all).map(\.id), [lucia.id])
            XCTAssertEqual(Upcoming.next(all, at("2027-02-01T10:00"))?.rail?.seat, "11D")
            XCTAssertTrue(Trips.other(lucia, all) && !Trips.other(mario, all))
            XCTAssertFalse(Island.notes(of: all).contains { $0.doc == lucia.id })
        }
        // بطاقة الطائرة تفتح على الطائرة، وبطاقة القطار على القطار
        let trip = Trips.legs(plane, [lucia, mario, plane, pass])
        XCTAssertEqual(Trips.own(plane, trip), 1)
        XCTAssertEqual(Trips.own(mario, trip), 0)
        // لكل تذكرة لونها وشكلها
        var a = mario; a.dye = TicketInk.sea.rawValue; a.form = RailLook.track.rawValue
        XCTAssertEqual(a.ink, .sea); XCTAssertEqual(a.look, .track); XCTAssertNil(lucia.dye); XCTAssertNil(lucia.form)
        XCTAssertEqual(Trips.pack(plane, [hers, pass, plane, mario, lucia]).map(\.id), [pass.id, mario.id])
        // تذكرتها وحدها في المحفظة: لا تُربط برحلتك أبدًا
        XCTAssertEqual(Trips.legs(plane, [lucia, plane, pass]).count, 1)
    }

    /// اسم الوثيقة ورمزها ورقمها ولونها من نصها وصورتها
    func testGroom() {
        let l = ["SPECIMEN Incident Report", "Employee ID: SP-ANM-00254", "Date: 14 / 02 / 2026", "Department: Test Materials", "Research Laboratory, Building 0", "Laboratory materials", "Name: Mario Alberto Rossi"]
        XCTAssertEqual(Groom.title(l, "scan 12"), "تقرير حادثة")
        XCTAssertEqual(Groom.title(["Comune di Prova", "Fattura n. 12"], ""), "فاتورة")
        XCTAssertEqual(Groom.title(["Hello"], "Lebenslauf_2025"), "سيرة ذاتية")
        XCTAssertNil(Groom.title(["Hello"], "scan"))
        XCTAssertEqual(Groom.sign(l), "atom")
        XCTAssertNil(Groom.sign(["Hello"]))
        XCTAssertEqual(Groom.number(l), "SP-ANM-00254")
        XCTAssertNil(Groom.number(["No smoking", "Id: none"]))
        // القسم: أول خانة في الصفحة، ثم معناه بالعربية
        XCTAssertEqual(Groom.unit(l), "Test Materials")
        XCTAssertEqual(Groom.unit(["Handler:   Dr. Anna Bianchi   Department:   Anomalous Materials", "Manager:   Dr. Luca Neri   Department:   Theoretical Physics"]), "Anomalous Materials")
        XCTAssertEqual(Groom.unit(["Department: Sales Date: 12 / 02 / 2026"]), "Sales")
        XCTAssertEqual(Groom.unit(["Employee ID: 12   Department:", "Location:   Anomalous Materials Lab, Example Facility"]), "Anomalous Materials")
        XCTAssertNil(Groom.unit(["The department of sales is closed", "Reparto"]))
        XCTAssertEqual(Groom.arabic(unit: "ANOMALOUS MATERIALS"), "المواد الشاذة")
        XCTAssertEqual(Groom.arabic(unit: "Risorse Umane"), "الموارد البشرية")
        XCTAssertNil(Groom.arabic(unit: "Zirkus"))
        // ورقة بيضاء فيها شعار صغير برتقالي، وورقة بلا لون
        func sheet(_ c: UIColor?) -> UIImage { UIGraphicsImageRenderer(size: CGSize(width: 600, height: 850)).image { x in UIColor.white.setFill(); x.fill(CGRect(x: 0, y: 0, width: 600, height: 850)); UIColor.black.setFill(); x.fill(CGRect(x: 60, y: 200, width: 480, height: 20)); if let c { c.setFill(); x.cgContext.fillEllipse(in: CGRect(x: 60, y: 50, width: 60, height: 60)) } } }
        let h = Groom.hue(sheet(UIColor(red: 1, green: 0.46, blue: 0.06, alpha: 1)))
        XCTAssertNotNil(h)
        XCTAssertEqual(h?[0] ?? 0, 1, accuracy: 0.06); XCTAssertEqual(h?[1] ?? 0, 0.46, accuracy: 0.06); XCTAssertEqual(h?[2] ?? 1, 0.06, accuracy: 0.08)
        XCTAssertNil(Groom.hue(sheet(nil)))
        var d = Doc(kind: .other, title: "Specimen_Report")
        let f = Groom.look(d, l, sheet(nil), me: "ROSSI MARIO ALBERTO")
        d.groom(f, nil)
        XCTAssertEqual(d.holder, "ROSSI MARIO ALBERTO"); XCTAssertEqual(d.number, "SP-ANM-00254"); XCTAssertEqual(d.sign, "atom"); XCTAssertNotNil(d.dated)
        XCTAssertTrue(d.ideas?.contains("Specimen_Report") == true)
        if Lingo.arabic { XCTAssertEqual(d.title, "تقرير حادثة") }
        XCTAssertEqual(d.unit, true)
        if Lingo.arabic { XCTAssertEqual(d.line, "المواد") }
        // استمارة مصوّرة بعمودين، والخط على سطر مرسوم: تُقرأ من الصورة كما في الهاتف
        let form = UIGraphicsImageRenderer(size: CGSize(width: 1500, height: 900)).image { x in
            UIColor.white.setFill(); x.fill(CGRect(x: 0, y: 0, width: 1500, height: 900))
            let r = [("Employee Name:", "Mario Rossi", "Date:", "14 / 02 / 2026"), ("Employee ID:", "SP-ANM-00254", "Job Title:", "Research Associate"), ("Handler:", "Dr. Anna Bianchi", "Department:", "Anomalous Materials"),
                     ("Employee Name:", "Dr. Luca Neri", "Date:", "14 / 02 / 2026"), ("Manager:", "Dr. Eva Conti", "Department:", "Theoretical Physics")]
            let f: [NSAttributedString.Key: Any] = [.font: UIFont(name: "Courier", size: 27)!]
            UIColor.black.setFill()
            for (i, w) in r.enumerated() {
                let y = 120 + CGFloat(i) * 52 + (i > 2 ? 70 : 0)
                for (t, h, up) in [(w.0, 40, 0), (w.1, 300, 4), (w.2, 780, 0), (w.3, 1040, 4)] as [(String, CGFloat, CGFloat)] { (t as NSString).draw(at: CGPoint(x: h, y: y - up), withAttributes: f) }
                for h in [285, 1030] as [CGFloat] { x.fill(CGRect(x: h, y: y + 30, width: 340, height: 2)) }
            }
        }
        let seen = DocReader.words(form)
        print("KZ-FORM", seen)
        XCTAssertEqual(Groom.unit(seen), "Anomalous Materials")
        // إعادة الترتيب لا تُضيّع اسم الملف الأول، ولا ما كتبته في السطر
        d.line = "كتبته بيدي"
        d.groom(f, nil)
        XCTAssertEqual(d.line, "كتبته بيدي"); XCTAssertTrue(d.ideas?.contains("Specimen_Report") == true)
        // ما كتبته بيدك لا يُمس
        var mine = Doc(kind: .other, title: "My paper", mark: "star.fill", titled: true)
        mine.groom(f, nil)
        XCTAssertEqual(mine.title, "My paper"); XCTAssertEqual(mine.mark, "star.fill")
    }

    /// ورقة تذكر رقم الجواز ليست جوازًا. وما حُفظ خطأً يُصحَّح وحده، وما اخترته أنت يبقى
    func testMistaken() {
        let share = ["Share Certificate No. 9900001   Number of Shares: 10", "Share Class: Ordinary", "EXAMPLE TRADING LIMITED", "Registered under the example company law", "Date of Incorporation Mar 3, 2024",
                     "THIS IS TO CERTIFY that Mario Rossi, with Passport Number X000000, is the owner of 10", "Ordinary shares with a nominal value of EUR 2.50 each in this example company", "This page is only an example for a test.", "17th June 2024.", "Director   Director"]
        let more = Array(repeating: "le parti convengono quanto segue in merito al presente rapporto e alle sue condizioni", count: 12)
        func kind(_ l: [String]) -> DocKind? { DocReader.kind(l.joined(separator: "\n")) }
        XCTAssertEqual(kind(share), .certificate)
        XCTAssertEqual(kind(["REPUBBLICA ITALIANA", "PASSAPORTO   PASSPORT", "Passaporto N. Passport No.", "YA0000000"]), .passport)
        XCTAssertEqual(kind(["Passport No.", "X000000", "ROSSI MARIO"]), .passport)
        XCTAssertEqual(kind(["REPUBBLICA ITALIANA", "CARTA D'IDENTITA' N. AX0000000", "ROSSI MARIO"]), .identity)
        XCTAssertEqual(kind(["CONTRATTO DI LAVORO", "Mario Rossi, passaporto n. X000000"] + more), .contract)
        XCTAssertNil(kind(["Modulo di registrazione", "Passaporto n. X000000", "Carta d'identità n. AX1"] + more))
        XCTAssertNil(Origin.kind(["Modulo di registrazione", "Carta d'identità n. AX1"] + more))
        XCTAssertEqual(Origin.kind(["PATENTE DI GUIDA", "REPUBBLICA ITALIANA"]), .license)
        var d = Doc(kind: .passport, number: "9900001")
        XCTAssertEqual(Origin.mistaken(d, share), .certificate)
        XCTAssertNil(Origin.mistaken(d, ["PASSPORT", "X000000"])); XCTAssertNil(Origin.mistaken(d, []))
        d.known = Origin.hand
        XCTAssertNil(Origin.mistaken(d, share))
        XCTAssertNil(Origin.mistaken(Doc(kind: .passport, country: "تونس"), share))
        var c = Doc(kind: .certificate)
        c.groom(Groom.look(c, share, nil, me: "ROSSI MARIO"), nil)
        XCTAssertEqual(c.holder, "ROSSI MARIO"); XCTAssertEqual(c.title, "شهادة ملكية"); XCTAssertEqual(c.number, "9900001"); XCTAssertEqual(c.sign, "chart.pie.fill"); XCTAssertEqual(c.outfit, .official); XCTAssertTrue(c.ideas?.contains("EXAMPLE TRADING LIMITED") == true)
        // ما فيها: الشركة، وأسهمك وحدها لا كل الأسهم
        XCTAssertEqual(c.line, "EXAMPLE TRADING LIMITED"); XCTAssertEqual(c.lineName, "الشركة"); XCTAssertEqual(c.fact(Facts.shares)?.count, 10)
        XCTAssertEqual(c.fact(Facts.worth)?.code, "EUR"); XCTAssertNotNil(c.fact("تأسست في")?.day)
        let full = Facts.find(["Number of Shares: 240   Total # of Shares in Class: 1,200,000"], kind: .certificate)
        XCTAssertEqual(full.first { $0.name == Facts.shares }?.value, "240"); XCTAssertEqual(full.first { $0.name == Facts.all }?.count, 1_200_000); XCTAssertEqual(full.first { $0.name == Facts.mine }?.value, "0.0200%")
        XCTAssertEqual(Facts.find(["Share Class: Ordinary Total # of Shares in Class: 1,200,000", "Number of Shares: 240"], kind: .certificate).first { $0.name == Facts.sort }?.value, Lingo.arabic ? "عادية" : "Ordinary")
        XCTAssertTrue(Facts.find(["Gentile signore, il responsabile del servizio la saluta"], kind: .other).isEmpty)
        let work = Facts.find(["Datore di lavoro: Esempio Hotel S.r.l.", "Qualifica: Cameriere", "Data di assunzione: 01/03/2024"], kind: .contract)
        XCTAssertEqual(work.first { $0.name == Facts.company }?.value, "Esempio Hotel S.r.l."); XCTAssertNotNil(work.first { $0.name == "البداية" }?.day)
        // نسخة سابقة سمّتها اسمًا آخر، وما كتبته أنت يبقى
        var was = Doc(kind: .certificate, title: "شهادة أسهم"); was.groom(Groom.look(was, share, nil, me: ""), nil)
        XCTAssertEqual(was.title, "شهادة ملكية"); XCTAssertTrue(was.facts?.isEmpty == false)
        var own = Doc(kind: .certificate, facts: [], titled: true); own.title = "شهادة أسهم"; own.groom(Groom.look(own, share, nil, me: ""), nil)
        XCTAssertEqual(own.title, "شهادة أسهم"); XCTAssertEqual(own.facts, [])
        XCTAssertEqual(c.dated.map { Calendar(identifier: .gregorian).dateComponents([.month, .day], from: $0) }, DateComponents(month: 6, day: 17))
    }

    /// لكل وثيقة شكلها، والجواز والبطاقات الرسمية بأغلفتها حتى تختار
    func testGuise() {
        XCTAssertEqual(Doc(kind: .other).outfit, .folder)
        XCTAssertEqual(Doc(kind: .contract).outfit, .envelope)
        XCTAssertEqual(Doc(kind: .residence, country: "إيطاليا").outfit, .seal)
        var r = Doc(kind: .residence, country: "إيطاليا"), p = Doc(kind: .passport), o = Doc(kind: .other, hasCover: true)
        r.guise = Guise.badge.rawValue; p.guise = Guise.book.rawValue
        XCTAssertEqual(r.outfit, .badge); XCTAssertEqual(p.outfit, .seal); XCTAssertEqual(o.outfit, .seal)
        o.guise = Guise.lab.rawValue
        XCTAssertEqual(o.outfit, .lab)
        // المظهر وحده ينتقل
        var a = Doc(kind: .other, holder: "Lucia Verdi"), b = a
        b.guise = 4; b.tint = [0.1, 0.2, 0.3]; b.mark = "atom"; b.holder = "X"
        let old = a
        a.title = "تقرير"                       // رتّبه التطبيق وصفحة الأشكال مفتوحة
        a.wear(b, since: old)
        XCTAssertEqual(a.outfit, .envelope); XCTAssertEqual(a.sign, "atom"); XCTAssertEqual(a.holder, "Lucia Verdi"); XCTAssertEqual(a.title, "تقرير")
        for g in Guise.allCases { XCTAssertTrue(Shade.lum(Shade.up(Shade.down(a.paint(g), 0.62), 0.16)) > 0.15) }
        for n in ["leather", "paper", "gilt", "wax", "worn", "rose", "stamp", "hand-d0", "hand-l3"] { XCTAssertNotNil(UIImage(named: "Cards/" + n), n) }
        // وثائق حُفظت قبل هذه النسخة تُقرأ كما هي
        XCTAssertNotNil(try? JSONDecoder().decode(Doc.self, from: JSONEncoder().encode(Doc(kind: .other))))
    }

    /// الأنواع الدقيقة وما تُربط به، وقائمة التجديد، وصيغ المشاركة
    func testPapers() throws {
        func doc(_ t: String, _ k: DocKind = .other) -> Doc { Doc(kind: k, title: t) }
        XCTAssertEqual(Breed.of(doc("كشف الراتب")), .salary); XCTAssertEqual(Breed.of(doc("عقد الكراء", .contract)), .rent); XCTAssertEqual(Breed.of(doc("Busta paga")), .salary)
        XCTAssertNil(Breed.of(doc("كشف الراتب", .passport))); XCTAssertNil(Breed.of(doc("تقرير حادثة")))
        for b in Breed.allCases { XCTAssertEqual(Breed.of(doc(b.title, b.kind)), b, b.rawValue); XCTAssertEqual(doc(b.title, b.kind).outfit, b.guise) }
        XCTAssertEqual(Set(Guise.shelves.flatMap(\.1)), Set(Guise.allCases)); XCTAssertEqual(Guise.shelves.flatMap(\.1).count, Guise.allCases.count)
        for g in Guise.allCases { if let p = Plate.of(g) { XCTAssertNotNil(UIImage(named: "Covers/" + p.art), p.art) } }
        XCTAssertEqual(Wages.amount("1.480,00"), 1480); XCTAssertEqual(Wages.amount("1,480.50"), 1480.5); XCTAssertEqual(Wages.amount("620"), 620); XCTAssertEqual(Wages.amount("1.200"), 1200)
        let c = Calendar(identifier: .gregorian), jan = try XCTUnwrap(c.date(from: DateComponents(year: 2027, month: 1, day: 31, hour: 9)))
        XCTAssertEqual(c.component(.day, from: Bond.next(day: 31, from: jan)), 31)
        XCTAssertEqual(c.dateComponents([.month, .day], from: Bond.next(day: 5, from: jan)), DateComponents(month: 2, day: 5))
        // قائمة حُفظت قديمًا تأخذ الأوراق الجديدة، وما حذفته بعدها لا يرجع
        var r = Doc(kind: .residence, country: "إيطاليا"); let all = Renewal.needs(r)
        XCTAssertEqual(all.count, 10); r.needs = Array(all.prefix(7)); XCTAssertEqual(Renewal.needs(r).count, 10); r.needed = Renewal.version; XCTAssertEqual(Renewal.needs(r).count, 7)
        for k in DocKind.allCases where Renewal.applies(k) { for n in Renewal.start(k) { XCTAssertNotNil(UIImage(named: "Needs/" + Renewal.art(n)), n.title) } }
        let health = doc("البطاقة الصحية", .insurance), rent = doc("عقد إيجار", .contract), work = doc("عقد العمل", .contract)
        XCTAssertEqual(Renewal.match(Need(title: "الرقم الجبائي"), r, [rent, health])?.id, health.id); XCTAssertEqual(Renewal.match(Need(title: "شهادة السكن"), r, [work, rent])?.id, rent.id)
        XCTAssertEqual(Renewal.match(Need(title: "عقد العمل", kind: .contract), r, [rent, work])?.id, work.id)
        let im = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 200)).image { x in UIColor.white.setFill(); x.fill(CGRect(x: 0, y: 0, width: 300, height: 200)); UIColor.red.setFill(); x.fill(CGRect(x: 40, y: 40, width: 80, height: 60)) }
        let two = Paper.pdf([im, im])
        XCTAssertEqual(Send.make(two, "x", .file).map(\.1), ["x.pdf"]); XCTAssertEqual(Send.make(two, "x", .photo).count, 2); XCTAssertTrue(Send.make(two, "x", .sharp).allSatisfy { UIImage(data: $0.0) != nil })
        let g = try XCTUnwrap(Send.make(two, "x", .scan).first); XCTAssertEqual(Paper.sheets(g.0).count, 2)
    }

    /// الأغلفة كلها على ورقتين نراها بأعيننا
    @MainActor func testCovers() async throws {
        let v = Vault.shared
        var d = Doc(kind: .other, title: "بطاقة إقامة", holder: "سليم بن عمر", number: "KZ 204417", expiry: Calendar.current.date(byAdding: .day, value: 70, to: Date()), sensitive: true, groomed: 99)
        let scan = UIGraphicsImageRenderer(size: CGSize(width: 1000, height: 630)).image { x in
            UIColor(white: 0.95, alpha: 1).setFill(); x.fill(CGRect(x: 0, y: 0, width: 1000, height: 630)); UIColor(red: 0.2, green: 0.4, blue: 0.7, alpha: 1).setFill(); x.fill(CGRect(x: 0, y: 0, width: 1000, height: 90))
            UIColor.gray.setFill(); x.fill(CGRect(x: 60, y: 150, width: 260, height: 330)); for i in 0..<7 { x.fill(CGRect(x: 380, y: 170 + i * 52, width: 520 - (i % 3) * 120, height: 18)) }
        }
        _ = v.put(d, pdf: Paper.pdf([Sheet(image: scan, mm: CGSize(width: 85.6, height: 54))]), cover: nil)
        defer { v.remove(d) }
        let l = Guise.shelves.flatMap(\.1), w = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        for (n, part) in [Array(l.prefix(16)), Array(l.dropFirst(16)), [.wallet, .airmail, .tape, .news, .board, .keytag, .clinic, .stub]].enumerated() {
            let docs = part.map { g -> Doc in d.guise = g.rawValue; return d }
            let grid = VStack(spacing: 14) { ForEach(0..<((docs.count + 1) / 2), id: \.self) { r in HStack(spacing: 14) { ForEach(docs.dropFirst(r * 2).prefix(2), id: \.guise) { CardFace(doc: $0).frame(width: 361) } } } }
                .padding(14).background(.black).environment(\.layoutDirection, n == 2 ? .leftToRight : .rightToLeft)
            let h = UIHostingController(rootView: grid), win = UIWindow(windowScene: w), s = CGSize(width: 764, height: CGFloat((docs.count + 1) / 2) * 241.6 + 14)
            win.frame = CGRect(origin: .zero, size: s); win.rootViewController = h; win.isHidden = false; h.view.frame = win.bounds; h.view.layoutIfNeeded()
            try await Task.sleep(for: .seconds(3))
            let f = UIGraphicsImageRendererFormat(); f.scale = 2
            let im = UIGraphicsImageRenderer(size: s, format: f).image { _ in h.view.drawHierarchy(in: CGRect(origin: .zero, size: s), afterScreenUpdates: true) }
            try im.pngData()?.write(to: URL(fileURLWithPath: "/tmp/kz-200-covers-\(n + 1).png"))
            win.isHidden = true
        }
    }

    /// الخط والسماء في تذكرة القطار
    func testRailArt() {
        for (a, l) in RailLines.near { XCTAssertNotNil(Stations.get(a), a); for b in l { XCTAssertNotNil(Stations.get(b), b) } }
        let way = ["S-Trento", "S-Verona"].compactMap { Stations.get($0)?.city }
        XCTAssertEqual(RailLines.between("S-Bolzano", "S-Bologna").map(\.name), way)
        XCTAssertEqual(RailLines.between("S-Bologna", "S-Bolzano").map(\.name), way.reversed())
        XCTAssertEqual(RailLines.between("S-Bolzano", "S-Merano"), [])
        XCTAssertEqual(RailLines.between("S-Bolzano", "S-Tunis"), [])
        func sky(_ a: String, _ b: String) -> RailSky { RailSky(Flight(from: "S-Bolzano", to: "S-Bologna", depart: at(a), arrive: at(b))) }
        XCTAssertEqual(sky("2027-02-14T06:20", "2027-02-14T09:05"), .dawn)
        XCTAssertEqual(sky("2027-02-14T12:00", "2027-02-14T14:50"), .day)
        XCTAssertEqual(sky("2027-02-14T16:40", "2027-02-14T19:30"), .dusk)
        XCTAssertEqual(sky("2027-02-14T21:00", "2027-02-14T23:50"), .night)
        for s in ["dawn", "day", "dusk", "night"] { for p in ["", "wide-", "train-"] { XCTAssertNotNil(UIImage(named: "Rail/" + p + s), p + s) } }
        for s in ["track", "wide-track", "above"] { XCTAssertNotNil(UIImage(named: "Rail/" + s), s) }
        XCTAssertEqual(Flap.roll("5", 4), ["1", "2", "3", "4", "5"].map { digits($0) })
    }

    func testRailLinks() {
        let r = Rail(from: "S-Bolzano", to: "S-Bologna", number: "FA 8521", depart: at("2027-02-14T05:55"), arrive: at("2027-02-14T08:32"))
        let train = Doc(kind: .ticket, rail: r, start: r.depart)
        var home = flight
        home.from = "TUN"; home.to = "BLQ"; home.depart = at("2027-02-28T10:00", "Africa/Tunis"); home.arrive = at("2027-02-28T11:45")
        var plane = Doc(kind: .ticket, flights: [flight, home])
        let far = Doc(kind: .ticket, rail: Rail(from: "S-Milan", to: "S-Rome", depart: at("2027-02-14T05:00"), arrive: at("2027-02-14T08:00")))
        let other = Doc(kind: .ticket, rail: Rail(from: "S-Bolzano", to: "S-Bologna", depart: at("2027-02-10T05:55"), arrive: at("2027-02-10T08:32")))
        let back = Doc(kind: .ticket, rail: Rail(from: "S-Bologna", to: "S-Bolzano", depart: at("2027-02-28T14:00"), arrive: at("2027-02-28T16:30")))
        let all = [far, other, train, plane, back]
        XCTAssertEqual(Trips.legs(plane, all).map { $0.flight.rail }, [true, false, false, true])
        XCTAssertEqual(Trips.legs(plane, all).first?.doc.id, train.id)
        XCTAssertEqual(Trips.host(train, all)?.doc.id, plane.id)
        XCTAssertNil(Trips.host(far, all))
        XCTAssertNil(Trips.host(other, all))
        XCTAssertEqual(Upcoming.next(all, at("2027-02-01T10:00"))?.rail, r)
        XCTAssertTrue(Trips.pack(plane, all).contains { $0.id == train.id })
        // قلت إنه ليس منها
        plane.apart = [train.id]
        XCTAssertNil(Upcoming.next([train, plane], at("2027-02-01T10:00"))?.rail)
        XCTAssertEqual(train.name, "قطار من بولزانو إلى بولونيا")
        XCTAssertTrue(train.drawn)
        // المحفوظ قبل هذه النسخة يُقرأ كما كان
        XCTAssertNoThrow(try JSONDecoder().decode(Live.self, from: Data(#"{"here":false}"#.utf8)))
        XCTAssertEqual(try? JSONDecoder().decode(Doc.self, from: JSONEncoder().encode(train)), train)
        // بطاقة القطار المربوط هي بطاقة الرحلة نفسها
        XCTAssertFalse(Island.notes(of: all).contains { $0.doc == train.id })
    }

    /// تذكرة قطار مصوّرة: نرسمها ثم نقرؤها كما تُقرأ صورة الكاميرا
    func testRailPhoto() async {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let im = UIGraphicsImageRenderer(size: CGSize(width: 1500, height: 2000), format: f).image { c in
            UIColor.white.setFill()
            c.fill(CGRect(x: 0, y: 0, width: 1500, height: 2000))
            for (i, t) in trenitalia.enumerated() {
                for (j, w) in t.components(separatedBy: "   ").enumerated() { (w as NSString).draw(at: CGPoint(x: 90 + CGFloat(j) * 730, y: 90 + CGFloat(i) * 140), withAttributes: [.font: UIFont.systemFont(ofSize: 42, weight: .medium), .foregroundColor: UIColor.black]) }
            }
        }
        for hint in [nil, DocKind.ticket] {
            let r = await DocReader.read([im], hint: hint)
            XCTAssertEqual(r.kind, .ticket)
            XCTAssertEqual(r.rail?.from, "S-Bolzano")
            XCTAssertEqual(r.rail?.to, "S-Bologna")
            XCTAssertEqual(r.rail?.depart, at("2027-02-14T05:55"))
            XCTAssertEqual(r.rail?.arrive, at("2027-02-14T08:32"))
        }
    }

    func testNews() {
        let u = Upcoming(doc: UUID(), flight: flight, go: flight.depart!), a = u.facts
        func s(_ r: Board.Row?) -> FlightState { Live(row: r, at: Date()).state(u) }
        XCTAssertNil(Live.news(s(nil), s(Board.Row(time: u.go)), a))
        XCTAssertTrue(Live.news(s(nil), s(Board.Row(gate: "10")), a)!.title.contains("10"))
        XCTAssertTrue(Live.news(s(Board.Row(gate: "10")), s(Board.Row(gate: "12")), a)!.title.contains("تغيّرت البوابة"))
        XCTAssertNil(Live.news(s(Board.Row(gate: "10")), s(Board.Row(gate: "10")), a))
        XCTAssertEqual(Live.news(s(Board.Row(gate: "10")), s(Board.Row(gate: "10", said: .boarding)), a)?.title, "بدأ الصعود إلى الطائرة")
        XCTAssertTrue(Live.news(s(nil), s(Board.Row(said: .off)), a)!.title.contains("أُلغيت"))
        XCTAssertTrue(Live.news(s(nil), s(Board.Row(time: u.go.addingTimeInterval(1800))), a)!.title.contains("تغيّر موعد"))
    }

    /// الفندق في يوم الدخول، والإقامة في آخر يوم للتجديد وآخر يوم في صلاحيتها
    func testNotes() {
        let cal = Calendar.current, day = cal.startOfDay(for: Date()).addingTimeInterval(10 * 86400)
        let hotel = Doc(kind: .hotel, title: "Hotel Aurora", start: day.addingTimeInterval(15 * 3600), place: "Via Prova 1")
        let res = Doc(kind: .residence, expiry: day.addingTimeInterval(80 * 86400))
        let l = Island.notes(of: [hotel, res])
        XCTAssertEqual(l.count, 3)
        XCTAssertEqual(l[0].doc, hotel.id)
        XCTAssertEqual(l[0].from, day.addingTimeInterval(11 * 3600))
        XCTAssertEqual(l[0].place, "Via Prova 1")
        XCTAssertEqual(l[1].state.title, "آخر يوم لطلب التجديد")
        XCTAssertEqual(cal.dateComponents([.day], from: cal.startOfDay(for: l[1].from), to: cal.startOfDay(for: res.expiry!)).day, 60)
        XCTAssertEqual(l[2].state.title, "تنتهي الصلاحية اليوم")
    }

    /// هل يقبل النظام بطاقة تبدأ وحدها بعد أيام أو أشهر، وكم واحدة تنتظر معًا
    func testSchedulesAhead() async throws {
        guard #available(iOS 26.0, *), Island.allowed else { throw XCTSkip("النظام أقدم") }
        var log = ""
        for days in [1.0, 24, 80, 200] {
            var f = flight
            f.depart = Date().addingTimeInterval(days * 86400)
            f.arrive = f.depart!.addingTimeInterval(6000)
            let u = Upcoming(doc: UUID(), flight: f, go: f.depart!)
            await Island.flight(u, Live())
            let l = Activity<FlightActivity>.activities
            log += "\(Int(days)): " + l.map { "\($0.attributes.stage) \($0.activityState) \(Int($0.attributes.starts.timeIntervalSinceNow / 3600))h" }.joined(separator: ", ") + " has=\(Island.has(u.doc))\n"
            if days == 24 {
                XCTAssertEqual(l.filter { $0.activityState == .pending }.count, 2)
                // تأخرت الرحلة: تتبدل البطاقتان ولا تتكرران
                await Island.flight(u, Live(row: Board.Row(time: u.go.addingTimeInterval(3600))))
                let m = Activity<FlightActivity>.activities.filter { $0.activityState == .pending }
                XCTAssertEqual(m.count, 2)
                XCTAssertTrue(m.allSatisfy { $0.content.state.depart == u.go.addingTimeInterval(3600) })
            }
        }
        await Island.flight(nil, Live())
        log += "after: \(Activity<FlightActivity>.activities.map { "\($0.activityState)" })"
        try? log.write(toFile: "/tmp/kz-island.txt", atomically: true, encoding: .utf8)
    }

    /// مطار بولونيا الآن: نأخذ رحلة من صفحته ونجد سطرها
    func testLiveAirport() async throws {
        var q = URLRequest(url: URL(string: "https://www.bologna-airport.it/en/flights/departing-from-bologna/live-flight-information/?idC=62178")!)
        q.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        guard let (d, r) = try? await URLSession.shared.data(for: q), (r as? HTTPURLResponse)?.statusCode == 200 else { throw XCTSkip("لا إنترنت") }
        let html = String(decoding: d, as: UTF8.self), all = Html(html).lines.joined(separator: "\n")
        try? html.write(toFile: "/tmp/kz-blq.txt", atomically: true, encoding: .utf8)
        var log = ""
        var hit = 0, gates = 0
        let codes = Set(all.matches(of: #/\b([A-Z][A-Z0-9])\s?([1-9][0-9]{1,3})\b/#).map { String($0.1) + " " + String($0.2) })
        for c in codes.sorted() {
            var f = Flight(from: "BLQ", to: "", number: c)
            f.depart = Date()
            guard let b = Board.page(html, f) else { continue }
            hit += 1
            if !b.gate.isEmpty { gates += 1 }
            log += "\(c) \(b.time.map { hourText($0, TimeZone(identifier: "Europe/Rome")) } ?? "-") gate=\(b.gate) desks=\(b.desks) said=\(b.said?.rawValue ?? "-")\n"
        }
        try? (log + "\n----\n" + all).write(toFile: "/tmp/kz-blq-read.txt", atomically: true, encoding: .utf8)
        XCTAssertGreaterThan(hit, 5)
        XCTAssertGreaterThan(gates, 0)
    }

    /// ما يصل إلى مجسم المطار من اللوحة والتذكرة
    func testTerminal() {
        func plan(_ to: String, _ gate: String, _ desks: String) -> Terminal {
            let f = Flight(from: "BLQ", to: to, number: "BJ 000", depart: Date().addingTimeInterval(7200))
            let up = Upcoming(doc: UUID(), flight: f, go: f.depart!)
            return Terminal(up, Live(row: Board.Row(gate: gate, desks: desks), at: Date()).state(up))
        }
        let a = plan("TUN", "21", "A15-17")
        XCTAssertEqual([a.desk, a.desks, String(a.gate), String(a.schengen)], ["A", "15-17", "21", "false"])
        let b = plan("CDG", "12", "C43")
        XCTAssertEqual([b.desk, b.desks, String(b.gate), String(b.schengen)], ["C", "43", "12", "true"])
        XCTAssertEqual(plan("TUN", "", "").gate, 0)
        XCTAssertEqual(plan("TUN", "99", "'];alert(1)").script, "{arabic:\(phoneUsesArabicDigits),desk:'',desks:'',gate:0,schengen:false}")
        // البوابة خلف الختم تعني ختمًا، مهما كانت الوجهة
        XCTAssertFalse(plan("CDG", "19", "").schengen)
        for c in ["LHR", "IST", "CMN", "DUB", "TIA", "DXB", "ALG", "DJE"] { XCTAssertFalse(plan(c, "", "").schengen, c) }
        for c in ["FCO", "MUC", "ZRH", "ATH", "OTP", "MLA", "WAW", "VIE"] { XCTAssertTrue(plan(c, "", "").schengen, c) }
        XCTAssertTrue(Terminal.has("BLQ"))
        XCTAssertFalse(Terminal.has("TUN"))
        XCTAssertNotNil(Bundle.main.url(forResource: "terminal", withExtension: "html"))
    }
}
