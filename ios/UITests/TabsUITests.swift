import XCTest

final class TabsUITests: XCTestCase {
	private func run(lab: Bool) {
		let app = XCUIApplication()
		app.launchArguments += lab ? ["-liquidLab"] : ["-liquid"]
		addUIInterruptionMonitor(withDescription: "perm") { alert in
			for t in ["Allow", "Allow While Using App", "OK", "Don’t Allow", "Don't Allow"] {
				let b = alert.buttons[t]
				if b.exists { b.tap(); return true }
			}
			return false
		}
		app.launch()
		let bar = app.tabBars.firstMatch
		XCTAssertTrue(bar.waitForExistence(timeout: 20))
		for _ in 0..<3 { sleep(2); app.tap() }
		sleep(3)
		func tap(_ n: String) {
			let b = bar.buttons[n]
			if b.exists { b.tap() } else { print("MISSING", n) }
		}
		for n in ["الفريق", "الإعدادات", "اليوم", "الإعدادات", "الفريق", "اليوم"] {
			tap(n)
			sleep(3)
		}
		// نفس التبويب مرة ثانية (ما لازمش يصير شي)، وبعدها تبديل سريع ورا بعضو
		tap("اليوم")
		sleep(2)
		tap("الفريق")
		tap("الإعدادات")
		sleep(4)
		app.terminate()
	}

	func test1Legacy() throws { run(lab: false) }
	func test2Lab() throws { run(lab: true) }

