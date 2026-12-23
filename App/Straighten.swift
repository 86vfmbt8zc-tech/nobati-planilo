import CoreImage
import UIKit
import Vision

extension DocKind {
    /// المقاس الرسمي بالمليمتر: صفحة الجواز والبطاقات. الأوراق الأخرى تبقى كما هي
    var millimeters: CGSize? {
        switch shape {
        case .booklet: return Straighten.passport
        case .card: return Straighten.card
        case .sheet: return nil
        }
    }
}

/// صفحة جاهزة: مستقيمة، ومقصوصة على المقاس الرسمي إذا عرفناه
struct Sheet: Sendable {
    var image: UIImage
    var mm: CGSize?
}

/// يعدّل الصورة كما يفعل قارئ الوثائق: يديرها، يجد صفحة البيانات، ويقصها على مقاسها
enum Straighten {
    static let passport = CGSize(width: 125, height: 88)
    static let card = CGSize(width: 85.6, height: 53.98)
    static func exact(_ mm: CGSize?) -> Bool { mm.map { m in [passport, card].contains { abs($0.width - m.width) < 0.6 && abs($0.height - m.height) < 0.6 } } ?? false }

    /// scanned: صورة من ماسح أبل، قصّها النظام ورأيت أنت حدودها، فلا نقصها مرة ثانية
    static func run(_ photo: UIImage, kind: DocKind?, scanned: Bool = false) -> Sheet {
        let full = Paper.shrink(photo, to: 3200)
        // القص على حواف الوثيقة قد يخطئ، فنحتفظ دائمًا بالصورة الكاملة
        let tries = ([scanned ? nil : Paper.cropped(photo), full] as [UIImage?]).compactMap { $0?.cgImage }
        let known = kind != nil && kind != .other
        let best = Sheet(image: tries.first.map { UIImage(cgImage: $0) } ?? full)

        // سطور الجواز تقول لنا أين الأسفل وأين الصفحة
        if !known || [.passport, .residence, .identity].contains(kind!) {
            look: for t in [CGImagePropertyOrientation.up, .down, .right, .left] {
                for cg in tries {
                    guard let im = turned(cg, t) else { continue }
                    let seen = MRZ.look(im)
                    if let hit = seen.hit, hit.box.width > hit.box.height * 3, hit.box.midY > CGFloat(im.height) / 2,   // السطور دائمًا في أسفل الصفحة
                       let out = page(im, box: hit.box, mm: hit.mrz.kind == .passport ? passport : card) { return out }
                    // نص كثير مقروء بلا سطور جواز: ورقة عادية في وضعها الصحيح
                    if !known, t == .up, seen.lines > 12 { break look }
                }
            }
        }
        // بطاقة بلا سطور: نقيسها على مقاس البطاقات إذا كانت قريبة منه
        guard let mm = kind?.millimeters else { return best }
        let r = mm.width / mm.height
        for cg in tries {
            let a = CGFloat(cg.width) / CGFloat(cg.height)
            if near(a, r) { return Sheet(image: polish(resized(cg, mm)), mm: mm) }
            if near(1 / a, r), let up = [CGImagePropertyOrientation.right, .left].compactMap({ turned(cg, $0) }).max(by: { textAmount($0) < textAmount($1) }) {
                return Sheet(image: polish(resized(up, mm)), mm: mm)
            }
        }
        return best
    }

    /// ملف ممسوح ضوئيًا: يُقص كما تُقص الصور. فارغ إذا كان ورقة عادية أو مقصوصًا من قبل
    static func refit(_ d: Data, _ k: DocKind) -> Data? {
        guard Paper.text(d).isEmpty else { return nil }
        let l = Paper.sheets(d, limit: 5)
        guard (1...4).contains(l.count), !l.allSatisfy({ exact($0.mm) }) else { return nil }
        let out = l.map { exact($0.mm) ? $0 : run($0.image, kind: k == .other ? nil : k) }
        guard out.contains(where: { $0.mm != nil }) else { return nil }
        return Paper.pdf(zip(out, l).map { $0.mm == nil ? $1 : $0 })
    }

