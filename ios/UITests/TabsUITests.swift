import XCTest

final class TabsUITests: XCTestCase {
	private func shot(_ name: String, wait: Double = 1.2) {
		usleep(UInt32(wait * 1_000_000))
		try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-" + name + ".png"))
	}
	private func start(_ args: [String]) -> XCUIApplication {
		let app = XCUIApplication()
		app.launchArguments = ["-shots"] + args
		app.launch()
		return app
	}
	private func drag(_ app: XCUIApplication, _ from: CGFloat, _ to: CGFloat, x: CGFloat = 0.5) {
		app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: from)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: to)))
	}
	private func press(_ app: XCUIApplication, _ id: String) {
		let b = app.descendants(matching: .any).matching(identifier: id).firstMatch
		if b.waitForExistence(timeout: 6) { b.tap() } else { print("MISSING", id) }
	}

	/// اليوم التالي: بالعربية هو إلى اليسار، فالإصبع يسحب إلى اليمين
	private func next(_ app: XCUIApplication, back: Bool = false) {
		let a = app.coordinate(withNormalizedOffset: CGVector(dx: back ? 0.8 : 0.2, dy: 0.6)), b = app.coordinate(withNormalizedOffset: CGVector(dx: back ? 0.15 : 0.85, dy: 0.6))
		a.press(forDuration: 0.04, thenDragTo: b)
	}

	// القميص في كل أوقات اليوم، ثم بطاقته، ثم الخزانة
	func testHome() throws {
		var app = start(["-at", "9.6"])
		XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "today").firstMatch.waitForExistence(timeout: 40))
		shot("1-today", wait: 5)
		press(app, "today")
		shot("2-card", wait: 2.5)
		drag(app, 0.8, 0.25)
		shot("3-card-low")
		drag(app, 0.8, 0.25)
		shot("4-card-end")
		press(app, "done")
		sleep(1)
		next(app)
		shot("5-tomorrow", wait: 2)
		press(app, "tab-days")
		shot("6-days", wait: 2)
		drag(app, 0.8, 0.3)
		shot("7-days-low")
		for i in 2...7 {
			press(app, "tab-days")
			press(app, "suit-\(i)")
			shot("8-suit-\(i)", wait: 1.6)
		}
		app.terminate()
		for (n, h, sky) in [("a", "5.2", "0"), ("b", "15.5", "73"), ("c", "19.2", "61"), ("d", "21.6", "2"), ("e", "23.4", "0")] {
			app = start(["-at", h, "-sky", sky])
			shot("9-hour-" + n, wait: 6)
			app.terminate()
		}
	}

	// كل صفحة وحدها
	func testPages() throws {
		func page(_ n: String, _ args: [String] = [], then: ((XCUIApplication) -> Void)? = nil) {
			let app = start(["-open", n, "-at", "9.6"] + args)
			shot("p-" + n, wait: 8)
			then?(app)
			app.terminate()
		}
		page("team") { a in self.press(a, "day-2"); self.shot("p-team-2") }
		page("month") { a in self.press(a, "last-month"); self.shot("p-month-2"); self.drag(a, 0.8, 0.2); self.shot("p-month-3") }
		page("pay") { a in
			let e = a.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'slip-'")).firstMatch
			self.drag(a, 0.8, 0.35); self.shot("p-pay-1b")
			if e.waitForExistence(timeout: 4) { e.tap() } else { print("MISSING slip") }
			self.shot("p-pay-2", wait: 1.6); self.drag(a, 0.8, 0.35); self.shot("p-pay-3")
		}
		page("harvest") { a in for i in 1...6 { a.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap(); self.shot("p-harvest-\(i)", wait: 2.4) } }
		page("tailor") { a in for c in [1, 3, 5] { self.press(a, "cloth-\(c)"); self.shot("p-cloth-\(c)", wait: 1.2) }; self.press(a, "flower-1"); self.shot("p-flower"); self.press(a, "done"); self.shot("p-after-tailor", wait: 2) }
		page("settings") { a in for p in ["places", "looks", "about"] { self.press(a, "part-" + p); self.shot("p-set-" + p); self.drag(a, 0.8, 0.3); self.shot("p-set-" + p + "-low") }; self.press(a, "change-log"); self.shot("p-set-log"); a.navigationBars.buttons.firstMatch.tap(); sleep(1); self.press(a, "maker"); self.shot("p-set-maker", wait: 2) }
		page("road", then: { a in self.press(a, "fly"); self.shot("p-road-2", wait: 4) })
		page("posters")
		let lab = start(["-widgetLab"])
		shot("p-widgets", wait: 5)
		drag(lab, 0.8, 0.2)
		shot("p-widgets-2")
		lab.terminate()
	}

	/// كشف الراتب يخرج من الجيب حين تلمسه
	func testSlip() throws {
		let a = start(["-open", "pay", "-at", "9.6"])
		let q = a.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'slip-'"))
		XCTAssertTrue(q.firstMatch.waitForExistence(timeout: 40))
		sleep(3)
		func dump(_ n: String) {
			for i in 0..<q.count { let e = q.element(boundBy: i); print("SLIP", n, i, e.elementType.rawValue, e.identifier, e.frame, e.isHittable, e.value ?? "-") }
			shot("slip-" + n)
		}
		dump("a")
		drag(a, 0.8, 0.35); sleep(1); dump("b")
		q.firstMatch.tap(); sleep(2); dump("c")
		let f = q.firstMatch.frame
		a.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.minY + 30)).tap(); sleep(2); dump("d")
		a.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.minX + 40, dy: f.minY + 30)).tap(); sleep(2); dump("e")
		a.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.minX + 40, dy: f.minY + 30)).press(forDuration: 0.3); sleep(2); dump("f")
	}

	/// أول فتح بلا مفتاح، وبطاقة يوم الراحة، وطلب يوم من الفريق مرتين، وملاحظة تُكتب
	func testMore() throws {
		var app = XCUIApplication()
		app.launch()
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		for _ in 0..<4 { let b = board.alerts.buttons; if b.count > 0 { b.element(boundBy: max(0, b.count - 1)).tap() }; sleep(1) }
		shot("m-fresh", wait: 6)
		press(app, "notice-key")
		shot("m-key", wait: 2)
		app.terminate()
		app = start(["-at", "9.6"])
		_ = app.descendants(matching: .any).matching(identifier: "today").firstMatch.waitForExistence(timeout: 40)
		sleep(4)
		press(app, "tab-days"); press(app, "suit-5"); sleep(1)
		press(app, "shirt-5")
		shot("m-rest-card", wait: 2)
		drag(app, 0.8, 0.25)
		shot("m-rest-card-low")
		press(app, "done"); sleep(1)
		press(app, "tab-days"); press(app, "suit-1"); sleep(1)
		press(app, "shirt-1"); sleep(2)
		shot("m-morrow-card")
		drag(app, 0.8, 0.35)
		press(app, "mates")
		shot("m-team-asked", wait: 2)
		press(app, "day-2")
		shot("m-team-moved")
		press(app, "tab-today"); sleep(1)
		press(app, "shirt-1"); sleep(2)
		drag(app, 0.8, 0.35)
		press(app, "mates")
		shot("m-team-again", wait: 2)
		press(app, "tab-today"); sleep(1)
		press(app, "shirt-1"); sleep(2)
		drag(app, 0.8, 0.2)
		press(app, "note"); sleep(1)
		app.typeText("Dinner")
		shot("m-note")
		app.terminate()
	}

	// وقتك الحقيقي: القميص وأنت تعمل بعد وقتك، والسؤال بعد خروجك، وشريط القياس، ثم البطاقة والشهر بعد التصحيح
	func testEnd() throws {
		var app = start(["-at", "12.62", "-over"])
		XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "today").firstMatch.waitForExistence(timeout: 40))
		shot("e-over", wait: 5)
		press(app, "today")
		shot("e-over-card", wait: 2.5)
		press(app, "done"); sleep(1)
		press(app, "notice-stop")
		shot("e-over-tape", wait: 2.5)
		app.terminate()
		app = start(["-at", "12.4", "-still"])
		shot("e-still", wait: 7)
		press(app, "notice-stay")
		shot("e-still-on", wait: 2)
		app.terminate()
		app = start(["-at", "13.2", "-late"])
		shot("e-late", wait: 7)
		press(app, "notice-late")
		shot("e-tape", wait: 2.5)
		let t = app.descendants(matching: .any).matching(identifier: "tape").firstMatch
		print("TAPE", t.exists, t.frame, t.value ?? "-")
		func pull(_ dx: CGFloat) {
			let a = t.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
			a.press(forDuration: 0.05, thenDragTo: a.withOffset(CGVector(dx: dx, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.2)
			usleep(700_000)
			print("TAPE", dx, t.value ?? "-")
		}
		pull(-52)
		shot("e-tape-more")
		pull(150)
		shot("e-tape-less")
		pull(-130)
		press(app, "tape-save")
		shot("e-saved", wait: 2)
		press(app, "today"); sleep(2)
		shot("e-saved-card")
		press(app, "mend-1")
		shot("e-mend", wait: 2)
		press(app, "tape-no")
		shot("e-back", wait: 2)
		app.terminate()
		app = start(["-open", "month", "-at", "9.6"])
		sleep(7)
		let day = Calendar(identifier: .gregorian).date(byAdding: .day, value: -1, to: Date())!
		var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Rome")!
		if c.component(.day, from: Date()) == 1 { press(app, "last-month"); sleep(1) }
		press(app, "month-day-\(c.component(.day, from: day))")
		shot("e-month", wait: 1.5)
		drag(app, 0.8, 0.4)
		shot("e-month-low")
		press(app, "mend-1")
		shot("e-month-tape", wait: 2)
		app.terminate()
		for l in ["de", "it", "en"] {
			app = start(["-lang", l, "-at", "13.2", "-late"])
			shot("e-" + l + "-late", wait: 7)
			press(app, "notice-late")
			shot("e-" + l + "-tape", wait: 2.5)
			app.terminate()
			app = start(["-lang", l, "-at", "12.62", "-over"])
			shot("e-" + l + "-over", wait: 7)
			app.terminate()
		}
	}

	/// حساب الخروج والجواب والنسيان، بلا شاشة: النتائج في السجل
	func testEndLab() throws {
		let app = XCUIApplication()
		app.launchArguments = ["-endLab"]
		app.launch()
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		for _ in 0..<3 { let b = board.alerts.buttons; if b.count > 0 { b.element(boundBy: max(0, b.count - 1)).tap() }; sleep(1) }
		sleep(105)
		app.terminate()
	}

	// أزرار الجزيرة تعمل فعلًا: ما زلت أعمل، ثم انتهيت، ثم جواب السؤال. ومرة من شاشة القفل
	func testEndIsland() throws {
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		func open() { board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.3); sleep(1) }
		func close() { board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap(); sleep(2) }
		func hit(_ name: String, _ x: CGFloat = 0.5, _ y: CGFloat = 0.165) {
			let b = board.buttons[name].firstMatch
			if b.waitForExistence(timeout: 3) { print("BUTTON", name, b.frame); b.tap() } else { print("MISSING", name); board.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap() }
		}
		// المحاكي البارد يتأخر في أول رسم للجزيرة: تشغيل يسخّنه أولًا
		var app = XCUIApplication()
		app.launchArguments = ["-islandDone", "two"]
		app.launch()
		sleep(6)
		XCUIDevice.shared.press(.home)
		sleep(60)
		open(); close()
		app.terminate()
		sleep(2)
		app = XCUIApplication()
		app.launchArguments = ["-islandDone", "stay"]
		app.launch()
		sleep(6)
		XCUIDevice.shared.press(.home)
		sleep(12)
		shot("ei-0-compact")
		open()
		shot("ei-1-stay")
		print("TAP stay", Date().timeIntervalSince1970)
		hit("ما زلت أعمل")
		for i in 0..<5 { shot("ei-2-over-\(i)", wait: 1.5) }
		close()
		shot("ei-3-over-compact")
		sleep(20)
		open()
		shot("ei-4-over-a"); shot("ei-4-over-b", wait: 3)
		print("TAP done", Date().timeIntervalSince1970)
		hit("انتهيت")
		for i in 0..<4 { shot("ei-5-finished-\(i)", wait: 1.5) }
		close()
		app.terminate()
		sleep(2)
		app = XCUIApplication()
		app.launchArguments = ["-islandDone", "ask"]
		app.launch()
		sleep(4)
		XCUIDevice.shared.press(.home)
		for i in 0..<10 { shot("ei-6-ask-\(i)", wait: 1) }
		sleep(6)
		shot("ei-7-ask-compact")
		open()
		shot("ei-8-ask-open")
		print("TAP yes", Date().timeIntervalSince1970)
		hit("احسبها", 0.3)
		for i in 0..<6 { shot("ei-9-yes-\(i)", wait: 1.5) }
		close()
		shot("ei-9-yes-compact")
	}

	// اللغات الثلاث الأخرى: لا نص عربي ولا كلام مقصوص
	func testTongues() throws {
		for l in ["de", "it", "en"] {
			var app = start(["-lang", l, "-at", "9.6"])
			shot("l-" + l + "-1", wait: 6)
			press(app, "today")
			shot("l-" + l + "-2", wait: 2.5)
			drag(app, 0.8, 0.25)
			shot("l-" + l + "-3")
			app.terminate()
			app = start(["-lang", l, "-at", "23.4"])
			shot("l-" + l + "-4", wait: 6)
			app.terminate()
			for p in ["days", "team", "month", "pay", "tailor", "settings", "harvest", "2"] {
				app = start(["-lang", l, "-open", p, "-at", "9.6"])
				shot("l-" + l + "-" + p, wait: 7)
				if p == "harvest" { for i in 1...5 { app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5)).tap(); shot("l-" + l + "-harvest-\(i)", wait: 2.2) } }
				if p == "settings" { press(app, "part-places"); shot("l-" + l + "-places") }
				app.terminate()
			}
		}
	}

	// الحركة أبطأ ثلاث مرات ونصفًا. نسرّع الفيديو بعدها، فتظهر كما هي على الهاتف
	func testSlow() throws {
		let app = XCUIApplication()
		app.launchArguments = ["-shots", "-moving", "-slow"]
		app.launch()
		sleep(14)
		press(app, "tab-days")
		sleep(7)
		press(app, "suit-2")
		sleep(7)
		print("SLOW end")
	}

	// فيديو الحركة: لبس البدلة، والأيام، والبابيون ينفك ليوم الراحة، والجيب، والحصاد
	func testFilm() throws {
		let app = XCUIApplication()
		app.launchArguments = ["-shots", "-moving"]
		app.launch()
		sleep(6)
		for _ in 0..<5 { next(app); usleep(900_000) }
		for _ in 0..<5 { next(app, back: true); usleep(500_000) }
		sleep(1)
		press(app, "card")
		press(app, "today")
		sleep(3)
		press(app, "done")
		sleep(2)
		press(app, "tab-days")
		sleep(3)
		press(app, "week")
		sleep(1)
		press(app, "suit-3")
		sleep(3)
		press(app, "tab-days")
		sleep(1)
		press(app, "month")
		sleep(3)
		press(app, "last-month")
		sleep(2)
		press(app, "done")
		sleep(2)
		press(app, "tab-team")
		sleep(3)
		press(app, "tab-pay")
		sleep(3)
		drag(app, 0.8, 0.35)
		let e = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'slip-'")).firstMatch
		if e.waitForExistence(timeout: 4) { e.tap() }
		sleep(4)
		press(app, "tab-today")
		sleep(2)
		// يخرج ويرجع: البابيون يُعقد من جديد
		XCUIDevice.shared.press(.home)
		sleep(5)
		app.activate()
		sleep(4)
		print("FILM end")
	}

	// الحصاد وحده: صفحاته تتبدل وحدها، ثم بلمسات سريعة إلى الأمام والخلف
	func testRecap() throws {
		let app = XCUIApplication()
		app.launchArguments = ["-shots", "-moving", "-open", "harvest"]
		app.launch()
		sleep(17)
		func at(_ x: CGFloat) { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.6)).tap() }
		at(0.4); at(0.4)
		sleep(2)
		at(0.93)
		sleep(2)
		at(0.4)
		sleep(17)
		print("FILM end")
	}

	// الجزيرة بعد نهاية النوبة، فوق تطبيق داكن: لا شيء مقصوص ولا خط حولها
	// كيف تنفتح الجزيرة وتنغلق عند كل تنبيه
	func test8Motion() throws {
		let app = XCUIApplication()
		app.launchArguments = ["-islandMotion"]
		app.launch()
		sleep(6)
		XCUIDevice.shared.press(.home)
		sleep(195)
	}

	// التنبيه في موعده والتطبيق مستيقظ ثم نائم، ثم منبّه الاستيقاظ مسحوبًا من الجزيرة: لا يبقى أي شكل فارغ
	func test9Alarm() throws {
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		func shot(_ name: String) {
			try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-alarm-" + name + ".png"))
		}
		func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { board.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
		func drag(_ a: XCUICoordinate, _ b: XCUICoordinate) { a.press(forDuration: 0.02, thenDragTo: b, withVelocity: .fast, thenHoldForDuration: 0) }
		func allow() {
			for _ in 0..<3 {
				let a = board.alerts.firstMatch
				guard a.waitForExistence(timeout: 6) else { return }
				print("ALERT", a.label)
				let yes = a.buttons["Allow"]
				if yes.exists { yes.tap() } else { a.buttons.element(boundBy: a.buttons.count - 1).tap() }
			}
		}
		for (kind, move) in [("awake", "up"), ("awake", "right"), ("asleep", "none")] {
			try? FileManager.default.removeItem(atPath: "/tmp/alarm-at-" + kind)
			let app = XCUIApplication()
			app.launchArguments = ["-alarmLab", kind]
			app.launch()
			allow()
			XCUIDevice.shared.press(.home)
			var when = 0.0
			for _ in 0..<100 where when == 0 { usleep(500_000); when = Double((try? String(contentsOfFile: "/tmp/alarm-at-" + kind, encoding: .utf8)) ?? "") ?? 0 }
			while Date().timeIntervalSince1970 < when - 3 { usleep(300_000) }
			let name = kind + "-" + move
			shot(name + "-0-before")
			for i in 1...3 { sleep(2); shot(name + "-\(i)") }
			if move == "up" { drag(at(0.5, 0.085), at(0.5, 0.0)) }
			if move == "right" { drag(at(0.1, 0.07), at(0.95, 0.07)) }
			sleep(3)
			shot(name + "-4-swiped")
			sleep(12)
			shot(name + "-5-later")
			app.terminate()
			sleep(2)
		}
		let app = XCUIApplication()
		app.launchArguments = ["-alarmLab", "wake"]
		app.launch()
		allow()
		XCUIDevice.shared.press(.home)
		for _ in 0..<250 where !FileManager.default.fileExists(atPath: "/tmp/alarm-ring-wake") { usleep(400_000) }
		sleep(3)
		shot("wake-0-ringing")
		drag(at(0.5, 0.085), at(0.5, 0.0))
		sleep(6)
		shot("wake-1-swiped")
		app.activate()
		sleep(4)
		XCUIDevice.shared.press(.home)
		sleep(6)
		shot("wake-2-opened-app")
		sleep(10)
		shot("wake-3-later")
	}

	// الجزيرة بكل لغة: بعد النوبة وأثناءها، ثم تنبيه حقيقي من زر التجربة
	func testLanguageIsland() throws {
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		func shot(_ name: String) {
			try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-lang-island-" + name + ".png"))
		}
		for (i, c) in [("two", "en"), ("two", "de"), ("two", "it"), ("two", "ar"), ("rest", "ar"), ("today", "de")].enumerated() {
			let app = XCUIApplication()
			app.launchArguments = ["-islandDone", c.0, "-lang", c.1]
			app.launch()
			sleep(6)
			XCUIDevice.shared.press(.home)
			sleep(i == 0 ? 60 : 12)
			board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.3)
			sleep(2)
			shot("\(i)-" + c.0 + "-" + c.1)
			board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
			sleep(2)
		}
		for (l, button) in [("ar", "جرّب التنبيه الآن")] {
			let app = XCUIApplication()
			app.launchArguments = ["-islandDone", "working", "-lang", l]
			app.launch()
			sleep(4)
			press(app, "settings")
			sleep(2)
			drag(app, 0.8, 0.45)
			let b = app.buttons[button].firstMatch
			XCTAssertTrue(b.waitForExistence(timeout: 5))
			b.tap()
			let allow = board.alerts.buttons["Allow"]
			if allow.waitForExistence(timeout: 4) { allow.tap() }
			XCUIDevice.shared.press(.home)
			for i in 0..<6 { sleep(1); shot("alert-" + l + "-\(i)") }
			sleep(12)
		}
	}

	func test7Done() throws {
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
		for (i, c) in [("two", "ar_TN"), ("rest", "ar_TN"), ("today", "ar_TN"), ("two", "ar_SA"), ("working", "ar_TN")].enumerated() {
			let app = XCUIApplication()
			app.launchArguments = ["-islandDone", c.0, "-AppleLocale", c.1]
			app.launch()
			sleep(6)
			settings.launch()
			sleep(i == 0 ? 60 : 12)
			board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.3)
			sleep(1)
			try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-done-\(i + 1)-\(c.0).png"))
			board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
			sleep(2)
		}
	}

	// الجزيرة: طريق، ثم تبدأ النوبة والتطبيق في الخلفية، ثم يتجدّد المبلغ
	func test3Island() throws {
		let app = XCUIApplication()
		app.launchArguments += ["-islandDemo"]
		app.launch()
		let t0 = Date()
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		func shot(_ name: String, at sec: TimeInterval, expand: Bool) {
			let wait = sec - Date().timeIntervalSince(t0)
			if wait > 0 { Thread.sleep(forTimeInterval: wait) }
			if expand { board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.3) }
			sleep(1)
			try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-\(name).png"))
			if expand { board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap(); sleep(2) }
		}
		shot("0-app", at: 6, expand: false)
		XCUIDevice.shared.press(.home)
		shot("1-walk", at: 330, expand: true)
		shot("2-walk-compact", at: 345, expand: false)
		shot("3-start", at: 455, expand: true)
		shot("4-start-compact", at: 470, expand: false)
		shot("5-five", at: 770, expand: true)
	}
}
