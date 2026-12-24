import SwiftUI
import UIKit

/// وضع التسليم: وثيقة واحدة تملأ الشاشة، وكل ما في خزنة مقفل خلفها.
/// من يمسك الهاتف لا يرى غيرها، والخروج ببصمة وجهك. إن غادر التطبيق تختفي هي أيضًا
@MainActor
final class HandOver: ObservableObject {
    static let shared = HandOver()

    @Published private(set) var on = false
    @Published private(set) var pages: [UIImage] = []       // فارغة: غادر أحدهم التطبيق فأُقفلت
    private var window: UIWindow?
    private var before: CGFloat?
    private var watch: NSObjectProtocol?
    private var awake: Task<Void, Never>?
    private static let slot = "handed"

    /// لا يبدأ بلا رمز دخول في الهاتف، وإلا لم يستطع أحد الخروج
    func start(_ l: [UIImage], file: URL) -> Bool {
        guard !on, !l.isEmpty, FaceGate.ready else { return false }
        pages = l
        show()
        shine(true)
        // صفحات أدق، فمن يقرأ الرقم يكبّرها
        Task {
            let sharp = await Task.detached(priority: .userInitiated) { Paper.images(file, limit: 12, side: 2600) }.value
            if on, pages.count == l.count, sharp.count >= l.count { pages = Array(sharp.prefix(l.count)) }
        }
        return true
    }
    /// أُغلق التطبيق كله وهو في يد غيرك: يفتح على القفل، لا على وثائقك
    func resume() {
        guard !on, Demo.handed || (!Demo.on && UserDefaults.standard.bool(forKey: Self.slot)) else { return }
        guard FaceGate.ready else { keep(false); return }
        show()
    }
    func finish() {
        shine(false)
        on = false
        pages = []
        keep(false)
        Curtain.guards.remove("hand")
        if let w = watch { NotificationCenter.default.removeObserver(w); watch = nil }
        guard let w = window else { return }
        window = nil
        UIView.animate(withDuration: 0.25, animations: { w.alpha = 0 }, completion: { _ in w.isHidden = true })
    }

    private func show() {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        on = true
        keep(true)
        Curtain.guards.insert("hand")
        let w = UIWindow(windowScene: scene)
        w.windowLevel = .alert                  // فوق كل شاشات خزنة، وتحت ستارتها
        // الصفحة المكبّرة تملأ الشاشة كلها، ونحن نحسب مكان الساعة والخط السفلي بأنفسنا
        let host = UIHostingController(rootView: HandView(hand: self, edge: scene.windows.first?.safeAreaInsets ?? .zero))
        host.safeAreaRegions = []
        w.rootViewController = host
        w.accessibilityViewIsModal = true
        if Demo.dark { w.overrideUserInterfaceStyle = .dark }
        w.alpha = 0
        w.isHidden = false
        UIView.animate(withDuration: 0.25) { w.alpha = 1 }
        window = w
        watch = NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.shine(false); self?.pages = [] }
        }
    }
    private func keep(_ yes: Bool) { if !Demo.on { UserDefaults.standard.set(yes, forKey: Self.slot) } }

    /// أقصى إضاءة، والشاشة لا تنطفئ خمس دقائق وهو يقرأ
    private func shine(_ up: Bool) {
        awake?.cancel()
        if up {
            before = UIScreen.main.brightness
            UIScreen.main.brightness = 1
            UIApplication.shared.isIdleTimerDisabled = true
            awake = Task {
                try? await Task.sleep(for: .seconds(300))
                if !Task.isCancelled { UIApplication.shared.isIdleTimerDisabled = false }
            }
        } else if let b = before {
            before = nil
            UIScreen.main.brightness = b
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }
}

private struct HandView: View {
    @ObservedObject var hand: HandOver
    let edge: UIEdgeInsets
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var page = 0
    @State private var turned = false
    @State private var fill: CGFloat = 0
    @State private var asking = false
    @State private var hint = true
    @State private var no = false
    private let press = 0.7

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            if hand.pages.isEmpty { shut } else { paper.ignoresSafeArea() }
            VStack(spacing: 0) {
                if hand.pages.count > 1 {
                    Text(digits(page + 1) + " من " + digits(hand.pages.count)).font(.footnote).monospacedDigit().foregroundStyle(.secondary).padding(.top, edge.top + 10)
                }
                Spacer()
                controls
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .environment(\.layoutDirection, .rightToLeft)
        .task {
            try? await Task.sleep(for: .seconds(5))
            withAnimation(.easeOut(duration: 0.4)) { hint = false }
        }
    }

    private var paper: some View {
        TabView(selection: $page) {
            ForEach(hand.pages.indices, id: \.self) { i in
                ZoomPage(image: hand.pages[i], turned: turned, edge: edge).tag(i)
                    .accessibilityElement().accessibilityLabel("صورة الوثيقة").accessibilityIdentifier("hand-page")
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
    }
    private var shut: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.fill").font(.system(size: 44)).foregroundStyle(Color.accentColor)
            Text("خزنة مقفلة").font(.title3.weight(.semibold))
        }
        .accessibilityElement(children: .combine).accessibilityIdentifier("hand-shut")
    }

