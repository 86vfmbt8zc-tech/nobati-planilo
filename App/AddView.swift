import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// من أين تأتي الوثيقة. بعدها القارئ يتولى كل شيء
struct AddView: View {
    enum Stop: Hashable { case link, mail, agent(Job) }
    /// ما أعطيته للقارئ. يسافر مع الصفحة نفسها، وإلا فُتحت فارغة
    final class Job: Hashable {
        let given: Given
        init(_ g: Given) { given = g }
        static func == (a: Job, b: Job) -> Bool { a === b }
        func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
    }
    @EnvironmentObject private var vault: Vault
    @ObservedObject private var inbox = Inbox.shared
    @Environment(\.dismiss) private var dismiss
    @State var path: [Stop] = []

    @State private var photos: [PhotosPickerItem] = []
    @State private var picking = false
    @State private var typing = false
    @State private var riding = false
    @State private var busy = false
    @State private var note: String?
    @State private var sent: Data?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 12) {
                    if Native.canScan || Demo.on { hero; pass }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                        tile(L("الصور"), L("صورة أو لقطة شاشة"), "photo.on.rectangle", "add-photos") { picking = true }
                        tile(L("الملفات"), L("ملف من هاتفك"), "folder", "add-files") { Task { await pickFile() } }
                        tile(L("رابط"), L("صفحة حجز أو تذكرة"), "link", "add-link") { path.append(.link) }
                        tile(L("جيميل"), inbox.user == nil ? L("تذاكرك من بريدك") : fresh == 0 ? L("ابحث في بريدك") : L("وجدت %@ لم تضفها", digits(fresh)), "envelope", "add-mail") { path.append(.mail) }
                    }
                    transit
                    HStack {
                        Text(L("نسخت نصًا أو صورة؟")).foregroundStyle(.secondary)
                        Spacer()
                        PasteButton(supportedContentTypes: [.pdf, .image, .url, .plainText]) { l in Task { await paste(l) } }
                            .buttonBorderShape(.capsule).labelStyle(.titleAndIcon)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 58)
                    .panel(18)
                    Text(L("خزنة تقرأ ما تعطيها، وتعرف نوعه، وتركّب بطاقته وتقفلها. القراءة كلها داخل هاتفك."))
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 18).padding(.top, 4)
                    Button(L("اكتبها بنفسك")) { typing = true }.frame(minHeight: 44).accessibilityIdentifier("add-type")
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L("أضف وثيقة")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("إلغاء")) { dismiss() } } }
            .navigationDestination(for: Stop.self) { s in
                switch s {
                case .link: LinkView(got: take)
                case .mail: MailView(got: take)
                case .agent(let j): AgentView(given: j.given, again: { path = [] }, close: { dismiss() })
                }
            }
        }
        .overlay { if busy { ProgressView().controlSize(.large).padding(26).glassPlate() } }
        .photosPicker(isPresented: $picking, selection: $photos, maxSelectionCount: 12, matching: .images)
        .onChange(of: photos) { _, l in
            guard !l.isEmpty else { return }
            photos = []
            Task { await load(l) }
        }
        .sheet(isPresented: $riding) { EditDoc(doc: Doc(kind: .transit), isNew: true, saved: { _ in dismiss() }) }
        .sheet(isPresented: $typing) { EditDoc(doc: Doc(kind: .other), isNew: true, chooseKind: true, saved: { _ in dismiss() }) }
        .alert(L("خزنة"), isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button(L("حسنًا")) {} } message: { Text(note ?? "") }
    }

    private var fresh: Int { inbox.fresh(vault.docs).count }
    private func take(_ g: Given) { path.append(.agent(Job(g))) }

    private var hero: some View {
        Button { Task { let l = await Native.scan(); if !l.isEmpty { take(.images(l, flat: true)) } } } label: {
            HStack(spacing: 18) {
                Image(systemName: "viewfinder").font(.system(size: 40, weight: .light))
                    .overlay { Image(systemName: "doc.text").font(.system(size: 15, weight: .medium)) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("صوّرها")).font(.title2.bold())
                    Text(L("جواز، بطاقة، عقد، أي ورقة")).font(.subheadline).opacity(0.85)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color(red: 0.96, green: 0.89, blue: 0.68))
            .padding(.horizontal, 20).frame(maxWidth: .infinity, minHeight: 104)
            .glassTile(Ink.wine, radius: 30, old: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("add-camera")
    }

    /// ورقة لا تريد حفظها: تُمسح وتُرسل فقط
    private var pass: some View {
        Button { Task { let l = await Native.scan(); if !l.isEmpty { sent = Paper.pdf(l) } } } label: {
            HStack(spacing: 13) {
                Image(systemName: "doc.viewfinder").font(.system(size: 21)).foregroundStyle(Color.accentColor).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("امسح وشارك")).font(.headline).foregroundStyle(.primary)
                    Text(L("تُرسل مباشرة ولا تُحفظ في خزنة")).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Image(systemName: "square.and.arrow.up").foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 15).frame(maxWidth: .infinity, minHeight: 64)
            .glassTile()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("add-pass")
        .confirmationDialog(L("كيف تريد إرسالها؟"), isPresented: Binding(get: { sent != nil }, set: { if !$0 { sent = nil } }), titleVisibility: .visible, presenting: sent) { d in
            ForEach([Send.Form.file, .scan, .photo, .sharp], id: \.self) { f in Button(f == .file ? L("ملف ملوّن") : Send.title(f)) { Task { await Send.go(d, L("مسح %@", dateText(Date())), f) } } }
            Button(L("إلغاء"), role: .cancel) {}
        }
    }

    private var transit: some View {
        Button { riding = true } label: {
            HStack(spacing: 13) {
                Image(systemName: "tram.fill").font(.system(size: 21)).foregroundStyle(Color.accentColor).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("بطاقة مواصلات")).font(.headline).foregroundStyle(.primary)
                    Text(L("تُفتح حين تقرّبها من هاتفك")).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Image(systemName: "wave.3.right").foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 15).frame(maxWidth: .infinity, minHeight: 64)
            .glassTile()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("add-transit")
    }

    private func tile(_ t: String, _ s: String, _ icon: String, _ id: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: icon).font(.system(size: 23, weight: .regular)).foregroundStyle(Color.accentColor).frame(height: 32)
                Spacer(minLength: 2)
                Text(t).font(.headline).foregroundStyle(.primary)
                Text(s).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.85)
            }
            .padding(15).frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .glassTile()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    // MARK: المصادر

    private func pickFile() async {
        guard let u = await Native.file([.pdf, .image, .emailMessage] + [UTType("com.apple.pkpass")].compactMap { $0 }) else { return }
        guard let (d, n) = await Native.load(u) else { note = L("تعذّر فتح الملف."); return }
        take(.file(d, n))
    }

    private func load(_ l: [PhotosPickerItem]) async {
        busy = true
        defer { busy = false }
        var ims: [UIImage] = [], flat = true
        for p in l { if let d = try? await p.loadTransferable(type: Data.self), let im = UIImage(data: d) { ims.append(im); flat = flat && EditDoc.isScreenshot(d, im) } }
        if ims.isEmpty { note = L("تعذّرت قراءة الصور المختارة.") } else { take(.images(ims, flat: flat)) }
    }

    private func paste(_ l: [NSItemProvider]) async {
        guard let p = l.first else { return }
        busy = true
        defer { busy = false }
        for t in [UTType.pdf, .image] where p.hasItemConformingToTypeIdentifier(t.identifier) {
            guard let d = await p.data(t) else { continue }
            if t == .pdf { take(.file(d, "")) } else if let im = UIImage(data: d) { take(.images([im], flat: EditDoc.isScreenshot(d, im))) }
            return
        }
        var s = p.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) ? await p.data(.plainText).flatMap { String(data: $0, encoding: .utf8) } : nil
        if s == nil, p.hasItemConformingToTypeIdentifier(UTType.url.identifier) { s = await p.link() }
        guard let s else { note = L("لا شيء يُقرأ في ما نسخته."); return }
        // رابط وحده: نفتحه. وإلا فهو نص رسالة
        if let u = Links.first(in: s), s.trimmingCharacters(in: .whitespacesAndNewlines).count < u.absoluteString.count + 12 { LinkView.waiting = u; path.append(.link) } else { take(.text(s)) }
    }
}

