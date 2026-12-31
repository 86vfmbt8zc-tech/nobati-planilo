import SwiftUI

struct WalletView: View {
    @EnvironmentObject private var vault: Vault
    @EnvironmentObject private var router: Router
    @ObservedObject private var inbox = Inbox.shared
    @ObservedObject private var copy = AutoCopy.shared
    @ObservedObject private var hand = HandOver.shared
    @Environment(\.scenePhase) private var phase

    private struct Shown: Equatable { var id: UUID; var from: CGRect; var page = 0; var word = ""; var token = UUID() }
    private enum Sheet: Identifiable {
        case add(DocKind?), edit(Doc), file(URL), settings, restore, copy, search, bundle, trip(UUID), mail, link(URL), lost(UUID)
        var id: String {
            switch self {
            case .add: return "add"
            case .edit(let d): return d.id.uuidString
            case .file(let u): return u.path
            case .settings: return "settings"
            case .restore: return "restore"
            case .copy: return "copy"
            case .search: return "search"
            case .bundle: return "bundle"
            case .trip(let i): return "trip" + i.uuidString
            case .mail: return "mail"
            case .link(let u): return u.absoluteString
            case .lost: return "lost"
            }
        }
        /// الزر الذي تكبر منه
        var door: String? {
            switch self {
            case .add(nil): return "add"
            case .search: return "search"
            case .settings, .bundle, .lost: return "more"
            default: return nil
            }
        }
    }

    /// بطاقة مرفوعة بالإصبع: من أين بدأت، وأين الإصبع الآن
    private struct Grab: Equatable { var id: UUID; var top: CGFloat; var start: CGFloat; var y: CGFloat }
    private final class Place { var rect = CGRect.zero; var dropped = Date.distantPast }

    @State private var deck = Place()       // مكان أول بطاقة في الشاشة. لا يعيد الرسم عند كل حركة تمرير
    @State private var grab: Grab?
    @State private var who: String?         // وثائق شخص واحد. فارغ: الكل
    @State private var draft: [UUID]?       // الترتيب أثناء السحب
    @State private var head: CGFloat = 0    // ارتفاع ما فوق البطاقات
    @State private var room = CGSize.zero   // قياس الشاشة
    private var tall: CGFloat { max(0, room.width - 32) / CardFace.ratio }
    @State private var stretch: CGFloat = 0 // تنفرد البطاقات عند سحب القائمة إلى الأسفل
    @State private var shown: Shown?
    @State private var piled = false        // بقية البطاقات متجمعة في الأسفل
    @State private var opened = false       // الوثيقة مفتوحة، فتختفي الكومة أيضًا
    @State private var sheet: Sheet?
    @Namespace private var doors
    @State private var risen = false        // ارتفعت البطاقات إلى أماكنها، مرة عند فتح التطبيق
    @ObservedObject private var door = Door.shared

