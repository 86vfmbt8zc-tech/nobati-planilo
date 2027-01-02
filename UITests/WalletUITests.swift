import Network
import XCTest

final class WalletUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() { continueAfterFailure = false; app = XCUIApplication() }
    private func shot(_ n: String) { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/kz-\(n).png")) }
    private func open(_ extra: String...) { app.launchArguments = ["-demo", "-AppleLanguages", "(ar)", "-AppleLocale", "ar_TN"] + extra; app.launch() }

    /// البطاقة إلى الأسفل بالإصبع، فترجع إلى مكانها
    private func pullDown(from y: CGFloat = 0.2, to z: CGFloat = 0.62) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: z)))
        sleep(1)
    }
    private func press(_ e: XCUIElement) { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
    private var detail: Bool { app.descendants(matching: .any)["grabber"].exists }
    /// بصمة الوجه تعمل وحدها، ثم تظهر «اسحب للأعلى» فنفتح
    private func unlock() {
        let m = app.descendants(matching: .any)["open-mark"].firstMatch
        XCTAssertTrue(m.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS 'اسحب' OR label CONTAINS 'Swipe'"), object: m)
        XCTAssertEqual(XCTWaiter().wait(for: [ready], timeout: 30), .completed)
        m.tap()
        // المحاكي المزدحم يفوّت اللمسة أحيانًا
        sleep(2)
        if m.exists, m.isHittable { m.tap() }
    }

    /// ضغطة طويلة ثم سحب: الجواز ينزل تحت الإقامة ويبقى هناك
    func test1Order() {
        open()
        let pass = app.buttons["card-passport"], res = app.buttons["card-residence"]
        XCTAssertTrue(pass.waitForExistence(timeout: 20))
        sleep(2)
        XCTAssertLessThan(pass.frame.minY, res.frame.minY)
        let a = pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        a.press(forDuration: 0.9)                       // ضغطة طويلة بلا سحب لا تفتح شيئًا
        sleep(1)
        XCTAssertFalse(detail)
        a.press(forDuration: 0.7, thenDragTo: res.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)), withVelocity: .slow, thenHoldForDuration: 1)
        sleep(1)
        XCTAssertGreaterThan(pass.frame.minY, res.frame.minY)
        shot("35-ordered")
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertTrue(app.descendants(matching: .any)["open-mark"].waitForExistence(timeout: 5))
        sleep(4)
        shot("36-no-button")
        pullDown()
        XCTAssertFalse(detail)
        XCTAssertGreaterThan(pass.frame.minY, res.frame.minY)
        app.swipeUp()                                   // والتمرير ما زال يعمل
        app.swipeDown()
        sleep(1)
        XCTAssertTrue(res.isHittable)
    }

    /// التذكرة أسفل الشاشة وحدها، لا فوق الجواز
    func test1Bottom() {
        open("-few")
        let trip = app.buttons["card-ticket"], res = app.buttons["card-residence"], pass = app.buttons["card-passport"]
        XCTAssertTrue(trip.waitForExistence(timeout: 20))
        sleep(2)
        shot("37-bottom")
        XCTAssertGreaterThan(trip.frame.minY, max(res.frame.maxY, pass.frame.maxY))
        XCTAssertLessThanOrEqual(trip.frame.maxY, app.frame.maxY)
        XCTAssertGreaterThan(trip.frame.maxY, app.frame.maxY - 90)
        trip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.descendants(matching: .any)["grabber"].waitForExistence(timeout: 5))
        sleep(1)
        shot("38-bottom-open")
        pullDown(from: 0.1, to: 0.4)                    // من فوق البطاقة، حيث كان الخط
        XCTAssertFalse(detail)
        XCTAssertGreaterThan(trip.frame.minY, pass.frame.maxY)
        // ترتيب الوثائق لا يمس التذكرة
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).press(forDuration: 0.7, thenDragTo: res.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)), withVelocity: .slow, thenHoldForDuration: 1)
        sleep(1)
        XCTAssertGreaterThan(pass.frame.minY, res.frame.minY)
        XCTAssertGreaterThan(trip.frame.minY, pass.frame.maxY)
        shot("39-bottom-ordered")
    }

    func test1Wallet() {
        open()
        let pass = app.buttons["card-passport"]
        XCTAssertTrue(pass.waitForExistence(timeout: 20))
        sleep(2)
        shot("1-wallet")
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        let mark = app.descendants(matching: .any)["open-mark"]
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        usleep(400_000)
        shot("2-shut")
        sleep(3)
        shot("3-asking")
        let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.80)), b = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        a.press(forDuration: 0.05, thenDragTo: b)
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 8))
        sleep(2)
        shot("4-open")
        app.swipeUp()
        sleep(1)
        app.buttons["رمز"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["code"].waitForExistence(timeout: 6))
        sleep(1)
        shot("17-code")
        app.buttons["الرقم"].firstMatch.tap()
        sleep(1)
        shot("18-bars")
        app.buttons["تم"].tap()
        sleep(1)
        for _ in 0..<4 where detail { pullDown(from: 0.3, to: 0.8) }
        XCTAssertFalse(detail)
        XCTAssertTrue(pass.isHittable)
        shot("5-back")
        app.buttons["card-car"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 8))
        sleep(2)
        shot("6-car")
    }

    /// الفيلم: نفس الحركة أبطأ أربع مرات، ثم تُسرَّع بعد التصوير
    func test9Film() {
        open("-slow")
        let pass = app.buttons["card-passport"]
        XCTAssertTrue(pass.waitForExistence(timeout: 20))
        sleep(4)
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        sleep(5)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.80)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        sleep(14)      // بلا أسئلة للتطبيق أثناء الحركة، فهي تقطّع التصوير
        pullDown(from: 0.3, to: 0.8)
        sleep(4)
    }

    func test5Dark() {
        open("-dark")
        let c = app.buttons["card-residence"]
        XCTAssertTrue(c.waitForExistence(timeout: 20))
        sleep(1)
        shot("12-dark")
        c.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        let mark = app.descendants(matching: .any)["open-mark"]
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        sleep(1)
        shot("13-dark-shut")
        unlock()
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 8))
        sleep(2)
        shot("14-dark-open")
        app.buttons["خيارات"].tap()
        app.buttons["تعديل"].tap()
        sleep(2)
        shot("15-dark-edit")
    }

    /// الخروج من التطبيق يقفل الوثيقة المفتوحة
    func test6LocksOnLeave() {
        open()
        let pass = app.buttons["card-passport"]
        XCTAssertTrue(pass.waitForExistence(timeout: 20))
        sleep(1)
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        let mark = app.descendants(matching: .any)["open-mark"]
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        sleep(1)
        unlock()
        let page = app.descendants(matching: .any)["page"]
        XCTAssertTrue(page.waitForExistence(timeout: 8))
        sleep(1)
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        sleep(1)
        XCTAssertFalse(page.exists)
        XCTAssertTrue(pass.isHittable)
        shot("16-relocked")
    }

    func test2Empty() {
        open("-empty")
        XCTAssertTrue(app.buttons["أضف الجواز"].waitForExistence(timeout: 20))
        sleep(1)
        shot("7-empty")
        app.buttons["أضف الجواز"].tap()
        sleep(2)
        shot("8-add")
        app.swipeUp()
        sleep(1)
        shot("9-add-cover")
    }

    func test3Settings() {
        open()
        XCTAssertTrue(app.buttons["المزيد"].waitForExistence(timeout: 20))
        app.buttons["المزيد"].tap()
        app.buttons["الإعدادات"].tap()
        sleep(2)
        app.swipeUp()
        sleep(1)
        shot("10-settings")
        app.buttons["التفضيلات"].firstMatch.tap()
        sleep(1)
        for _ in 0..<5 where !app.switches["ear"].firstMatch.isHittable { app.swipeUp(velocity: .slow); sleep(1) }
        XCTAssertTrue(app.switches["ear"].firstMatch.exists)
        shot("101-settings-guard")
    }

    /// التذكرة: الخريطة، ثم العودة برمزها، ثم الرمز كبيرًا
    func test7Ticket() {
        open()
        let c = app.buttons["card-ticket"]
        XCTAssertTrue(c.waitForExistence(timeout: 20))
        sleep(3)
        shot("20-wallet")
        app.swipeUp()
        sleep(1)
        c.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertTrue(app.buttons["add-boarding"].waitForExistence(timeout: 10))
        sleep(4)
        shot("21-ticket")
        app.buttons["العودة"].tap()
        sleep(4)
        shot("22-return")
        app.buttons["ticket-code"].firstMatch.tap()
        sleep(1)
        shot("23-big")
        app.buttons["ticket-code-big"].firstMatch.tap()
        sleep(1)
        for i in 1...3 {
            app.buttons["ink-\(i)"].tap()
            sleep(2)
            shot("24-ink\(i)")
        }
        app.buttons["ink-0"].tap()
    }

    /// من تطبيق الملفات إلى بطاقة في مكانها: لمسة على الملف، والقارئ يكمل
    func test7Files() {
        open("-empty", "-files")
        XCTAssertTrue(app.buttons["وثيقة أخرى"].waitForExistence(timeout: 20))
        app.buttons["وثيقة أخرى"].tap()
        XCTAssertTrue(app.buttons["add-files"].waitForExistence(timeout: 8))
        sleep(1)
        shot("40-sources")
        app.buttons["add-files"].tap()
        let file = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'مثال حجز'")).firstMatch
        if !file.waitForExistence(timeout: 10) {
            for n in ["Browse", "تصفح", "Recents", "الحديثة"] where app.buttons[n].exists { app.buttons[n].firstMatch.tap(); sleep(2); if file.exists { break } }
            for n in ["On My iPhone", "على الـ iPhone", "خزنة"] where !file.exists { let c = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", n)).firstMatch; if c.exists { c.tap(); sleep(2) } }
        }
        XCTAssertTrue(file.waitForExistence(timeout: 5))
        file.tap()
        XCTAssertTrue(app.buttons["تم"].waitForExistence(timeout: 60))
        sleep(1)
        shot("33-filled")
        app.buttons["تم"].tap()
        XCTAssertTrue(app.buttons["card-ticket"].waitForExistence(timeout: 8))
        sleep(3)
        shot("34-saved")
    }

    /// تعطيه ملفًا وتخرج: القراءة تكمل، والجزيرة تقول النتيجة
    func test7Reading() {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        open("-empty", "-read")
        XCTAssertTrue(app.navigationBars["أقرأ…"].waitForExistence(timeout: 20))
        XCUIDevice.shared.press(.home)
        sleep(2)
        shot("60-reading")
        board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.3)
        sleep(1)
        shot("61-reading-open")
        board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()
        for i in 0..<5 { sleep(4); shot("62-read-\(i)") }
        app.activate()
        XCTAssertTrue(app.buttons["تم"].waitForExistence(timeout: 60))
    }

    /// بريد وهمي برسائل مخترعة: الربط، ثم الحجوزات، ثم بطاقة
    func test8Mail() {
        open("-dark")
        XCTAssertTrue(app.buttons["add"].waitForExistence(timeout: 20))
        app.buttons["add"].tap()
        XCTAssertTrue(app.buttons["add-mail"].waitForExistence(timeout: 8))
        sleep(1)
        shot("41-sources-dark")
        app.buttons["add-mail"].tap()
        sleep(1)
        shot("42-mail-steps")
        app.swipeUp()
        let u = app.textFields["mail-user"], p = app.secureTextFields["mail-pass"]
        XCTAssertTrue(u.waitForExistence(timeout: 5))
        u.tap(); u.typeText("mario.rossi")
        p.tap(); p.typeText("abcdefghijklmnop\n")
        let add = app.buttons["mail-add"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 40))
        sleep(2)
        shot("43-mail-found")
        app.buttons.matching(identifier: "mail-add").element(boundBy: 1).tap()
        sleep(3)
        shot("44-agent")
        XCTAssertTrue(app.buttons["تم"].waitForExistence(timeout: 60))
        sleep(1)
        shot("45-agent-done")
        app.buttons["تم"].tap()
        sleep(2)
        shot("46-wallet-mail")
        XCTAssertEqual(app.buttons.matching(identifier: "card-ticket").count, 2)
    }

    /// رابط: صفحة شركة طيران حديثة، ثم رابط ينزل ملفًا
    func test8Link() throws {
        let l = try NWListener(using: .tcp, on: 8137)
        let page = """
        <html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Your booking</title><style>body{font-family:-apple-system;margin:20px}.r{display:flex;justify-content:space-between;font-size:30px;font-weight:700}.s{color:#667}</style></head><body>
        <h2>Example Air</h2><p class="s">Booking reference</p><p><b>21XXXX</b></p><div class="r"><div>VRN</div><div>TUN</div></div><div class="r"><div>10:20</div><div>12:05</div></div><p>14 February 2027</p><p>Flight BJ 123</p><p>Mr. MARIO ROSSI</p></body></html>
        """
        l.newConnectionHandler = { c in
            c.start(queue: .global())
            c.receive(minimumIncompleteLength: 1, maximumLength: 8192) { _, _, _, _ in
                let b = Data(page.utf8)
                c.send(content: Data("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(b.count)\r\nConnection: close\r\n\r\n".utf8) + b, completion: .contentProcessed { _ in c.cancel() })
            }
        }
        l.start(queue: .global())
        defer { l.cancel() }
        open("-empty")
        XCTAssertTrue(app.buttons["add"].waitForExistence(timeout: 20))
        app.buttons["add"].tap()
        XCTAssertTrue(app.buttons["add-link"].waitForExistence(timeout: 8))
        app.buttons["add-link"].tap()
        let f = app.textFields["link-field"]
        XCTAssertTrue(f.waitForExistence(timeout: 5))
        f.tap()
        f.typeText("http://127.0.0.1:8137/ticket")
        shot("47-link")
        app.buttons["link-go"].tap()
        sleep(1)
        shot("48-link-page")
        XCTAssertTrue(app.buttons["تم"].waitForExistence(timeout: 60))
        sleep(1)
        shot("49-link-done")
        app.buttons["تم"].tap()
        XCTAssertTrue(app.buttons["card-ticket"].waitForExistence(timeout: 8))
    }

    func test8Trip() {
        open()
        let bar = app.buttons["travel-bar"]
        XCTAssertTrue(bar.waitForExistence(timeout: 20))
        sleep(2)
        bar.tap()
        sleep(4)
        shot("25-trip")
        app.swipeUp()
        sleep(1)
        shot("26-trip-docs")
        app.buttons["trip-passport"].tap()
        unlock()
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 12))
        sleep(1)
        shot("27-trip-passport")
    }

    /// يوم السفر: الصفحة، ثم الجزيرة وشاشة القفل. النظام يبدّل البطاقات في وقتها والتطبيق في الخلفية
    func test9Day() {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func island(_ n: String) {
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.3)
            sleep(1)
            shot(n)
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()
            sleep(2)
        }
        func locked(_ n: String) {
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.002)).press(forDuration: 0.05, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.8)))
            sleep(2)
            shot(n)
            XCUIDevice.shared.press(.home)
            sleep(2)
        }
        open("-day-gate")
        let t0 = Date()
        let bar = app.buttons["travel-bar"]
        XCTAssertTrue(bar.waitForExistence(timeout: 20))
        sleep(1)
        shot("50-day-wallet")
        bar.tap()
        XCTAssertTrue(app.descendants(matching: .any)["day-card"].waitForExistence(timeout: 10))
        sleep(2)
        app.swipeUp()
        sleep(1)
        shot("51-day")
        XCUIDevice.shared.press(.home)
        sleep(3)
        shot("52-island")
        island("53-island-open")
        let left = 62 - Date().timeIntervalSince(t0)
        if left > 0 { Thread.sleep(forTimeInterval: left) }
        shot("54-island-gate")
        locked("55-lock")

        open("-day-soon")
        XCTAssertTrue(bar.waitForExistence(timeout: 20))
        sleep(3)
        XCUIDevice.shared.press(.home)
        sleep(2)
        shot("56-before")
        sleep(52)
        shot("57-started")
        island("58-started-open")

        open("-day-air")
        XCTAssertTrue(app.buttons["card-passport"].waitForExistence(timeout: 20))
        sleep(3)
        XCUIDevice.shared.press(.home)
        sleep(2)
        island("59-air")
        app.activate()
    }

    /// لمعة الجواز في ثلاث زوايا: الغلاف في القائمة، ثم صفحة البيانات
    func test1Shine() {
        for (i, a) in ["-0.4,0", "0.02,0", "0.4,0.1"].enumerated() {
            open("-few", "-tilt=" + a)
            let pass = app.buttons["card-passport"]
            XCTAssertTrue(pass.waitForExistence(timeout: 20))
            sleep(1)
            pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()     // وسطه تحت البطاقة التي تليه
            sleep(2)
            shot("7\(1 + i)-shine-cover")
            unlock()
            XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 15))
            sleep(3)
            shot("7\(4 + i)-shine-page")
        }
    }

    /// أشكال البلد تدور وحدها: التونسية على الجواز، والإيطالية على الإقامة
    func test1Shapes() {
        for (i, id) in ["passport", "residence"].enumerated() {
            open("-few", "-moving", "-tilt=0.10,-0.04", i == 1 ? "-dark" : "-light")
            let card = app.buttons["card-" + id]
            XCTAssertTrue(card.waitForExistence(timeout: 20))
            sleep(1)
            card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
            unlock()
            XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 15))
            for k in 0..<3 { sleep(3); shot("\(150 + i * 3 + k)-shapes-\(id)") }
        }
    }
    /// كم صورة في الثانية والقائمة تُمرَّر، ثم الإعدادات، ثم وثيقة مفتوحة
    func test1Smooth() {
        func note(_ s: String) { let p = "/tmp/kz-fps.txt"; try? ((try? String(contentsOfFile: p, encoding: .utf8)) ?? "").appending("# " + s + "\n").write(toFile: p, atomically: false, encoding: .utf8) }
        open("-moving", "-meter", "-sway")
        XCTAssertTrue(app.buttons["card-passport"].waitForExistence(timeout: 30))
        sleep(8)
        note("list still")
        sleep(4)
        note("list scroll")
        for _ in 0..<5 { app.swipeUp(velocity: .fast); app.swipeDown(velocity: .fast) }
        note("open")
        app.buttons["card-passport"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        sleep(3)
        unlock()
        XCTAssertTrue(any("page").waitForExistence(timeout: 20))
        sleep(4)
        note("page scroll")
        for _ in 0..<3 { app.swipeUp(velocity: .fast); app.swipeDown(velocity: .slow) }
        note("end")
    }
    /// تترك التطبيق فلا يظهر في المبدّل غير الشعار، وترجع فينشقّ البابان
    func test1Curtain() {
        open("-few", "-moving", "-slow")
        for k in 0..<5 { shot("\(171 + k)-doors") }
        XCTAssertTrue(app.buttons["card-passport"].waitForExistence(timeout: 20))
        sleep(5)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.998)).press(forDuration: 0.05, thenDragTo: home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)), withVelocity: .slow, thenHoldForDuration: 1.5)
        sleep(1)
        shot("170-switcher")
        // الرجوع بلا بابين
        app.activate()
        for k in 0..<2 { shot("\(176 + k)-back") }
        sleep(2)
        shot("178-inside")
        XCTAssertTrue(app.buttons["card-passport"].isHittable)
    }
    /// علامة الوجه وهي تتحرك: قفل، فوجه، فعلامة النجاح، ثم الخطأ
    func test1Mark() {
        for (i, extra) in [["-light"], ["-dark"], ["-stranger", "-light"]].enumerated() {
            app.launchArguments = ["-demo", "-AppleLanguages", "(ar)", "-AppleLocale", "ar_TN", "-few", "-moving"] + extra
            app.launch()
            let card = app.buttons["card-passport"]
            XCTAssertTrue(card.waitForExistence(timeout: 20))
            sleep(2)
            card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
            for k in 0..<8 { shot("\(180 + i * 8 + k)-mark") }
        }
    }
    /// بطاقة صعود من الشركة: زر محفظة أبل فوق أبواب التذكرة
    func test1WalletDoor() {
        open("-few", "-pass")
        let trip = app.buttons["card-ticket"]
        XCTAssertTrue(trip.waitForExistence(timeout: 20))
        sleep(2)
        trip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let door = app.buttons["door-wallet"]
        XCTAssertTrue(door.waitForExistence(timeout: 15))
        reach(door)
        sleep(1)
        shot("156-wallet-door")
    }

    /// ضبط صورة الجواز: من الوثيقة المفتوحة إلى نسخة إلكترونية، ثم الرجوع إلى الأصل
    func test1Adjust() {
        open("-few", "-photo", "-tilt=0.02,0")
        let pass = app.buttons["card-passport"]
        XCTAssertTrue(pass.waitForExistence(timeout: 20))
        sleep(1)
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        let mark = app.descendants(matching: .any)["open-mark"].firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        sleep(1)
        unlock()
        let go = app.buttons["ضبط"].firstMatch
        XCTAssertTrue(go.waitForExistence(timeout: 20))
        sleep(2)
        shot("77-adjust-before")
        go.tap()
        XCTAssertTrue(app.descendants(matching: .any)["adjust-page"].waitForExistence(timeout: 20))
        sleep(4)
        shot("78-adjust")
        app.buttons["look-1"].tap()
        sleep(2)
        shot("79-adjust-strong")
        let knob = app.sliders["knob-2"], was = knob.value as? String
        knob.coordinate(withNormalizedOffset: CGVector(dx: 0.47, dy: 0.5)).press(forDuration: 0.2, thenDragTo: knob.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        XCTAssertNotEqual(knob.value as? String, was)       // المؤشر يتحرك تحت الإصبع
        sleep(2)
        shot("80-adjust-knob")
        app.buttons["look-0"].tap()
        sleep(1)
        app.navigationBars.buttons["حفظ"].tap()
        XCTAssertTrue(go.waitForExistence(timeout: 20))
        sleep(3)
        shot("81-adjust-after")
        go.tap()
        XCTAssertTrue(app.buttons["look-3"].waitForExistence(timeout: 20))
        sleep(2)
        XCTAssertTrue(app.buttons["look-0"].isSelected)
        XCTAssertFalse(app.navigationBars.buttons["حفظ"].isEnabled)
        app.buttons["look-3"].tap()
        sleep(1)
        app.navigationBars.buttons["حفظ"].tap()
        XCTAssertTrue(go.waitForExistence(timeout: 20))
        sleep(3)
        shot("82-adjust-back")
    }

    /// المطار من فوق: من بطاقة يوم السفر، خطوة خطوة إلى البوابة
    /// السفرة كلها: القطار والطائرة في مكان واحد، ووقت الانطلاق، والمنبه، والطائرة في السماء إلى أن تصل
    func test9Sky() {
        open("-trip")
        XCTAssertTrue(app.buttons["door-sky"].waitForExistence(timeout: 25))
        sleep(4)
        shot("190-first-screen")
        app.buttons["door-sky"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["sky-map"].waitForExistence(timeout: 90))
        sleep(6)
        shot("191-sky-ground")
        app.buttons["إغلاق"].firstMatch.tap()
        XCTAssertTrue(app.buttons["tab-net"].waitForExistence(timeout: 10))
        open("-trip", "-fly")
        XCTAssertTrue(app.buttons["travel-bar"].waitForExistence(timeout: 25))
        app.buttons["travel-bar"].tap()
        let card = app.buttons["sky-card"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        sleep(3)
        shot("193-trip-page")
        card.tap()
        XCTAssertTrue(app.buttons["sky-stop"].waitForExistence(timeout: 90))
        for n in 0..<6 { sleep(n == 0 ? 3 : 7); shot("\(194 + n)-sky-fly") }
        sleep(9)
        shot("200-sky-down")
        app.buttons["sky-stop"].tap()
        app.buttons["إغلاق"].firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 10))
    }

    /// تكتب «قطار» فيجد التذكرة الإيطالية، وفيها مسافران
    func test9Train() {
        open()
        XCTAssertTrue(app.buttons["add"].waitForExistence(timeout: 20))
        app.buttons["add"].tap()
        XCTAssertTrue(app.buttons["add-mail"].waitForExistence(timeout: 8))
        app.buttons["add-mail"].tap()
        sleep(1)
        app.swipeUp()
        let u = app.textFields["mail-user"], p = app.secureTextFields["mail-pass"]
        XCTAssertTrue(u.waitForExistence(timeout: 5))
        u.tap(); u.typeText("mario.rossi")
        p.tap(); p.typeText("abcdefghijklmnop\n")
        let chip = app.buttons["find-tram.fill"]
        XCTAssertTrue(chip.waitForExistence(timeout: 40))
        sleep(4)
        shot("210-mail")
        chip.tap()
        let m = app.staticTexts["Il tuo biglietto"].firstMatch
        XCTAssertTrue(m.waitForExistence(timeout: 20))
        sleep(1)
        shot("211-mail-train")
        m.tap()
        XCTAssertTrue(app.buttons["تم"].waitForExistence(timeout: 60))
        sleep(1)
        shot("212-train-made")
        app.buttons["تم"].tap()
        sleep(2)
        shot("213-train-wallet")
        XCTAssertEqual(app.buttons.matching(identifier: "card-ticket").count, 3)
    }

    /// الختم ينزل على التذكرة، وصفحة محفظة أبل
    func test9Stamp() {
        open("-landed")
        let t = app.buttons["card-ticket"].firstMatch
        XCTAssertTrue(t.waitForExistence(timeout: 25))
        sleep(2)
        t.tap()
        sleep(7)
        shot("203-stamp")
        app.swipeUp()
        sleep(1)
        app.buttons["door-wallet-guide"].tap()
        sleep(2)
        shot("204-wallet-guide")
    }

    /// في المطار قبل المشي إلى البوابة، ثم في الجو: الجزيرة وشاشة القفل
    func test9Island() {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for (i, d) in ["early", "gate", "air"].enumerated() {
            open("-day-" + d)
            XCTAssertTrue(app.buttons["travel-bar"].waitForExistence(timeout: 25) || d == "air")
            sleep(3)
            XCUIDevice.shared.press(.home)
            sleep(3)
            shot("\(205 + i * 3)-island-\(d)")
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.3)
            sleep(1)
            shot("\(206 + i * 3)-island-\(d)-open")
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()
            sleep(1)
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.002)).press(forDuration: 0.05, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.8)))
            sleep(2)
            shot("\(207 + i * 3)-lock-\(d)")
            XCUIDevice.shared.press(.home)
            sleep(2)
        }
        app.activate()
    }

    func test9Map() {
        open("-day-gate")
        let door = app.buttons["door-airport"]
        XCTAssertTrue(door.waitForExistence(timeout: 20))
        sleep(2)
        shot("63-first-screen")
        door.tap()
        let next = app.webViews.buttons["ابدأ"]
        XCTAssertTrue(next.waitForExistence(timeout: 60))
        sleep(3)
        shot("64-map")
        next.tap()
        for (i, n) in ["bag", "stairs", "check", "stamp", "gate"].enumerated() {
            sleep(3)
            shot("\(66 + i)-map-\(n)")
            if i == 2 {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.70)).tap()         // زر «حمام»، والاسم نفسه على علامات الخريطة
                sleep(4)
                shot("71-map-wc")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.194, dy: 0.884)).tap()       // «طريقي» في مكان «التالي»
                sleep(3)
            }
            if i < 4 { app.coordinate(withNormalizedOffset: CGVector(dx: 0.194, dy: 0.884)).tap() }     // مكان «التالي»: السؤال عنه يتعثر والخريطة تشغل المحاكي
        }
        app.buttons["airport-ticket"].tap()
        sleep(2)
        shot("72-map-code")
    }

    /// ستة أشكال للوثيقة العادية: تُختار وتُفتح، كل واحد بطريقته
    func test9Cards() {
        open("-cards", "-moving", "-dark")
        let card = app.buttons["card-other"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 25))
        sleep(6)
        shot("170-cards")
        var hinted = false
        func lift() {
            card.tap()
            let m = app.descendants(matching: .any)["open-mark"].firstMatch
            XCTAssertTrue(m.waitForExistence(timeout: 20))
            sleep(3)
            if !hinted { hinted = true; for i in 0..<5 { shot("169-hint-\(i)") } }
            let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)), b = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42))
            a.press(forDuration: 0.05, thenDragTo: b, withVelocity: 220, thenHoldForDuration: 0.4)
        }
        func shut() {
            app.descendants(matching: .any)["grabber"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)))
            sleep(2)
        }
        lift()
        let door = app.buttons["door-studio"].firstMatch
        XCTAssertTrue(door.waitForExistence(timeout: 20))
        sleep(2)
        shot("171-card-open")
        for i in 1...6 {
            for _ in 0..<4 where !door.isHittable { app.swipeUp(velocity: .slow) }
            door.tap()
            let g = app.buttons["guise-\(i)"].firstMatch
            XCTAssertTrue(g.waitForExistence(timeout: 20))
            g.tap()
            sleep(2)
            shot("172-studio-\(i)")
            if i == 5 {
                app.buttons["paint-1"].firstMatch.tap()
                app.buttons["mark-briefcase.fill"].firstMatch.tap()
                sleep(1)
                shot("173-studio-paint")
                app.buttons["paint-auto"].firstMatch.tap()
                app.buttons["mark-atom"].firstMatch.tap()
            }
            app.buttons["تم"].firstMatch.tap()
            sleep(2)
            for _ in 0..<2 { app.swipeDown(velocity: .slow) }
            if !card.isHittable { shut() }
            XCTAssertTrue(card.waitForExistence(timeout: 10))
            sleep(1)
            if i == 2 || i == 4 { shot("174-stack-\(i)") }
            lift()
            XCTAssertTrue(door.waitForExistence(timeout: 20))
            sleep(1)
        }
        shot("175-card-page")
    }

    /// شهادة أسهم: غلافها، وختمها، وما قرأناه منها، وتعديله
    func test9Share() {
        open("-cards", "-moving", "-dark", "-sway")
        let card = app.buttons.matching(NSPredicate(format: "identifier == 'card-certificate' AND label CONTAINS 'ملكية'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 40))
        sleep(2)
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        XCTAssertTrue(app.descendants(matching: .any)["open-mark"].firstMatch.waitForExistence(timeout: 20))
        sleep(3)
        shot("176-share-cover")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)), withVelocity: 220, thenHoldForDuration: 0.4)
        XCTAssertTrue(app.buttons["door-studio"].firstMatch.waitForExistence(timeout: 20))
        sleep(3)
        shot("177-share-open")
        app.swipeUp(velocity: .slow)
        sleep(1)
        shot("178-share-facts")
        app.swipeDown(velocity: .fast)
        app.buttons["خيارات"].firstMatch.tap()
        app.buttons["تعديل"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["تعديل"].waitForExistence(timeout: 20))
        for _ in 0..<4 where !app.buttons["fact-add"].firstMatch.isHittable { app.swipeUp(velocity: .slow) }
        sleep(1)
        shot("179-share-edit")
        app.buttons["إلغاء"].firstMatch.tap()
        sleep(1)
        let door = app.buttons["door-studio"].firstMatch
        for _ in 0..<4 where !door.isHittable { app.swipeUp(velocity: .slow) }
        door.tap()
        let photo = app.buttons["guise-8"].firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 20))
        sleep(1)
        shot("180-share-studio")
        photo.tap()
        sleep(2)
        shot("181-share-photo")
    }

    /// قائمة التجديد تحت الصلاحية، والأوراق وما تُربط به
    func test9Papers() {
        func see(_ id: String, _ name: String, _ wait: String) {
            open("-papers", "-moving", "-dark")
            let card = app.buttons["card-" + id].firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 40))
            sleep(2)
            card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
            XCTAssertTrue(app.descendants(matching: .any)[wait].firstMatch.waitForExistence(timeout: 25), id)
            sleep(3)
            shot(name)
        }
        see("residence", "201-renewal", "renewal-head")
        app.swipeUp(velocity: .slow)
        sleep(1)
        shot("202-renewal-list")
        let need = app.descendants(matching: .any)["need-استمارة الطلب"].firstMatch
        XCTAssertTrue(need.exists)
        need.tap()
        sleep(2)
        shot("203-renewal-tick")
        see("car", "204-car", "bonds")
        app.swipeUp(velocity: .slow)
        sleep(2)
        shot("205-car-bonds")
        see("other", "206-other", "bonds")
        app.swipeUp(velocity: .slow)
        sleep(2)
        shot("207-other-bonds")
        see("contract", "208-rent", "bonds")
        app.swipeUp(velocity: .slow)
        sleep(4)
        shot("209-rent-bonds")
        app.swipeDown(velocity: .fast)
        app.buttons["share"].firstMatch.tap()
        sleep(2)
        shot("210-share")
    }

    /// شهادة الخبرة وغلاف البرمجة، والشاشة الكاملة، والمشاركة: لمن، وما يُغطى، والمشفّرة
    func test9Sealed() {
        func any(_ s: String) -> XCUIElement { app.descendants(matching: .any)[s].firstMatch }
        open("-career", "-code", "-moving", "-dark")
        XCTAssertTrue(app.buttons["card-certificate"].firstMatch.waitForExistence(timeout: 40))
        sleep(2)
        shot("220-code-cover")
        app.buttons["card-certificate"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        XCTAssertTrue(any("page").waitForExistence(timeout: 25))
        sleep(3)
        app.swipeUp(velocity: .slow)
        sleep(4)
        shot("221-code-banner")
        app.swipeUp(velocity: .slow)
        sleep(2)
        shot("222-career")
        // لمسة على الصفحة: الشاشة الكاملة، والخروج بضغطة طويلة وبصمة
        open("-home", "-watched", "-moving", "-dark")
        XCTAssertTrue(app.buttons["card-passport"].firstMatch.waitForExistence(timeout: 40))
        sleep(2)
        app.buttons["card-passport"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        unlock()
        XCTAssertTrue(app.buttons["trust"].firstMatch.waitForExistence(timeout: 20))
        app.buttons["trust"].firstMatch.tap()
        sleep(2)
        any("page").tap()
        XCTAssertTrue(any("hand-exit").waitForExistence(timeout: 10))
        sleep(4)
        shot("223-full")
        any("hand-exit").press(forDuration: 1.4)
        sleep(3)
        XCTAssertFalse(any("hand-exit").exists)
        // المشاركة
        open("-home", "-secrets", "-dark")
        XCTAssertTrue(app.buttons["card-passport"].firstMatch.waitForExistence(timeout: 40))
        sleep(2)
        app.buttons["card-passport"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        unlock()
        for _ in 0..<5 where !app.buttons["share"].firstMatch.isHittable { app.swipeUp(velocity: .slow) }
        app.buttons["share"].firstMatch.tap()
        XCTAssertTrue(any("party-hotel").waitForExistence(timeout: 10))
        sleep(1)
        shot("224-share-who")
        any("party-hotel").tap()
        // المشاركة مقفلة حتى نعرف ما يجب تغطيته
        _ = any("hide-strip").waitForExistence(timeout: 150)
        XCTAssertTrue(any("hide-strip").exists)
        XCTAssertTrue(any("share-go").isEnabled)
        sleep(1)
        shot("225-share-hotel")
        any("party-friend").tap()
        sleep(1)
        shot("225-share-friend")
        any("party-hotel").tap()
        sleep(1)
        app.swipeUp(velocity: .slow)
        sleep(1)
        app.segmentedControls.buttons["مشفّرة"].firstMatch.tap()
        sleep(1)
        shot("226-share-sealed")
        any("share-go").tap()
        XCTAssertTrue(any("sealed-code").waitForExistence(timeout: 20))
        sleep(1)
        shot("227-code")
        // وعلى الهاتف الآخر
        open("-home", "-sealed", "-dark")
        let field = app.textFields["sealed-field"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 40))
        sleep(1)
        shot("228-sealed")
        field.tap()
        field.typeText("1234123412341234")
        sleep(1)
        shot("228-sealed-typed")
        XCTAssertTrue(any("hand-page").waitForExistence(timeout: 20))
        sleep(2)
        shot("229-sealed-open")
        any("hand-exit").press(forDuration: 1.4)
        sleep(2)
        XCTAssertFalse(any("hand-exit").exists)
    }

    /// هاتف يصوّر الشاشة: الضباب فوق الوثيقة وحدها. ومن لكل شخص، وضاع جوازي، ولقطة الشاشة
    func test9Guard() {
        func pass() -> XCUIElement { app.buttons["card-passport"].firstMatch }
        open("-home", "-watched", "-moving", "-dark")
        XCTAssertTrue(pass().waitForExistence(timeout: 40))
        sleep(2)
        shot("211-folk")
        app.buttons["ليلى"].firstMatch.tap()
        sleep(1)
        XCTAssertFalse(pass().exists)
        shot("212-folk-one")
        app.buttons["الكل"].firstMatch.tap()
        sleep(1)
        pass().coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        unlock()
        let trust = app.buttons["trust"].firstMatch
        XCTAssertTrue(trust.waitForExistence(timeout: 12))
        sleep(1)
        XCTAssertFalse(app.staticTexts["سليم المثال"].exists)      // الاسم والرقم تحت الضباب لا يُقرآن
        shot("213-fog")
        trust.tap()
        sleep(1)
        XCTAssertFalse(trust.exists)
        shot("214-clear")
        // عين الحارس فوق الوثيقة، ولمسها يفتح السجل: فيه المرة التي غطّى فيها وأنك سمحت
        let mark = app.buttons["guard-mark"].firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 8))
        mark.tap()
        XCTAssertTrue(any("guard-page").waitForExistence(timeout: 10))
        sleep(1)
        XCTAssertTrue(app.staticTexts["هاتف موجّه إلى شاشتك"].firstMatch.exists)
        shot("215-guard-page")
        app.buttons["ليس صحيحًا"].firstMatch.tap()
        sleep(1)
        XCTAssertFalse(app.buttons["ليس صحيحًا"].firstMatch.exists)
        app.buttons["تم"].firstMatch.tap()
        sleep(1)
        let lost = app.buttons["door-lost"].firstMatch
        for _ in 0..<4 where !lost.isHittable { app.swipeUp(velocity: .slow) }
        lost.tap()
        sleep(3)
        shot("215-lost")
        // شخص ينظر معك
        open("-home", "-peek", "-moving", "-dark")
        XCTAssertTrue(pass().waitForExistence(timeout: 40))
        sleep(2)
        pass().coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        unlock()
        XCTAssertTrue(trust.waitForExistence(timeout: 15))
        sleep(1)
        shot("218-peek")
        // ما يخرج في لقطة الشاشة
        open("-home", "-guard", "-dark")
        XCTAssertTrue(pass().waitForExistence(timeout: 40))
        sleep(2)
        pass().coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        unlock()
        XCTAssertTrue(app.descendants(matching: .any)["grabber"].waitForExistence(timeout: 10))
        sleep(4)
        shot("216-shot")
        app.buttons["معاينة"].firstMatch.tap()
        sleep(2)
        shot("217-viewer")
    }

    /// الجواز المفتوح دفتر: فوق صفحته ظهر الغلاف «نسخة رقمية»، لا فراغ
    func test9Leaf() {
        for (n, more) in [("264-leaf", ["-guard"]), ("265-leaf-light", [])] {
            open(contentsOf: ["-few"] + more + (more.isEmpty ? [] : ["-dark"]))
            let pass = app.buttons["card-passport"].firstMatch
            XCTAssertTrue(pass.waitForExistence(timeout: 40))
            sleep(1)
            pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
            unlock()
            XCTAssertTrue(app.descendants(matching: .any)["grabber"].waitForExistence(timeout: 15))
            sleep(3)
            shot(n)
            XCTAssertGreaterThan(paper(), 0.4, "ظهر الغلاف غير ظاهر")
        }
    }
    private func open(contentsOf l: [String]) { app.launchArguments = ["-demo", "-AppleLanguages", "(ar)", "-AppleLocale", "ar_TN"] + l; app.launch() }
    /// كم من ربع الشاشة الأعلى لونه ورق الجواز، لا أبيض خالص ولا أسود
    private func paper() -> Double {
        guard let i = XCUIScreen.main.screenshot().image.cgImage else { return 0 }
        let w = 60, h = 130
        var b = [UInt8](repeating: 0, count: w * h * 4)
        guard let c = CGContext(data: &b, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
        var hit = 0, all = 0
        for y in 18..<36 { for x in 8..<52 {
            let k = (y * w + x) * 4
            all += 1
            if b[k] > 60, !(b[k] > 251 && b[k + 1] > 251 && b[k + 2] > 251) { hit += 1 }
        } }
        return Double(hit) / Double(all)
    }

    /// بطاقة المواصلات: تُضاف برقمها، ويصل القطار وتنفتح أبوابه، وتُربط بشريحتها، ويفتحها رابط الاختصارات
    func test9Transit() {
        open("-moving", "-dark", "-chip")
        XCTAssertTrue(app.buttons["add"].waitForExistence(timeout: 40))
        sleep(2)
        app.buttons["add"].tap()
        let row = app.buttons["add-transit"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        sleep(1)
        shot("280-ride-add")
        row.tap()
        let number = app.textFields["الرقم"]
        XCTAssertTrue(number.waitForExistence(timeout: 10))
        number.tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 8) { number.tap(); sleep(2) }
        number.typeText("0000 0000 0000")
        shot("281-ride-form")
        app.buttons["حفظ"].tap()
        let card = app.buttons["card-transit"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        sleep(3)
        app.swipeUp()
        app.swipeUp()
        sleep(1)
        card.tap()
        let link = app.buttons["ride-chip"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 15))
        sleep(2)
        shot("282-ride-open")
        link.tap()
        sleep(3)
        shot("283-ride-linked")
        app.swipeUp()
        sleep(1)
        shot("284-ride-rules")
        app.swipeDown()
        sleep(1)
        app.buttons["ride-guide"].firstMatch.tap()
        XCTAssertTrue(app.buttons["guide-open"].waitForExistence(timeout: 10))
        sleep(2)
        shot("285-ride-guide")
        app.swipeUp()
        sleep(1)
        shot("286-ride-guide-more")
        app.navigationBars.buttons["تم"].firstMatch.tap()
        sleep(1)
        pullDown()
        sleep(2)
        app.swipeDown()
        app.swipeDown()
        sleep(1)
        app.buttons["more"].firstMatch.tap()
        XCTAssertTrue(app.buttons["near"].waitForExistence(timeout: 5))
        app.buttons["near"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["ride"].firstMatch.waitForExistence(timeout: 15))
        // وما يفعله تطبيق الاختصارات
        open("-moving", "-dark", "-transit")
        XCTAssertTrue(app.buttons["card-transit"].firstMatch.waitForExistence(timeout: 40))
        sleep(2)
        shot("287-ride-home")
        app.open(URL(string: "khazna://transit")!)
        XCTAssertTrue(app.descendants(matching: .any)["ride"].firstMatch.waitForExistence(timeout: 20))
        sleep(2)
        shot("288-ride-shortcut")
    }

    /// بطاقة المواصلات في آخر القائمة: أغلفتها الأربعة، وما تحت كل واحد وهو مقفل، ثم تبادلها وحدها
    /// خريطة الحافلات والقطارات: من مربعها في أول شاشة، ومن بطاقة المواصلات
    func test9Net() {
        let door = app.buttons["tab-net"].firstMatch
        for (i, s) in ["over.me.real.storm@14:02:20", "rail.side.real@14:52:20", "bus.side.real@14:03:30"].enumerated() {
            open("-trip", "-dark", "-net", s)
            if i == 0 { sleep(40) } // أول تشغيل على جهاز التجارب بطيء
            XCTAssertTrue(door.waitForExistence(timeout: 40))
            sleep(3)
            if i == 0 { shot("300-net-home") }
            for _ in 0..<5 where !app.webViews.firstMatch.exists { press(door); _ = app.webViews.firstMatch.waitForExistence(timeout: 9) }
            XCTAssertTrue(app.webViews.firstMatch.exists)
            if i == 0 { for k in 0..<4 { sleep(k == 0 ? 0 : 4); shot("302-net-open\(k)") } }
            sleep(i == 0 ? 30 : 44)
            shot("31\(i)-net-" + s.prefix(while: { $0 != "@" }))
            sleep(4)
            shot("32\(i)-net-" + s.prefix(while: { $0 != "@" }))
        }
        // الأشكال السبعة: من لوحة الطبقات، وصورة لكل واحد وهو ملبوس، واللوحة نفسها
        let web = app.webViews.firstMatch
        for (i, g) in ["الشمع", "الكنوز", "النقطة الحية", "الورق المقصوص", "لوحة المحطة", "الجليد"].enumerated() {
            if !web.buttons[g].firstMatch.isHittable { web.buttons["شكل الخريطة"].firstMatch.tap(); sleep(3) }
            if !web.buttons[g].firstMatch.isHittable, let near = ["النقطة الحية", "الكنوز", "الشمع", "الورق المقصوص"].map({ web.buttons[$0].firstMatch }).first(where: { $0.exists && $0.isHittable }) { near.swipeRight(); sleep(2) }
            guard web.buttons[g].firstMatch.exists else { XCTFail(g); continue }
            web.buttons[g].firstMatch.tap()
            sleep(3)
            if i % 3 == 0 { shot("35\(i)-net-panel") }
            web.buttons["شكل الخريطة"].firstMatch.tap()
            sleep(3)
            shot("36\(i)-net-look")
        }
        // كما يفتحها هو: بلا مشهد، ثم إغلاق، ثم مرة ثانية
        open("-trip", "-dark")
        XCTAssertTrue(door.waitForExistence(timeout: 40))
        sleep(3)
        for _ in 0..<5 where !app.webViews.firstMatch.exists { press(door); _ = app.webViews.firstMatch.waitForExistence(timeout: 9) }
        sleep(45)
        shot("329-net-plain")
        // اللوحة السفلية تُسحب إلى أعلى فيظهر كل ما على الطريق، والطقس من زره
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.93)), to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.05, thenDragTo: to)
        sleep(4)
        shot("3291-net-now")
        to.press(forDuration: 0.05, thenDragTo: from)
        sleep(3)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.87, dy: 0.096)).tap()
        sleep(5)
        shot("3292-net-weather")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.87, dy: 0.096)).tap()
        sleep(3)
        // المحفظة من خانتها، والخريطة تُغلق
        press(app.buttons["tab-wallet"])
        sleep(2)
        XCTAssertFalse(app.webViews.firstMatch.exists)
        shot("330-net-back")
        press(door)
        for k in 0..<3 { sleep(k == 0 ? 2 : 5); shot("33\(k + 1)-net-again") }
        // الغلاف نفسه
        open("-door")
        sleep(4)
        shot("340-cover")
    }

    /// الخانتان في كل هاتف، حتى الفارغ. واحدة تفتح فتُغلق الأخرى
    func test9Tabs() {
        open("-empty")
        let net = app.buttons["tab-net"], wallet = app.buttons["tab-wallet"], web = app.webViews.firstMatch
        XCTAssertTrue(net.waitForExistence(timeout: 60))
        sleep(6)
        shot("400-empty")
        press(net)
        for k in 0..<7 { shot("401-in\(k)"); usleep(200_000) }
        XCTAssertTrue(web.waitForExistence(timeout: 30))
        sleep(55)
        shot("402-net")
        XCTAssertFalse(app.buttons["add"].exists)
        press(wallet)
        for k in 0..<3 { shot("403-out\(k)"); usleep(150_000) }
        sleep(2)
        shot("404-back")
        XCTAssertFalse(web.exists)
        XCTAssertTrue(app.buttons["add"].exists)
        // وبالسحب: العدسة تتبع الإصبع
        let a = wallet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)), b = net.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        a.press(forDuration: 0.05, thenDragTo: b, withVelocity: .slow, thenHoldForDuration: 0.4)
        XCTAssertTrue(web.waitForExistence(timeout: 30))
        press(wallet)
        sleep(3)
        XCTAssertFalse(web.exists)
        shot("405-dragged")
    }

    /// كل جواز بغلاف بلده
    func test9Passes() {
        let net = app.buttons["tab-net"]
        for (i, l) in ["SA,IT,JP,BR", "DZ,FR,MA,CA,TN", "AE,DE,EG,GB,EG"].enumerated() {
            open("-nations", "-pass=" + l, i == 1 ? "-dark" : "-light")
            XCTAssertTrue(app.buttons["card-passport"].firstMatch.waitForExistence(timeout: 40))
            sleep(3)
            shot("41\(i)-passes")
        }
        app.buttons["card-passport"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        sleep(3)
        shot("414-open")
        XCTAssertFalse(net.isHittable)
        // ووثائق كثيرة وتذكرة: الشريط لا يغطي آخرها
        open("-trip", "-dark")
        XCTAssertTrue(net.waitForExistence(timeout: 40))
        sleep(3)
        shot("420-trip")
        app.swipeUp()
        sleep(1)
        shot("421-trip-end")
    }

    func test9Station() {
        let tram = app.buttons["card-transit"].firstMatch
        for k in 0..<5 {
            let n = "\(290 + k)", light = k == 4
            open(contentsOf: ["-moving", "-dressed", "-look\(k % 4)"] + (light ? [] : ["-dark"]))
            XCTAssertTrue(tram.waitForExistence(timeout: 40))
            sleep(3)
            if k == 0 {
                // في أعلى القائمة لا أثر لها
                shot(n + "-ride-top")
                XCTAssertGreaterThan(tram.frame.maxY, app.frame.height)
            }
            app.swipeUp()
            app.swipeUp()
            sleep(2)
            XCTAssertLessThan(tram.frame.maxY, app.frame.height)
            let was = tram.frame
            shot(n + "-ride-end")
            tram.tap()
            XCTAssertTrue(app.descendants(matching: .any)["open-mark"].firstMatch.waitForExistence(timeout: 10))
            shot(n + "-ride-look")
            shot(n + "-ride-go")
            XCTAssertTrue(app.descendants(matching: .any)["ride"].firstMatch.waitForExistence(timeout: 20))
            sleep(2)
            shot(n + "-ride-open")
            pullDown()
            sleep(2)
            XCTAssertFalse(detail)
            XCTAssertEqual(tram.frame.minY, was.minY, accuracy: 1)
        }
        open("-moving", "-dressed", "-dark")
        XCTAssertTrue(tram.waitForExistence(timeout: 40))
        sleep(2)
        app.swipeUp()
        app.swipeUp()
        var seen = Set<String>()
        for i in 0..<26 {
            seen.insert(tram.value as? String ?? "")
            if i % 6 == 0 { shot("296-ride-turn-\(i / 6)") }
            sleep(1)
        }
        XCTAssertGreaterThanOrEqual(seen.count, 3, "\(seen)")
    }

    /// ما تلمسه هو ما ينفتح: آخر ما يظهر من الجواز، فوق البطاقة التي أمامه بقليل. وترجع البطاقة إلى مكانها بالضبط
    func test9Aim() {
        for (n, up) in [("270", 5.0), ("272", 40.0)] {
            open("-moving", "-dark")
            let pass = app.buttons["card-passport"].firstMatch, next = app.buttons["card-residence"].firstMatch
            XCTAssertTrue(pass.waitForExistence(timeout: 40))
            sleep(3)
            let was = pass.frame, edge = next.frame.minY
            shot(n + "-aim-before")
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: was.midX, dy: edge - up)).tap()
            let m = app.descendants(matching: .any)["open-mark"].firstMatch
            XCTAssertTrue(m.waitForExistence(timeout: 10))
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS 'الجواز'"), object: m)
            XCTAssertEqual(XCTWaiter().wait(for: [ready], timeout: 20), .completed, "انفتحت جارتها: \(m.label)")
            sleep(1)
            pullDown()
            sleep(2)
            XCTAssertFalse(detail)
            XCTAssertEqual(pass.frame.minY, was.minY, accuracy: 0.6)
            shot(n + "-aim-after")
        }
    }

    /// اللمس على الكومة: تلعب بها بإصبعك فلا تنفتح، وترفعها وتنقلها، ولمسة قصيرة تفتحها
    func test9Touch() {
        open("-moving", "-dark")
        let ids = app.buttons["card-residence"].firstMatch
        XCTAssertTrue(ids.waitForExistence(timeout: 40))
        sleep(2)
        app.swipeUp(velocity: .slow)
        sleep(1)
        let all = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'card-'"))
        func at(_ e: XCUIElement, _ x: Double, _ y: Double = 0.10) -> XCUICoordinate { e.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        shot("260-touch-before")
        // يمينًا ويسارًا على البطاقة نفسها
        at(ids, 0.25).press(forDuration: 0.06, thenDragTo: at(ids, 0.85), withVelocity: .slow, thenHoldForDuration: 0.05)
        sleep(2)
        XCTAssertFalse(app.descendants(matching: .any)["page"].firstMatch.exists)
        shot("261-touch-played")
        // ضغطة ثم رفع بلا نقل
        at(ids, 0.5).press(forDuration: 1.6)
        sleep(2)
        // ضغطة ثم نقل إلى أسفل
        let y = ids.frame.minY
        at(ids, 0.5).press(forDuration: 0.9, thenDragTo: at(ids, 0.62, 0.85), withVelocity: .slow, thenHoldForDuration: 0.9)
        sleep(2)
        shot("262-touch-moved")
        XCTAssertGreaterThan(ids.frame.minY, y + 40)
        XCTAssertGreaterThan(all.count, 3)
        // ولمسة قصيرة تفتح
        at(ids, 0.5).tap()
        sleep(3)
        shot("263-touch-open")
        XCTAssertFalse(app.buttons["settings"].firstMatch.isHittable && ids.isHittable)
    }

    /// أشكال تذكرة الطائرة الستة: على البطاقة، ومفتوحة، ثم الاختيار بينها
    func test9Air() {
        for n in 1...6 {
            open("-air=\(n)", "-few", "-moving")
            let door = app.buttons["card-ticket"].firstMatch
            XCTAssertTrue(door.waitForExistence(timeout: 40))
            app.swipeUp()
            sleep(2)
            shot("23\(n)-air-card")
            app.swipeDown()
            sleep(1)
            door.tap()
            XCTAssertTrue(app.buttons["look-air-\(n)"].waitForExistence(timeout: 25))
            if n == 5 { shot("235-air-moving") }
            sleep(4)
            shot("24\(n)-air")
            if n == 6 {
                for _ in 0..<3 where !app.buttons["look-air-5"].isHittable { app.swipeUp(velocity: .slow) }
                sleep(1)
                shot("247-air-choose")
                app.buttons["look-air-5"].tap()
                sleep(1)
                XCTAssertTrue(app.buttons["look-air-5"].isSelected)
                app.buttons["look-air-5"].swipeRight()
                sleep(1)
                shot("248-air-choose")
            }
        }
        for n in 32...34 {
            open("-career", "-code", "-guise=\(n)", "-moving")
            XCTAssertTrue(app.buttons["card-certificate"].firstMatch.waitForExistence(timeout: 40))
            sleep(2)
            shot("25\(n - 32)-feast")
        }
        for t in ["0.10,-0.04", "0.35,0.10"] {
            open("-home", "-moving", "-tilt=" + t)
            XCTAssertTrue(app.buttons["card-passport"].firstMatch.waitForExistence(timeout: 40))
            sleep(1)
            app.buttons["card-passport"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
            sleep(3)
            shot(t.hasPrefix("0.10") ? "255-gold-a" : "256-gold-b")
        }
    }

    /// تذكرة القطار بأشكالها الثلاثة، والبطاقتان في أول شاشة، ومن معك في الرحلة
    func test9Rail() {
        open("-trip")
        XCTAssertTrue(app.buttons["tab-net"].waitForExistence(timeout: 25))
        sleep(3)
        app.swipeUp()
        sleep(1)
        shot("160-rail-cards")
        app.swipeDown()
        app.buttons["travel-bar"].tap()
        let train = app.buttons["القطار"].firstMatch, plane = app.buttons["الذهاب"].firstMatch
        XCTAssertTrue(plane.waitForExistence(timeout: 20))
        XCTAssertTrue(plane.isSelected)                 // لمست رحلة الطائرة، فتفتح على الطائرة
        sleep(1)
        shot("159-plane-first")
        train.tap()
        XCTAssertTrue(app.buttons["look-rail-0"].waitForExistence(timeout: 20))
        sleep(4)
        shot("161-rail-peaks")
        app.buttons["look-rail-1"].tap()
        sleep(1)
        shot("162-rail-flip")
        sleep(3)
        shot("163-rail-board")
        app.buttons["look-rail-2"].tap()
        sleep(4)
        shot("164-rail-track")
        let mate = app.buttons["trip-mate"]
        for _ in 0..<6 where !mate.isHittable { app.swipeUp(velocity: .slow) }
        shot("165-rail-mates")
        mate.tap()
        XCTAssertTrue(app.buttons["door-mate"].waitForExistence(timeout: 25))
        sleep(2)
        XCTAssertTrue(app.buttons["look-rail-0"].isSelected)      // بدّلت تذكرتك وحدها، وتذكرتها كما هي
        app.buttons["ink-3"].tap()
        sleep(1)
        shot("166-rail-hers")
        open("-trip")
        XCTAssertTrue(app.buttons["tab-net"].waitForExistence(timeout: 25))
        sleep(2)
        app.swipeUp()
        sleep(1)
        shot("167-rail-cards")
        app.swipeDown()
        app.buttons["travel-bar"].tap()
        let there = app.buttons["الذهاب"].firstMatch
        XCTAssertTrue(there.waitForExistence(timeout: 25))
        XCTAssertTrue(there.isSelected)
        shot("168-plane-card")
    }

    /// اللمعة على بطاقة الإقامة والعقد، غلافًا وصفحة
    func test2ShineAll() {
        for (i, a) in ["-0.35,0", "0.12,-0.04"].enumerated() {
            open("-tilt=" + a)
            let res = app.buttons["card-residence"]
            XCTAssertTrue(res.waitForExistence(timeout: 20))
            sleep(2)
            shot("8\(3 + i)-shine-wallet")
            res.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
            sleep(2)
            shot("8\(5 + i)-shine-residence")
            unlock()
            XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 15))
            sleep(3)
            shot("8\(7 + i)-shine-residence-page")
        }
    }

    /// قائمة السفر من التذكرة، وملف تجديد الجواز
    func test2Packing() {
        open("-few")
        let trip = app.buttons["card-ticket"]
        XCTAssertTrue(trip.waitForExistence(timeout: 20))
        sleep(2)
        trip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let bag = app.buttons["door-bag"]
        XCTAssertTrue(bag.waitForExistence(timeout: 15))
        for _ in 0..<3 where !bag.isHittable { app.swipeUp(velocity: .slow) }
        sleep(1)
        bag.tap()
        XCTAssertTrue(app.buttons["شاحن الهاتف"].waitForExistence(timeout: 8))
        app.buttons["شاحن الهاتف"].tap()
        sleep(1)
        XCTAssertEqual(app.buttons["شاحن الهاتف"].value as? String, "جاهز")
        shot("89-packing")
        app.buttons["تم"].firstMatch.tap()
        sleep(1)
        app.buttons["door-trip"].tap()
        XCTAssertTrue(app.buttons["suitcase"].waitForExistence(timeout: 8))
        for _ in 0..<3 where !app.buttons["suitcase"].isHittable { app.swipeUp(velocity: .slow) }
        sleep(1)
        shot("90-trip-bag")
        app.terminate()
        open("-few")
        let pass = app.buttons["card-passport"]
        XCTAssertTrue(pass.waitForExistence(timeout: 20))
        sleep(1)
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        let mark = app.descendants(matching: .any)["open-mark"].firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        sleep(1)
        unlock()
        let head = app.buttons["renewal-head"], door = app.buttons["door-renewal"]
        XCTAssertTrue(head.waitForExistence(timeout: 15))
        if !door.exists { for _ in 0..<3 where !head.isHittable { app.swipeUp(velocity: .slow) }; head.tap(); sleep(1) }
        for _ in 0..<3 where !door.isHittable { app.swipeUp(velocity: .slow) }
        sleep(1)
        door.tap()
        sleep(2)
        shot("91-renewal-passport")
    }

    /// البحث يفتح الوثيقة على الكلمة. والأداة بكل مقاساتها في الإعدادات
    func test2FindAndWidgets() {
        open("-find")
        XCTAssertTrue(app.buttons["card-residence"].waitForExistence(timeout: 20))
        sleep(6)
        app.buttons["بحث"].tap()
        let hit = app.buttons["hit"].firstMatch
        XCTAssertTrue(hit.waitForExistence(timeout: 10))
        sleep(1)
        shot("92-search-lit")
        hit.tap()
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 15))
        sleep(4)
        shot("93-search-page")
        app.terminate()
        open("-few")
        XCTAssertTrue(app.buttons["المزيد"].waitForExistence(timeout: 20))
        app.buttons["المزيد"].tap()
        app.buttons["الإعدادات"].tap()
        any("tile-widget").tap()
        XCTAssertTrue(any("widget-preview").waitForExistence(timeout: 6))
        sleep(1)
        shot("94-widget-medium")
        app.swipeUp()
        sleep(1)
        shot("95-widget-lock")
    }

    private func any(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
    private func settings() {
        XCTAssertTrue(app.buttons["المزيد"].waitForExistence(timeout: 20))
        sleep(1)
        app.buttons["المزيد"].tap()
        app.buttons["الإعدادات"].tap()
        sleep(2)
    }
    /// ينزل في القائمة حتى يظهر الصف كاملًا
    private func reach(_ e: XCUIElement) {
        for _ in 0..<14 where !(e.exists && e.frame.height > 1 && e.frame.minY > 60 && e.frame.maxY < app.frame.maxY - 30 && e.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(e.isHittable)
    }

    /// وضع التسليم: الوثيقة وحدها، ثم الخروج من التطبيق يخفيها، والرجوع بضغطة طويلة وبصمة
    func test1Hand() {
        open("-few")
        let pass = app.buttons["card-passport"]
        XCTAssertTrue(pass.waitForExistence(timeout: 20))
        sleep(1)
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        unlock()
        XCTAssertTrue(any("page").waitForExistence(timeout: 15))
        sleep(3)
        shot("106-e-passport")
        reach(any("door-hand"))
        shot("107-hand-door")
        any("door-hand").tap()
        XCTAssertTrue(any("hand-page").waitForExistence(timeout: 8))
        sleep(2)
        shot("108-hand")
        app.buttons["تدوير"].tap()
        sleep(1)
        shot("109-hand-turned")
        any("hand-page").doubleTap()
        sleep(1)
        shot("110-hand-zoom")
        any("hand-exit").tap()                  // لمسة عابرة لا تُخرج أحدًا
        sleep(2)
        XCTAssertTrue(any("hand-page").exists)
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        XCTAssertTrue(any("hand-shut").waitForExistence(timeout: 8))
        XCTAssertFalse(any("hand-page").exists)
        XCTAssertFalse(pass.exists && pass.isHittable)
        sleep(1)
        shot("111-hand-shut")
        any("hand-exit").press(forDuration: 1.4)
        sleep(3)
        XCTAssertFalse(any("hand-exit").exists)
        XCTAssertTrue(pass.isHittable)
        shot("112-hand-back")
    }

    /// أُغلق التطبيق وهو في يد غيرك: يفتح مقفلًا، والاختصار لا يتجاوز القفل
    func test1Handed() {
        open("-few", "-handed")
        XCTAssertTrue(any("hand-shut").waitForExistence(timeout: 20))
        sleep(1)
        app.open(URL(string: "khazna://passport")!)
        sleep(3)
        XCTAssertTrue(any("hand-shut").exists)
        XCTAssertFalse(any("open-mark").exists)
        any("hand-exit").press(forDuration: 1.4)
        XCTAssertTrue(any("open-mark").waitForExistence(timeout: 10))       // خرجت أنت، فيكمل ما طلبته
    }

    /// النسخ التلقائي: كلمتا سر، ثم مجلد، ثم نسخة وصلت
    func test3Copy() {
        open("-few")
        settings()
        shot("114-settings-top")
        any("part-copies").tap()
        reach(any("auto-copy"))
        shot("115-settings-copy")
        any("auto-copy").tap()
        XCTAssertTrue(any("copy-password").waitForExistence(timeout: 6))
        sleep(1)
        shot("116-copy-setup")
        any("copy-password").tap()
        any("copy-password").typeText("77777777")
        any("copy-again").tap()
        any("copy-again").typeText("77777777\n")
        sleep(1)
        any("copy-start").tap()
        XCTAssertTrue(any("copy-state").waitForExistence(timeout: 20))
        sleep(2)
        XCTAssertTrue(any("copy-state").label.contains("محفوظة"))
        shot("117-copy-on")
    }

    /// الإعدادات: الشريط يتحرك، والتبويبات الأربعة، وصفحة شرح
    func test3Portal() {
        open("-few", "-moving")
        settings()
        XCTAssertTrue(any("ribbon").exists)
        shot("150-portal")
        sleep(3)
        shot("151-portal-later")
        any("tile-tap").tap()
        sleep(2)
        shot("152-portal-guide")
        app.navigationBars.buttons.firstMatch.tap()
        sleep(1)
        for (i, p) in ["copies", "tastes", "about"].enumerated() { any("part-" + p).tap(); sleep(1); shot("15\(3 + i)-portal-" + p) }
        app.swipeUp()
        sleep(1)
        shot("156-portal-foot")
        app.terminate()
        open("-few", "-dark")
        settings()
        shot("157-portal-dark")
    }

    private func speak(_ code: String, _ extra: String...) { app.launchArguments = ["-demo", "-AppleLanguages", "(\(code))", "-AppleLocale", code + "_IT"] + extra; app.launch() }

    /// باب التطبيق: بصمة عند الدخول. الأولى لا تنجح فيظهر الزر، ثم الخروج والرجوع يقفلانه من جديد
    func test1Door() {
        open("-few", "-door", "-moving", "-stranger")
        XCTAssertTrue(any("door-open").waitForExistence(timeout: 25))
        sleep(1)
        shot("160-door-failed")
        any("door-open").tap()
        XCTAssertTrue(app.buttons["card-passport"].waitForExistence(timeout: 15))
        sleep(2)
        XCTAssertTrue(app.buttons["card-passport"].isHittable)
        shot("161-door-in")
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        usleep(700_000)
        shot("162-door-again")
        sleep(4)
        XCTAssertTrue(app.buttons["card-passport"].isHittable)
    }

    /// خزنة بالإنجليزية: من اليسار إلى اليمين، ثم نبدّلها من التفضيلات ونحن فيها
    func test1Tongue() {
        speak("en", "-light")
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 25))
        sleep(2)
        shot("170-en-list")
        app.buttons["card-passport"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        sleep(4)
        shot("171-en-ready")
        unlock()
        XCTAssertTrue(any("page").waitForExistence(timeout: 15))
        sleep(2)
        shot("172-en-passport")
        app.swipeUp()
        sleep(1)
        shot("173-en-doors")
        app.terminate()
        speak("en", "-few", "-light", "-moving")
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 25))
        sleep(1)
        any("add").tap()
        sleep(2)
        shot("174-en-add")
        app.buttons["Cancel"].firstMatch.tap()
        sleep(1)
        app.buttons["More"].tap()
        app.buttons["Settings"].tap()
        sleep(2)
        shot("175-en-settings")
        any("tile-widget").tap()
        sleep(2)
        shot("176-en-widgets")
        app.navigationBars.buttons.firstMatch.tap()
        sleep(1)
        any("part-tastes").tap()
        sleep(1)
        shot("177-en-tastes")
        any("tongue").tap()
        sleep(1)
        shot("178-en-tongues")
        any("tongue-it").tap()
        sleep(3)
        shot("179-it-list")
        settings2()
        any("part-tastes").tap()
        any("tongue").tap()
        sleep(1)
        any("tongue-ar").tap()
        sleep(3)
        shot("180-ar-list")
        app.buttons["المزيد"].tap()
        app.buttons["الإعدادات"].tap()
        sleep(2)
        shot("181-ar-settings")
        any("part-tastes").tap()
        any("tongue").tap()
        sleep(1)
        shot("182-ar-tongues")
        any("tongue-phone").tap()
        sleep(2)
    }
    /// أطول اللغات وأقصرها: هل يبقى كل شيء في مكانه؟
    func test1Wide() {
        for (i, c) in ["de", "ru", "zh-Hans"].enumerated() {
            speak(c, "-few", "-light")
            let pass = app.buttons["card-passport"]
            XCTAssertTrue(pass.waitForExistence(timeout: 25))
            sleep(2)
            shot("\(190 + i * 4)-\(c)-list")
            app.buttons["more"].firstMatch.tap()
            sleep(1)
            app.buttons["settings"].firstMatch.tap()
            sleep(2)
            shot("\(191 + i * 4)-\(c)-settings")
            app.swipeDown(velocity: .fast)
            sleep(2)
            pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
            sleep(5)
            shot("\(192 + i * 4)-\(c)-ready")
            any("open-mark").tap()
            XCTAssertTrue(any("page").waitForExistence(timeout: 15))
            sleep(2)
            app.swipeUp()
            sleep(1)
            shot("\(193 + i * 4)-\(c)-doors")
            app.terminate()
        }
    }
    private func settings2() { app.buttons.matching(NSPredicate(format: "label IN %@", ["Altro", "More"])).firstMatch.tap(); sleep(1); app.buttons.matching(NSPredicate(format: "label IN %@", ["Impostazioni", "Settings"])).firstMatch.tap(); sleep(2) }

    /// التذكرة ويوم السفر بلغة أخرى
    func test7TongueTicket() {
        speak("en", "-light")
        let t = app.buttons["card-ticket"].firstMatch
        XCTAssertTrue(t.waitForExistence(timeout: 25))
        sleep(2)
        shot("185-en-all")
        t.tap()
        sleep(6)
        shot("186-en-ticket")
        app.swipeUp()
        sleep(1)
        shot("187-en-ticket-doors")
    }

    /// المطوّر: صفّه في آخر الإعدادات، ثم بطاقته
    func test3Maker() {
        open("-few")
        settings()
        any("part-about").tap()
        reach(any("maker-row"))
        shot("118-maker-row")
        any("maker-row").tap()
        XCTAssertTrue(any("maker").waitForExistence(timeout: 6))
        sleep(2)
        shot("119-maker")
        XCTAssertTrue(app.buttons["راسلني"].exists)
    }

    /// الحركات بعد البصمة، ثم الغلاف يتبع الإصبع ويُكمل من حيث تركته
    func test1Swipe() {
        open("-few", "-moving", "-dark")
        let card = app.buttons["card-passport"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 60))
        sleep(2)
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        sleep(5)
        for i in 0..<6 { shot("13\(i)-finger"); usleep(120_000) }
        let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.80))
        // سحبة قصيرة لا تكفي: يرجع الغلاف
        a.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)), withVelocity: .slow, thenHoldForDuration: 0.6)
        sleep(1)
        XCTAssertTrue(any("open-mark").exists)
        a.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.58)), withVelocity: .slow, thenHoldForDuration: 0.8)
        XCTAssertTrue(any("page").waitForExistence(timeout: 8))
        sleep(2)
        shot("137-opened")
        XCTAssertTrue(any("door-hand").exists)
    }
    /// وثيقة لم نعرف بلدها: سؤال بالأعلام، ولمسة واحدة تغيّر الغلاف
    func test1AskCountry() {
        open("-nations", "-blank")
        let card = app.buttons["card-license"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 60))
        sleep(2)
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        unlock()
        XCTAssertTrue(app.buttons["from-IT"].waitForExistence(timeout: 15))
        sleep(1)
        shot("141-ask")
        app.buttons["from-IT"].tap()
        sleep(1)
        XCTAssertFalse(app.buttons["from-IT"].exists)
        shot("142-answered")
        pullDown()
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "رخصة سياقة إيطالية")).firstMatch.waitForExistence(timeout: 8))
        shot("143-flag")
    }

    /// بطاقات محفوظة بلا بلد: تعرفها خزنة وحدها، ويظهر العلم والاسم في الكومة وعلى الغلاف قبل فتحه
    func test1Nations() {
        open("-nations", "-dark")
        XCTAssertTrue(app.buttons["card-license"].waitForExistence(timeout: 20))
        let names = ["رخصة سياقة إيطالية", "بطاقة تعريف تونسية", "بطاقة تعريف جزائرية", "بطاقة هوية إيطالية", "بطاقة إقامة إيطالية"]
        for n in names { XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", n)).firstMatch.waitForExistence(timeout: 180), n) }
        sleep(2)
        shot("120-nations")
        for (i, n) in names.enumerated() {                                                    // غلاف كل بلد: المنظر والنقشة يتبدّلان
            app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", n)).firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
            if !any("open-mark").waitForExistence(timeout: 15) {
                shot("190-stuck")
                try? app.debugDescription.write(toFile: "/tmp/kz-tree.txt", atomically: false, encoding: .utf8)
                app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", n)).firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                let again = any("open-mark").waitForExistence(timeout: 15)
                shot("191-again")
                XCTFail("stuck \(n) again=\(again)")
                return
            }
            sleep(2)
            shot("\(160 + i)-land")
            pullDown()
            sleep(1)
        }
        let pick = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", names[0])).firstMatch
        pick.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertTrue(any("open-mark").waitForExistence(timeout: 10))
        sleep(2)
        shot("121-nation-cover")
        unlock()
        XCTAssertTrue(any("page").waitForExistence(timeout: 15))
        sleep(2)
        shot("122-nation-open")
    }
    func test1NationsMore() {
        open("-nations", "-more")
        XCTAssertTrue(app.buttons["card-car"].waitForExistence(timeout: 20))
        sleep(12)
        shot("123-nations-light")
        app.swipeUp()
        sleep(1)
        shot("124-nations-light-low")
    }
    /// تغيير البلد باليد
    func test1NationPick() {
        open("-nations")
        let c = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "رخصة سياقة إيطالية")).firstMatch
        XCTAssertTrue(c.waitForExistence(timeout: 240))
        c.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        unlock()
        XCTAssertTrue(any("page").waitForExistence(timeout: 15))
        app.buttons["خيارات"].firstMatch.tap()
        app.buttons["تعديل"].firstMatch.tap()
        let row = app.buttons["nation"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        sleep(1)
        shot("125-nation-edit")
        row.tap()
        sleep(2)
        shot("126-nation-list")
        app.staticTexts["فرنسا"].firstMatch.tap()
        sleep(1)
        app.buttons["حفظ"].firstMatch.tap()
        sleep(3)
        shot("127-nation-changed")
        XCTAssertTrue(app.descendants(matching: .any).containing(NSPredicate(format: "label CONTAINS %@", "رخصة سياقة فرنسية")).firstMatch.exists)
    }

    /// نسخة معدّلة: شاشة التحذير وحدها، بلا وثائق
    func test3Tamper() {
        open("-tamper")
        XCTAssertTrue(app.descendants(matching: .any)["tamper"].waitForExistence(timeout: 20))
        sleep(1)
        shot("97-tamper")
        XCTAssertFalse(app.buttons["card-passport"].exists)
    }

    /// بصمة لا تنجح: علامة حمراء، ثم لمسة تعيدها، ثم تنجح فتدعوك إلى السحب
    func test3Stranger() {
        open("-few", "-stranger")
        let pass = app.buttons["card-passport"]
        XCTAssertTrue(pass.waitForExistence(timeout: 20))
        sleep(1)
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        let m = app.descendants(matching: .any)["open-mark"].firstMatch
        let no = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS 'مرة أخرى'"), object: m)
        XCTAssertEqual(XCTWaiter().wait(for: [no], timeout: 12), .completed)
        sleep(1)
        shot("105-face-no")
        XCTAssertFalse(app.descendants(matching: .any)["page"].exists)
        m.tap()
        unlock()
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 8))
    }

    /// الخلفية خلف الوثيقة المفتوحة، والشريط التحذيري فوق المحفظة
    func test3Look() {
        open("-few", "-dark", "-tilt=0.05,0")
        let res = app.buttons["card-residence"]
        XCTAssertTrue(res.waitForExistence(timeout: 20))
        sleep(2)
        XCTAssertTrue(app.descendants(matching: .any)["alert-bar"].exists)
        shot("98-wallet-alert")
        res.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        let mark = app.descendants(matching: .any)["open-mark"].firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 6))
        sleep(2)
        shot("99-unlock-frost")
        unlock()
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 15))
        sleep(3)
        shot("100-open-frost")
        // الشريط العلوي: شفاف في مكانه، وزجاجي حين تمر الصفحة تحته
        pullDown(from: 0.3, to: 0.85)
        let pass = app.buttons["card-passport"]
        XCTAssertTrue(pass.waitForExistence(timeout: 10))
        sleep(2)
        shot("101-back-in-wallet")
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertTrue(mark.waitForExistence(timeout: 6))
        sleep(1)
        unlock()
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 15))
        sleep(3)
        shot("102-passport-frost")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        sleep(2)
        shot("103-passport-under")
        XCUIDevice.shared.press(.home)
        sleep(3)
        shot("104-home-icon")
    }

    func test8Tools() {
        open("-find")
        XCTAssertTrue(app.buttons["card-residence"].waitForExistence(timeout: 20))
        sleep(6)
        app.buttons["بحث"].tap()
        sleep(3)
        shot("28-search")
        app.buttons["إغلاق"].firstMatch.tap()
        sleep(2)
        app.buttons["المزيد"].tap()
        app.buttons["ملف واحد من عدة وثائق"].tap()
        sleep(1)
        app.buttons["pick-passport"].tap()
        app.buttons["pick-residence"].tap()
        app.buttons["pick-contract"].tap()
        sleep(1)
        shot("29-onefile")
        app.buttons["إغلاق"].firstMatch.tap()
        sleep(1)
        app.buttons["card-residence"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        let mark = app.descendants(matching: .any)["open-mark"]
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        sleep(1)
        unlock()
        XCTAssertTrue(app.buttons["renewal-head"].waitForExistence(timeout: 8))
        if !app.buttons["door-renewal"].exists { app.buttons["renewal-head"].tap() }
        for _ in 0..<4 where !app.buttons["door-renewal"].isHittable { app.swipeUp(velocity: .slow) }
        sleep(2)
        app.buttons["door-renewal"].tap()
        sleep(2)
        shot("30-renewal")
        app.buttons["تم"].firstMatch.tap()
        sleep(1)
        app.buttons["مشاركة"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["party-hotel"].firstMatch.waitForExistence(timeout: 12))
        sleep(2)
        shot("31-copy")
    }

    func test4Direct() {
        open()
        XCTAssertTrue(app.buttons["card-passport"].waitForExistence(timeout: 20))
        sleep(1)
        app.open(URL(string: "khazna://passport")!)
        unlock()
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 12))
        sleep(1)
        shot("11-direct")
    }
}
