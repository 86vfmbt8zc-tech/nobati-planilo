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

    static func run(_ photo: UIImage, kind: DocKind?) -> Sheet {
        let base = Paper.cropped(photo) ?? Paper.shrink(photo, to: 3200)
        guard let cg = base.cgImage else { return Sheet(image: base) }
        let reads = kind == nil || [.passport, .residence, .identity, .other].contains(kind!)

        // سطور الجواز تقول لنا أين الأسفل وأين الصفحة
        if reads {
            let turns: [CGImagePropertyOrientation] = kind == nil || kind == .other ? [.up, .right, .left, .down] : [.up, .down, .right, .left]
            for t in turns {
                guard let im = turned(cg, t), let hit = MRZ.locate(im), hit.box.width > hit.box.height * 3,
                      hit.box.midY > CGFloat(im.height) / 2 else { continue }     // السطور دائمًا في أسفل الصفحة
                let mm = hit.mrz.kind == .passport ? passport : card
                return Sheet(image: polish(page(im, box: hit.box, mm: mm)), mm: mm)
            }
        }
        // بطاقة بلا سطور: نقيسها على مقاس البطاقات إذا كانت قريبة منه
        guard let mm = kind?.millimeters else { return Sheet(image: base) }
        let a = CGFloat(cg.width) / CGFloat(cg.height), r = mm.width / mm.height
        if near(a, r) { return Sheet(image: polish(resized(cg, mm)), mm: mm) }
        if near(1 / a, r) {
            let best = [CGImagePropertyOrientation.right, .left].compactMap { turned(cg, $0) }.max { textAmount($0) < textAmount($1) }
            if let best { return Sheet(image: polish(resized(best, mm)), mm: mm) }
        }
        return Sheet(image: base)
    }

    private static func near(_ a: CGFloat, _ r: CGFloat) -> Bool { abs(a / r - 1) < 0.10 }

    /// الصورة كلها هي الصفحة، أو جزء منها نحسب مكانه من السطور
    private static func page(_ im: CGImage, box: CGRect, mm: CGSize) -> CGImage {
        let w = CGFloat(im.width), h = CGFloat(im.height)
        if near(w / h, mm.width / mm.height) { return resized(im, mm) }
        // حروف السطور متباعدة ٢٫٥٤ مم، فعرض السطر يعطينا كم بكسلًا في المليمتر
        let chars: CGFloat = mm == passport ? 44 : 30
        let k = box.width / ((chars - 1) * 2.54 + 1.6)
        let size = CGSize(width: mm.width * k, height: mm.height * k)
        // منتصف السطور على بُعد نحو ١١٫٥ مم من الحافة السفلى
        let r = CGRect(x: box.midX - size.width / 2, y: box.midY + 11.5 * k - size.height, width: size.width, height: size.height)
        let inside = r.intersection(CGRect(x: 0, y: 0, width: w, height: h))
        guard inside.width * inside.height > 0.88 * r.width * r.height, let cut = im.cropping(to: inside.integral) else { return im }
        return near(inside.width / inside.height, mm.width / mm.height) ? resized(cut, mm) : cut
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

    /// الصورة الشخصية من الوثيقة، بمقاس صور الجوازات
    static func portrait(_ image: UIImage) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let q = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: cg).perform([q])
        guard let f = q.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width })?.boundingBox, f.width > 0.05 else { return nil }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        let fw = f.width * w, side = fw * 1.65
        let r = CGRect(x: f.midX * w - side / 2, y: (1 - f.midY) * h - side * 45 / 35 * 0.52, width: side, height: side * 45 / 35)
        guard let cut = cg.cropping(to: r.intersection(CGRect(x: 0, y: 0, width: w, height: h)).integral) else { return nil }
        return UIImage(cgImage: cut)
    }
}