extension NSItemProvider {
    func data(_ t: UTType) async -> Data? { await withCheckedContinuation { c in _ = loadDataRepresentation(forTypeIdentifier: t.identifier) { d, _ in c.resume(returning: d) } } }
    func link() async -> String? { await withCheckedContinuation { c in _ = loadObject(ofClass: NSURL.self) { u, _ in c.resume(returning: (u as? NSURL)?.absoluteString) } } }
}

enum Links {
    /// أول رابط في النص. ما كُتب بلا https يُقبل أيضًا
    static func first(in s: String) -> URL? {
        guard let d = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let u = d.matches(in: s, range: NSRange(s.startIndex..., in: s)).lazy.compactMap(\.url).first { $0.scheme?.hasPrefix("http") == true }
        // http بلا تشفير: نجرّب المشفّر أولًا
        return u
    }
}

/// القارئ وهو يعمل: كل خطوة تظهر عندما تتم
struct AgentView: View {
    @EnvironmentObject private var vault: Vault
    @StateObject private var agent = Agent()
    @Environment(\.accessibilityReduceMotion) private var calm
    let given: Given
    let again: () -> Void
    let close: () -> Void
    @State private var editing: Doc?
    @State private var sweep = false

    /// آخر ما حُفظ، فقد تكون عدّلتها للتو
    private var made: [Doc] { agent.made.compactMap { m in vault.docs.first { $0.id == m.id } } }

