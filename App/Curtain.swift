import SwiftUI
import UIKit

/// باب الخزنة: ينزل فوق كل شيء، حتى شاشات النظام، لحظة تترك التطبيق. فلا يظهر في مبدّل التطبيقات غير الشعار.
/// وحين ترجع ينشقّ من وسطه بابين
@MainActor
enum Curtain {
    private static var window: UIWindow?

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
    static func handle(_ go: (() -> Void)?) { (window?.rootViewController as? Doors)?.handle(go) }

    static func lift() {
        guard let w = window else { return }
        window = nil
        w.isUserInteractionEnabled = false              // ما تحته يُلمس من أول لحظة
        guard !UIAccessibility.isReduceMotionEnabled, let d = w.rootViewController as? Doors else {
            UIView.animate(withDuration: 0.2, animations: { w.alpha = 0 }, completion: { _ in w.isHidden = true })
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
    private var seams: [UIView] = [], shades: [UIView] = []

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
    func handle(_ go: (() -> Void)?) {
        knob?.removeFromSuperview()
        knob = nil
        view.isAccessibilityElement = go == nil
        guard let go else { return }
        var c = UIButton.Configuration.filled()
        c.title = L("المس للدخول")
        c.image = UIImage(systemName: "faceid")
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
        NSLayoutConstraint.activate([b.centerXAnchor.constraint(equalTo: view.centerXAnchor), b.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -46)])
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
            // حافة ذهبية ينزل فيها الضوء، وظل يقع على ما ينكشف
            let edge = door === left ? s.width / 2 : 0
            let seam = Fade([UIColor(red: 1, green: 0.95, blue: 0.78, alpha: 1), UIColor(Ink.gilt), UIColor(red: 0.72, green: 0.52, blue: 0.22, alpha: 1)], from: CGPoint(x: 0.5, y: 0), to: CGPoint(x: 0.5, y: 1))
            seam.layer.anchorPoint = CGPoint(x: 0.5, y: 0)
            seam.frame = CGRect(x: door === left ? edge - 2.5 : 0, y: 0, width: 2.5, height: s.height)
            seam.transform = CGAffineTransform(scaleX: 1, y: 0.001)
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
    }

    /// ضوء ينزل في الشق، ثم ينفتح البابان على مهل ويسرعان ثم يهدآن
    func open(done: @escaping () -> Void) {
        view.layoutIfNeeded()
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
