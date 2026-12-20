import XCTest

final class TabsUITests: XCTestCase {
	private func run(lab: Bool) {
		let app = XCUIApplication()
		if lab { app.launchArguments += ["-liquidLab"] }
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
}
