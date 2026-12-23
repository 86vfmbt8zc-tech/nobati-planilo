import SwiftUI

private struct FrameKey: PreferenceKey {
    static let defaultValue: [UUID: CGRect] = [:]
    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) { value.merge(nextValue()) { $1 } }
}

struct WalletView: View {
    @EnvironmentObject private var vault: Vault
    @EnvironmentObject private var router: Router
    @Environment(\.scenePhase) private var phase

    private struct Shown: Equatable { var id: UUID; var from: CGRect; var askNow: Bool; var token = UUID() }
    private enum Sheet: Identifiable {
        case add(DocKind?), edit(Doc), file(URL), settings, search, bundle, trip(UUID)
        var id: String {
            switch self {
            case .add: return "add"
            case .edit(let d): return d.id.uuidString
            case .file(let u): return u.path
            case .settings: return "settings"
            case .search: return "search"
            case .bundle: return "bundle"
            case .trip(let i): return "trip" + i.uuidString
            }
        }
    }

    @State private var frames: [UUID: CGRect] = [:]
    @State private var shown: Shown?
    @State private var piled = false        // بقية البطاقات متجمعة في الأسفل
    @State private var opened = false       // الوثيقة مفتوحة، فتختفي الكومة أيضًا
    @State private var sheet: Sheet?
    @State private var hold = false         // رجعت وأنت تعدّل وثيقة مقفلة: نطلب بصمة الوجه
    @State private var asking = false

