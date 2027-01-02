import CoreImage.CIFilterBuiltins
import UIKit
import Vision

/// القراءة كلها داخل الهاتف: نص الصورة، ثم سطور الجواز، ثم قواعد معروفة،
/// ثم ذكاء أبل المحلي لما بقي ناقصًا إذا كان متاحًا في الهاتف
enum DocReader {
    /// ما في صورة واحدة: أسطرها ورموزها، وسطور الجواز إن وُجدت
    struct Page { var lines: [String] = []; var codes: [DocCode] = []; var mrz: MRZ? }

    static func look(_ im: UIImage) async -> Page {
        var p = Page(mrz: await MRZ.read(im))
        let s = await scan(im, text: p.mrz?.kind != .passport)
        p.lines = s.lines
        p.codes = s.codes
        return p
    }

    /// text: نص الملف نفسه إذا كان فيه نص، فهو أدق من قراءة الصورة
    static func read(_ images: [UIImage], hint: DocKind?, text: [String] = []) async -> Reading {
        var l: [Page] = []
        for im in images.prefix(3) { l.append(await look(im)) }
        return await grasp(l, hint: hint, text: text, photo: images.first)
    }

    static func grasp(_ pages: [Page], hint: DocKind?, text: [String] = [], photo: UIImage? = nil) async -> Reading {
        var out = Reading()
        var all = pages.flatMap(\.lines)
        for c in pages.flatMap(\.codes) where !out.codes.contains(c) { out.codes.append(c) }
        if let m = pages.lazy.compactMap(\.mrz).first {        // سطور الجواز أدق من أي قراءة أخرى
            out.kind = m.kind != .passport && kind(all.joined(separator: "\n")) == .residence ? .residence : m.kind
            out.holder = m.holder
            out.number = m.number
            out.country = m.countryName.isEmpty ? m.country : m.countryName
            out.expiry = m.expiry
            out.stamped = m.kind == .passport
            return out
        }
        if hint == nil || hint == .ticket, ticket(text, &out) || ticket(all, &out) { return out }
        if !text.isEmpty { all = text }
        if hint == nil || hint == .hotel, var h = Booking.text(all), h.kind == .hotel { h.codes = out.codes; return h }
        // قطار أو حافلة: من محطة إلى محطة بتاريخ وساعة
        if hint == nil || hint == .ticket, var t = Booking.train(all) { t.codes = out.codes; return t }
        let r = parse(all, hint: hint)
        out.kind = r.kind; out.holder = r.holder; out.number = r.number; out.expiry = r.expiry; out.country = r.country; out.title = r.title
        await Smart.fill(all, hint, &out)
        // من أي بلد: من النص، ثم بعين ذكاء أبل إذا لم يكفِ
        if let k = hint ?? out.kind, Nation.kinds.contains(k) || out.title == "البطاقة الصحية" {
            if out.country.isEmpty { out.country = Origin.nation(all)?.name ?? "" }
            if out.country.isEmpty, let p = photo { out.country = await Smart.see(p, all).nation?.name ?? "" }
        }
        return out
    }