    private static func near(_ a: CGFloat, _ r: CGFloat) -> Bool { abs(a / r - 1) < 0.10 }

    /// الصورة كلها هي الصفحة، أو جزء منها نحسب مكانه من السطور
    private static func page(_ im: CGImage, box: CGRect, mm: CGSize) -> Sheet? {
        let w = CGFloat(im.width), h = CGFloat(im.height), r = mm.width / mm.height
        // حروف السطور متباعدة ٢٫٥٤ مم، فعرض السطر يعطينا كم بكسلًا في المليمتر
        let k = box.width / (((mm == passport ? 44 : 30) - 1) * 2.54 + 1.6)
        if near(w / h, r), near(w / k, mm.width) { return Sheet(image: polish(resized(im, mm)), mm: mm) }
        let size = CGSize(width: mm.width * k, height: mm.height * k)
        // منتصف السطور على بُعد نحو ١١٫٥ مم من الحافة السفلى
        let f = CGRect(x: box.midX - size.width / 2, y: box.midY + 11.5 * k - size.height, width: size.width, height: size.height)
        let inside = f.intersection(CGRect(x: 0, y: 0, width: w, height: h))
        guard inside.width * inside.height > 0.88 * f.width * f.height, near(inside.width / inside.height, r),
              let cut = im.cropping(to: inside.integral) else { return nil }
        return Sheet(image: polish(resized(cut, mm)), mm: mm)
    }

    /// عشرون بكسلًا لكل مليمتر للجواز، أي وضوح طباعة جيد
    private static func resized(_ im: CGImage, _ mm: CGSize) -> CGImage {
        let k: CGFloat = 20
        let s = CGSize(width: (mm.width * k).rounded(), height: (mm.height * k).rounded())
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        let out = UIGraphicsImageRenderer(size: s, format: f).image { c in
            c.cgContext.interpolationQuality = .high
            UIImage(cgImage: im).draw(in: CGRect(origin: .zero, size: s))
        }
        return out.cgImage ?? im
    }

    static func turned(_ cg: CGImage, _ o: CGImagePropertyOrientation) -> CGImage? {
        if o == .up { return cg }
        let c = CIImage(cgImage: cg).oriented(o)
        return CIContext().createCGImage(c, from: c.extent)
    }

    /// وضوح خفيف فقط. لا نغيّر شيئًا من محتوى الوثيقة
    private static func polish(_ cg: CGImage) -> UIImage {
        let c = CIImage(cgImage: cg)
        let o = c.applyingFilter("CIUnsharpMask", parameters: [kCIInputRadiusKey: 2.0, kCIInputIntensityKey: 0.35])
            .applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.03])
        guard let out = CIContext().createCGImage(o, from: c.extent) else { return UIImage(cgImage: cg) }
        return UIImage(cgImage: out)
    }

    private static func textAmount(_ cg: CGImage) -> Int {
        let q = VNRecognizeTextRequest()
        q.recognitionLevel = .fast
        try? VNImageRequestHandler(cgImage: cg).perform([q])
        return (q.results ?? []).reduce(0) { $0 + Int(Double($1.topCandidates(1).first?.string.count ?? 0) * Double($1.confidence) * 10) }
    }

    /// الصورة الشخصية من الوثيقة، بمقاس صور الجوازات، بلا ما طُبع حولها
    static func portrait(_ image: UIImage) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let q = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: cg).perform([q])
        guard let f = q.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width })?.boundingBox, f.width > 0.05 else { return nil }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        let fw = f.width * w, side = fw * 1.40
        let r = CGRect(x: f.midX * w - side / 2, y: (1 - f.midY) * h - side * 45 / 35 * 0.64, width: side, height: side * 45 / 35)
        guard let cut = cg.cropping(to: r.intersection(CGRect(x: 0, y: 0, width: w, height: h)).integral) else { return nil }
        return UIImage(cgImage: cut)
    }
}
