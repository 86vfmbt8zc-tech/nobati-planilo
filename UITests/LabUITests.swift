import XCTest

/// يفتح مختبر ختم بكل لغة وحالة ويحفظ صورًا في /tmp/kh-*.png
final class LabUITests: XCTestCase {
	private func open(_ screen: String, lang: String = "ar", locale: String = "ar_TN", forced: String? = nil, extra: [String] = []) -> XCUIApplication {
		let app = XCUIApplication()
		app.launchArguments = ["-screen", screen, "-AppleLanguages", "(\(lang))", "-AppleLocale", locale, "-Khatm.language", forced ?? "system"] + extra
		app.launch()
		return app
	}

	private func shot(_ name: String, after seconds: TimeInterval = 2) {
		Thread.sleep(forTimeInterval: seconds)
		try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/kh-\(name).png"))
	}

	func test1Screens() throws {
		_ = open("library")
		shot("01-library-ar")
		_ = open("library", extra: ["-dark", "1"])
		shot("02-library-ar-dark")
		_ = open("install", extra: ["-progress", "0.30", "-waiting", "1", "-dark", "1"])
		shot("03-install-wait-ar-dark", after: 3.5)
		_ = open("install", extra: ["-progress", "0.78"])
		shot("04-install-ar", after: 5.5)
		_ = open("install", extra: ["-progress", "1"])
		shot("05-install-done-ar", after: 7.5)
		_ = open("install", locale: "ar_SA", extra: ["-progress", "0.64"])
		shot("06-install-eastern-digits", after: 5)
		_ = open("signing", locale: "ar_SA")
		shot("07-signing-eastern-digits", after: 2.6)
		_ = open("signing")
		shot("08-signing-ar", after: 2.6)
		_ = open("signing", extra: ["-doneAfter", "2.5"])
		shot("09-signing-done-ar", after: 4)
		_ = open("empty")
		shot("10-empty-ar")
		_ = open("settings")
		shot("11-settings-ar")
	}

	func test2Languages() throws {
		for (lang, locale) in [("en", "en_US"), ("fr", "fr_FR"), ("de", "de_DE"), ("tr", "tr_TR")] {
			_ = open("library", lang: lang, locale: locale)
			shot("20-library-\(lang)")
			_ = open("install", lang: lang, locale: locale, extra: ["-progress", "0.42", "-waiting", "1"])
			shot("21-install-\(lang)", after: 4)
		}
		_ = open("signing", lang: "fr", locale: "fr_FR")
		shot("22-signing-fr", after: 2.6)
		// التونسية تُختار باليد والهاتف عربي
		_ = open("library", forced: "tounsi")
		shot("30-library-tounsi")
		_ = open("install", forced: "tounsi", extra: ["-progress", "0.78"])
		shot("31-install-tounsi", after: 5.5)
		_ = open("settings", forced: "tounsi")
		shot("32-settings-tounsi")
		_ = open("signing", forced: "tounsi")
		shot("33-signing-tounsi", after: 2.6)
		// عربية مختارة باليد والهاتف إنجليزي
		_ = open("library", lang: "en", locale: "en_US", forced: "ar")
		shot("34-library-forced-ar")
		_ = open("settings", lang: "en", locale: "en_US", forced: "fr")
		shot("35-settings-forced-fr")
	}

	func test3Island() throws {
		let app = open("island")
		let t0 = Date()
		let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
		func at(_ second: TimeInterval) {
			let wait = second - Date().timeIntervalSince(t0)
			if wait > 0 { Thread.sleep(forTimeInterval: wait) }
		}
		func save(_ name: String) {
			try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/kh-\(name).png"))
		}
		func expanded(_ name: String) {
			board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.2)
			Thread.sleep(forTimeInterval: 0.8)
			save(name)
			board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()
			Thread.sleep(forTimeInterval: 1.2)
		}
		at(1.5)
		save("40-island-in-app")
		XCUIDevice.shared.press(.home)
		at(8)
		save("41-island-compact-early")
		at(34)
		save("42-island-compact-waiting")
		at(35)
		expanded("43-island-expanded-waiting")
		at(47)
		save("44-island-compact-installing")
		at(47.5)
		expanded("45-island-expanded-installing")
		at(60)
		save("46-island-compact-done")
		at(60.5)
		expanded("47-island-expanded-done")
		// شاشة القفل
		at(66)
		let lock = NSSelectorFromString("pressLockButton")
		if XCUIDevice.shared.responds(to: lock) {
			XCUIDevice.shared.perform(lock)
			Thread.sleep(forTimeInterval: 2)
			XCUIDevice.shared.perform(lock)
			Thread.sleep(forTimeInterval: 9)
			save("48-island-lock-screen")
			XCUIDevice.shared.press(.home)
			Thread.sleep(forTimeInterval: 2)
		}
		at(108)
		save("49-island-gone")
		app.activate()
		Thread.sleep(forTimeInterval: 1.5)
		save("50-back-in-app")
	}
}
