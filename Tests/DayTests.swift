import ActivityKit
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
        XCTAssertEqual(now(-60, s).title(a, s), "امشِ إلى بوابتك")
        // في المطار والبوابة معلنة: نقولها فورًا
        l.here = true
        l.row = Board.Row(gate: "10")
        let g = l.state(u)
        XCTAssertEqual(now(-170, g), .gate)
        XCTAssertTrue(now(-170, g).title(a, g).contains("10"))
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
        // العدّ إلى الإقلاع ثم إلى الوصول، ولا يرجع إلى الصفر وأنت تنتظر
        XCTAssertEqual(now(-60, s).goal(s), s.depart)
        XCTAssertEqual(now(5, s).goal(s), s.arrive)
        XCTAssertNil(now(300, s).goal(s))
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
