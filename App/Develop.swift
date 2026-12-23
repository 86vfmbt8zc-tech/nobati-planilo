import PDFKit
import UIKit
import Vision

extension Pixels {
    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    private static let layout = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.noneSkipLast.rawValue

    init?(_ im: UIImage) {
        guard let cg = im.cgImage, cg.width > 0, cg.height > 0 else { return nil }
        w = cg.width
        h = cg.height
        rgba = [UInt8](repeating: 255, count: w * h * 4)
        let (w, h) = (w, h)
        let ok = rgba.withUnsafeMutableBytes { b -> Bool in
            guard let c = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: Pixels.space, bitmapInfo: Pixels.layout) else { return false }
            c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
    }

    var image: UIImage? {
        guard let p = CGDataProvider(data: Data(rgba) as CFData),
              let cg = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: Pixels.space,
                               bitmapInfo: CGBitmapInfo(rawValue: Pixels.layout), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

extension Look {
    /// ما نطبّقه وحدنا على صفحة صوّرتها وقصصناها على مقاسها. الأوراق وبطاقات البنك تبقى كما هي
    static func auto(_ k: DocKind) -> Look? {
        guard k != .bank else { return nil }
        switch k.shape {
        case .booklet: return .digital
        case .card: return .card
        case .sheet: return nil
        }
    }
    static func ready(_ k: DocKind) -> Look { k.shape == .card ? .card : .digital }
    /// إلكترونية، بحبر أغمق وحروف أحدّ
    static func strong(_ k: DocKind) -> Look { var l = ready(k); l.light = 0.05; l.contrast = 0.45; l.color = 0.25; l.sharp = 0.9; return l }
    static func gray(_ k: DocKind) -> Look { var l = ready(k); l.white = 1; l.contrast = 0.35; l.color = -1; l.sharp = 0.7; return l }
}

/// من الصفحات الأصلية وضبطها إلى الملف الذي تراه وترسله
enum Develop {
    /// تزيد كلما تحسّن الضبط، فتُعاد الوثائق المضبوطة من أصلها
    static let version = 2

    /// أماكن الصور الشخصية: الوجه وما حوله حتى حدود الصورة
    static func faces(_ im: UIImage) -> [CGRect] {
        guard let cg = Paper.shrink(im, to: 1200).cgImage else { return [] }
        let q = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: cg).perform([q])
        return (q.results ?? []).map { f in
            let b = f.boundingBox
            return CGRect(x: b.midX - b.width * 0.85, y: 1 - b.midY - b.height * 1.0, width: b.width * 1.7, height: b.height * 1.9)
        }
    }

    /// فارغ إذا تعذّر الضبط، فلا نحفظ ملفًا ناقصًا
    static func pdf(_ raw: Data, _ looks: [Look]) -> Data? {
        guard looks.contains(where: { $0 != .raw }) else { return raw }
        guard let d = PDFDocument(data: raw), !d.isLocked else { return nil }
        var made: [PDFDocument] = []
        for i in 0..<min(d.pageCount, looks.count) where looks[i] != .raw {
            let one: PDFDocument? = autoreleasepool {
                guard let p = d.page(at: i) else { return nil }
                let s = Paper.size(p), mm = CGSize(width: s.width / 72 * 25.4, height: s.height / 72 * 25.4)
                // الوضوح الذي حُفظت به: عشرون بكسلًا لكل مليمتر في الجواز والبطاقات
                let side = Straighten.exact(mm) ? (max(mm.width, mm.height) * 20).rounded() : 2600
                let photo = Paper.draw(p, side: side)
                guard let im = Pixels(photo).flatMap({ Enhance.run($0, looks[i], faces: faces(photo)).image }) else { return nil }
                return PDFDocument(data: Paper.pdf([Sheet(image: im, mm: mm)]))
            }
            guard let one, let page = one.page(at: 0) else { return nil }
            made.append(one)
            d.removePage(at: i)
            d.insert(page, at: i)
        }
        return withExtendedLifetime(made) { d.dataRepresentation() }
    }

    static func pages(_ d: Data) -> Int { PDFDocument(data: d)?.pageCount ?? 0 }

    /// يضبط الصفحات الجديدة، من first وما بعدها، إذا قصصناها على مقاسها. ما اخترته أنت لصفحاتك السابقة يبقى
    static func auto(_ raw: Data, _ looks: [Look], _ k: DocKind, from first: Int = 0) -> [Look] {
        guard let a = Look.auto(k), let d = PDFDocument(data: raw) else { return looks }
        return looks.enumerated().map { i, l in
            guard i >= first, l == .raw, let s = d.page(at: i).map(Paper.size) else { return l }
            return Straighten.exact(CGSize(width: s.width / 72 * 25.4, height: s.height / 72 * 25.4)) ? a : l
        }
    }
}
