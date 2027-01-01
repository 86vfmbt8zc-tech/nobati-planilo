import PassKit
import SwiftUI

struct DocDetail: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.openURL) private var openURL

    let doc: Doc
    let from: CGRect            // مكان البطاقة في القائمة، منه تطلع وإليه ترجع
    let size: CGSize
    var lift: CGFloat = 0       // كم كانت مرتفعة تحت إصبعك لحظة فتحتها
    var gap: CGFloat = 4000     // كم يظهر منها في القائمة فوق البطاقة التي أمامها
    var pile: CGFloat = 4000    // أين تنتظر البطاقة التي أمامها وهي في الكومة أسفل الشاشة
    var start = 0               // من البحث: الصفحة التي فيها الكلمة، من واحد
    var word = ""
    @Binding var opened: Bool
    let close: (_ animated: Bool) -> Void
    let edit: () -> Void

    /// مقفلة، ثم بصمة الوجه، ثم علامة النجاح، ثم تنتظر سحبك، ثم مفتوحة
    private enum Step { case shut, asking, done, ready, open }
    private enum Extra: String, Identifiable { case code, copy, trip, renewal, adjust, bag, wallet, studio, lost, ride; var id: String { rawValue } }
    /// التذكرة تُفتح على تصميمها، لا على صورة الملف
    private var isTicket: Bool { doc.drawn }
    /// القطار والطائرة في مكان واحد، تقلّب بينهما
    private var legs: [Trips.Leg] { Trips.legs(doc, vault.docs) }
    @State private var step = Step.shut
    @State private var extra: Extra?
    @Namespace private var doors            // الصفحة تكبر من الزر الذي لمسته وترجع إليه
    @State private var cards: [PKPass] = []       // بطاقات الصعود الأصلية من الشركة
    private var kept: Bool { !cards.isEmpty && PKPassLibrary.isPassLibraryAvailable() && cards.allSatisfy(PKPassLibrary().containsPass) }
    @State private var side: Int?                 // ما قلّبت إليه بيدك. فارغ: ما لمست بطاقته
    private var leg: Int { side ?? Trips.own(doc, legs) }
    @State private var zoomed = false
    @State private var boarding = false
    @State private var up = false
    @State private var back = false         // راجعة إلى مكانها، ولا إصبع يرفعها هناك
    @State private var clear = false        // خرجت من خلف البطاقات التي أمامها
    @State private var angle = 0.0
    @State private var pull: CGFloat = 0
    @State private var fall: CGFloat = 0           // كم نزلت البطاقة مع الإصبع
    @State private var pages: [UIImage] = []
    @State private var page = 0
    @State private var cover: UIImage?
    @State private var note: String?
    @State private var failed = false       // لم تنجح بصمة الوجه
    @State private var dip: CGFloat = 0     // كم نزلت بطاقة المواصلات إلى القارئ
    @State private var struck = false       // لمسته
    @State private var portrait: UIImage?
    @State private var copied = false
    @State private var deleting = false
    @State private var stuck = false        // لا رمز دخول في الهاتف، فلا وضع تسليم
    @State private var settled = false      // انتهت حركة الغلاف
    @State private var train = 0            // قطار بطاقة المواصلات يعبر غلافها
    @State private var gleam = 0            // كم مرة عبرت اللمعة الغلاف
    @State private var shown = false        // المعلومات تحت الصفحة تظهر بعد أن يستقر الغلاف
    @State private var past = false         // سحبت ما يكفي لفتحها
    @State private var moving = false       // إصبعك يمرّر الصفحة، أو هي تكمل وحدها
    @State private var under = false        // الصفحة مرّت تحت الشريط العلوي
    @State private var photo = false        // الصفحات صور، لا ملف فيه نص حقيقي
    @State private var raw: Data?           // الصفحات قبل الضبط، لشاشة الضبط
    @State private var marks: [CGRect] = []  // أين الكلمة التي بحثت عنها
    @ObservedObject private var look = Lookout.shared
    @AppStorage(Shield.slot) private var shield = true
    @State private var veiled = false       // الصفحة خلف لوح لا تراه لقطة الشاشة
    @State private var caught: String?      // حاول أحد لقطة الشاشة

    private let bar: CGFloat = 44
    private var width: CGFloat { size.width - 32 }
    private var cardHeight: CGFloat { width / CardFace.ratio }
    private var aspect: CGFloat {
        guard let p = pages.first, p.size.height > 0 else { return CardFace.ratio }
        return p.size.width / p.size.height
    }
    private var isOpen: Bool { step == .open }
    /// تنتظر يدك: السحب يفتحها بعد النجاح، أو يعيد البصمة إن لم تنجح
    private var waiting: Bool { step == .shut || step == .ready }
    /// أين تبدأ البطاقة التي أمامها، من أعلى هذه. في الكومة أسفل الشاشة، أو في مكانها من القائمة
    private var cut: CGFloat { clear ? pile + (isOpen ? 160 : 0) - bar - fall - (isOpen && leaf ? pageHeight : 0) : gap + (lift > 0 && !back ? lift + Finger.gap : 0) }
    /// وجها البطاقة يلمعان، ومن غيرها الصفحة الأولى
    private func shines(_ i: Int) -> Bool { i == 0 || (doc.kind.shape == .card && i < 2) }
    /// دفتر مفتوح: ظهر الغلاف فوق وصفحة البيانات تحت
    private var leaf: Bool { doc.kind.shape == .booklet && aspect > 1.1 }
    private var pageHeight: CGFloat { isOpen && isTicket ? width * TicketView.ratio + (legs.count > 1 ? 44 : 0) : isOpen ? min(width / aspect, size.height * 0.62) : cardHeight }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Color.clear.frame(height: bar + (isOpen && leaf ? pageHeight : 0))
                    .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).minY < -3 } action: { under = $0 }
                ZStack(alignment: .top) {
                    if pageThere { inner }
                    front
                    .frame(width: width, height: isOpen && leaf ? pageHeight : cardHeight, alignment: .top)
                    .environment(\.trainTurn, train)
                    .modifier(Gleam(run: gleam))
                    .shadow(color: .black.opacity(isOpen ? plain ? 0.10 : 0 : 0.24), radius: 14, y: 8)
                    .allowsHitTesting(!isOpen)
                }
                .frame(width: width)
                // البطاقات التي أمامها في القائمة تمر فوقها، فلا تقفز خلفها في آخر الحركة
                .overlay {
                    Covered(cut: cut).fill(.black).shadow(color: .black.opacity(0.16), radius: 6, y: -1)
                        .clipped().allowsHitTesting(false).accessibilityHidden(true)
                }
                .mask { Covered(cut: cut, rest: true).fill(style: FillStyle(eoFill: true)) }
                .scaleEffect(1 - min(fall, 500) / 5000)
                // بطاقة المواصلات تميل وتنزل حتى تلمس القارئ
                .rotation3DEffect(.degrees(26 * dip), axis: (1, 0, 0), perspective: 0.45)
                .scaleEffect(1 - 0.06 * dip)
                .offset(y: 84 * dip)
                .offset(y: up ? fall : from.minY - bar - (back ? 0 : lift))
                below
                .zIndex(-1)         // البطاقة تنزل فوق القارئ لا تحته
                .opacity(back ? 0 : 1 - Double(min(fall, 130)) / 130)       // الختم لا يعود فوق البطاقة وهي راجعة
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 40)
        }
        .modifier(PullToClose(on: isOpen, close: leave))
        .modifier(ScrollWatch(moving: $moving))
        .scrollDisabled(!isOpen)
        .scrollIndicators(.hidden)
        .background { backdrop }
        .overlay(alignment: .top) { topBar }
        .overlay(alignment: .bottom) {
            // بقية البطاقات في الأسفل: لمسها يرجعك إليها
            if !isOpen, !rides { Color.clear.frame(height: 96).contentShape(Rectangle()).onTapGesture(perform: leave).accessibilityHidden(true) }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(swipe, including: isOpen ? .subviews : .all)
        .defersSystemGestures(on: isOpen ? [] : .bottom)
        .task { await begin() }
        .sheet(item: $extra) { e in
            Group { switch e {
            case .code: CodeSheet(doc: doc)
            case .copy: SharePage(doc: doc)
            case .trip: TripView(id: Trips.host(doc, vault.docs)?.doc.id ?? doc.id)
            case .wallet: if let f = doc.nextFlight { WalletGuide(doc: doc, flight: f) }
            case .renewal: Renewal(id: doc.id)
            case .bag: PackingView(id: doc.id)
            case .lost: LostPassport(id: doc.id)
            case .ride: TransitGuide()
            case .studio: Studio(given: doc, cover: cover) { vault.wear($0, since: $1) }
            case .adjust:
                let r = raw ?? vault.origin(doc) ?? Data()
                Adjust(kind: doc.kind, raw: r, looks: doc.looks ?? [], done: { apply($0, $1, r) })
            } }
            .grown(from: e.rawValue, in: doors)
        }
        .onChange(of: vault.edits[doc.id]) { _, _ in Task { await reload() } }
        .onChange(of: settled) { _, on in if on, doc.sensitive { veiled = shield && Shield.wanted; Task { await look.start(ask: true) } } else { veiled = false; look.stop() } }
        .onChange(of: shield) { _, on in veiled = settled && doc.sensitive && on && Shield.wanted }
        .onDisappear { look.stop() }
        // رجعت من الشاشة الكاملة: ما سمحت به فيها انتهى
        .onReceive(HandOver.shared.$on.dropFirst()) { on in
            guard !on else { return }
            look.stop()
            if isOpen, doc.sensitive { Task { await look.start(ask: false) } }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in if veiled { warn(L("لم تظهر الوثيقة في لقطة الشاشة")) } }
        .overlay(alignment: .top) { if let caught { Notch(text: caught).padding(.top, 6).transition(.move(edge: .top).combined(with: .opacity)) } }
        .alert(L("وضع التسليم"), isPresented: $stuck) { Button(L("حسنًا")) {} } message: { Text(L("فعّل رمز الدخول في هاتفك أولًا، فبه أو ببصمة وجهك تخرج من هذا الوضع.")) }
        .modifier(FullBright(on: zoomed))
        .modifier(BoardingAdder(shown: $boarding, id: doc.id))
        .confirmationDialog(L("تُحذف «%@» من هاتفك نهائيًا، ولا يمكن استرجاعها إلا من نسخة احتياطية.", doc.name), isPresented: $deleting, titleVisibility: .visible) {
            Button(L("حذف الوثيقة"), role: .destructive) { close(false); vault.remove(doc) }
            Button(L("إلغاء"), role: .cancel) {}
        }
    }

    /// بطاقة مواصلات: تحتها قارئ التذاكر، لا علامة الوجه العادية
    private var rides: Bool { doc.kind == .transit }
    private var light: ReaderLight { struck ? .go : step == .asking || step == .done ? .look : failed ? .no : .wait }
    /// ما يُكتب تحت القارئ
    private var says: String {
        if struck { return L("تفضّل") }
        if step == .asking || step == .done { return L("انظر إلى الهاتف") }
        return failed ? L("المس للمحاولة مرة أخرى") : L("المس لفتح %@ بوجهك", doc.kind.short)
    }
    /// تنزل فتلمس القارئ، فيخضرّ لحظة اللمسة نفسها
    private func strike() async {
        if !calm {
            withAnimation(.timingCurve(0.45, 0, 0.75, 0.75, duration: 0.25).speed(1 / Demo.pace)) { dip = 1 }
            try? await Task.sleep(for: .seconds(0.23 * Demo.pace))
        }
        guard up, step == .done else { return }
        struck = true
        haptic(.success)
        Foley.sound(Foley.stuff(doc))
    }

    /// الصفحة تحت الغلاف قبل أن ينفتح
    private var pageThere: Bool { isOpen || angle > 0 || !pages.isEmpty || (isTicket && (step == .done || step == .ready)) }
    private var inner: some View {
        sheet.modifier(Fogged(on: look.seen != nil))
            .overlay { if let l = look.seen { Caught(lens: l) { look.trust() }.transition(.scale(scale: 0.92).combined(with: .opacity)) } }
            .modifier(PageShade(angle: angle)).modifier(Drawn(angle: angle, outfit: doc.outfit)).accessibilityHidden(!isOpen)
    }
    /// غلاف ينقلب كغلاف الجواز: الأصلي والرسمي
    private var plain: Bool { doc.outfit == .seal || doc.outfit == .official }
    /// الغلاف. وهو مقفل يميل قليلًا مع إصبعك
    @ViewBuilder private var front: some View {
        let lean: Double = step == .shut || step == .asking ? Double(min(pull, 120)) * 0.09 : 0
        // اللمعان على وجه الغلاف وحده: لو لُفّ به كله لقُصّ ما يخرج عن حدوده، كظهره المفتوح فوق الصفحة
        let gilt = Gilded(on: !isTicket && !isOpen, power: max(0, 1 - angle / 25))
        if plain {
            Flip(angle: angle + lean, staysOpen: leaf) { CardFace(doc: doc, cover: cover, twin: vault.twin(doc)).modifier(gilt) } back: { insideCover }
        } else {
            Unseal(angle: angle + lean, doc: doc, twin: vault.twin(doc), gilt: gilt, goal: min(1, min(width / aspect, size.height * 0.62) * aspect / width)) { insideCover }
        }
    }

    private func begin() async {
        cover = vault.cover(doc)
        let runs = doc.outfit == .transit && !calm && !Demo.still
        if runs { train += 1 }
        withAnimation(.spring(duration: 0.45, bounce: 0.12).speed(1 / Demo.pace)) { up = true }
        // أسرع من الصعود: تظهر كاملة قبل أن تذوب البطاقات التي كانت أمامها
        withAnimation(.easeOut(duration: 0.2).speed(1 / Demo.pace)) { clear = true }
        try? await Task.sleep(for: .seconds(0.45 * Demo.pace))
        guard !Task.isCancelled else { return }
        gleam += 1
        Foley.warm(Foley.stuff(doc))
        Foley.listen()
        if doc.sensitive { look.warm() }
        // المقفلة تطلب بصمة الوجه وحدها، ثم تنتظر أن تسحبها
        if doc.sensitive { await ask() } else {
            step = .done
            await load()
            // القطار يصل ويقف، ثم تنفتح أبوابه. وبطاقة المواصلات تلمس القارئ
            if rides { await strike(); try? await Task.sleep(for: .seconds(0.5 * Demo.pace)) } else if runs { try? await Task.sleep(for: .seconds(0.72 * Demo.pace)) }
            await reveal()
        }
    }

    private func leave() {
        look.stop()
        settled = false
        shown = false
        zoomed = false
        back = true
        withAnimation(.spring(duration: 0.42, bounce: 0.06).speed(1 / Demo.pace)) {
            up = false
            clear = false
            angle = 0
            pull = 0
            fall = 0
            dip = 0
            struck = false
            step = .shut
        }
        close(true)
    }

    // MARK: الفتح

    /// كم ينقلب الغلاف مع الإصبع: يتبعها في أول السحب، ثم يثقل كلما اقترب من آخره
    private static func follow(_ d: CGFloat) -> Double { 104 * (1 - exp(-Double(max(0, d)) / 150)) }
    /// بعد نجاح البصمة يصير الغلاف في يدك
    private var held: Bool { step == .ready && !calm }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { v in
                guard waiting, up else { return }
                pull = max(0, -v.translation.height)
                fall = max(0, v.translation.height)
                guard held else { return }
                angle = Self.follow(pull)
                if (pull > 70) != past { past.toggle(); if past { tap(doc.outfit == .envelope ? .rigid : .light) } }
            }
            .onEnded { v in
                guard waiting, up else { return }
                past = false
                if v.translation.height > 90 || v.predictedEndTranslation.height > 260 { leave(); return }
                let go = -v.translation.height > 70 || -v.predictedEndTranslation.height > 170
                // يُكمل من حيث تركته إصبعك وبسرعتها، ولا يرجع إلى أوله
                if go, held {
                    let turn = max(0, -v.velocity.height) * (104 - angle) / 150
                    Task { tap(); await reveal(push: min(5, turn / max(30, 180 - angle))) }
                    return
                }
                withAnimation(.spring(duration: 0.45, bounce: 0.18)) { pull = 0; fall = 0; if held { angle = 0 } }
                if go { Task { await act(on: step) } }
            }
    }

    private func act(on s: Step) async {
        if s == .ready { tap(); await reveal() } else { await ask() }
    }

    private func ask() async {
        guard step == .shut, up else { return }
        withAnimation(.easeOut(duration: 0.2)) { step = .asking; note = nil; failed = false }
        let answer: FaceGate.Answer = await Door.shared.used() ? .ok : FaceGate.ask(L("لفتح «%@»", doc.name))
        switch answer {
        case .ok:
            Task { await look.start(ask: false) }          // ينظر قبل أن تنفتح، فلا تفوته أول لحظة
            withAnimation(.spring(duration: 0.3)) { step = .done }
            Task { if rides { await strike() } else { try? await Task.sleep(for: .seconds(0.24 * Demo.pace)); haptic(.success) } }       // مع اكتمال علامة النجاح
            // الصفحات تُقرأ أثناء علامة النجاح، فتنفتح مع إصبعك بلا انتظار
            async let seen: Void? = try? Task.sleep(for: .seconds((rides ? 0.78 : 0.85) * Demo.pace))
            await load()
            _ = await seen
            guard !Task.isCancelled, up, step == .done else { return }
            // اخترت الفتح المباشر، أو جئت من البحث تريد صفحة بعينها
            if start > 0 || rides { await reveal(); return }
            withAnimation(.smooth(duration: 0.3)) { step = .ready }
        case .cancelled:
            withAnimation(.smooth(duration: 0.3)) { step = .shut }
        case .failed(let why):
            haptic(.error)
            withAnimation(.spring(duration: 0.3)) { step = .shut; note = why; failed = true }
        }
    }

    /// يقرأ الصفحات قبل الفتح
    private func load() async {
        let u = vault.url(doc)
        // التذكرة تُفتح على تصميمها، فلا تنتظر صور الملف
        if !isTicket {
            pages = await Task.detached(priority: .userInitiated) { Paper.images(u, limit: 30) }.value
            photo = await Task.detached(priority: .userInitiated) { (try? Data(contentsOf: u)).map { Paper.text($0).isEmpty } ?? false }.value && !pages.isEmpty
            if start > 0 { page = min(start - 1, max(0, pages.count - 1)) }
        }
        if let first = pages.first, [DocShape.booklet, .card].contains(doc.kind.shape), doc.kind != .bank, doc.pass?.drawn != true {
            portrait = Demo.on ? Demo.portrait : await Task.detached { Straighten.portrait(first) }.value
        }
    }

    /// push: سرعة الإصبع لحظة تركته، بالنسبة إلى ما بقي من الدورة
    private func reveal(push: Double = 0) async {
        let u = vault.url(doc)
        // الصفحة تأخذ مكانها تحت الغلاف قبل أن ينقلب، فلا تتقطع الحركة
        if step == .done { try? await Task.sleep(for: .milliseconds(60)) }
        guard !Task.isCancelled, up, step == .done || step == .ready else { return }
        if !rides { Foley.play(Foley.stuff(doc)) }
        // ترتفع عن القارئ أولًا، ثم تنفتح
        if dip > 0 {
            withAnimation(.spring(duration: 0.40, bounce: 0.10).speed(1 / Demo.pace)) { dip = 0 }
            try? await Task.sleep(for: .seconds(0.16 * Demo.pace))
            guard !Task.isCancelled, up, step == .done || step == .ready else { return }
        }
        // نابض ثقيل بلا ارتداد: يبدأ بسرعة إصبعك ويهدأ وحده
        withAnimation(calm ? .easeOut(duration: 0.25) : .interpolatingSpring(mass: 1, stiffness: 58, damping: 15.2, initialVelocity: push).speed(1 / Demo.pace)) {
            angle = 180
            pull = 0
            fall = 0
            step = .open
            opened = true
        }
        // المعلومات تنتظر حتى يعبر الغلاف، فلا تزاحمه
        try? await Task.sleep(for: .seconds((calm ? 0 : 0.42) * Demo.pace))
        guard isOpen else { return }
        if doc.kind == .ticket { cards = vault.passes(doc).compactMap { try? PKPass(data: $0) } }
        withAnimation(.smooth(duration: 0.45).speed(1 / Demo.pace)) { shown = true }
        try? await Task.sleep(for: .seconds(0.16 * Demo.pace))
        guard isOpen else { return }
        tap(.soft)                                          // لحظة يستقر الغلاف
        try? await Task.sleep(for: .seconds(0.45 * Demo.pace))
        settled = isOpen
        if isTicket { pages = await Task.detached(priority: .userInitiated) { Paper.images(u, limit: 30) }.value }
        if start > 0, !word.isEmpty, !isTicket, page == start - 1 { let (w, i) = (word, page); marks = await Task.detached(priority: .userInitiated) { await Paper.find(w, in: u, page: i) }.value }
    }

    /// تغيّر ملف الوثيقة وهي مفتوحة
    private func reload() async {
        guard isOpen else { return }
        let u = vault.url(doc)
        let l = await Task.detached(priority: .userInitiated) { Paper.images(u, limit: 30) }.value
        guard isOpen else { return }
        withAnimation(.easeOut(duration: 0.25)) { pages = l; page = min(page, max(0, l.count - 1)) }
        if portrait != nil, !Demo.on, let first = l.first { portrait = await Task.detached { Straighten.portrait(first) }.value ?? portrait }
    }
    private func apply(_ looks: [Look], _ pdf: Data, _ raw: Data) -> Bool {
        var d = doc
        d.looks = looks.allSatisfy { $0 == .raw } ? nil : looks
        d.made = Develop.version
        return vault.put(d, pdf: pdf, cover: nil, origin: raw)
    }

    // MARK: الأجزاء

    /// لا زر إغلاق ولا خط: تسحب البطاقة إلى الأسفل فترجع إلى مكانها
    private var topBar: some View {
        HStack {
            Spacer()
            if isOpen {
                Menu {
                    Button(L("تعديل"), systemImage: "pencil", action: edit)
                    if doc.wears { Button(L("شكل البطاقة"), systemImage: "paintpalette") { extra = .studio } }
                    Button(L("حذف"), systemImage: "trash", role: .destructive) { deleting = true }
                } label: { Image(systemName: "ellipsis").font(.system(size: 15, weight: .semibold)).frame(width: 20, height: 20) }
                    .glassy(.circle)
                    .accessibilityLabel(L("خيارات"))
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: bar - 4)
        .overlay {
            // لا يُرى: تسحب منه إلى الأسفل فتُغلق، وبه يغلقها من يسمع الشاشة ولا يراها
            Rectangle().fill(.primary.opacity(0.001)).frame(width: 130, height: bar - 4)
                .gesture(DragGesture(minimumDistance: 12).onEnded { if $0.translation.height > 60 { leave() } }, including: isOpen ? .all : .none)
                .accessibilityElement().accessibilityLabel(L("إغلاق")).accessibilityAddTraits(.isButton).accessibilityIdentifier("grabber")
                .accessibilityAction { leave() }
        }
        // شفاف فوق الخلفية المصنفرة، ولا يظهر زجاجه إلا حين تمر الصفحة تحته
        .background {
            if settled {
                Rectangle().fill(.ultraThinMaterial)
                    .overlay(Color(.systemBackground).opacity(0.6))
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .padding(.bottom, -14)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
                    .opacity(under ? 1 : 0).animation(.easeOut(duration: 0.2), value: under)
            }
        }
        .opacity(up ? 1 : 0)
    }

    /// خلف البطاقة المفتوحة: أبيض في الوضع الفاتح، وأسود في الداكن
    private var backdrop: some View {
        Color(.systemBackground)
        .ignoresSafeArea()
        .opacity(up ? 1 : 0)
        .animation(.easeOut(duration: 0.35), value: up)
        .accessibilityHidden(true)
    }

    private var insideCover: some View {
        ZStack {
            if doc.kind == .passport { PassportLeaf(color: doc.color) } else {
                Ink.paper
                doc.color.opacity(0.14)
                Guilloche(color: doc.color.opacity(0.28), petals: 11)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous))
        .drawingGroup()
    }

    @ViewBuilder private var sheet: some View {
        if isTicket {
            TicketPager(legs: legs, width: width, leg: Binding(get: { leg }, set: { side = $0 }), zoomed: $zoomed) { boarding = true }
                .frame(width: width, height: pageHeight, alignment: .top).clipped()
                .accessibilityIdentifier("ticket")
        } else { scan }
    }

    private var scan: some View {
        Group {
            if pages.isEmpty {
                ContentUnavailableView(L("تعذّر فتح الملف"), systemImage: "doc.questionmark", description: Text(L("ربما نُقل أو حُذف من تطبيق الملفات.")))
            } else if pages.count == 1 {
                leafView(0)
            } else {
                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { i in leafView(i).tag(i) }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
        }
        // ورقة واحدة طويلة: إطارها على مقاسها، بلا شريطين حولها
        .frame(width: isOpen && pages.count == 1 && doc.kind.shape == .sheet ? min(width, pageHeight * aspect) : width, height: pageHeight)
        .background(Ink.paper)
        .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous).strokeBorder(.black.opacity(0.10), lineWidth: 0.5) }
        .contentShape(Rectangle())
        .onTapGesture { if isOpen, !pages.isEmpty { preview() } }
        .accessibilityElement()
        .accessibilityLabel(pages.isEmpty ? L("تعذّر فتح الملف") : L("صورة الوثيقة. المس مرتين للتكبير"))
        .accessibilityIdentifier("page")
    }

    private func leafArt(_ i: Int, _ early: Bool) -> some View {
        Image(uiImage: pages[i]).resizable().aspectRatio(contentMode: early ? .fill : .fit)
            .modifier(Shine(nation: doc.foil, on: doc.foil != nil && shines(i), rest: moving))
    }
    /// كل وثيقة تملأ الشاشة وحدها، والخروج ببصمة وجهك
    private func preview() { fill(guest: false) }
    private func fill(guest: Bool) {
        tap()
        if !HandOver.shared.start(pages, file: vault.url(doc), at: page, veiled: doc.sensitive && shield && Shield.wanted, guest: guest) { stuck = true }
    }
    private func warn(_ t: String) {
        haptic(.warning)
        withAnimation(.spring(duration: 0.4, bounce: 0.2)) { caught = t }
        Task { try? await Task.sleep(for: .seconds(3)); withAnimation(.easeIn(duration: 0.25)) { caught = nil } }
    }

    /// صفحة واحدة. رسوم البلد تلمع فوق وثائق الدول، وغيرها عليه ختم صغير في أسفله.
    /// وهي تحت الغلاف تملأ عرضه من أعلاها، فلا تظهر خلفه ورقة صغيرة بين فراغين
    private func leafView(_ i: Int) -> some View {
        let early = !isOpen && doc.kind.shape == .sheet
        return Group {
            if veiled {
                // ما تحت اللوح لا يراه إلا من يصوّر الشاشة
                Veil { leafArt(i, false) }.allowsHitTesting(false).background { Under(art: leafArt(i, false)) }.aspectRatio(pages[i].size, contentMode: .fit)
            } else { leafArt(i, early) }
        }
            .overlay { if !marks.isEmpty, pages.count == 1 || i == start - 1 { Highlights(spots: marks) } }
            .overlay {
                if shown, doc.foil == nil, i == 0, doc.pass?.drawn != true {
                    GeometryReader { g in
                        let s = min(112, max(70, g.size.width * 0.29))
                        MinistrySeal(side: s).position(x: g.size.width - s * 0.5 - g.size.width * 0.04, y: g.size.height - s * 0.5 - g.size.width * 0.04)
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: 0.12))))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: early ? .top : .center)
    }

    @ViewBuilder private var below: some View {
        if isOpen, !shown { EmptyView() } else if isOpen {
            VStack(spacing: 18) {
                if isTicket { TicketStyles(leg: legs.indices.contains(leg) ? legs[leg] : nil).padding(.top, -6) }
                if pages.count > 1, !isTicket {
                    Text(L("%1$@ من %2$@", digits(page + 1), digits(max(doc.pages, pages.count)))).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                    if doc.pages > pages.count { Text(L("بقية الصفحات في المعاينة.")).font(.footnote).foregroundStyle(.secondary) }
                }
                if asks { origin }
                // زجاج واحد مشترك لكل الصفوف، فيُحسب ما خلفها مرة لا مرات
                GlassGroup(spacing: 0) {
                    VStack(spacing: 18) {
                        // التذكرة: أبوابها أولًا. وغيرها: ما فيها أولًا، ثم ما تفعله بها
                        if isTicket { more; fields; actions } else {
                            if rides { TransitPanel(doc: doc) { extra = .ride }.modifier(Cascade(turn: 0)) }
                            fields.modifier(Cascade(turn: rides ? 1 : 0))
                            // تحت الصلاحية مباشرة: ما ينقصك لتجددها
                            if Renewal.applies(doc.kind), doc.expiry != nil || doc.kind == .residence { RenewalPanel(id: doc.id) { extra = .renewal }.source(of: "renewal", in: doors, round: 26).modifier(Cascade(turn: 1)) }
                            if BondsPanel.any(doc, vault.docs) { BondsPanel(doc: doc) { edit() }.modifier(Cascade(turn: 1)) }
                            if doc.outfit == .code { CodeBanner(doc: doc).modifier(Cascade(turn: 1)) }
                            if doc.career { CareerPanel(doc: doc).modifier(Fogged(on: look.seen != nil, round: 26, blades: false)).modifier(Cascade(turn: 1)) }
                            if doc.facts?.isEmpty == false { facts.modifier(Cascade(turn: 1)) }
                            actions.modifier(Cascade(turn: 2))
                            VStack(spacing: 18) { more }.modifier(Cascade(turn: 3))
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 18)), removal: .identity))
        } else if rides {
            VStack(spacing: 2) {
                let w = min(width - 8, (size.height - bar - cardHeight - 78) * ReaderPad.ratio)
                ReaderPad(light: light).frame(width: w).padding(.top, 26 - w * ReaderPad.air)
                SwapText(text: says).font(.body.weight(.medium)).foregroundStyle(.primary)
                if let note { Text(note).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center).padding(.horizontal, 40).padding(.top, 6) }
            }
            .frame(maxWidth: .infinity)
            .offset(y: up ? 0 : from.minY - bar)
            .contentShape(Rectangle())
            .onTapGesture { if waiting, doc.sensitive { Task { await act(on: step) } } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(says).accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("open-mark")
            .transition(.asymmetric(insertion: .opacity, removal: .offset(y: 120).combined(with: .opacity).animation(.easeIn(duration: 0.24))))
        } else if doc.sensitive {
            VStack(spacing: 18) {
                OpenMark(style: .finger, face: step == .asking ? .look : step == .done ? .ok : step == .ready ? .go : failed ? .no : .shut, lift: min(1, pull / 110), side: 82)
                SwapText(text: step == .done ? L("تم") : step == .asking ? L("انظر إلى الهاتف") : step == .ready ? L("اسحب للأعلى لفتح %@", doc.kind.short) : failed ? L("المس للمحاولة مرة أخرى") : L("المس لفتح %@ بوجهك", doc.kind.short))
                    .font(.body.weight(.medium)).foregroundStyle(.primary)
                if let note {
                    Text(note).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center).padding(.horizontal, 40)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 30)
            .offset(y: -min(pull, 120) * 0.2)
            // الأغلفة التي تنزل أو تكبر تمر من هنا، فتفسح لها الكلمة المكان
            .opacity(up ? plain ? 1 : 1 - Double(min(pull, 64)) / 64 : 0)
            .contentShape(Rectangle())
            .onTapGesture { if waiting { Task { await act(on: step) } } }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("open-mark")
        }
    }

    /// لم نعرف من أي بلد هي: نسألك مرة واحدة، بلمسة علم
    private var asks: Bool { Nation.kinds.contains(doc.kind) && doc.kind != .passport && doc.nation == nil }
    private var origin: some View {
        let mine = vault.docs.compactMap(\.nation) + ["إيطاليا", "تونس", "الجزائر"].compactMap(Nation.named)
        let near = mine.enumerated().filter { i, n in mine.firstIndex { $0.id == n.id } == i }.map(\.element).prefix(3)
        func choice(_ t: String, _ badge: some View) -> some View {
            VStack(spacing: 7) { badge.frame(width: 44, height: 44); Text(t).font(.footnote).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.8) }
                .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        return VStack(alignment: .leading, spacing: 14) {
            Text(L("من أي دولة %@؟", doc.kind.short)).fontWeight(.semibold)
            HStack(spacing: 8) {
                ForEach(near) { n in
                    Button { belongs(n) } label: { choice(n.label, FlagBadge(nation: n, size: 44)) }.buttonStyle(.plain).accessibilityIdentifier("from-" + n.id)
                }
                Menu {
                    ForEach(Nation.all) { n in Button(n.label) { belongs(n) } }
                } label: { choice(L("دولة أخرى"), Image(systemName: "ellipsis").foregroundStyle(Color.accentColor).frame(width: 44, height: 44).background(Color.accentColor.opacity(0.14), in: Circle())) }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
        .transition(.opacity)
    }
    private func belongs(_ n: Nation) {
        var d = doc
        d.country = n.name
        d.known = Origin.hand
        haptic(.success)
        withAnimation(.smooth(duration: 0.35)) { _ = vault.put(d, pdf: nil, cover: nil) }
    }

    /// باب إلى وضع السفر أو ملف التجديد
    @ViewBuilder private var more: some View {
        // المطار والطائرة تحت التذكرة مباشرة
        if isTicket, doc.rail == nil, let u = FlightDay.shared.current(doc)?.with(vault.docs) { TravelDoors(up: u, high: 112) }
        if isTicket { ForEach(Trips.crew(doc, vault.docs)) { m in door(L("معك: %@", m.holder), "person.2.fill", Trips.chair(m), "mate") { tap(.light); Router.shared.target = .doc(m.id) } } }
        if !cards.isEmpty || Demo.pass { door(L("أضف إلى محفظة أبل"), "wallet.pass", kept ? L("هي فيها") : "", "wallet") { tap(); Native.wallet(cards) } }
        else if isTicket, doc.rail == nil { door(L("محفظة أبل"), "wallet.pass", L("كيف تضيفها"), "wallet-guide") { extra = .wallet } }
        if let h = Trips.host(doc, vault.docs) { door(L("رحلة %@", h.flight.toCity), "airplane", h.flight.depart.map { dayText($0, h.flight.start?.tz) } ?? "", "trip") { extra = .trip } }
        if isTicket, doc.rail == nil { door(L("وثائق الرحلة"), "suitcase.fill", digits(Trips.pack(doc, vault.docs).count), "trip") { extra = .trip } }
        if isTicket, doc.rail == nil { let n = Packing.count(doc); door(L("قائمة السفر"), "checklist", n.ready == n.all ? L("جاهزة") : L("%1$@ من %2$@", digits(n.ready), digits(n.all)), "bag") { extra = .bag } }
        if doc.kind == .passport { door(L("ضاع جوازي"), "exclamationmark.shield", L("ماذا تفعل الآن"), "lost") { extra = .lost } }
        if doc.wears { door(L("شكل البطاقة"), "paintpalette", doc.outfit.name, "studio") { extra = .studio } }
        if !isTicket, !pages.isEmpty { door(L("وضع التسليم"), "lock.iphone", L("هذه الوثيقة فقط"), "hand") { handOver() } }
    }
    /// تعطي هاتفك لموظف الاستقبال: لا يرى غير هذه الوثيقة
    private func handOver() { fill(guest: true) }
    private func door(_ t: String, _ icon: String, _ note: String, _ id: String, open: @escaping () -> Void) -> some View {
        Button(action: open) {
            HStack(spacing: 13) {
                Image(systemName: icon).foregroundStyle(Color.accentColor).frame(width: 26)
                Text(t).fontWeight(.medium).lineLimit(1).minimumScaleFactor(0.75).layoutPriority(1)
                Spacer(minLength: 4)
                Text(note).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.trailing).minimumScaleFactor(0.75)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16).frame(minHeight: 52)
            .glassTile(old: 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(Squeeze(by: 0.98))
        .source(of: ["bag": "bag", "trip": "trip", "studio": "studio", "renewal": "renewal", "wallet-guide": "wallet"][id], in: doors, round: 26)
        .accessibilityIdentifier("door-" + id)
    }

    private var rows: [(String, String, Bool)] {
        var l: [(String, String, Bool)] = []
        if !doc.holder.isEmpty, portrait == nil { l.append((L("الاسم"), doc.holder, false)) }
        if !doc.number.isEmpty { l.append((doc.kind == .ticket || doc.kind == .hotel ? L("رقم الحجز") : L("الرقم"), ltr(digits(doc.number)), true)) }
        if let v = doc.validity { l.append((L("الصلاحية"), v.text.replacingOccurrences(of: L("الصلاحية"), with: "").split(separator: " ").joined(separator: " "), false)) }
        return l
    }

    /// قبل شهر من الانتهاء، إن بقي أكثر من شهر
    private var early: Date? { doc.expiry.flatMap { Calendar.current.date(byAdding: .month, value: -1, to: $0) }.flatMap { $0 > Date() ? $0 : nil } }

    /// البطاقة الرقمية: صورتك من الوثيقة نفسها، واسمك
    private func person(_ im: UIImage) -> some View {
        HStack(spacing: 14) {
            Image(uiImage: im).resizable().scaledToFill().frame(width: 58, height: 74)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityLabel(L("الصورة الشخصية"))
            VStack(alignment: .leading, spacing: 4) {
                Text(doc.holder.isEmpty ? doc.name : doc.holder).font(.title3.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                Text(rides ? doc.ride.network : doc.nation != nil ? doc.formal : doc.country.isEmpty ? doc.kind.name : L("%1$@، %2$@", doc.kind.name, doc.country)).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
    }

    @ViewBuilder private var fields: some View {
        if portrait != nil || !rows.isEmpty || doc.contactPhone != nil {
            shut { VStack(spacing: 0) {
                if let portrait { person(portrait); if !rows.isEmpty { Divider().padding(.leading, 16) } }
                ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                    if i > 0 { Divider().padding(.leading, 16) }
                    HStack {
                        Text(r.0).foregroundStyle(.secondary)
                        Spacer(minLength: 12)
                        Text(r.1).fontWeight(.medium).multilineTextAlignment(.trailing)
                            .foregroundStyle(r.0 == L("الصلاحية") && doc.validity?.warn == true ? Color.orange : .primary)
                        // موعد في تقويمك قبل شهر من الانتهاء
                        if r.0 == L("الصلاحية"), let m = early {
                            Button { tap(.light); Native.remind(L("قرب انتهاء %@", doc.name), m) } label: { Image(systemName: "calendar.badge.plus").frame(width: 30, height: 30) }
                                .foregroundStyle(Color.accentColor).accessibilityLabel(L("ذكّرني في التقويم قبل شهر")).accessibilityIdentifier("calendar")
                        }
                        if r.2 {
                            Button(action: copyNumber) { Image(systemName: copied ? "checkmark" : "doc.on.doc").contentTransition(.symbolEffect(.replace)).frame(width: 30, height: 30) }
                                .accessibilityLabel(copied ? L("نُسخ الرقم") : L("انسخ الرقم"))
                        }
                    }
                    .padding(.horizontal, 16).frame(minHeight: 50)
                }
                if let phone = doc.contactPhone {
                    if !rows.isEmpty { Divider().padding(.leading, 16) }
                    Button {
                        let n = phone.filter { $0.isNumber || $0 == "+" }
                        if let u = URL(string: "tel:" + n) { openURL(u) }
                    } label: {
                        HStack {
                            Text(doc.contactName ?? "").foregroundStyle(.primary)
                            Spacer(minLength: 12)
                            Label(L("اتصال"), systemImage: "phone.fill")
                        }
                        .padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).foregroundStyle(Color.accentColor)
                }
            } }
            .glassPlate(old: 14, solid: true)
        }
    }
    /// الاسم والرقم أيضًا لا يدخلان في لقطة الشاشة
    private func shut(@ViewBuilder _ c: () -> some View) -> some View {
        Group { if doc.sensitive, shield, Shield.wanted { Veil { c() } } else { c() } }
            .modifier(Fogged(on: look.seen != nil, round: 26, blades: false))      // قبل الزجاج، وإلا رفع النظام الكلام فوق الضباب
    }

    /// ما قرأناه من نصها: الشركة وحدها فوق، والباقي خانتين خانتين
    @ViewBuilder private var facts: some View {
        let l = (doc.facts ?? []).filter { !doc.career || !Career.hidden.contains($0.name) }, firm = l.first { $0.name == Facts.company }, rest = l.filter { $0 != firm }
        if !l.isEmpty {
            shut { VStack(spacing: 0) {
                if let firm {
                    HStack(spacing: 13) {
                        Image(systemName: "building.2.fill").font(.system(size: 17)).foregroundStyle(Color.accentColor).frame(width: 42, height: 42).background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L(firm.name)).font(.footnote).foregroundStyle(.secondary)
                            Text(firm.shown).fontWeight(.semibold).lineLimit(2).minimumScaleFactor(0.8)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 13)
                    .accessibilityElement(children: .combine)
                }
                ForEach(Array(stride(from: 0, to: rest.count, by: 2)), id: \.self) { i in
                    if i > 0 || firm != nil { Divider().padding(.leading, 16) }
                    HStack(alignment: .top, spacing: 0) {
                        FactTile(fact: rest[i])
                        if i + 1 < rest.count { Divider(); FactTile(fact: rest[i + 1]) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            } }
            .glassPlate(old: 14, solid: true)
            .accessibilityIdentifier("facts")
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            if CodeSheet.has(doc), !isTicket, doc.kind != .transit { action(L("رمز"), "qrcode") { extra = .code }.source(of: "code", in: doors, round: 22) }
            if photo, doc.pass?.drawn != true { action(L("ضبط"), "slider.horizontal.3") { raw = vault.origin(doc); if raw != nil { extra = .adjust } }.source(of: "adjust", in: doors, round: 22) }
            action(L("معاينة"), "eye", run: preview)
            action(L("مشاركة"), "square.and.arrow.up") { extra = .copy }.source(of: "copy", in: doors, round: 22).accessibilityIdentifier("share")
        }
        .disabled(pages.isEmpty)
    }

    private func action(_ t: String, _ icon: String, run: @escaping () -> Void) -> some View {
        Button(action: run) { face(t, icon) }
            .glassy(.roundedRectangle(radius: 22))
    }
    private func face(_ t: String, _ icon: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 19, weight: .medium)).frame(height: 24)
            Text(t).font(.footnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 3).frame(maxWidth: .infinity, minHeight: 48)
    }

    /// الرقم المنسوخ يبقى في هذا الهاتف ويُمحى بعد دقيقتين
    private func copyNumber() {
        UIPasteboard.general.setItems([["public.utf8-plain-text": doc.number]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
        haptic(.success)
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation { copied = false }
        }
    }
}

/// تحت اللوح المحمي: الصورة نفسها لحظة وضعه، فلا تومض الشاشة، ثم ما يظهر في لقطة الشاشة
private struct Under<Art: View>: View {
    let art: Art
    @State private var plate = false
    var body: some View {
        ZStack { if plate { ShieldPlate() } else { art } }
            .task { try? await Task.sleep(for: .seconds(0.5)); plate = true }
    }
}

/// كلمة قصيرة تنزل من أعلى الشاشة ثم تذهب
private struct Notch: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "eye.slash.fill").font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(.white)
            .padding(.horizontal, 18).frame(height: 44).background(.black, in: Capsule()).padding(.horizontal, 20)
    }
}

/// معلومة في خانتها. الأعداد تصعد إلى قيمتها
private struct FactTile: View {
    let fact: Fact
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var up = false
    var body: some View {
        let rolls = fact.count != nil && [Facts.shares, Facts.all].contains(fact.name) && !calm && !Demo.still
        VStack(alignment: .leading, spacing: 3) {
            Text(L(fact.name)).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
            Text(rolls && !up ? digits(String(fact.value.map { $0.isNumber ? "0" : $0 })) : fact.shown).font(.body.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
                .lineLimit(2).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 16).padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .task {
            guard rolls, !up else { return }
            try? await Task.sleep(for: .seconds(0.22))
            withAnimation(.spring(duration: 0.75, bounce: 0.12)) { up = true }
        }
    }
}

/// ما تغطيه البطاقة الأمامية من هذه، أو ما يبقى ظاهرًا منها
struct Covered: Shape {
    var cut: CGFloat
    var rest = false
    var animatableData: CGFloat {
        get { cut }
        set { cut = newValue }
    }
    func path(in r: CGRect) -> Path {
        let c = CardFace.corner
        var front = Path(roundedRect: CGRect(x: 0, y: cut, width: r.width, height: 5000), cornerRadius: c, style: .continuous)
        guard rest else { return front }
        // الغلاف وهو ينقلب أعرض من البطاقة قليلًا، فيُقصّ من الجانبين أيضًا
        front.addRect(CGRect(x: -400, y: cut + c, width: 400, height: 5000 - c))
        front.addRect(CGRect(x: r.width, y: cut + c, width: 400, height: 5000 - c))
        front.addRect(CGRect(x: -400, y: -1000, width: r.width + 800, height: 12000))
        return front
    }
}

/// يخبرك أن الصفحة تتحرك الآن
private struct ScrollWatch: ViewModifier {
    @Binding var moving: Bool
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) { content.onScrollPhaseChange { _, p in if moving != p.isScrolling { moving = p.isScrolling } } } else { content }
    }
}

/// الوثيقة مفتوحة: السحب إلى الأسفل من أعلى الصفحة يغلقها عند رفع الإصبع
private struct PullToClose: ViewModifier {
    let on: Bool
    let close: () -> Void
    @State private var over: CGFloat = 0
    @State private var armed = false

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .onScrollGeometryChange(for: CGFloat.self) { max(0, -($0.contentOffset.y + $0.contentInsets.top)) } action: { _, v in
                    over = v
                    guard on, (v > 62) != armed else { return }
                    armed.toggle()
                    if armed { tap(.light) }
                }
                .onScrollPhaseChange { old, new, c in
                    guard on, old == .interacting, new != .interacting else { return }
                    if over > 62 || (over > 16 && abs(c.velocity?.dy ?? 0) > 900) { close() }
                }
        } else {
            content.simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { v in
                if on, v.translation.height > 220, v.startLocation.y < 420 { close() }
            })
        }
    }
}

/// ظل الغلاف على الصفحة وهو يرتفع عنها، والصفحة تتقدم قليلًا كلما انكشفت
private struct PageShade: ViewModifier, Animatable {
    var angle: Double
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        let k = max(0, 1 - max(0, angle) / 150)
        content
            .overlay {
                if k > 0 {
                    LinearGradient(colors: [.black.opacity(0.55 * k), .black.opacity(0.22 * k)], startPoint: .top, endPoint: .bottom)
                        .clipShape(RoundedRectangle(cornerRadius: CardFace.corner, style: .continuous)).allowsHitTesting(false)
                }
            }
            .scaleEffect(1 - 0.03 * k, anchor: .top)
    }
}
