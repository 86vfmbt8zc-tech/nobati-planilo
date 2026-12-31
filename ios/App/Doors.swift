import SwiftUI
import UIKit

/// باب ميقات: قماش بترولي عليه الشعار. عند فتح التطبيق يدور عقربا الساعة إلى وقتك الآن، ثم ينشقّ الباب من وسطه.
/// مرة واحدة عند الإقلاع. إذا خرجت ورجعت تجد نفسك حيث كنت
@MainActor
enum Doors {
    private static var window: UIWindow?
    private(set) static var opened = false

    static func close() {
        guard window == nil, !opened, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let w = UIWindow(windowScene: scene)
        w.windowLevel = .alert + 1
        w.backgroundColor = .clear
        w.rootViewController = Leaves()
        w.isHidden = false
        w.layoutIfNeeded()
        window = w
    }

    static func skip() { opened = true }

    /// يستدعي done قبل أن ينفتح الباب بلحظة، فتصعد البطاقات من خلفه
    static func open(_ done: @escaping () -> Void) {
        guard !opened else { return done() }
        opened = true
        guard let w = window, let v = w.rootViewController as? Leaves else { return done() }
        window = nil
        w.isUserInteractionEnabled = false
        guard !UIAccessibility.isReduceMotionEnabled else {
            done()
            return UIView.animate(withDuration: 0.25, animations: { w.alpha = 0 }, completion: { _ in w.isHidden = true })
        }
        v.run(start: done) { w.isHidden = true }
    }
}

/// كل باب عليه نصف الشعار. يحرّكهما النظام نفسه، فلا تتقطع الحركة ولو كان التطبيق مشغولًا بالإقلاع
private final class Leaves: UIViewController {
    /// قياس الشعار هو نفسه في شاشة الإقلاع، فلا يقفز حين تُسلَّم إليه
    private static let crest: CGFloat = 330
    /// مركز الساعة ونصف قطرها داخل صورة الشعار (من Design/crest.py)
    private static let middle = CGPoint(x: 0.5011, y: 0.4741), radius: CGFloat = 0.1731

