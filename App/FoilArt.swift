import SwiftUI

/// أشكال اللمعة لكل بلد: هلال تونس وياسمينها، ونجمة ساحات إيطاليا وغارها، وخريطة البلد واسمه.
/// رسم من خزنة، ليس نسخة من ختم أي وثيقة رسمية، ومعه دائمًا «نسخة رقمية»
struct FoilArt: @unchecked Sendable {
    let image: Image
    let one: [Double]
    let two: [Double]

    private static let lock = NSLock()
    nonisolated(unsafe) private static var made: [String: FoilArt] = [:]

    /// صورة واحدة صغيرة تكفي البلد كله، تُرسم أول مرة وتبقى
    static func of(_ n: Nation?) -> FoilArt {
        let id = n?.id ?? ""
        lock.lock()
        defer { lock.unlock() }
        if let a = made[id] { return a }
        let a = FoilArt(image: Image(uiImage: draw(n)), one: n?.tones[0] ?? [0.10, 0.17, 0.55], two: n?.tones[1] ?? [1, 0.78, 0.38])
        made[id] = a
        return a
    }
    /// قبل أن تُفتح الوثيقة، فلا تتعثر حركتها
    static func warm(_ l: [Nation]) { Task.detached(priority: .utility) { for n in l { _ = of(n) } } }

    static let side: CGFloat = 512
    static let plain = ["star12", "laurel", "star5", "olive"]

    /// نصفان: الأيسر أحمره خريطة البلد وأخضره أشكاله الأربعة وأزرقه «نسخة رقمية»، والأيمن علمه
    static func draw(_ n: Nation?) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: side * 2, height: side), format: f).image { c in
            UIColor.black.setFill()
            c.fill(CGRect(x: 0, y: 0, width: side, height: side))
            func put(_ im: UIImage?, _ r: CGRect, _ color: UIColor) { im?.withTintColor(color, renderingMode: .alwaysOriginal).draw(in: r, blendMode: .plusLighter, alpha: 1) }
            let l = n?.shapes ?? plain
            put(n.flatMap { UIImage(named: $0.map) } ?? UIImage(named: "Shapes/" + l[0]), CGRect(x: 0, y: 0, width: side, height: side), .red)
            for i in 0..<4 { put(UIImage(named: "Shapes/" + l[i]), CGRect(x: CGFloat(i % 2) * side / 2, y: CGFloat(i / 2) * side / 2, width: side / 2, height: side / 2), .green) }
            put(ribbon(), CGRect(x: 0, y: 0, width: side, height: 64), .blue)
            // النصف الأيمن: العلم بألوانه، يملأ مربعه
            let half = CGRect(x: side, y: 0, width: side, height: side)
            c.cgContext.clip(to: half)
            if let flag = n.flatMap({ UIImage(named: $0.flag) }) {
                let k = max(side / flag.size.width, side / flag.size.height), w = flag.size.width * k, h = flag.size.height * k
                flag.draw(in: CGRect(x: half.midX - w / 2, y: half.midY - h / 2, width: w, height: h))
            } else {
                UIColor.white.setFill()
                c.fill(half)
                UIImage(named: "Shapes/" + l[0])?.withTintColor(UIColor(red: 0.72, green: 0.54, blue: 0.20, alpha: 1), renderingMode: .alwaysOriginal).draw(in: half.insetBy(dx: 70, dy: 70))
            }
        }
    }

    /// الشريط الذي يدور حول الختم
    private static func ribbon() -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: 64), format: f).image { _ in
            func write(_ s: String, middle: CGFloat, wide: CGFloat) {
                let kufi = Find.arabic(s) > 1
                for size in stride(from: CGFloat(48), through: 12, by: -1) {
                    let font = (kufi ? UIFont(name: "KhaznaKufi-SemiBold", size: size) : nil) ?? .systemFont(ofSize: size * (kufi ? 1 : 0.86), weight: .bold)
                    let t = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: UIColor.white, .kern: kufi ? 0 : size * 0.06]), b = t.size()
                    guard b.width <= wide || size == 12 else { continue }
                    t.draw(at: CGPoint(x: middle - b.width / 2, y: 32 - b.height / 2))
                    break
                }
            }
            // لا اسم دولة هنا: الكلمة نفسها تقول إنها نسخة
            write("نسخة رقمية", middle: side * 0.25, wide: side * 0.40)
            write("نسخة رقمية", middle: side * 0.75, wide: side * 0.40)
            UIColor.white.setFill()
            for x in [side * 0.01, side * 0.5] {
                let p = UIBezierPath(rect: CGRect(x: -6, y: -6, width: 12, height: 12))
                p.apply(CGAffineTransform(translationX: x, y: 32).rotated(by: .pi / 4))
                p.fill()
            }
        }
    }
}
