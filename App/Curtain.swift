import SwiftUI
import UIKit

/// باب الخزنة: ينزل فوق كل شيء، حتى شاشات النظام، لحظة تترك التطبيق. فلا يظهر في مبدّل التطبيقات غير الشعار.
/// ينشقّ من وسطه بابين مرة واحدة، حين يقلع التطبيق. وإذا خرجت ورجعت يختفي بهدوء، فتجد نفسك حيث كنت
@MainActor
enum Curtain {
    private static var window: UIWindow?
    /// لم ينفتح الباب بعد منذ أقلع التطبيق
    fileprivate private(set) static var fresh = true

    /// force: خرجت فعلًا. وإلا فقد تكون نافذة بصمة الوجه وحدها فوقنا
    static func drop(force: Bool = false) {
        guard window == nil, force || !FaceGate.busy,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let w = UIWindow(windowScene: scene)
        w.windowLevel = .alert + 1
        w.backgroundColor = .clear
        w.rootViewController = Doors()
        w.isHidden = false
        w.layoutIfNeeded()                              // قبل أن يلتقط النظام صورة المبدّل
        window = w
    }

    /// زر على الباب حين لا تنجح البصمة. بلا فعل: يختفي
    static func handle(note: String? = nil, _ go: (() -> Void)?) { (window?.rootViewController as? Doors)?.handle(note, go) }

    static func lift() {
        guard let w = window else { return }
        window = nil
        w.isUserInteractionEnabled = false              // ما تحته يُلمس من أول لحظة
        let first = fresh
        fresh = false
        guard first, !UIAccessibility.isReduceMotionEnabled, let d = w.rootViewController as? Doors else {
            UIView.animate(withDuration: 0.18, animations: { w.alpha = 0 }, completion: { _ in w.isHidden = true })
            return
        }
        d.open { w.isHidden = true }
    }
}

