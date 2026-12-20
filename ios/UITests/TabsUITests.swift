import XCTest

final class TabsUITests: XCTestCase {
	func testSwitchTabs() throws {
		let app = XCUIApplication()
		app.launch()
		let bar = app.tabBars.firstMatch
		XCTAssertTrue(bar.waitForExistence(timeout: 20))
		sleep(5)
		print("TABBUTTONS", bar.buttons.count, bar.buttons.allElementsBoundByIndex.map { $0.label })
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