    private let strip: CGFloat = 62         // ما يظهر من كل بطاقة تحت التي فوقها

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Color(.systemBackground).ignoresSafeArea()
                if vault.loaded, vault.docs.isEmpty {
                    empty
                } else {
                    list(geo.size, bottom: geo.safeAreaInsets.bottom)
                }
                if let s = shown, let d = vault.docs.first(where: { $0.id == s.id }) {
                    let front = ahead(d, geo.size, geo.safeAreaInsets.bottom)
                    DocDetail(doc: d, from: s.from, size: geo.size, gap: front.gap, pile: front.pile, start: s.page, word: s.word, opened: $opened,
                              close: hide, edit: { sheet = .edit(d) })
                        .id(s.token)
                        .transition(.identity)
                }
            }
            .coordinateSpace(name: "wallet")
        }
        .sheet(item: $sheet) { s in
            Group { switch s {
            case .add(let k?): EditDoc(doc: Doc(kind: k), isNew: true)
            case .add: AddView()
            case .edit(let d): EditDoc(doc: d, isNew: false)
            case .file(let u): Incoming(url: u)
            case .mail: AddView(path: [.mail])
            case .link: AddView(path: [.link])
            case .settings: SettingsView()
            case .restore: SettingsView(restore: true)
            case .copy: NavigationStack { AutoCopyView().toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { sheet = nil } } } }
            case .search: SearchView { d, page, word in Task { try? await Task.sleep(for: .seconds(0.5)); jump(d, page: page, word: word) } }
            case .bundle: OneFile()
            case .trip(let i): TripView(id: i)
            case .lost(let i): LostPassport(id: i)
            } }
            .grown(from: s.door, in: doors)
        }
        .onChange(of: router.target, initial: true) { _, _ in follow() }
        .onChange(of: vault.loaded) { _, _ in follow() }
        .onChange(of: vault.loaded && !door.shut, initial: true) { _, on in if on { risen = true; Task { try? await Task.sleep(for: .seconds(1.5)); Lookout.shared.warm() } } }
        .onChange(of: hand.on) { _, on in if !on { Task { await door.come() }; follow() } }
        .onChange(of: door.shut) { _, s in if !s { follow() } }
        .onChange(of: phase) { _, p in guardScreen(p) }
        .task(id: phase) { if phase == .active { await inbox.scan(force: false) } }
        .alert(L("خزنة"), isPresented: Binding(get: { vault.problem != nil }, set: { if !$0 { vault.problem = nil } })) {
            Button(L("حسنًا")) {}
        } message: { Text(vault.problem ?? "") }
    }

    // MARK: القفل عند الخروج

    private func guardScreen(_ p: ScenePhase) {
        switch p {
        case .inactive:
            Curtain.drop()
        case .background:
            Curtain.drop(force: true)
            Door.shared.leave()
            guard let s = shown, vault.docs.first(where: { $0.id == s.id })?.sensitive == true else { return }
            // تعديل لم تحفظه يبقى مكانه: الباب وحده يكفيه
            if case .edit = sheet { if FaceGate.ready { return }; sheet = nil }
            Native.closePreview()
            hide(false)
        case .active:
            Task { await door.come() }
        @unknown default: break
        }
    }

    // MARK: القائمة

    private var ordered: [Doc] { draft.map { l in l.compactMap { i in vault.docs.first { $0.id == i } } } ?? settled }
    /// كومتان: وثائقك فوق، والتذاكر والحجوزات وحدها أسفل الشاشة.
    /// داخل كل كومة ترتيبك أنت إذا رتّبتها بيدك. وإلا فالرحلة القادمة هي الظاهرة كاملة
    private var settled: [Doc] {
        let own = who.flatMap { n in folk.first { $0.name == n } }?.docs, all = own.map { o in vault.docs.filter { o.contains($0.id) } } ?? vault.docs
        let docs = all.filter { !$0.kind.travels }, trips = all.filter(\.kind.travels)
        if vault.manual { return docs + trips }
        // تذاكر من معك في الخلف، ثم تذاكرك أنت
        let next = TravelBar.next(vault.docs), rest = trips.filter { $0.id != next?.id }, theirs = rest.filter { Trips.other($0, vault.docs) }
        return docs + theirs.reversed() + rest.filter { d in !theirs.contains { $0.id == d.id } }.reversed() + trips.filter { $0.id == next?.id }
    }
    private var folk: [Person] { People.folk(vault.docs) }
    /// أين تبدأ كومة السفر. صفر: كومة واحدة
    private func split(_ all: [Doc]) -> Int { all.firstIndex(where: \.kind.travels) ?? 0 }

    private func list(_ size: CGSize, bottom: CGFloat) -> some View {
        let all = ordered
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              VStack(alignment: .leading, spacing: 0) {
                header.opacity(piled ? 0 : 1)
                let family = folk
                if family.count > 1 { FolkStrip(folk: family, pick: $who).padding(.bottom, 14).opacity(piled ? 0 : 1) }
                if let t = TravelBar.next(vault.docs) {
                    VStack(spacing: 10) {
                        TravelBar(doc: t) { sheet = .trip(t.id) }
                        // التذكرة والمطار والطائرة أمامك من أول شاشة
                        if let u = FlightDay.shared.current(t)?.with(vault.docs) { TravelDoors(up: u, ticket: { jump(t) }) }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 14).opacity(piled ? 0 : 1)
                }
                if let f = inbox.fresh(vault.docs).first {
                    MailBar(found: f, pass: vault.docs.contains { $0.same(as: f.doc) }, more: inbox.fresh(vault.docs).count - 1, open: { sheet = .mail }, hide: { withAnimation { inbox.hide(f) } })
                        .padding(.horizontal, 16).padding(.bottom, 14).opacity(piled ? 0 : 1)
                }
                if let u = AlertBar.urgent(vault.docs) {
                    AlertBar(doc: u) { jump(u) }.padding(.horizontal, 16).padding(.bottom, 14).opacity(piled ? 0 : 1)
                }
                if copy.plan?.trouble != nil {
                    NoticeBar(icon: "externaldrive.badge.exclamationmark", title: L("النسخ التلقائي توقّف"), line: L("المس لإصلاحه"), tint: NoticeBar.amber) { sheet = .copy }
                        .padding(.horizontal, 16).padding(.bottom, 14).opacity(piled ? 0 : 1)
                }
              }
              .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { head = $0 }
              .modifier(Rise(up: risen, turn: 0, from: 16))
                ZStack(alignment: .top) {
                    ForEach(Array(all.enumerated()), id: \.element.id) { i, d in
                        cell(d, i, all, size, bottom)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: tall + slot(all.count - 1, all, 0), alignment: .top)
                .background {
                    CardGrip(can: { shown == nil && who == nil && at($0.y, all) != nil }, began: lift, moved: drag, ended: drop)
                }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("wallet")) } action: { deck.rect = $0 }
                .padding(.horizontal, 16)
                .padding(.bottom, edge)
            }
        }
        .onChange(of: size, initial: true) { _, s in room = s }
        .modifier(Stretch(value: $stretch))
        .scrollDisabled(piled)
        .scrollIndicators(.hidden)
        .allowsHitTesting(shown == nil)
        .accessibilityHidden(shown != nil)
    }

    private func cell(_ d: Doc, _ i: Int, _ all: [Doc], _ size: CGSize, _ bottom: CGFloat) -> some View {
        // ترتيب البطاقة في الكومة بعد إخراج المفتوحة منها، والأمامية رقمها صفر
        let rest = all.filter { $0.id != shown?.id }
        let depth = rest.firstIndex { $0.id == d.id }.map { rest.count - 1 - $0 } ?? 0
        let level = CGFloat(min(depth, 2))
        let pile = size.height + bottom - 72 - level * 11 + (opened ? 160 : 0) - deck.rect.minY
        let out = shown?.id == d.id
        let mine = grab.flatMap { $0.id == d.id ? $0 : nil }
        let y = mine.map { $0.top + $0.y - $0.start } ?? (piled && !out ? pile : slot(i, all, stretch))
        return CardButton(doc: d, raised: mine != nil) { show(d) }
            .scaleEffect(mine != nil ? 1.035 : piled && !out ? 1 - level * 0.045 : 1, anchor: mine != nil ? .center : .top)
            .offset(y: y)
            .modifier(Rise(up: risen, turn: i + 1))
            .opacity(out || (piled && depth > 2) ? 0 : 1)
            .zIndex(mine != nil ? 1000 : Double(i))
            .accessibilityAction(named: L("انقلها إلى الأعلى")) { move(d, by: -1) }
            .accessibilityAction(named: L("انقلها إلى الأسفل")) { move(d, by: 1) }
    }
    /// البطاقة التي أمام هذه في القائمة: كم تبعد عنها، وأين تنتظر في الكومة أسفل الشاشة
    private func ahead(_ d: Doc, _ size: CGSize, _ bottom: CGFloat) -> (gap: CGFloat, pile: CGFloat) {
        let all = ordered
        guard let i = all.firstIndex(where: { $0.id == d.id }), i + 1 < all.count else { return (4000, 4000) }
        let level = CGFloat(min(all.count - i - 2, 2))
        return (slot(i + 1, all, 0) - slot(i, all, 0), size.height + bottom - 72 - level * 11)
    }
    private let edge: CGFloat = 14
    /// ارتفاع البطاقة رقم i. كومة السفر تلتصق بأسفل الشاشة ما دام فيها متسع، وإلا تأتي بعد الوثائق بفراغ
    private func slot(_ i: Int, _ all: [Doc], _ pull: CGFloat) -> CGFloat {
        guard i > 0 else { return 0 }
        let step = strip + min(pull, 180) * 0.14, k = split(all)
        guard k > 0, i >= k else { return CGFloat(i) * step }
        let after = CGFloat(k - 1) * step + tall + 22
        let low = room.height - head - edge - tall - CGFloat(all.count - 1 - k) * strip
        return max(after, low) + CGFloat(i - k) * step
    }

    // MARK: الترتيب بالإصبع، كما في محفظة أبل

    /// رقم البطاقة الظاهرة على هذا الارتفاع من الكومة
    private func at(_ y: CGFloat, _ all: [Doc]) -> Int? {
        guard let i = all.indices.last(where: { slot($0, all, stretch) <= y }), y < slot(i, all, stretch) + tall else { return nil }
        // بطاقة وحدها في كومتها لا مكان آخر لها
        return group(i, all).count > 1 ? i : nil
    }
    private func group(_ i: Int, _ all: [Doc]) -> Range<Int> { let k = split(all); return i < k ? 0..<k : k..<all.count }
    private func lift(_ y: CGFloat) {
        let all = ordered
        guard let i = at(y, all) else { return }
        tap(.medium)
        draft = all.map(\.id)
        withAnimation(.spring(duration: 0.28, bounce: 0.25)) { grab = Grab(id: all[i].id, top: slot(i, all, stretch), start: y, y: y) }
    }
    private func drag(_ y: CGFloat) {
        guard var g = grab, var l = draft, let i = l.firstIndex(of: g.id) else { return }
        g.y = y
        grab = g
        // كل بطاقة تتحرك داخل كومتها
        let all = ordered, top = g.top + g.y - g.start
        guard let to = group(i, all).min(by: { abs(slot($0, all, 0) - top) < abs(slot($1, all, 0) - top) }), to != i else { return }
        l.remove(at: i)
        l.insert(g.id, at: to)
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.spring(duration: 0.32, bounce: 0.12)) { draft = l }
    }
    private func drop() {
        guard let l = draft else { return }
        deck.dropped = Date()
        if l != settled.map(\.id) { vault.arrange(l) }
        withAnimation(.spring(duration: 0.36, bounce: 0.14)) { grab = nil; draft = nil }
    }
    private func move(_ d: Doc, by n: Int) {
        var l = ordered.map(\.id)
        guard let i = l.firstIndex(of: d.id), l.indices.contains(i + n) else { return }
        l.swapAt(i, i + n)
        withAnimation { vault.arrange(l) }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(L("خزنة")).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Spacer()
            GlassGroup {
                HStack(spacing: 10) {
                    if !vault.docs.isEmpty {
                        Button { sheet = .search } label: { Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold)).frame(width: 24, height: 24) }
                            .source(of: "search", in: doors, round: 24)
                            .accessibilityLabel(L("بحث"))
                    }
                    Menu {
                        Button(L("ملف واحد من عدة وثائق"), systemImage: "doc.on.doc") { sheet = .bundle }.disabled(vault.docs.isEmpty)
                        if let p = vault.docs.first(where: { $0.kind == .passport }) { Button(L("ضاع جوازي"), systemImage: "exclamationmark.shield") { Task { if await FaceGate.ask(L("لفتح «%@»", p.name)) == .ok { sheet = .lost(p.id) } } } }
                        Button(L("الإعدادات"), systemImage: "gearshape") { sheet = .settings }.accessibilityIdentifier("settings")
                    } label: { Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold)).frame(width: 24, height: 24) }
                        .source(of: "more", in: doors, round: 24)
                        .accessibilityLabel(L("المزيد")).accessibilityIdentifier("more")
                    Button { sheet = .add(nil) } label: { Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).frame(width: 24, height: 24) }
                        .source(of: "add", in: doors, round: 24)
                        .accessibilityLabel(L("أضف وثيقة")).accessibilityIdentifier("add")
                }
            }
        }
        .glassy(.circle)
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 14)
    }

    private var empty: some View {
        VStack(spacing: 0) {
            header
            Spacer(minLength: 12)
            CardFace(doc: Doc(kind: .passport))
                .shadow(color: .black.opacity(0.22), radius: 16, y: 9)
                .padding(.horizontal, 16)
            Text(L("ابدأ بجوازك")).font(.title2.bold()).padding(.top, 34)
            Text(L("صوّره مرة واحدة، ثم افتحه بوجهك متى احتجته. كل شيء يبقى داخل هاتفك."))
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
                .padding(.horizontal, 36).padding(.top, 8)
            Spacer(minLength: 20)
            VStack(spacing: 12) {
                Button { sheet = .add(.passport) } label: { Text(L("أضف الجواز")).font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                    .glassyMain()
                Button(L("وثيقة أخرى")) { sheet = .add(nil) }.frame(minHeight: 44)
                Button(L("استرجع من نسخة احتياطية")) { sheet = .restore }.frame(minHeight: 44)
            }
            .padding(.horizontal, 16).padding(.bottom, 12)
        }
    }

    // MARK: الفتح والإغلاق

    private func show(_ d: Doc, page: Int = 0, word: String = "") {
        // رفع الإصبع بعد الضغطة الطويلة ليس لمسة
        guard shown == nil, grab == nil, Date().timeIntervalSince(deck.dropped) > 0.3 else { return }
        tap(.light)
        let all = ordered
        shown = Shown(id: d.id, from: deck.rect.offsetBy(dx: 0, dy: slot(all.firstIndex { $0.id == d.id } ?? 0, all, 0)), page: page, word: word)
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
        // في وضع التسليم لا يفتح تنبيه ولا اختصار وثيقة أخرى. ينتظر حتى تخرج أنت
        guard vault.loaded, !hand.on, !door.shut, let t = router.target else { return }
        router.target = nil
        switch t {
        case .passport:
            door.guide()
            if let d = vault.docs.first(where: { $0.kind == .passport }) { jump(d) } else { sheet = .add(.passport) }
        case .doc(let id):
            door.guide()
            if let d = vault.docs.first(where: { $0.id == id }) { jump(d) }
        case .trip(let id):
            if vault.docs.contains(where: { $0.id == id }) { hide(false); sheet = .trip(id) }
        case .add: sheet = .add(nil)
        case .file(let u): sheet = .file(u)
        case .link(let u): LinkView.waiting = u; sheet = .link(u)
        }
    }
    private func jump(_ d: Doc, page: Int = 0, word: String = "") {
        sheet = nil
        if shown?.id == d.id, word.isEmpty { return }
        if let n = who, folk.first(where: { $0.name == n })?.docs.contains(d.id) != true { who = nil }
        hide(false)
        // لحظة قصيرة حتى تأخذ البطاقات أماكنها إذا كان التطبيق يُفتح الآن
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            show(d, page: page, word: word)
        }
    }
}