/// بابان من القماش الأحمر، على كل واحد نصف الشعار. يحرّكهما النظام نفسه، فلا تتقطع الحركة ولو كان التطبيق مشغولًا بالإقلاع
private final class Doors: UIViewController {
    /// قياس الشعار، وهو نفسه في شاشة الإقلاع، فلا يقفز حين تُسلّم إليه
    private let crest: CGFloat = 330
    private let left = UIView(), right = UIView()
    private var seams: [UIView] = [], shades: [UIView] = [], leaves: [(view: UIView, eagle: UIView, x: CGFloat)] = [], words: [UIView] = []
    private var printed = ""

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.semanticContentAttribute = .forceLeftToRight
        view.isAccessibilityElement = true
        view.accessibilityLabel = L("خزنة مقفلة")
        view.accessibilityIdentifier = "curtain"
        for side in [left, right] { view.addSubview(side) }
    }

    private var knob: UIButton?
    func handle(_ note: String?, _ go: (() -> Void)?) {
        knob?.removeFromSuperview()
        knob = nil
        view.isAccessibilityElement = go == nil
        // الزر مكان كلام الوزارة
        words.forEach { $0.alpha = go == nil ? 1 : 0 }
        guard let go else { return }
        var c = UIButton.Configuration.filled()
        c.title = note ?? L("المس للدخول")
        c.titleAlignment = .center
        c.image = UIImage(systemName: note == nil ? "faceid" : "lock.fill")
        c.imagePadding = 10
        c.cornerStyle = .capsule
        c.baseBackgroundColor = UIColor(Ink.gilt)
        c.baseForegroundColor = UIColor(Ink.wine)
        c.contentInsets = NSDirectionalEdgeInsets(top: 15, leading: 26, bottom: 15, trailing: 26)
        c.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { var a = $0; a.font = .preferredFont(forTextStyle: .headline); return a }
        let b = UIButton(configuration: c, primaryAction: UIAction { _ in tap(.light); go() })
        b.semanticContentAttribute = Lingo.arabic ? .forceRightToLeft : .forceLeftToRight
        b.accessibilityIdentifier = "door-open"
        b.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(b)
        NSLayoutConstraint.activate([b.centerXAnchor.constraint(equalTo: view.centerXAnchor), b.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -40), b.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -46)])
        b.alpha = 0
        UIView.animate(withDuration: 0.25) { b.alpha = 1 }
        knob = b
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let s = view.bounds.size
        guard s.width > 0, left.transform.isIdentity, left.bounds.size != CGSize(width: s.width / 2, height: s.height) else { return }
        seams = []
        shades = []
        leaves = []
        printed = ""
        for (door, x) in [(left, 0), (right, s.width / 2)] {
            door.subviews.forEach { $0.removeFromSuperview() }
            door.frame = CGRect(x: x, y: 0, width: s.width / 2, height: s.height)
            // كل باب يقصّ نصفه من الصورة الكاملة، فيلتقي النصفان بلا فرق
            let leaf = UIView(frame: door.bounds)
            leaf.clipsToBounds = true
            leaf.backgroundColor = UIColor(Ink.wine)
            let cloth = UIImageView(image: UIImage(named: "Cloth"))
            cloth.contentMode = .scaleAspectFill
            cloth.clipsToBounds = true
            cloth.frame = CGRect(x: -x, y: 0, width: s.width, height: s.height)
            let eagle = UIImageView(image: UIImage(named: "Crest"))
            eagle.contentMode = .scaleAspectFit
            eagle.frame = CGRect(x: (s.width - crest) / 2 - x, y: (s.height - crest) / 2, width: crest, height: crest)
            leaf.addSubview(cloth)
            leaf.addSubview(eagle)
            leaves.append((leaf, eagle, x))
            // حافة ذهبية ينزل فيها الضوء، وظل يقع على ما ينكشف
            let edge = door === left ? s.width / 2 : 0
            let seam = Fade([UIColor(red: 1, green: 0.95, blue: 0.78, alpha: 1), UIColor(Ink.gilt), UIColor(red: 0.72, green: 0.52, blue: 0.22, alpha: 1)], from: CGPoint(x: 0.5, y: 0), to: CGPoint(x: 0.5, y: 1))
            seam.layer.anchorPoint = CGPoint(x: 0.5, y: 0)
            seam.frame = CGRect(x: door === left ? edge - 2.5 : 0, y: 0, width: 2.5, height: s.height)
            seam.transform = CGAffineTransform(scaleX: 1, y: 0.001)
            seam.isHidden = true                        // وإلا بقي منها أثر أصفر أعلى الشاشة
            let dark = UIColor.black.withAlphaComponent(0.42), clear = UIColor.black.withAlphaComponent(0)
            let shade = Fade(door === left ? [dark, clear] : [clear, dark], from: CGPoint(x: 0, y: 0.5), to: CGPoint(x: 1, y: 0.5))
            shade.frame = CGRect(x: door === left ? edge : -28, y: 0, width: 28, height: s.height)
            shade.alpha = 0
            door.addSubview(shade)
            door.addSubview(leaf)
            door.addSubview(seam)
            seams.append(seam)
            shades.append(shade)
        }
        stamp()
    }
    override func viewSafeAreaInsetsDidChange() { super.viewSafeAreaInsetsDidChange(); stamp() }

    /// خطوط الوثائق وكلام الوزارة. عند الإقلاع تُرسم بعيدًا عن الواجهة وتظهر بهدوء، وبعدها تكون جاهزة
    private func stamp() {
        let s = view.bounds.size, i = view.safeAreaInsets
        let key = "\(Int(s.width))-\(Int(s.height))-\(Int(i.top))-\(Int(i.bottom))-\(Lingo.code)"
        guard !leaves.isEmpty, key != printed else { return }
        printed = key
        if let p = Self.print, p.key == key { put(p); return }
        guard Curtain.fresh else {                      // الصورة تُلتقط الآن، فلا ننتظر
            let p = Print(key, s, i.top, i.bottom)
            Self.print = p
            put(p)
            return
        }
        Task { [weak self] in
            let p = await Task.detached(priority: .userInitiated) { Print(key, s, i.top, i.bottom) }.value
            Self.print = p
            guard let self, self.printed == key else { return }
            self.put(p, soft: true)
        }
    }
    private static var print: Print?
    private func put(_ p: Print, soft: Bool = false) {
        words = []
        for l in leaves {
            l.view.subviews.filter { $0.tag == 7 }.forEach { $0.removeFromSuperview() }
            let lines = UIImageView(image: p.lines), text = UIImageView(image: p.words)
            lines.frame = CGRect(x: -l.x, y: 0, width: view.bounds.width, height: view.bounds.height)
            text.frame = p.foot.offsetBy(dx: -l.x, dy: 0)
            l.view.insertSubview(lines, belowSubview: l.eagle)
            l.view.addSubview(text)
            words.append(text)
            let clear = knob != nil
            text.alpha = clear ? 0 : 1
            for v in [lines, text] {
                v.tag = 7
                guard soft, !(clear && v === text) else { continue }
                v.alpha = 0
                UIView.animate(withDuration: 0.4) { v.alpha = 1 }
            }
        }
    }

    /// ضوء ينزل في الشق، ثم ينفتح البابان على مهل ويسرعان ثم يهدآن
    func open(done: @escaping () -> Void) {
        view.layoutIfNeeded()
        seams.forEach { $0.isHidden = false }
        let pace = Demo.pace, far = view.bounds.width / 2 + 30
        let light = UIViewPropertyAnimator(duration: 0.18 * pace, curve: .easeOut) { self.seams.forEach { $0.transform = .identity } }
        let part = UIViewPropertyAnimator(duration: 0.68 * pace, controlPoint1: CGPoint(x: 0.58, y: 0), controlPoint2: CGPoint(x: 0.18, y: 1)) {
            self.left.transform = CGAffineTransform(translationX: -far, y: 0)
            self.right.transform = CGAffineTransform(translationX: far, y: 0)
        }
        part.addCompletion { _ in done() }
        light.startAnimation()
        part.startAnimation(afterDelay: 0.12 * pace)
        UIView.animate(withDuration: 0.16 * pace, delay: 0.14 * pace) { self.shades.forEach { $0.alpha = 1 } }
        Task { try? await Task.sleep(for: .seconds(0.13 * pace)); tap(.soft) }
    }

    /// تدرّج لوني يتمدد مع إطاره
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

