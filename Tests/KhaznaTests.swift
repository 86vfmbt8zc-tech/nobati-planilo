import PDFKit
import XCTest
@testable import Khazna

@MainActor
final class KhaznaTests: XCTestCase {
    private var dir: URL!
    private func vault(_ n: String = "a") -> Vault {
        let v = Vault(privateDir: dir.appendingPathComponent(n + "/p"), filesDir: dir.appendingPathComponent(n + "/f"), quiet: true)
        v.load()
        return v
    }
    private func image(_ c: UIColor = .systemTeal, _ s: CGSize = CGSize(width: 600, height: 400)) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: s, format: f).image { x in c.setFill(); x.fill(CGRect(origin: .zero, size: s)) }
    }
    override func setUp() async throws { dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    // عيّنة المنظمة الدولية للطيران المدني المنشورة، لشخص غير حقيقي
    func testPassportLines() throws {
        let m = try XCTUnwrap(MRZ.parse(["PASSPORT", "P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", "L898902C36UTO7408122F1204159ZE184226B<<<<<10"]))
        XCTAssertEqual(m.number, "L898902C3")
        XCTAssertEqual(m.holder, "Anna Maria Eriksson")
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: try XCTUnwrap(m.expiry))
        XCTAssertEqual([c.year, c.month, c.day], [2012, 4, 15])
    }
    func testCardLines() throws {
        let m = try XCTUnwrap(MRZ.parse(["I<UTOD231458907<<<<<<<<<<<<<<<", "7408122F1204159UTO<<<<<<<<<<<6", "ERIKSSON<<ANNA<MARIA<<<<<<<<<<"]))
        XCTAssertEqual(m.number, "D23145890")
        XCTAssertEqual(m.holder, "Anna Maria Eriksson")
    }
    func testRejectsWrongCheckDigits() {
        XCTAssertNil(MRZ.parse(["P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", "L898902C35UTO7408122F1204158ZE184226B<<<<<10"]))
        XCTAssertNil(MRZ.parse(["عقد كراء", "HELLO WORLD THIS IS A LONG LINE OF TEXT"]))
    }

    private func day(_ d: Date?) -> [Int?] {
        guard let d else { return [] }
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: d)
        return [c.year, c.month, c.day]
    }
    func testReadsLicense() {
        let r = DocReader.parse(["PATENTE DI GUIDA REPUBBLICA ITALIANA", "1. ROSSI", "2. MARIO", "3. 01/02/90 ROMA (RM)", "4a. 12/03/2025 4c. MIT-UCO", "4b. 01/02/2035", "5. U1A23456B"], hint: nil)
        XCTAssertEqual(r.kind, .license)
        XCTAssertEqual(DocReader.parse(["1. ROSSI", "2. MARIO", "4b. 01/02/2035", "5. U1A23456B"], hint: .license).holder, "Mario Rossi")
        XCTAssertEqual(r.number, "U1A23456B")
        XCTAssertEqual(day(r.expiry), [2035, 2, 1])
    }
    func testReadsInsurance() {
        let r = DocReader.parse(["COMPAGNIA ASSICURAZIONI", "Nome: MARIO ROSSI", "Polizza n° 12/3456789", "Decorrenza 01/01/2031", "Scadenza 31.12.2031"], hint: nil)
        XCTAssertEqual(r.kind, .insurance)
        XCTAssertEqual(r.number, "12/3456789")
        XCTAssertEqual(day(r.expiry), [2031, 12, 31])
    }
    func testReadsBankCardAndArabicDigits() {
        let r = DocReader.parse(["BANCA", "4111 1111 1111 1111", "VALID THRU 09/31"], hint: nil)
        XCTAssertEqual(r.kind, .bank)
        XCTAssertEqual(r.number, "4111111111111111")
        XCTAssertEqual(day(r.expiry), [2031, 9, 30])
        XCTAssertEqual(DocReader.parse(["بطاقة التعريف الوطنية", "٠١٢٣٤٥٦٧"], hint: nil).number, "01234567")
        XCTAssertTrue(DocReader.parse(["مرحبا", "نص بلا بيانات"], hint: nil).isEmpty)
    }
    /// من الصورة إلى الحقول: عيّنة الطيران المدني المنشورة مرسومة ثم مقروءة
    func testReadsPassportPicture() async throws {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let s = CGSize(width: 1500, height: 1050)
        let im = UIGraphicsImageRenderer(size: s, format: f).image { c in
            UIColor.white.setFill(); c.fill(CGRect(origin: .zero, size: s))
            let a: [NSAttributedString.Key: Any] = [.font: UIFont(name: "Menlo-Regular", size: 52)!, .foregroundColor: UIColor.black]
            ("SPECIMEN" as NSString).draw(at: CGPoint(x: 60, y: 80), withAttributes: a)
            ("P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<" as NSString).draw(at: CGPoint(x: 60, y: 860), withAttributes: a)
            ("L898902C36UTO7408122F1204159ZE184226B<<<<<10" as NSString).draw(at: CGPoint(x: 60, y: 940), withAttributes: a)
        }
        let r = await DocReader.read([im], hint: nil)
        XCTAssertEqual(r.kind, .passport)
        XCTAssertEqual(r.number, "L898902C3")
        XCTAssertEqual(r.holder, "Anna Maria Eriksson")
        XCTAssertEqual(day(r.expiry), [2012, 4, 15])
    }
    /// جواز مفتوح مرسوم بمقاسه: الصفحة العليا زرقاء وصفحة البيانات عاجية، ١٢ بكسلًا للمليمتر
    private func spread(onlyData: Bool = false) -> UIImage {
        let k: CGFloat = 12, f = UIGraphicsImageRendererFormat(); f.scale = 1
        let top: CGFloat = onlyData ? 0 : 88, s = CGSize(width: 125 * k, height: (top + 88) * k)
        return UIGraphicsImageRenderer(size: s, format: f).image { c in
            UIColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: s))
            UIColor(red: 0.97, green: 0.97, blue: 0.90, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: top * k, width: s.width, height: 88 * k))
            let font = UIFont(name: "Menlo-Regular", size: 2.54 * k / 0.602)!
            let a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
            for (i, l) in ["P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<", "L898902C36UTO7408122F1204159ZE184226B<<<<<10"].enumerated() {
                let mid = (top + 88 - 14.7 + CGFloat(i) * 6.35) * k
                (l as NSString).draw(at: CGPoint(x: 6.5 * k, y: mid - font.lineHeight / 2), withAttributes: a)
            }
        }
    }
    private func expectDataPage(_ out: Sheet, _ what: String) throws {
        XCTAssertEqual(out.mm, Straighten.passport, what)
        XCTAssertEqual(out.image.size, CGSize(width: 2500, height: 1760), what)
        XCTAssertEqual(MRZ.locate(try XCTUnwrap(out.image.cgImage))?.mrz.number, "L898902C3", what)
        // ثلاثة مليمترات تحت الحافة العليا: من صفحة البيانات لا من التي فوقها
        let cut = try XCTUnwrap(out.image.cgImage?.cropping(to: CGRect(x: 1200, y: 60, width: 4, height: 4)))
        XCTAssertGreaterThan(try XCTUnwrap(UIImage(cgImage: cut).pixel())[0], 200, what)
    }
    func testCutsDataPageToSize() throws {
        for turn in [CGImagePropertyOrientation.up, .down, .right] {
            let photo = UIImage(cgImage: try XCTUnwrap(Straighten.turned(try XCTUnwrap(spread().cgImage), turn)))
            try expectDataPage(Straighten.run(photo, kind: .passport, scanned: turn == .up), "دوران \(turn.rawValue)")
        }
        // والملف بحجم الجواز الحقيقي
        let b = try XCTUnwrap(PDFDocument(data: Paper.pdf([Straighten.run(spread(), kind: nil)]))?.page(at: 0)).bounds(for: .cropBox)
        XCTAssertEqual(b.width / 72 * 25.4, 125, accuracy: 0.1)
        XCTAssertEqual(b.height / 72 * 25.4, 88, accuracy: 0.1)
    }
    /// صورة عادية من الهاتف: الصفحة مائلة فوق طاولة داكنة
    func testStraightensPhotoOnTable() throws {
        let page = spread(onlyData: true), f = UIGraphicsImageRendererFormat(); f.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 2400, height: 1800), format: f).image { c in
            UIColor(red: 0.20, green: 0.14, blue: 0.10, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: 0, width: 2400, height: 1800))
            c.cgContext.translateBy(x: 1200, y: 900)
            c.cgContext.rotate(by: 5 * .pi / 180)
            page.draw(at: CGPoint(x: -page.size.width / 2, y: -page.size.height / 2))
        }
        try expectDataPage(Straighten.run(photo, kind: .passport), "على طاولة")
    }
    func testCardSizeWithoutLines() {
        XCTAssertNil(Straighten.run(image(.white, CGSize(width: 1000, height: 1414)), kind: .contract).mm)
        XCTAssertEqual(Straighten.run(image(.brown, CGSize(width: 1600, height: 1000)), kind: .bank).mm, Straighten.card)
    }

    /// الرمز الذي نرسمه يُقرأ من جديد بنفس محتواه
    func testCodesReadBack() async throws {
        var d = Doc(kind: .passport, holder: "Amine Test", number: "X000000", country: "تونس")
        d.expiry = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2031, month: 1, day: 30, hour: 12))
        let c = try XCTUnwrap(CodeArt.card(d))
        XCTAssertTrue(c.text.contains("Expires: 2031-01-30"))
        for code in [c, try XCTUnwrap(CodeArt.bars(d))] {
            let art = try XCTUnwrap(CodeArt.image(code))
            let f = UIGraphicsImageRendererFormat(); f.scale = 1
            let page = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 1600), format: f).image { x in
                UIColor.white.setFill(); x.fill(CGRect(x: 0, y: 0, width: 1600, height: 1600))
                x.cgContext.interpolationQuality = .none
                let k = 1200 / art.size.width
                art.draw(in: CGRect(x: 200, y: 200, width: 1200, height: art.size.height * k))
            }
            let r = await DocReader.read([page], hint: .passport)
            if r.codes.isEmpty { throw XCTSkip("قراءة الرموز لا تعمل في هذا المحاكي") }
            XCTAssertEqual(r.codes, [code])
        }
        XCTAssertNil(CodeArt.card(Doc(kind: .bank, number: "4111111111111111")))
    }

    func testLockedDocStaysOutOfFiles() throws {
        let v = vault()
        var d = Doc(kind: .passport)
        XCTAssertTrue(v.put(d, pdf: Paper.pdf([image()]), cover: nil))
        d = v.docs[0]
        XCTAssertTrue(v.url(d).path.hasPrefix(v.privateDir.path))
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: v.filesDir.path).isEmpty)
        // فتح القفل ينقل الملف إلى «الملفات»، وإرجاعه يخفيه
        d.sensitive = false
        v.put(d, pdf: nil, cover: nil)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: v.filesDir.path), ["جواز سفر.pdf"])
        d = v.docs[0]; d.sensitive = true
        v.put(d, pdf: nil, cover: nil)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: v.filesDir.path).isEmpty)
        XCTAssertTrue(v.fileExists(v.docs[0]))
    }
    func testNamesDoNotCollideAndSurviveReload() throws {
        let v = vault()
        for _ in 0..<2 { v.put(Doc(kind: .contract, title: "عقد / الكراء", sensitive: false), pdf: Paper.pdf([image()]), cover: nil) }
        XCTAssertEqual(Set(v.docs.compactMap(\.fileName)).count, 2)
        let again = vault()
        XCTAssertEqual(again.docs, v.docs)
        v.remove(v.docs[0])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: v.filesDir.path).count, 1)
    }
    func testDroppedFileIsAdopted() throws {
        let v = vault()
        try Paper.pdf([image(), image()]).write(to: v.filesDir.appendingPathComponent("شهادة.pdf"))
        try image().jpegData(compressionQuality: 0.8)!.write(to: v.filesDir.appendingPathComponent("صورة.jpg"))
        v.load()
        XCTAssertEqual(Set(v.docs.map(\.title)), ["شهادة", "صورة"])
        XCTAssertEqual(v.docs.first { $0.title == "شهادة" }?.pages, 2)
        v.load()
        XCTAssertEqual(v.docs.count, 2)
    }
    func testRenamedInFilesIsFollowed() throws {
        let v = vault()
        v.put(Doc(kind: .contract, title: "عقد", number: "7", sensitive: false), pdf: Paper.pdf([image()]), cover: nil)
        try FileManager.default.moveItem(at: v.filesDir.appendingPathComponent("عقد.pdf"), to: v.filesDir.appendingPathComponent("عقد الدار.pdf"))
        v.load()
        XCTAssertEqual(v.docs.count, 1)
        XCTAssertEqual(v.docs[0].title, "عقد الدار")
        XCTAssertEqual(v.docs[0].number, "7")
        XCTAssertTrue(v.fileExists(v.docs[0]))
    }
    func testBrokenIndexIsNotOverwritten() throws {
        let v = vault()
        v.put(Doc(kind: .identity), pdf: Paper.pdf([image()]), cover: nil)
        let index = v.privateDir.appendingPathComponent("index.json")
        try Data("x".utf8).write(to: index)
        let again = vault()
        XCTAssertFalse(again.loaded)
        XCTAssertFalse(again.put(Doc(kind: .other), pdf: Paper.pdf([image()]), cover: nil))
        XCTAssertEqual(try Data(contentsOf: index), Data("x".utf8))
    }

    func testBackupRoundTrip() async throws {
        let v = vault()
        v.put(Doc(kind: .passport, holder: "أمين", number: "NUMBER-X123456"), pdf: Paper.pdf([image()]), cover: image(.systemGreen))
        v.put(Doc(kind: .car, sensitive: false), pdf: Paper.pdf([image()]), cover: nil)
        let file = try await v.makeBackup(password: "سرّ طويل 12")
        XCTAssertNil(file.range(of: Data("NUMBER-X123456".utf8)))
        let w = vault("b")
        do { _ = try await w.restore(file, password: "خطأ"); XCTFail("فُتحت بكلمة خاطئة") } catch { XCTAssertEqual(error.localizedDescription, Backup.Failure.wrongPassword.errorDescription) }
        let n = try await w.restore(file, password: "سرّ طويل 12")
        XCTAssertEqual(n, 2)
        XCTAssertEqual(w.docs.map(\.kind), v.docs.map(\.kind))
        XCTAssertNotNil(w.cover(w.docs[0]))
        _ = try await w.restore(file, password: "سرّ طويل 12")
        XCTAssertEqual(w.docs.count, 2)
    }

    func testMergeAndRemovePages() throws {
        let one = Paper.pdf([image()])
        let two = try XCTUnwrap(Paper.merge(one, Paper.pdf([image(.red)])))
        XCTAssertEqual(PDFDocument(data: two)?.pageCount, 2)
        XCTAssertEqual(PDFDocument(data: try XCTUnwrap(Paper.removing(0, from: two)))?.pageCount, 1)
        XCTAssertNil(Paper.removing(0, from: one))
        XCTAssertNil(Paper.merge(nil, Data("لا".utf8)))
    }
    func testSpans() {
        XCTAssertEqual(spanText(days: 2), "يومين")
        XCTAssertTrue(spanText(days: 7).hasSuffix("أيام"))
        XCTAssertTrue(spanText(days: 30).hasSuffix("يومًا"))
        XCTAssertTrue(spanText(days: 180).hasSuffix("أشهر"))
        var d = Doc(kind: .passport)
        d.expiry = Calendar.current.date(byAdding: .day, value: 100, to: Date())
        XCTAssertEqual(d.validity?.warn, true)
        d.kind = .car
        XCTAssertEqual(d.validity?.warn, false)
    }
}

private extension UIImage {
    func pixel() -> [UInt8]? {
        guard let cg = cgImage else { return nil }
        var p = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        c?.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return p
    }
}