	// صور التصميم: الصفحات الثلاث في الوضع الداكن، وصفحتان في الفاتح
	func test5Design() throws {
		for mode in ["dark", "light"] {
			let app = XCUIApplication()
			app.launchArguments = ["-shots", "-" + mode]
			app.launch()
			let bar = app.tabBars.firstMatch
			XCTAssertTrue(bar.waitForExistence(timeout: 30))
			sleep(7)
			func shot(_ name: String) {
				sleep(2)
				try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-" + mode + "-" + name + ".png"))
			}
			func scroll(_ from: CGFloat, _ to: CGFloat) {
				let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
				let b = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to))
				a.press(forDuration: 0.05, thenDragTo: b)
			}
			shot("1-today")
			scroll(0.75, 0.3)
			shot("2-today-more")
			scroll(0.3, 0.8)
			scroll(0.3, 0.8)
			let chip = app.buttons["day-2"]
			if chip.waitForExistence(timeout: 3) { chip.tap() } else { print("MISSING day-2") }
			shot("3-other-day")
			bar.buttons["الشهر"].tap()
			shot("8-month")
			scroll(0.75, 0.25)
			shot("9-month-more")
			bar.buttons["الفريق"].tap()
			shot("4-team")
			if mode == "dark" {
				scroll(0.75, 0.3)
				shot("5-team-more")
				bar.buttons["الإعدادات"].tap()
				shot("6-settings")
				scroll(0.75, 0.25)
				shot("7-settings-more")
			}
			app.terminate()
			app.launchArguments = ["-widgetLab", "-" + mode]
			app.launch()
			shot("widgets")
			app.terminate()
		}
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

	// كل صفحة بكل لغة، ثم تبديل اللغة من الإعدادات والتطبيق مفتوح، ثم الجزيرة
	func testLanguages() throws {
		func shot(_ name: String) {
			sleep(2)
			try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-lang-" + name + ".png"))
		}
		func scroll(_ app: XCUIApplication, _ from: CGFloat, _ to: CGFloat) {
			app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
				.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to)))
		}
		for l in ["de", "en", "it"] {
			let app = XCUIApplication()
			app.launchArguments = ["-shots", l == "en" ? "-light" : "-dark", "-lang", l]
			app.launch()
			let bar = app.tabBars.firstMatch
			XCTAssertTrue(bar.waitForExistence(timeout: 30))
			sleep(6)
			func tab(_ i: Int) { bar.buttons.element(boundBy: i).tap() }
			print("TABS", l, bar.buttons.allElementsBoundByIndex.map { $0.label })
			shot(l + "-1-today")
			scroll(app, 0.75, 0.3)
			shot(l + "-2-today-more")
			tab(1)
			shot(l + "-3-month")
			scroll(app, 0.75, 0.2)
			shot(l + "-4-month-more")
			tab(2)
			shot(l + "-5-team")
			tab(3)
			shot(l + "-6-settings")
			scroll(app, 0.8, 0.2)
			shot(l + "-7-settings-more")
			scroll(app, 0.8, 0.2)
			shot(l + "-8-settings-end")
			app.terminate()
			app.launchArguments = ["-widgetLab", "-dark", "-lang", l]
			app.launch()
			shot(l + "-9-widgets")
			app.terminate()
		}
		let app = XCUIApplication()
		app.launchArguments = ["-shots", "-dark"]
		app.launch()
		XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30))
		sleep(4)
		shot("switch-0-arabic")
		app.tabBars.firstMatch.buttons["الإعدادات"].tap()
		shot("switch-1-settings")
		app.descendants(matching: .any).matching(identifier: "language").firstMatch.tap()
		shot("switch-2-menu")
		app.buttons["الألمانية"].firstMatch.tap()
		sleep(2)
		shot("switch-3-german")
		XCTAssertTrue(app.tabBars.firstMatch.buttons["Einstellungen"].exists)
		app.tabBars.firstMatch.buttons["Heute"].tap()
		shot("switch-4-today")
		app.terminate()
		app.launch()
		sleep(5)
		shot("switch-5-relaunched")
		XCTAssertTrue(app.tabBars.firstMatch.buttons["Heute"].exists)
		app.tabBars.firstMatch.buttons["Einstellungen"].tap()
		app.descendants(matching: .any).matching(identifier: "language").firstMatch.tap()
		app.buttons["العربية"].firstMatch.tap()
		sleep(2)
		shot("switch-6-back-to-arabic")
		XCTAssertTrue(app.tabBars.firstMatch.buttons["الإعدادات"].exists)
		app.terminate()
	}

	// الجزيرة بكل لغة: بعد النوبة وأثناءها، ثم تنبيه حقيقي من زر التجربة
	func testLanguageIsland() throws {
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		func shot(_ name: String) {
			try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-lang-island-" + name + ".png"))
		}
		for (i, c) in [("two", "de"), ("two", "it"), ("two", "en"), ("two", "ar"), ("working", "de"), ("working", "it"), ("working", "ar")].enumerated() {
			let app = XCUIApplication()
			app.launchArguments = ["-islandDone", c.0, "-lang", c.1]
			app.launch()
			sleep(6)
			XCUIDevice.shared.press(.home)
			sleep(i == 0 ? 60 : 12)
			board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.3)
			sleep(1)
			shot("\(i)-" + c.0 + "-" + c.1)
			board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
			sleep(2)
		}
		for (l, button) in [("de", "Jetzt ausprobieren"), ("en", "Try the alert now"), ("it", "Prova l'avviso")] {
			let app = XCUIApplication()
			app.launchArguments = ["-islandDone", "working", "-lang", l]
			app.launch()
			XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30))
			app.tabBars.firstMatch.buttons.element(boundBy: 3).tap()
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

	// بعيد عن البيت: وقت الانطلاق من المكان الحالي (سجل away.log وصورتان)
	func test6Away() throws {
		let app = XCUIApplication()
		app.launchArguments = ["-awayDemo", "-dark"]
		app.launch()
		XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30))
		let row = app.staticTexts["انطلق من موقعك الحالي"]
		let found = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "انطلق من موقعك الحالي")).firstMatch.waitForExistence(timeout: 20)
		print("AWAYROW \(found) \(row.exists)")
		sleep(110)
		try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-away-1-today.png"))
		let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
		low.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
		sleep(2)
		try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-away-3-routes.png"))
		app.tabBars.firstMatch.buttons["الإعدادات"].tap()
		sleep(2)
		let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
		a.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)))
		sleep(2)
		try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-away-2-settings.png"))
	}

	// تبديل سريع ورا بعضو (التطبيق يبدّل وحدو)، ونشوفو السجل
	func test4Rapid() throws {
		let app = XCUIApplication()
		app.launchArguments += ["-liquid", "-liquidRapid"]
		app.launch()
		XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
		sleep(14)
		try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-rapid.png"))
		app.terminate()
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