    var body: some View {
        VStack(spacing: 0) {
            stage.frame(height: 232).frame(maxWidth: .infinity).padding(.top, 10)
            VStack(alignment: .leading, spacing: 0) { ForEach(Agent.Step.allCases) { row($0) } }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 20)
            Spacer(minLength: 8)
            foot
        }
        .padding(.horizontal, 22).padding(.bottom, 12)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(agent.problem != nil ? L("لم تكتمل") : agent.now == nil ? L("جاهزة") : L("أقرأ…")).navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .interactiveDismissDisabled(agent.now != nil)
        .task { await agent.run(given, vault) }
        .sheet(item: $editing) { EditDoc(doc: $0, isNew: false) }
    }

    private var stage: some View {
        ZStack {
            if !made.isEmpty {
                ZStack(alignment: .top) {
                    ForEach(Array(made.prefix(3).enumerated()), id: \.element.id) { i, d in
                        CardFace(doc: d, cover: vault.cover(d))
                            .shadow(color: .black.opacity(0.22), radius: 14, y: 7)
                            .offset(y: CGFloat(i) * 34).scaleEffect(made.count > 1 ? 0.84 : 0.96, anchor: .top)
                    }
                }
                .frame(maxHeight: .infinity, alignment: made.count > 1 ? .top : .center)
                .transition(.scale(scale: 0.82).combined(with: .opacity))
                .accessibilityIdentifier("agent-card")
            } else if let im = agent.page {
                Image(uiImage: im).resizable().scaledToFit()
                    .overlay { if agent.now != nil, !calm { beam } }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
                    .transition(.opacity)
            } else if agent.problem == nil { ProgressView().controlSize(.large) } else {
                Image(systemName: "doc.questionmark").font(.system(size: 54, weight: .light)).foregroundStyle(.tertiary)
            }
        }
    }

    /// خط القراءة يمر فوق الورقة
    private var beam: some View {
        GeometryReader { g in
            LinearGradient(colors: [.clear, Ink.wine.opacity(0.30), Ink.gilt.opacity(0.9), Ink.wine.opacity(0.30), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 74).offset(y: sweep ? g.size.height - 37 : -37)
                .onAppear { withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { sweep = true } }
        }
        .accessibilityHidden(true)
    }

    private func row(_ s: Agent.Step) -> some View {
        let did = agent.now.map { s.rawValue < $0.rawValue } ?? (agent.problem == nil), on = agent.now == s
        return HStack(alignment: .top, spacing: 13) {
            Group {
                if did { Image(systemName: "checkmark.circle.fill").font(.system(size: 21)).foregroundStyle(Color.accentColor).transition(.scale.combined(with: .opacity)) }
                else if on { ProgressView() }
                else { Image(systemName: "circle").font(.system(size: 21, weight: .light)).foregroundStyle(.quaternary) }
            }
            .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(did ? (s == .lock && agent.open ? L("تركتها بلا قفل") : s.did) : s.doing).fontWeight(did || on ? .semibold : .regular)
                    .foregroundStyle(did || on ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                if did || on, let t = agent.said[s] { Text(t).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            .padding(.top, 2)
        }
        .frame(minHeight: 48, alignment: .top)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var foot: some View {
        if let p = agent.problem {
            VStack(spacing: 14) {
                Text(p).multilineTextAlignment(.center).foregroundStyle(.secondary)
                big(L("جرّب مصدرًا آخر"), again)
            }
        } else if agent.now == nil {
            VStack(spacing: 6) {
                if agent.unsure, let d = made.first {
                    big(L("اختر نوعها")) { editing = d }
                    Button(L("تم"), action: close).frame(minHeight: 44)
                } else {
                    big(L("تم"), close)
                    if let d = made.last { Button(L("تعديل البيانات")) { editing = d }.frame(minHeight: 44) }
                }
            }
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }
    private func big(_ t: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Text(t).font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
            .glassyMain()
    }
}

/// رابط تلصقه: تُفتح صفحته هنا وتُقرأ وحدها. وإن احتاجت تسجيل دخول فسجّل ثم اضغط اقرأ
struct LinkView: View {
    /// رابط جاء من اللصق أو من تطبيق آخر
    @MainActor static var waiting: URL?
    let got: (Given) -> Void
    @StateObject private var page = WebPage(lasting: true)
    @State private var text = ""
    @State private var opened = false
    @State private var reading = false
    @State private var tried = false
    @State private var note: String?
    @FocusState private var typing: Bool

    var body: some View {
        Group { if opened { browser } else { ask } }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(opened ? L("صفحة الرابط") : L("من رابط")).navigationBarTitleDisplayMode(.inline)
            .onAppear {
                page.gotFile = { d, n in got(.file(d, n)) }
                page.settled = { Task { await read(auto: true) } }
                if let u = LinkView.waiting { LinkView.waiting = nil; go(u) } else if !opened { typing = true }
            }
    }

    private var ask: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("رابط التذكرة أو الحجز أو الملف")).font(.headline)
            HStack(spacing: 10) {
                TextField(L("الصق الرابط هنا"), text: $text).keyboardType(.URL).textContentType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .environment(\.layoutDirection, .leftToRight).focused($typing).submitLabel(.go).onSubmit(start)
                    .accessibilityIdentifier("link-field")
                if text.isEmpty {
                    PasteButton(payloadType: String.self) { l in Task { @MainActor in text = l.first.flatMap(Links.first)?.absoluteString ?? l.first ?? ""; start() } }
                        .buttonBorderShape(.capsule).labelStyle(.titleOnly)
                } else { Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }.accessibilityLabel(L("امسح")) }
            }
            .padding(.horizontal, 16).frame(minHeight: 56)
            .panel(16)
            Text(note ?? L("في رسالة شركة الطيران أو الفندق رابط اسمه «تذكرتك» أو «حجزك». انسخه وألصقه هنا.")).font(.footnote).foregroundStyle(note == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
            Button(action: start) { Text(L("افتحه واقرأه")).font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                .glassyMain()
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("link-go")
            Spacer()
        }
        .padding(18)
    }

    private var browser: some View {
        WebFrame(page: page)
            .ignoresSafeArea(edges: .bottom)
            .overlay { if page.failed { ContentUnavailableView(L("تعذّر فتح الصفحة"), systemImage: "wifi.exclamationmark", description: Text(L("تأكد من الرابط ومن الإنترنت."))).background(Color(.systemGroupedBackground)) } }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        if page.loading || reading { ProgressView() }
                        Text(page.loading ? L("تُفتح الصفحة…") : reading ? L("أقرأ الصفحة…") : tried ? L("لم أجد وثيقة بعد. افتح التذكرة أو سجّل دخولك، ثم اضغط اقرأ.") : L("الصفحة جاهزة")).font(.subheadline).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    Button { Task { await read(auto: false) } } label: { Text(L("اقرأ هذه الصفحة")).font(.headline).frame(maxWidth: .infinity, minHeight: 34) }
                        .glassyMain()
                        .disabled(page.loading || reading).accessibilityIdentifier("link-read")
                }
                .padding(.horizontal, 18).padding(.vertical, 12).background(.bar)
            }
    }

    private func start() {
        guard let u = Links.first(in: text) else { note = L("هذا ليس رابطًا. انسخ الرابط كاملًا من الرسالة."); return }
        go(u)
    }
    private func go(_ u: URL) { typing = false; note = nil; opened = true; page.open(u) }

    /// auto: نمضي وحدنا فقط إذا فهمنا ما في الصفحة
    private func read(auto: Bool) async {
        guard !reading else { return }
        reading = true
        defer { reading = false }
        guard let h = await page.read(), let u = page.address else { return }
        if auto, Booking.read(h).isEmpty { tried = true; return }
        got(.page(h, page.pdf(), u))
    }
}