    private var controls: some View {
        VStack(spacing: 14) {
            if no { Text("لم نتعرّف عليك.").foregroundStyle(.red).transition(.opacity) }
            else if hint, !hand.pages.isEmpty { Text("لا يظهر غير هذه الوثيقة، والخروج ببصمة وجهك.").foregroundStyle(.secondary).transition(.opacity) }
            GlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    exit
                    if !hand.pages.isEmpty {
                        Button { tap(.light); turned.toggle() } label: { Image(systemName: "rotate.right").font(.system(size: 17, weight: .semibold)).frame(width: 28, height: 36) }
                            .glassy(.circle).accessibilityLabel("تدوير")
                    }
                }
            }
        }
        .font(.footnote).multilineTextAlignment(.center)
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, max(edge.bottom, 12) + 8)
        .frame(maxWidth: .infinity)
    }

    /// ضغطة طويلة، فلا تُطلب بصمتك كلما لمس أحد الشاشة
    private var exit: some View {
        Label("المس مطوّلًا للخروج", systemImage: "lock.fill").font(.body.weight(.semibold))
            .padding(.horizontal, 24).frame(height: 50)
            .background { Capsule().fill(Color.accentColor.opacity(0.28)).mask { Rectangle().scaleEffect(x: fill) } }
            .glassTile(radius: 25, old: 25)
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: press, maximumDistance: 70) { ask() } onPressingChanged: { p in
                withAnimation(p ? .linear(duration: calm ? 0 : press) : .easeOut(duration: 0.2)) { fill = p ? 1 : 0 }
            }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityIdentifier("hand-exit")
            .accessibilityAction { ask() }
    }

    private func ask() {
        guard !asking else { return }
        asking = true
        tap(.medium)
        Task {
            switch await FaceGate.ask("للخروج من وضع التسليم") {
            case .ok: haptic(.success); hand.finish()
            case .cancelled: break
            case .failed:
                haptic(.error)
                withAnimation { no = true }
                try? await Task.sleep(for: .seconds(2.5))
                withAnimation { no = false }
            }
            asking = false
        }
    }
}

/// صفحة تُكبَّر بإصبعين أو بلمستين
private struct ZoomPage: UIViewRepresentable {
    let image: UIImage
    let turned: Bool
    let edge: UIEdgeInsets
    func makeUIView(context: Context) -> Board { Board(edge) }
    func updateUIView(_ v: Board, context: Context) { v.set(image, turned) }

    final class Board: UIScrollView, UIScrollViewDelegate {
        private let pic = UIImageView()
        private var source: UIImage?
        private var side = false
        private var fitted = CGSize.zero
        /// ما تحت الساعة وفوق الأزرار، والصفحة المكبّرة تمر تحتهما
        private let above: CGFloat, below: CGFloat

        init(_ edge: UIEdgeInsets) {
            above = edge.top + 24
            below = edge.bottom + 124
            super.init(frame: .zero)
            delegate = self
            maximumZoomScale = 5
            showsVerticalScrollIndicator = false
            showsHorizontalScrollIndicator = false
            contentInsetAdjustmentBehavior = .never
            pic.clipsToBounds = true
            pic.layer.cornerRadius = 12
            pic.layer.cornerCurve = .continuous
            addSubview(pic)
            let two = UITapGestureRecognizer(target: self, action: #selector(twice))
            two.numberOfTapsRequired = 2
            addGestureRecognizer(two)
        }
        required init?(coder: NSCoder) { nil }

        func set(_ im: UIImage, _ turned: Bool) {
            guard im !== source || turned != side else { return }
            source = im
            side = turned
            pic.image = turned ? im.cgImage.map { UIImage(cgImage: $0, scale: im.scale, orientation: .right) } ?? im : im
            fitted = .zero
            setNeedsLayout()
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            guard let s = pic.image?.size, s.width > 0, bounds.width > 40, bounds.height > 300 else { return }
            if fitted != bounds.size {
                fitted = bounds.size
                zoomScale = 1
                let k = min((bounds.width - 32) / s.width, (bounds.height - above - below) / s.height)
                pic.frame = CGRect(x: 0, y: 0, width: s.width * k, height: s.height * k)
                contentSize = pic.frame.size
            }
            // في الوسط ما دامت أصغر من الشاشة
            let room = bounds.height - above - below
            contentInset = UIEdgeInsets(top: above + max(0, (room - pic.frame.height) / 2), left: max(0, (bounds.width - pic.frame.width) / 2), bottom: below, right: 0)
        }
        func viewForZooming(in s: UIScrollView) -> UIView? { pic }
        func scrollViewDidZoom(_ s: UIScrollView) { setNeedsLayout() }
        @objc private func twice(_ g: UITapGestureRecognizer) {
            if zoomScale > 1.05 { setZoomScale(1, animated: true); return }
            let p = g.location(in: pic), w = CGSize(width: bounds.width / 2.6, height: bounds.height / 2.6)
            zoom(to: CGRect(x: p.x - w.width / 2, y: p.y - w.height / 2, width: w.width, height: w.height), animated: true)
        }
    }
}
