import CoreImage
import PDFKit
import UIKit
import Vision

/// تحويل الصور إلى وثيقة، وإلى صفحات تُعرض
enum Paper {
    static func pdf(_ images: [UIImage]) -> Data { pdf(images.map { Sheet(image: $0) }) }

    /// الصفحة التي نعرف مقاسها تُحفظ بحجمها الحقيقي، فتخرج من الطابعة بحجم الوثيقة نفسها
    static func pdf(_ sheets: [Sheet]) -> Data {
        let r = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842))
        return r.pdfData { ctx in
            for s in sheets {
                let im = shrink(s.image, to: 2600)
                let j = im.jpegData(compressionQuality: 0.88).flatMap(UIImage.init(data:)) ?? im
                let k = 842 / max(im.size.width, im.size.height)
                let page = s.mm.map { CGRect(x: 0, y: 0, width: $0.width * 72 / 25.4, height: $0.height * 72 / 25.4) }
                    ?? CGRect(x: 0, y: 0, width: im.size.width * k, height: im.size.height * k)
                ctx.beginPage(withBounds: page, pageInfo: [:])
                j.draw(in: page)
            }
        }
    }

    /// صورة مستقيمة بحجم معقول
    static func shrink(_ im: UIImage, to side: CGFloat) -> UIImage {
        let w = im.size.width * im.scale, h = im.size.height * im.scale
        let k = min(1, side / max(w, h, 1))
        let size = CGSize(width: max(1, (w * k).rounded()), height: max(1, (h * k).rounded()))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: size, format: f).image { c in
            UIColor.white.setFill()
            c.fill(CGRect(origin: .zero, size: size))
            im.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    static func images(_ url: URL, limit: Int, side: CGFloat = 1600) -> [UIImage] {
        guard let d = PDFDocument(url: url) else { return [] }
        return pages(d, limit: limit, side: side)
    }
    static func images(_ data: Data, limit: Int, side: CGFloat = 1600) -> [UIImage] {
        guard let d = PDFDocument(data: data) else { return [] }
        return pages(d, limit: limit, side: side)
    }
    private static func pages(_ d: PDFDocument, limit: Int, side: CGFloat) -> [UIImage] {
        // ملف طويل: صفحات أخف حتى لا تمتلئ الذاكرة
        let side = d.pageCount > 6 ? min(side, 1000) : side
        return (0..<min(limit, d.pageCount)).compactMap { i in
            d.page(at: i).map { draw($0, side: side) }
        }
    }

    /// صفحة واحدة صورةً، أطول ضلع فيها side
    static func draw(_ p: PDFPage, side: CGFloat) -> UIImage {
        let b = size(p), k = side / max(b.width, b.height, 1)
        let s = CGSize(width: max(1, (b.width * k).rounded()), height: max(1, (b.height * k).rounded()))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: s, format: f).image { c in
            UIColor.white.setFill()
            c.fill(CGRect(origin: .zero, size: s))
            c.cgContext.interpolationQuality = .high
            c.cgContext.translateBy(x: 0, y: s.height)
            c.cgContext.scaleBy(x: s.width / b.width, y: -s.height / b.height)
            p.draw(with: .cropBox, to: c.cgContext)
        }
    }
    /// مقاس الصفحة كما تراها، بعد دورانها
    static func size(_ p: PDFPage) -> CGSize {
        let b = p.bounds(for: .cropBox).size
        return p.rotation % 180 == 0 ? b : CGSize(width: b.height, height: b.width)
    }

    /// يقص الصورة على حواف الوثيقة إذا كانت واضحة
    static func cropped(_ image: UIImage) -> UIImage? {
        guard let cg = shrink(image, to: 3200).cgImage else { return nil }
        let q = VNDetectDocumentSegmentationRequest()
        try? VNImageRequestHandler(cgImage: cg).perform([q])
        guard let o = q.results?.first, o.confidence > 0.85 else { return nil }
        let area = o.boundingBox.width * o.boundingBox.height
        guard area > 0.12, area < 0.93 else { return nil }
        let s = CGSize(width: cg.width, height: cg.height)
        func v(_ p: CGPoint) -> CIVector { CIVector(x: p.x * s.width, y: p.y * s.height) }
        let out = CIImage(cgImage: cg).applyingFilter("CIPerspectiveCorrection", parameters: [
            "inputTopLeft": v(o.topLeft), "inputTopRight": v(o.topRight),
            "inputBottomLeft": v(o.bottomLeft), "inputBottomRight": v(o.bottomRight)
        ])
        return CIContext().createCGImage(out, from: out.extent).map { UIImage(cgImage: $0) }
    }

    /// لون الغلاف الغالب، داكن بما يكفي ليُقرأ فوقه الذهبي
    static func mainColor(_ im: UIImage) -> [Double]? {
        guard let cg = shrink(im, to: 200).cgImage else { return nil }
        let ci = CIImage(cgImage: cg)
        let inner = ci.extent.insetBy(dx: ci.extent.width * 0.08, dy: ci.extent.height * 0.08)
        let a = ci.applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: inner)])
        var px = [UInt8](repeating: 0, count: 4)
        CIContext(options: [.workingColorSpace: NSNull()]).render(a, toBitmap: &px, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: nil)
        let c = px.prefix(3).map { Double($0) / 255 }
        let l = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
        let k = l > 0.26 ? 0.26 / l : 1
        return c.map { min(1, $0 * k) }
    }
}