/// شريط تحذير فوق المحفظة: الوثيقة الأقرب إلى انتهاء صلاحيتها، مثل إشعار دائم. لمسه يفتحها
struct AlertBar: View {
    let doc: Doc
    let action: () -> Void

    /// الوثيقة الأكثر إلحاحًا: أقربها انتهاءً بين ما استحقّ الانتباه. التذاكر والحجوزات لها شريط السفر
    static func urgent(_ docs: [Doc]) -> Doc? {
        docs.filter { !$0.kind.travels && ($0.validity?.warn ?? false) }
            .min { ($0.daysLeft ?? .max) < ($1.daysLeft ?? .max) }
    }
    private var expired: Bool { (doc.daysLeft ?? 0) < 0 }
    private var line: String {
        guard let n = doc.daysLeft else { return "" }
        if n < 0 { return L("انتهت صلاحيتها") }
        if n == 0 { return L("تنتهي صلاحيتها اليوم") }
        return L("تنتهي صلاحيتها بعد %@", spanText(days: n))
    }
    private var tint: Color {
        expired ? Color(red: 0.62, green: 0.14, blue: 0.12) : NoticeBar.amber
    }

    var body: some View {
        NoticeBar(icon: expired ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill", title: doc.name, line: line, tint: tint, action: action)
            .accessibilityIdentifier("alert-bar")
    }
}

/// شريط واحد لكل ما ينتظر منك شيئًا
struct NoticeBar: View {
    static let amber = Color(red: 0.76, green: 0.43, blue: 0.07)
    let icon: String
    let title: String
    let line: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold)).frame(width: 42, height: 42)
                    .background(.white.opacity(0.18), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).lineLimit(1)
                    Text(line).font(.subheadline).opacity(0.92).lineLimit(1)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).opacity(0.75)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .slab(tint)
            .contentShape(Rectangle())
        }
        .buttonStyle(Squeeze())
        .accessibilityLabel(L("%1$@، %2$@", title, line))
    }
}

