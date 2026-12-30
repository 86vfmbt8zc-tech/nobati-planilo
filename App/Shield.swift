import PDFKit
import SwiftUI
import UIKit

/// لقطة الشاشة وتسجيلها لا يريان الوثيقة. ما في داخله يراه من يمسك الهاتف وحده، كخانة كلمة السر عند النظام
enum Shield {
    static let slot = "shield"
    static var wanted: Bool { (UserDefaults.standard.object(forKey: slot) as? Bool ?? true) && (!Demo.on || Demo.guarded) }

    /// اللوح الذي يخفيه النظام من الصور. فارغ: تغيّر النظام، فنعرض الوثيقة كما هي
    @MainActor fileprivate static func pane() -> (field: UITextField, view: UIView)? {
        let f = UITextField(frame: CGRect(x: 0, y: 0, width: 100, height: 40))
        f.isSecureTextEntry = true
        f.layoutIfNeeded()
        guard let v = f.subviews.first(where: { NSStringFromClass(type(of: $0)).contains("CanvasView") }) else { return nil }
        v.subviews.forEach { $0.removeFromSuperview() }
        v.isUserInteractionEnabled = true
        return (f, v)
    }
    /// هل يعمل في هذا النظام
    @MainActor static let works = pane() != nil

    @MainActor final class Box: UIView {
        private let pane = Shield.pane()
        let inner: UIView
        init(_ inner: UIView) {
            self.inner = inner
            super.init(frame: .zero)
            backgroundColor = .clear
            inner.backgroundColor = .clear
            if let v = pane?.view { addSubview(v); v.addSubview(inner) } else { addSubview(inner) }
        }
        required init?(coder: NSCoder) { nil }
        override func layoutSubviews() {
            super.layoutSubviews()
            pane?.view.frame = bounds
            inner.frame = bounds
        }
    }
}

/// محتوى لا يظهر في لقطة الشاشة
struct Veil<C: View>: UIViewRepresentable {
    @ViewBuilder let content: C

    final class Keeper { var host: UIHostingController<AnyView>? }
    func makeCoordinator() -> Keeper { Keeper() }
    private func dressed(_ c: Context) -> AnyView { AnyView(content.environment(\.self, c.environment)) }

    func makeUIView(context: Context) -> Shield.Box {
        let h = UIHostingController(rootView: dressed(context))
        h.safeAreaRegions = []
        context.coordinator.host = h
        return Shield.Box(h.view)
    }
    func updateUIView(_ v: Shield.Box, context: Context) {
        withTransaction(context.transaction) { context.coordinator.host?.rootView = dressed(context) }
        v.setNeedsLayout()
    }
    func sizeThatFits(_ p: ProposedViewSize, uiView: Shield.Box, context: Context) -> CGSize? {
        let big = CGFloat(10_000)
        guard let s = context.coordinator.host?.sizeThatFits(in: CGSize(width: p.width ?? big, height: p.height ?? big)) else { return nil }
        return CGSize(width: min(s.width, p.width ?? s.width), height: min(s.height, p.height ?? s.height))
    }
}

/// ما يظهر في لقطة الشاشة مكان الوثيقة
struct ShieldPlate: View {
    var body: some View {
        ZStack {
            Ink.wine
            VStack(spacing: 10) {
                Image(systemName: "eye.slash.fill").font(.system(size: 34, weight: .medium))
                Text(L("محمية من لقطة الشاشة")).font(.headline)
            }
            .foregroundStyle(Ink.gilt).padding(12).minimumScaleFactor(0.6)
        }
        .accessibilityHidden(true)
    }
}

/// الوثيقة كاملة تكبّرها بإصبعيك، ولا تدخل في لقطة الشاشة
struct SafeViewer: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var look = Lookout.shared
    let url: URL, title: String

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemBackground).ignoresSafeArea()
                VStack(spacing: 10) { Image(systemName: "eye.slash.fill").font(.largeTitle); Text(L("محمية من لقطة الشاشة")).font(.headline) }.foregroundStyle(.secondary).accessibilityHidden(true)
                Sheets(url: url).ignoresSafeArea(edges: .bottom).modifier(Fogged(on: look.seen != nil, round: 0))
                if let l = look.seen { Caught(lens: l) { look.trust() }.transition(.scale(scale: 0.9).combined(with: .opacity)) }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() } } }
        }
    }

    private struct Sheets: UIViewRepresentable {
        let url: URL
        func makeUIView(context: Context) -> Shield.Box {
            let v = PDFView()
            v.document = PDFDocument(url: url)
            v.autoScales = true
            v.displayMode = .singlePageContinuous
            v.pageShadowsEnabled = false
            let b = Shield.Box(v)
            v.backgroundColor = .systemBackground
            return b
        }
        func updateUIView(_ v: Shield.Box, context: Context) {}
    }
}
