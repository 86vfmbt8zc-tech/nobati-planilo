import XCTest

final class WalletUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() { continueAfterFailure = false; app = XCUIApplication() }
    private func shot(_ n: String) { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/kz-\(n).png")) }
    private func open(_ extra: String...) { app.launchArguments = ["-demo", "-AppleLanguages", "(ar)", "-AppleLocale", "ar_TN"] + extra; app.launch() }

    func test1Wallet() {
        open()
        let pass = app.buttons["card-passport"]
        XCTAssertTrue(pass.waitForExistence(timeout: 20))
        sleep(2)
        shot("1-wallet")
        pass.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        let mark = app.descendants(matching: .any)["open-mark"]
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        sleep(1)
        shot("2-shut")
        let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.80)), b = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        a.press(forDuration: 0.05, thenDragTo: b)
        usleep(500_000)
        shot("3-asking")
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 8))
        sleep(2)
        shot("4-open")
        app.swipeUp()
        app.buttons["رمز"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["code"].waitForExistence(timeout: 6))
        sleep(1)
        shot("17-code")
        app.buttons["الرقم"].firstMatch.tap()
        sleep(1)
        shot("18-bars")
        app.buttons["تم"].tap()
        sleep(1)
        app.buttons["إغلاق"].tap()
        sleep(1)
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
        app.buttons["إغلاق"].tap()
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
        mark.tap()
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
        mark.tap()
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
        XCTAssertTrue(app.buttons["الإعدادات"].waitForExistence(timeout: 20))
        app.buttons["الإعدادات"].tap()
        sleep(2)
        shot("10-settings")
        app.swipeUp(velocity: .slow)
        sleep(1)
        shot("19-marks")
    }

    func test4Direct() {
        open()
        XCTAssertTrue(app.buttons["card-passport"].waitForExistence(timeout: 20))
        sleep(1)
        app.open(URL(string: "khazna://passport")!)
        XCTAssertTrue(app.descendants(matching: .any)["page"].waitForExistence(timeout: 12))
        sleep(1)
        shot("11-direct")
    }
}
