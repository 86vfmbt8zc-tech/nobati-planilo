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

	// منبّه يرنّ والهاتف مفتوح، ثم يُسحب من الجزيرة بدل زر الإيقاف
	func test9Alarm() throws {
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		let app = XCUIApplication()
		app.launchArguments = ["-alarmLab"]
		func shot(_ name: String) {
			try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/isl-alarm-" + name + ".png"))
		}
		func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { board.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
		app.launch()
		let alert = board.alerts.firstMatch
		if alert.waitForExistence(timeout: 20) {
			print("ALERT", alert.label, alert.buttons.allElementsBoundByIndex.map { $0.label })
			shot("00-permission")
			alert.buttons.element(boundBy: alert.buttons.count - 1).tap()
		}
		sleep(4)
		XCUIDevice.shared.press(.home)
		let stop = board.buttons.matching(NSPredicate(format: "label CONTAINS %@", "تمام")).firstMatch
		var rang = false
		for _ in 0..<300 where !rang { usleep(500_000); rang = FileManager.default.fileExists(atPath: "/tmp/alarm-ringing") }
		sleep(4)
		print("RANG", rang, "BUTTON", stop.exists)
		shot("01-ringing")
		at(0.5, 0.085).press(forDuration: 0.02, thenDragTo: at(0.5, 0.0), withVelocity: .fast, thenHoldForDuration: 0)
		sleep(2)
		print("AFTER UP", stop.exists)
		shot("02-swiped-up")
		if stop.exists {
			at(0.1, 0.07).press(forDuration: 0.02, thenDragTo: at(0.9, 0.07), withVelocity: .fast, thenHoldForDuration: 0)
			sleep(2)
			print("AFTER SIDE", stop.exists)
			shot("03-swiped-side")
		}
		sleep(4)
		shot("04-left")
		at(0.5, 0.035).press(forDuration: 1.2)
		sleep(1)
		shot("05-long-press")
		at(0.5, 0.7).tap()
		sleep(2)
		at(0.74, 0.035).press(forDuration: 1.2)
		sleep(1)
		shot("06-long-press-circle")
		XCUIDevice.shared.press(.home)
		for i in 0..<34 {
			sleep(4)
			shot(String(format: "1%02d", i) + "-" + String(Int(Date().timeIntervalSince1970)))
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