    private let left = UIView(), right = UIView()
    private var hands: [(hour: UIImageView, minute: UIImageView)] = [], seams: [UIView] = [], shades: [UIView] = [], words: [UIView] = []
    private static func turn(_ v: Double) -> CGAffineTransform { CGAffineTransform(rotationAngle: CGFloat(v * 2 * .pi)) }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.semanticContentAttribute = .forceLeftToRight
        view.isAccessibilityElement = true
        view.accessibilityLabel = appName
        view.accessibilityIdentifier = "doors"
        for v in [left, right] { view.addSubview(v) }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let s = view.bounds.size
        guard s.width > 0, left.transform.isIdentity, left.bounds.size != CGSize(width: s.width / 2, height: s.height) else { return }
        (hands, seams, shades, words) = ([], [], [], [])
        let c = Self.crest
        for (door, x) in [(left, CGFloat(0)), (right, s.width / 2)] {
            door.subviews.forEach { $0.removeFromSuperview() }
            door.frame = CGRect(x: x, y: 0, width: s.width / 2, height: s.height)
            let leaf = UIView(frame: door.bounds)
            leaf.clipsToBounds = true
            leaf.backgroundColor = UIColor(named: "Launch")
            let cloth = UIImageView(image: UIImage(named: "Cloth"))
            cloth.contentMode = .scaleAspectFill
            cloth.clipsToBounds = true
            cloth.frame = CGRect(x: -x, y: 0, width: s.width, height: s.height)
            leaf.addSubview(cloth)
            let lines = UIImageView(image: Print.lines(s, view.safeAreaInsets))
            lines.frame = cloth.frame
            leaf.addSubview(lines)
            let box = CGRect(x: (s.width - c) / 2 - x, y: (s.height - c) / 2, width: c, height: c)
            let crest = UIImageView(image: UIImage(named: "CrestBare"))
            crest.frame = box
            leaf.addSubview(crest)
            func hand(_ name: String) -> UIImageView {
                let v = UIImageView(image: UIImage(named: name)), r = Self.radius * c
                v.bounds = CGRect(x: 0, y: 0, width: 2 * r, height: 2 * r)
                v.center = CGPoint(x: box.minX + Self.middle.x * c, y: box.minY + Self.middle.y * c)
                leaf.addSubview(v)
                return v
            }
            let pair = (hour: hand("HandHour"), minute: hand("HandMinute"))
            // كما في صورة الإقلاع: العاشرة وتسع دقائق
            pair.hour.transform = Self.turn(10.0 / 12 + 9.0 / 720)
            pair.minute.transform = Self.turn(9.0 / 60)
            hands.append(pair)
            let word = UILabel(frame: CGRect(x: -x, y: s.height - max(view.safeAreaInsets.bottom, 10) - 74, width: s.width, height: 30))
            word.text = tr("وقتك أمامك", "Your time, ahead of you", "Deine Zeit im Blick", "Il tuo tempo, davanti a te")
            word.textAlignment = .center
            word.font = Lang.now == .ar ? UIFont(name: "KhaznaKufi-SemiBold", size: 21) : .systemFont(ofSize: 17, weight: .medium)
            word.textColor = UIColor(Ink.gilt)
            word.alpha = 0
            leaf.addSubview(word)
            words.append(word)

            // حافة ذهبية ينزل فيها الضوء، وظل يقع على ما ينكشف
            let edge = door === left ? s.width / 2 : 0
            let seam = Fade([UIColor(red: 1, green: 0.96, blue: 0.82, alpha: 1), UIColor(Ink.gilt), UIColor(red: 0.66, green: 0.52, blue: 0.24, alpha: 1)], from: CGPoint(x: 0.5, y: 0), to: CGPoint(x: 0.5, y: 1))
            seam.layer.anchorPoint = CGPoint(x: 0.5, y: 0)
            seam.frame = CGRect(x: door === left ? edge - 2.5 : 0, y: 0, width: 2.5, height: s.height)
            seam.transform = CGAffineTransform(scaleX: 1, y: 0.001)
            seam.isHidden = true
            let dark = UIColor.black.withAlphaComponent(0.42), clear = UIColor.black.withAlphaComponent(0)
            let shade = Fade(door === left ? [dark, clear] : [clear, dark], from: CGPoint(x: 0, y: 0.5), to: CGPoint(x: 1, y: 0.5))
            shade.frame = CGRect(x: door === left ? edge : -28, y: 0, width: 28, height: s.height)
            shade.alpha = 0
            for v in [shade, leaf, seam] { door.addSubview(v) }
            seams.append(seam)
            shades.append(shade)
        }
    }

    /// يدور العقربان إلى الوقت الحقيقي، ثم ينزل الضوء في الشق وينفتح البابان
    func run(start: @escaping () -> Void, end: @escaping () -> Void) {
        view.layoutIfNeeded()
        let pace = Demo.pace, now = dayHour(Demo.now, in: Demo.now)
        let from = (hour: 10.0 / 12 + 9.0 / 720, minute: 9.0 / 60)
        // إلى الأمام دائمًا، ودورة كاملة للدقائق على الأقل
        var hour = (now / 12).truncatingRemainder(dividingBy: 1)
        if hour < from.hour { hour += 1 }
        let minute = (now).truncatingRemainder(dividingBy: 1) + 1
        let spin = 0.62 * pace
        for h in hands {
            sweep(h.hour, from.hour, hour, spin)
            sweep(h.minute, from.minute, minute, spin)
        }
        UIView.animate(withDuration: 0.3 * pace) { self.words.forEach { $0.alpha = 1 } }
        let wait = spin + 0.10 * pace, far = view.bounds.width / 2 + 30
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [self] in
            // الصفحة أولًا، ثم الباب. لو احتاج رسمها لحظة يبقى الباب مغلقًا، ولا ينفتح على فراغ
            start()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [self] in part(far, pace, end) }
        }
    }

    private func part(_ far: CGFloat, _ pace: Double, _ end: @escaping () -> Void) {
        seams.forEach { $0.isHidden = false }
        let light = UIViewPropertyAnimator(duration: 0.18 * pace, curve: .easeOut) { self.seams.forEach { $0.transform = .identity } }
        let open = UIViewPropertyAnimator(duration: 0.70 * pace, controlPoint1: CGPoint(x: 0.58, y: 0), controlPoint2: CGPoint(x: 0.18, y: 1)) {
            self.left.transform = CGAffineTransform(translationX: -far, y: 0)
            self.right.transform = CGAffineTransform(translationX: far, y: 0)
        }
        open.addCompletion { _ in end() }
        light.startAnimation()
        open.startAnimation(afterDelay: 0.12 * pace)
        UIView.animate(withDuration: 0.16 * pace, delay: 0.14 * pace) { self.shades.forEach { $0.alpha = 1 } }
        tap(.rigid)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24 * pace) { tap(.soft) }
    }

    private func sweep(_ v: UIView, _ a: Double, _ b: Double, _ time: Double) {
        let k = CABasicAnimation(keyPath: "transform.rotation.z")
        k.fromValue = a * 2 * .pi
        k.toValue = b * 2 * .pi
        k.duration = time
        k.timingFunction = CAMediaTimingFunction(controlPoints: 0.45, 0, 0.12, 1)
        v.layer.add(k, forKey: "turn")
        v.transform = Self.turn(b.truncatingRemainder(dividingBy: 1))
    }

    private final class Fade: UIView {
        override class var layerClass: AnyClass { CAGradientLayer.self }
        init(_ colors: [UIColor], from: CGPoint, to: CGPoint) {
            super.init(frame: .zero)
            guard let g = layer as? CAGradientLayer else { return }
            g.colors = colors.map(\.cgColor)
            g.startPoint = from
            g.endPoint = to
        }
        required init?(coder: NSCoder) { nil }
    }
}