    /// نص صورة واحدة بكل اللغات المتاحة
    static func words(_ im: UIImage) -> [String] { im.cgImage.map { rows(seen($0)) } ?? [] }
    /// قراءة ثانية لصورة لم نجد فيها ما نبحث عنه: الأخضر وحده يُظهر الحبر الوردي، ثم نصفًا نصفًا مكبّرًا، ثم مقلوبة.
    /// تقف عند أول قراءة تكفي
    static func harder(_ im: UIImage, enough: ([String]) -> Bool) -> [String] {
        guard let cg = Paper.shrink(im, to: 2600).cgImage else { return [] }
        let base = CIImage(cgImage: cg), ctx = CIContext(), g = CIVector(x: 0, y: 1, z: 0, w: 0)
        let ink = base.applyingFilter("CIColorMatrix", parameters: ["inputRVector": g, "inputGVector": g, "inputBVector": g])
            .applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.7, kCIInputSaturationKey: 0])
        let w = base.extent.width, h = base.extent.height
        func half(_ c: CIImage, _ y: CGFloat) -> CIImage {
            c.cropped(to: CGRect(x: 0, y: y, width: w, height: h * 0.55)).transformed(by: CGAffineTransform(translationX: 0, y: -y))
                .applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: 1.8])
        }
        var got: [String] = []
        func read(_ c: CIImage) -> Bool {
            autoreleasepool { if let o = ctx.createCGImage(c, from: c.extent.integral) { got += rows(seen(o)) } }
            return enough(got)
        }
        if read(ink) { return got }
        for c in [half(ink, h * 0.45), half(base, h * 0.45), half(ink, 0)] where read(c) { return got }
        for o in [CGImagePropertyOrientation.left, .right, .down] where read(ink.oriented(o)) { return got }
        return got
    }

    /// كل كلمة ومكانها في الصورة
    static func boxes(_ im: UIImage) async -> [(String, CGRect)] {
        guard let cg = Paper.shrink(im, to: 2600).cgImage else { return [] }
        return await Task.detached(priority: .userInitiated) { seen(cg) }.value
    }
    static var languages: [String] { (try? VNRecognizeTextRequest().supportedRecognitionLanguages()) ?? [] }

    /// نموذج العربية في الهاتف غير نموذج الحروف اللاتينية، ولا يعملان معًا.
    /// فنقرأ الصورة مرتين، ونأخذ من كل قراءة ما تحسنه
    static func seen(_ cg: CGImage) -> [(String, CGRect)] {
        let latin = ask(cg, ["it-IT", "fr-FR", "en-US", "de-DE"]), arab = ask(cg, ["ar-SA"]).filter { Find.arabic($0.text) >= 2 }
        // حروف لاتينية بلا معنى في مكان كلمة عربية: قراءة خاطئة لها
        let good = latin.filter { w in !arab.contains { a in
            let c = a.box.intersection(w.box)
            return !c.isNull && c.width * c.height > w.box.width * w.box.height * 0.5 && w.sure <= a.sure
        } }
        return (good + arab).map { ($0.text, $0.box) }
    }
    static func ask(_ cg: CGImage, _ langs: [String], fix: Bool = false) -> [(text: String, box: CGRect, sure: Float)] {
        let t = VNRecognizeTextRequest()
        t.recognitionLevel = .accurate
        t.usesLanguageCorrection = fix
        let want = langs.filter(Set((try? t.supportedRecognitionLanguages()) ?? []).contains)
        guard !want.isEmpty else { return [] }
        t.recognitionLanguages = want
        try? VNImageRequestHandler(cgImage: cg).perform([t])
        return (t.results ?? []).compactMap { o in o.topCandidates(1).first.map { ($0.string, o.boundingBox, $0.confidence) } }
    }

    private static func scan(_ image: UIImage, text: Bool) async -> (lines: [String], codes: [DocCode]) {
        guard let cg = Paper.shrink(image, to: 2600).cgImage else { return ([], []) }
        return await Task.detached(priority: .userInitiated) {
            let b = VNDetectBarcodesRequest()
            #if targetEnvironment(simulator)
            b.revision = VNDetectBarcodesRequestRevision1     // المحاكي لا يشغّل النسخة الأحدث
            #endif
            try? VNImageRequestHandler(cgImage: cg).perform([b])
            let lines = text ? rows(seen(cg)) : []
            let codes = (b.results ?? []).compactMap { o -> DocCode? in
                guard let s = o.payloadStringValue, !s.isEmpty else { return nil }
                switch o.symbology {
                case .qr: return DocCode(shape: .qr, text: s)
                case .aztec: return DocCode(shape: .aztec, text: s)
                case .pdf417: return DocCode(shape: .pdf417, text: s)
                case .code128: return DocCode(shape: .bars, text: s)
                default: return nil
                }
            }
            return (lines, codes)
        }.value
    }

    /// تذكرة سفر: من رمز بطاقة الصعود ومن النص معًا. الرمز فيه المقعد، والنص فيه الساعة
    private static func ticket(_ lines: [String], _ out: inout Reading) -> Bool {
        let t = TicketText.parse(lines)
        guard let c = out.codes.lazy.compactMap({ BoardingCode.parse($0.text) }).first else {
            guard !t.flights.isEmpty else { return false }
            out.kind = .ticket; out.flights = t.flights; out.holder = t.holder; out.number = t.booking
            return true
        }
        out.kind = .ticket
        out.holder = c.holder
        out.number = c.booking
        out.flights = c.flights.map { f in
            var f = f
            if let s = t.flights.first(where: { $0.from == f.from && $0.to == f.to }) {
                f.depart = s.depart ?? f.depart
                f.arrive = s.arrive
                f.boarding = s.boarding
                f.gate = s.gate
            }
            return f
        }
        return true
    }
}

/// رسم الرموز
enum CodeArt {
    static func image(_ c: DocCode) -> UIImage? {
        var out: CIImage?
        switch c.shape {
        case .qr:
            let f = CIFilter.qrCodeGenerator()
            f.message = Data(c.text.utf8)
            f.correctionLevel = "M"
            out = f.outputImage
        case .aztec:
            let f = CIFilter.aztecCodeGenerator()
            f.message = Data(c.text.utf8)
            out = f.outputImage
        case .pdf417:
            let f = CIFilter.pdf417BarcodeGenerator()
            f.message = Data(c.text.utf8)
            out = f.outputImage
        case .bars:
            guard let d = c.text.data(using: .ascii) else { return nil }
            let f = CIFilter.code128BarcodeGenerator()
            f.message = d
            f.quietSpace = 4
            f.barcodeHeight = 60
            out = f.outputImage
        }
        guard let o = out?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)), let cg = CIContext().createCGImage(o, from: o.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// بياناتك في رمز واحد. الكلمات بالإنجليزية لأن من يقرأه غالبًا موظف استقبال أو نظام أجنبي
    static func card(_ d: Doc) -> DocCode? {
        guard ![.bank, .ticket, .hotel].contains(d.kind), !d.number.isEmpty || !d.holder.isEmpty else { return nil }
        var l = [String]()
        if !d.holder.isEmpty { l.append("Name: " + d.holder) }
        if !d.number.isEmpty { l.append((d.kind == .passport ? "Passport No: " : "Document No: ") + d.number) }
        if !d.country.isEmpty { l.append("Issued by: " + (Nation.named(d.country)?.en ?? d.country)) }
        if let e = d.expiry {
            let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: e)
            l.append(String(format: "Expires: %04d-%02d-%02d", locale: Locale(identifier: "en_US_POSIX"), c.year!, c.month!, c.day!))
        }
        return DocCode(shape: .qr, text: l.joined(separator: "\n"))
    }
    static func bars(_ d: Doc) -> DocCode? {
        ![.bank, .ticket].contains(d.kind) && !d.number.isEmpty && d.number.allSatisfy(\.isASCII) ? DocCode(shape: .bars, text: d.number) : nil
    }
}