/// بطاقة تُضغط، وصورة غلافها تُقرأ مرة واحدة
private struct CardButton: View {
    @EnvironmentObject private var vault: Vault
    let doc: Doc
    var raised = false                      // في يدك: ظلها أبعد
    let action: () -> Void
    @State private var cover: UIImage?
    var body: some View {
        Button(action: action) { Shaded(face: CardFace(doc: doc, cover: cover, twin: vault.twin(doc)), hour: Int(Date().timeIntervalSince1970 / 600)).equatable() }
            .background {
                if raised { RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous).fill(.black).shadow(color: .black.opacity(0.42), radius: 20, y: 12).transition(.opacity) }
            }
            .buttonStyle(Press())
            .accessibilityIdentifier("card-" + doc.kind.rawValue)
            .task(id: doc) { cover = vault.cover(doc) }
    }
    /// البطاقة وظلها صورة واحدة. النظام يحرّكها عند التمرير ولا يعيد حساب الظل في كل صورة
    private struct Shaded: View, Equatable {
        let face: CardFace
        let hour: Int                       // «باقي ١٣ يومًا» يتبدّل مع الوقت ولو لم تتبدّل الوثيقة
        var body: some View {
            face.shadow(color: .black.opacity(0.16), radius: 6, y: -1).padding(14).drawingGroup().padding(-14)
        }
    }
    private struct Press: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .offset(y: configuration.isPressed ? -5 : 0)
                .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
        }
    }
}