/// ما يُطبع على الباب: إطار وخطوط رفيعة كصفحات الوثائق، وتحت الشعار ختم الوزارة وكلامها. الوزارة من خيال صاحب التطبيق
private struct Print {
    let key: String
    let lines: UIImage, words: UIImage
    let foot: CGRect

    init(_ key: String, _ s: CGSize, _ top: CGFloat, _ bottom: CGFloat) {
        self.key = key
        let y = max(top, 20) + 6, page = CGRect(x: 16, y: y, width: s.width - 32, height: s.height - y - max(bottom, 10) - 6)
        lines = Print.lines(s, page)
        (words, foot) = Print.words(s, page)
    }

    private static func draw(_ s: CGSize, _ go: (CGContext) -> Void) -> UIImage {
        let f = UIGraphicsImageRendererFormat.preferred()
        f.preferredRange = .standard
        f.opaque = false
        return UIGraphicsImageRenderer(size: s, format: f).image { go($0.cgContext) }
    }

    private static func lines(_ s: CGSize, _ page: CGRect) -> UIImage {
        draw(s) { c in
            func ink(_ width: CGFloat, _ alpha: CGFloat) {
                c.setLineWidth(width)
                c.setStrokeColor(UIColor(red: 0.96, green: 0.84, blue: 0.55, alpha: alpha).cgColor)
            }
            c.setLineJoin(.round)
            c.saveGState()
            c.addPath(UIBezierPath(roundedRect: page.insetBy(dx: 5, dy: 5), cornerRadius: 23).cgPath)
            c.clip()
            // الوردة: أمواج متشابكة بين حدّين
            let r = Double(s.width) / 2, cx = Double(s.width) / 2, cy = Double(s.height) / 2
            func ring(_ count: Int, _ mid: Double, _ wob: Double, _ amp: Double, _ more: Double, _ waves: Double, _ lobes: Double) {
                for j in 0..<count {
                    let shift = Double(j) / Double(count) * 2 * .pi
                    var p: [CGPoint] = []
                    p.reserveCapacity(961)
                    for i in 0...960 {
                        let t = Double(i) / 960 * 2 * .pi, w = cos(lobes * t)
                        let q = r * (mid + wob * w + (amp + more * w) * sin(waves * t + shift))
                        p.append(CGPoint(x: cx + q * cos(t), y: cy + q * sin(t)))
                    }
                    c.addLines(between: p)
                    c.strokePath()
                }
            }
            ink(0.45, 0.26)
            ring(16, 1.02, 0.035, 0.125, 0.045, 48, 10)
            ink(0.4, 0.2)
            ring(12, 0.815, 0, 0.04, 0, 60, 1)
            // أمواج أعلى الصفحة وأسفلها، تخفّ كلما اقتربت من الوسط
            for (edge, way) in [(Double(page.minY), 1.0), (Double(page.maxY), -1.0)] {
                for j in 0..<26 {
                    let e = Double(j) / 25
                    ink(0.45, 0.26 * pow(1 - e, 1.1) + 0.02)
                    c.addLines(between: stride(from: 0, through: Double(s.width), by: 3).map { x in
                        let u = x / Double(s.width) * 2 * .pi
                        let rise = 6 + 118 * e + (4 + 12 * e) * sin(2 * u + e * 3.2) + 5 * sin(5 * u - e * 4.4)
                        return CGPoint(x: x, y: edge + way * rise)
                    })
                    c.strokePath()
                }
            }
            c.restoreGState()
            ink(1.2, 0.85)
            c.addPath(UIBezierPath(roundedRect: page, cornerRadius: 28).cgPath)
            c.strokePath()
            ink(0.5, 0.45)
            c.addPath(UIBezierPath(roundedRect: page.insetBy(dx: 4.5, dy: 4.5), cornerRadius: 23.5).cgPath)
            c.strokePath()
        }
    }

