import XCTest

final class TabsUITests: XCTestCase {
	func testSwitchTabs() throws {
		let app = XCUIApplication()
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
		for _ in 0..<4 { sleep(2); app.tap() }
		sleep(2)
		let names = ["الفريق", "الإعدادات", "اليوم", "الإعدادات", "الفريق", "اليوم"]
		for _ in 0..<2 {
			for n in names {
				let b = bar.buttons[n]
				if b.exists { b.tap() } else { print("MISSING", n) }
				sleep(3)
			}
		}
		sleep(2)
	}
}