/// إطار رفيع وخطوط متموجة كصفحات الوثائق، وحول الشعار ستون شرطة كوجه ساعة كبيرة
private enum Print {
    private static var made: (key: String, image: UIImage)?
    static func lines(_ s: CGSize, _ i: UIEdgeInsets) -> UIImage {
        let key = "\(Int(s.width))-\(Int(s.height))-\(Int(i.top))"
        if let m = made, m.key == key { return m.image }
        let f = UIGraphicsImageRendererFormat.preferred()
        f.preferredRange = .standard
        f.opaque = false
        let y = max(i.top, 20) + 6, page = CGRect(x: 16, y: y, width: s.width - 32, height: s.height - y - max(i.bottom, 10) - 6)
        let image = UIGraphicsImageRenderer(size: s, format: f).image { r in
            let c = r.cgContext
            func ink(_ w: CGFloat, _ a: CGFloat) { c.setLineWidth(w); c.setStrokeColor(UIColor(Ink.gilt).withAlphaComponent(a).cgColor) }
            c.setLineCap(.round)
            c.saveGState()
            c.addPath(UIBezierPath(roundedRect: page.insetBy(dx: 5, dy: 5), cornerRadius: 23).cgPath)
            c.clip()
            for (edge, way) in [(Double(page.minY), 1.0), (Double(page.maxY), -1.0)] {
                for j in 0..<24 {
                    let e = Double(j) / 23
                    ink(0.45, 0.26 * CGFloat(pow(1 - e, 1.1)) + 0.02)
                    c.addLines(between: stride(from: 0.0, through: Double(s.width), by: 3).map { x in
                        let u = x / Double(s.width) * 2 * .pi
                        let rise = 6 + 112 * e + (4 + 12 * e) * sin(2 * u + e * 3.2) + 5 * sin(5 * u - e * 4.4)
                        return CGPoint(x: x, y: edge + way * rise)
                    })
                    c.strokePath()
                }
            }
            c.restoreGState()
            let m = CGPoint(x: s.width / 2, y: s.height / 2 - 6), r0 = min(page.width / 2 - 14, 186)
            for k in 0..<60 {
                let a = Double(k) / 60 * 2 * .pi, big = k % 5 == 0, x = CGFloat(sin(a)), v = -CGFloat(cos(a))
                ink(big ? 1.8 : 0.8, big ? 0.62 : 0.34)
                c.move(to: CGPoint(x: m.x + x * r0, y: m.y + v * r0))
                c.addLine(to: CGPoint(x: m.x + x * (r0 - (big ? 11 : 6)), y: m.y + v * (r0 - (big ? 11 : 6))))
                c.strokePath()
            }
            ink(1.2, 0.85)
            c.addPath(UIBezierPath(roundedRect: page, cornerRadius: 28).cgPath)
            c.strokePath()
            ink(0.5, 0.45)
            c.addPath(UIBezierPath(roundedRect: page.insetBy(dx: 4.5, dy: 4.5), cornerRadius: 23.5).cgPath)
            c.strokePath()
        }
        made = (key, image)
        return image
    }
}