/// سطور الأرقام والأسهم أسفل الجواز والإقامة. تُقرأ داخل الهاتف ولا تُرسل إلى أي مكان
struct MRZ: Equatable {
    var number: String
    var holder: String
    var country: String      // رمز الدولة، مثل TUN
    var expiry: Date?
    var kind: DocKind = .passport

    static func read(_ image: UIImage) async -> MRZ? {
        guard let cg = Paper.shrink(image, to: 2600).cgImage else { return nil }
        return await Task.detached(priority: .userInitiated) {
            let q = VNRecognizeTextRequest()
            q.recognitionLevel = .accurate
            q.usesLanguageCorrection = false
            q.recognitionLanguages = ["en-US"]
            try? VNImageRequestHandler(cgImage: cg).perform([q])
            let lines = (q.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }
                .compactMap { $0.topCandidates(1).first?.string }
            return MRZ.parse(lines)
        }.value
    }

    /// مكان السطور في الصورة، بالبكسل ومن أعلى اليسار
    static func locate(_ cg: CGImage) -> (mrz: MRZ, box: CGRect)? { look(cg).hit }

    static func look(_ cg: CGImage) -> (hit: (mrz: MRZ, box: CGRect)?, lines: Int) {
        let q = VNRecognizeTextRequest()
        q.recognitionLevel = .accurate
        q.usesLanguageCorrection = false
        q.recognitionLanguages = ["en-US"]
        try? VNImageRequestHandler(cgImage: cg).perform([q])
        let seen = (q.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }
        guard let hit = find(seen.map { $0.topCandidates(1).first?.string ?? "" }) else { return (nil, seen.count) }
        let b = hit.rows.map { seen[$0].boundingBox }.reduce(CGRect.null) { $0.union($1) }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        return ((hit.mrz, CGRect(x: b.minX * w, y: (1 - b.maxY) * h, width: b.width * w, height: b.height * h)), seen.count)
    }

    static func parse(_ raw: [String]) -> MRZ? { find(raw)?.mrz }

    static func find(_ raw: [String]) -> (mrz: MRZ, rows: [Int])? {
        let kept = raw.enumerated().map { i, l in
            (row: i, text: String(l.uppercased().replacingOccurrences(of: "«", with: "<<").replacingOccurrences(of: "‹", with: "<")
                .filter { $0 == "<" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }))
        }.filter { $0.text.count >= 26 }
        let lines = kept.map(\.text)

        // جواز: سطران من ٤٤
        for i in lines.indices.dropLast() where lines[i].hasPrefix("P") && lines[i].contains("<") && (38...46).contains(lines[i].count) {
            let a = pad(lines[i], 44), b = pad(lines[i + 1], 44)
            guard (38...46).contains(lines[i + 1].count), let exp = date(b, 21, 27) else { continue }
            let num = part(b, 0, 9)
            guard check(num) == digit(b, 9) || check(part(b, 21, 27)) == digit(b, 27) else { continue }
            return (MRZ(number: num.replacingOccurrences(of: "<", with: ""), holder: names(part(a, 5, 44)), country: part(a, 2, 5).replacingOccurrences(of: "<", with: ""), expiry: exp), kept[i...(i + 1)].map(\.row))
        }
        // بطاقة: ثلاثة أسطر من ٣٠
        for i in lines.indices.dropLast(2) where "IAC".contains(lines[i].prefix(1)) && (28...32).contains(lines[i].count) {
            let a = pad(lines[i], 30), b = pad(lines[i + 1], 30), c = pad(lines[i + 2], 30)
            guard (28...32).contains(lines[i + 1].count), let exp = date(b, 8, 14) else { continue }
            let num = part(a, 5, 14)
            guard check(num) == digit(a, 14) || check(part(b, 8, 14)) == digit(b, 14) else { continue }
            return (MRZ(number: num.replacingOccurrences(of: "<", with: ""), holder: names(String(c)), country: part(a, 2, 5).replacingOccurrences(of: "<", with: ""), expiry: exp, kind: a[0] == "A" || a[1] == "R" || a[1] == "T" ? .residence : .identity), kept[i...(i + 2)].map(\.row))
        }
        return nil
    }