/// ضغطة طويلة ثم سحب، على قائمة النظام نفسها، فلا تعطّل التمرير ولا اللمس.
/// كل ارتفاع محسوب من أعلى الكومة
private struct CardGrip: UIViewRepresentable {
    let can: (CGPoint) -> Bool
    let began: (CGFloat) -> Void
    let moved: (CGFloat) -> Void
    let ended: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> Probe {
        let v = Probe()
        v.isUserInteractionEnabled = false
        v.found = { [weak c = context.coordinator] in c?.attach($0) }
        return v
    }
    func updateUIView(_ v: Probe, context: Context) { context.coordinator.grip = self }
    static func dismantleUIView(_ v: Probe, coordinator: Coordinator) { coordinator.press.view?.removeGestureRecognizer(coordinator.press) }

    final class Probe: UIView {
        var found: ((Probe) -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { found?(self) }
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var grip: CardGrip
        private weak var deck: UIView?
        lazy var press: UILongPressGestureRecognizer = {
            let g = UILongPressGestureRecognizer(target: self, action: #selector(run))
            g.minimumPressDuration = 0.32
            g.delegate = self
            return g
        }()
        init(_ g: CardGrip) { grip = g }

        func attach(_ v: Probe) {
            deck = v
            var s = v.superview
            while let x = s, !(x is UIScrollView) { s = x.superview }
            guard let s, press.view !== s else { return }
            s.addGestureRecognizer(press)
        }
        /// زر البطاقة يبدأ مع اللمسة، فلا ننتظره. أما التمرير فيتوقف ما دامت البطاقة في يدك
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { !(o is UIPanGestureRecognizer) }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { deck.map { grip.can(g.location(in: $0)) } ?? false }
        @objc private func run(_ g: UILongPressGestureRecognizer) {
            guard let deck else { return }
            let y = g.location(in: deck).y
            switch g.state {
            case .began: grip.began(y)
            case .changed: grip.moved(y)
            case .ended, .cancelled, .failed: grip.ended()
            default: break
            }
        }
    }
}

/// كم سُحبت القائمة إلى الأسفل من أعلاها
private struct Stretch: ViewModifier {
    @Binding var value: CGFloat
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { max(0, -($0.contentOffset.y + $0.contentInsets.top)) } action: { _, v in value = v }
        } else { content }
    }
}

/// ملف أرسلته إلى خزنة من تطبيق آخر: يقرؤه القارئ مباشرة
private struct Incoming: View {
    let url: URL
    @State private var given: Given?
    @State private var sealed: Data?
    @State private var failed = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        if let given { AddView(path: [.agent(AddView.Job(given))]) }
        else if let sealed { SealedOpen(data: sealed) }
        else if failed {
            ContentUnavailableView { Label(L("تعذّر فتح الملف"), systemImage: "doc.questionmark") } description: { Text(L("احفظه في تطبيق الملفات أولًا، ثم أضفه من هناك.")) } actions: { Button(L("حسنًا")) { dismiss() } }
        } else {
            ProgressView().controlSize(.large).task {
                if let (d, n) = await Native.load(url) {
                    // النظام يضع نسخة في مجلدنا، فلا نتركها بعد قراءتها
                    if url.path.contains("/Documents/Inbox/") { try? FileManager.default.removeItem(at: url) }
                    if (n as NSString).pathExtension.lowercased() == Sealed.ext || url.pathExtension.lowercased() == Sealed.ext { sealed = d } else { given = .file(d, n) }
                } else { failed = true }
            }
        }
    }
}
