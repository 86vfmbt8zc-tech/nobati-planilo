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