    private let strip: CGFloat = 62         // ما يظهر من كل بطاقة تحت التي فوقها

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Color(.systemGroupedBackground).ignoresSafeArea()
                if vault.loaded, vault.docs.isEmpty {
                    empty
                } else {
                    list(geo.size, bottom: geo.safeAreaInsets.bottom)
                }
                if let s = shown, let d = vault.docs.first(where: { $0.id == s.id }) {
                    DocDetail(doc: d, from: s.from, size: geo.size, askNow: s.askNow, opened: $opened,
                              close: hide, edit: { sheet = .edit(d) })
                        .id(s.token)
                        .transition(.identity)
                }
            }
            .coordinateSpace(name: "wallet")
        }
        .onPreferenceChange(FrameKey.self) { frames = $0 }
        .sheet(item: $sheet) { s in
            switch s {
            case .add(let k): EditDoc(doc: Doc(kind: k ?? .other), isNew: true, chooseKind: k == nil)
            case .edit(let d): EditDoc(doc: d, isNew: false)
            case .file(let u): EditDoc(doc: Doc(kind: .other), isNew: true, chooseKind: true, incoming: u)
            case .settings: SettingsView()
            case .search: SearchView { d in Task { try? await Task.sleep(for: .seconds(0.5)); jump(d) } }
            case .bundle: OneFile()
            case .trip(let i): TripView(id: i)
            }
        }
        .onChange(of: router.target, initial: true) { _, _ in follow() }
        .onChange(of: vault.loaded) { _, _ in follow() }
        .onChange(of: phase) { _, p in guardScreen(p) }
        .alert("خزنة", isPresented: Binding(get: { vault.problem != nil }, set: { if !$0 { vault.problem = nil } })) {
            Button("حسنًا") {}
        } message: { Text(vault.problem ?? "") }
    }

    // MARK: القفل عند الخروج

    private func guardScreen(_ p: ScenePhase) {
        switch p {
        case .inactive:
            Curtain.drop()
        case .background:
            Curtain.drop()
            guard let s = shown, vault.docs.first(where: { $0.id == s.id })?.sensitive == true else { return }
            if case .edit = sheet { hold = true } else { Native.closePreview(); hide(false) }
        case .active:
            if hold {
                hold = false
                asking = true
                Task {
                    if await FaceGate.ask("للرجوع إلى تعديل الوثيقة") != .ok { sheet = nil; hide(false) }
                    asking = false
                    Curtain.lift()
                }
            } else if !asking { Curtain.lift() }
        @unknown default: break
        }
    }

    // MARK: القائمة

    /// يوم السفر تصعد التذكرة إلى الأعلى، وبعد الرحلة تنزل إلى الآخر
    private var ordered: [Doc] {
        let past = vault.docs.filter { $0.kind == .ticket && $0.upcoming == nil && $0.flights?.isEmpty == false }
        let now = vault.docs.filter { TravelBar.today($0) }
        return now + vault.docs.filter { d in !past.contains { $0.id == d.id } && !now.contains { $0.id == d.id } } + past
    }

    private func list(_ size: CGSize, bottom: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header.opacity(piled ? 0 : 1)
                if let t = TravelBar.next(vault.docs) {
                    TravelBar(doc: t) { sheet = .trip(t.id) }.padding(.horizontal, 16).padding(.bottom, 14).opacity(piled ? 0 : 1)
                }
                VStack(spacing: strip - (size.width - 32) / CardFace.ratio) {
                    ForEach(Array(ordered.enumerated()), id: \.element.id) { i, d in
                        cell(d, i, size, bottom)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 40)
            }
        }
        .scrollDisabled(piled)
        .scrollIndicators(.hidden)
        .allowsHitTesting(shown == nil)
        .accessibilityHidden(shown != nil)
    }

    private func cell(_ d: Doc, _ i: Int, _ size: CGSize, _ bottom: CGFloat) -> some View {
        // ترتيب البطاقة في الكومة بعد إخراج المفتوحة منها، والأمامية رقمها صفر
        let rest = ordered.filter { $0.id != shown?.id }
        let depth = rest.firstIndex { $0.id == d.id }.map { rest.count - 1 - $0 } ?? 0
        let level = CGFloat(min(depth, 2))
        let y = size.height + bottom - 72 - level * 11 + (opened ? 160 : 0)
        let f = frames[d.id] ?? .zero
        let out = shown?.id == d.id
        return CardButton(doc: d) { show(d, askNow: false) }
            .background {
                GeometryReader { g in Color.clear.preference(key: FrameKey.self, value: [d.id: g.frame(in: .named("wallet"))]) }
            }
            .scaleEffect(piled && !out ? 1 - level * 0.045 : 1, anchor: .top)
            .offset(y: piled && !out ? y - f.minY : 0)
            .opacity(out || (piled && depth > 2) ? 0 : 1)
            .shadow(color: .black.opacity(0.16), radius: 6, y: -1)
            .zIndex(Double(i))
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("خزنة").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Spacer()
            if !vault.docs.isEmpty {
                Button { sheet = .search } label: { Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold)).frame(width: 24, height: 24) }
                    .accessibilityLabel("بحث")
            }
            Menu {
                Button("ملف واحد من عدة وثائق", systemImage: "doc.on.doc") { sheet = .bundle }.disabled(vault.docs.isEmpty)
                Button("الإعدادات", systemImage: "gearshape") { sheet = .settings }
            } label: { Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold)).frame(width: 24, height: 24) }
                .accessibilityLabel("المزيد")
            Button { sheet = .add(nil) } label: { Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).frame(width: 24, height: 24) }
                .accessibilityLabel("أضف وثيقة").accessibilityIdentifier("add")
        }
        .buttonStyle(.bordered).buttonBorderShape(.circle)
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 14)
    }

    private var empty: some View {
        VStack(spacing: 0) {
            header
            Spacer(minLength: 12)
            CardFace(doc: Doc(kind: .passport))
                .shadow(color: .black.opacity(0.22), radius: 16, y: 9)
                .padding(.horizontal, 16)
            Text("ابدأ بجوازك").font(.title2.bold()).padding(.top, 34)
            Text("صوّره مرة واحدة، ثم افتحه بوجهك متى احتجته. كل شيء يبقى داخل هاتفك.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
                .padding(.horizontal, 36).padding(.top, 8)
            Spacer(minLength: 20)
            VStack(spacing: 12) {
                Button { sheet = .add(.passport) } label: { Text("أضف الجواز").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 15)).foregroundStyle(Color(.systemBackground))
                Button("وثيقة أخرى") { sheet = .add(nil) }.frame(minHeight: 44)
            }
            .padding(.horizontal, 16).padding(.bottom, 12)
        }
    }

    // MARK: الفتح والإغلاق

    private func show(_ d: Doc, askNow: Bool) {
        guard shown == nil else { return }
        tap(.light)
        shown = Shown(id: d.id, from: frames[d.id] ?? CGRect(x: 16, y: 300, width: 0, height: 0), askNow: askNow)
        opened = false
        withAnimation(.spring(duration: 0.45, bounce: 0.10).speed(1 / Demo.pace)) { piled = true }
    }

    /// البطاقة ترجع إلى مكانها أولًا، ثم تُرفع النسخة التي كانت فوق القائمة
    private func hide(_ animated: Bool) {
        guard animated, let token = shown?.token else { shown = nil; piled = false; opened = false; return }
        withAnimation(.spring(duration: 0.42, bounce: 0.06).speed(1 / Demo.pace)) { piled = false; opened = false }
        Task {
            try? await Task.sleep(for: .seconds(0.45 * Demo.pace))
            if shown?.token == token { shown = nil }
        }
    }

    private func follow() {
        guard vault.loaded, let t = router.target else { return }
        router.target = nil
        switch t {
        case .passport:
            if let d = vault.docs.first(where: { $0.kind == .passport }) { jump(d) } else { sheet = .add(.passport) }
        case .doc(let id):
            if let d = vault.docs.first(where: { $0.id == id }) { jump(d) }
        case .trip(let id):
            if vault.docs.contains(where: { $0.id == id }) { hide(false); sheet = .trip(id) }
        case .add: sheet = .add(nil)
        case .file(let u): sheet = .file(u)
        }
    }
    private func jump(_ d: Doc) {
        sheet = nil
        if shown?.id == d.id { return }
        hide(false)
        // لحظة قصيرة حتى تأخذ البطاقات أماكنها إذا كان التطبيق يُفتح الآن
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            show(d, askNow: true)
        }
    }
}

/// بطاقة تُضغط، وصورة غلافها تُقرأ مرة واحدة
private struct CardButton: View {
    @EnvironmentObject private var vault: Vault
    let doc: Doc
    let action: () -> Void
    @State private var cover: UIImage?
    var body: some View {
        Button(action: action) { CardFace(doc: doc, cover: cover) }
            .buttonStyle(Press())
            .accessibilityIdentifier("card-" + doc.kind.rawValue)
            .task(id: doc) { cover = vault.cover(doc) }
    }
    private struct Press: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .offset(y: configuration.isPressed ? -5 : 0)
                .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
        }
    }
}