    private static func words(_ s: CGSize, _ page: CGRect) -> (UIImage, CGRect) {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.baseWritingDirection = Lingo.arabic ? .rightToLeft : .leftToRight
        func text(_ t: String, _ f: UIFont, _ alpha: CGFloat) -> NSAttributedString {
            NSAttributedString(string: t, attributes: [.font: f, .paragraphStyle: style, .foregroundColor: UIColor(red: 0.94, green: 0.83, blue: 0.56, alpha: alpha)])
        }
        let rows = [text(L("وزارة البرمجة والتعريب"), .systemFont(ofSize: 18, weight: .semibold), 1),
                    text(L("سجل الوثائق الشخصية"), .systemFont(ofSize: 14, weight: .medium), 0.92),
                    text(L("ما في هذا السجل ملك لصاحبه، ولا يطّلع عليه أحد إلا بإذنه"), .systemFont(ofSize: 11.5), 0.78)]
        let wide = page.width - 40, how: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        let tall = rows.map { ceil($0.boundingRect(with: CGSize(width: wide, height: 200), options: how, context: nil).height) }
        let seal: CGFloat = s.height < 740 ? 48 : 80, height = seal + 6 + tall.reduce(0, +) + 4
        let image = draw(CGSize(width: wide, height: height)) { _ in
            UIImage(named: "Ministry")?.draw(in: CGRect(x: (wide - seal) / 2, y: 0, width: seal, height: seal))
            var y = seal + 6
            for (r, h) in zip(rows, tall) {
                r.draw(with: CGRect(x: 0, y: y, width: wide, height: h), options: how, context: nil)
                y += h + 2
            }
        }
        return (image, CGRect(x: (s.width - wide) / 2, y: page.maxY - 20 - height, width: wide, height: height))
    }
}