    private static func pad(_ s: String, _ n: Int) -> [Character] { Array(s.padding(toLength: n, withPad: "<", startingAt: 0)) }
    private static func part(_ s: [Character], _ a: Int, _ b: Int) -> String { String(s[a..<b]) }
    private static func asDigits(_ s: String) -> String {
        String(s.map { ["O": "0", "Q": "0", "D": "0", "I": "1", "L": "1", "Z": "2", "S": "5", "B": "8", "G": "6"][$0] ?? $0 })
    }
    private static func digit(_ s: [Character], _ i: Int) -> Int? { Int(asDigits(String(s[i]))) }

    static func check(_ s: String) -> Int {
        zip(s, 0...).reduce(0) { sum, p in
            let v = p.0 == "<" ? 0 : p.0.wholeNumberValue ?? Int(p.0.asciiValue ?? 65) - 55
            return sum + v * [7, 3, 1][p.1 % 3]
        } % 10
    }
    private static func date(_ s: [Character], _ a: Int, _ b: Int) -> Date? {
        let t = Array(asDigits(part(s, a, b)))
        guard let y = Int(String(t[0..<2])), let m = Int(String(t[2..<4])), let d = Int(String(t[4..<6])), (1...12).contains(m), (1...31).contains(d) else { return nil }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: 2000 + y, month: m, day: d, hour: 12))
    }
    private static func names(_ s: String) -> String {
        let p = s.components(separatedBy: "<<").map { $0.split(separator: "<").joined(separator: " ").capitalized }.filter { !$0.isEmpty }
        guard let family = p.first else { return "" }
        return p.count > 1 ? p[1] + " " + family : family
    }

    var countryName: String {
        ["TUN": "تونس", "DZA": "الجزائر", "MAR": "المغرب", "LBY": "ليبيا", "EGY": "مصر", "ITA": "إيطاليا", "FRA": "فرنسا", "D": "ألمانيا", "DEU": "ألمانيا", "AUT": "النمسا", "CHE": "سويسرا", "TUR": "تركيا"][country] ?? ""
    }
}

extension Paper {
    /// نص الملف سطرًا سطرًا، إذا كان نصًا حقيقيًا لا صورة
    static func text(_ d: Data) -> [String] {
        guard let p = PDFDocument(data: d) else { return [] }
        let s = (0..<min(6, p.pageCount)).compactMap { p.page(at: $0)?.string }.joined(separator: "\n")
        return s.count > 60 ? s.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } : []
    }
    /// نص الصفحات إذا كانت كلها نصًا حقيقيًا، وهو سريع. وإلا فارغ
    static func quick(_ d: Data) -> [String]? {
        guard let p = PDFDocument(data: d), p.pageCount > 0 else { return nil }
        let l = (0..<min(40, p.pageCount)).map { p.page(at: $0)?.string ?? "" }
        return l.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).count > 20 } ? l : nil
    }
    /// نص كل صفحة للبحث: من الملف نفسه، أو من صورته
    static func searchable(_ d: Data) -> [String] {
        guard let p = PDFDocument(data: d) else { return [] }
        return (0..<min(40, p.pageCount)).map { i in
            autoreleasepool {
                if let s = p.page(at: i)?.string, s.trimmingCharacters(in: .whitespacesAndNewlines).count > 20 { return s }
                guard let one = p.page(at: i).flatMap({ g -> Data? in let q = PDFDocument(); q.insert(g.copy() as! PDFPage, at: 0); return q.dataRepresentation() }),
                      let im = images(one, limit: 1, side: 2000).first else { return "" }
                return DocReader.words(im).joined(separator: "\n")
            }
        }
    }
    /// صفحة مكتوبة، لتذكرة أدخلتها بيدك بلا ملف
    static func note(_ lines: [String]) -> Data {
        UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { c in
            c.beginPage()
            let s = NSMutableParagraphStyle()
            s.alignment = .right
            s.baseWritingDirection = .rightToLeft
            s.lineSpacing = 12
            (lines.joined(separator: "\n") as NSString).draw(in: CGRect(x: 60, y: 70, width: 475, height: 700), withAttributes: [.font: UIFont.systemFont(ofSize: 20), .paragraphStyle: s])
        }
    }

    static func merge(_ a: Data?, _ b: Data) -> Data? {
        guard let new = PDFDocument(data: b), !new.isLocked, new.pageCount > 0 else { return nil }
        guard let a else { return b }
        guard let base = PDFDocument(data: a) else { return nil }
        for i in 0..<new.pageCount { if let p = new.page(at: i) { base.insert(p, at: base.pageCount) } }
        return base.dataRepresentation()
    }
    static func removing(_ i: Int, from d: Data) -> Data? {
        guard let p = PDFDocument(data: d), p.pageCount > 1, i < p.pageCount else { return nil }
        p.removePage(at: i)
        return p.dataRepresentation()
    }
}
