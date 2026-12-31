import ActivityKit
import PDFKit
import SwiftUI

/// أي شيء تعطيه لخزنة
enum Given {
    case images([UIImage], flat: Bool)          // flat: لقطة شاشة أو صورة من الماسح، فلا تُقص
    case file(Data, String)
    case mail([Mail], Doc?)                     // رسائل الحجز الواحد، وما عرفناه عنه من قبل
    case page(Html, Data?, URL)
    case text(String)
}

/// يقرأ، يفهم، يركّب البطاقة، يقفلها، ويضعها في مكانها.
/// كل خطوة تُكتب عندما تتم فعلًا
@MainActor
final class Agent: ObservableObject {
    enum Step: Int, CaseIterable, Identifiable {
        case read, grasp, build, lock, place
        var id: Int { rawValue }
        var doing: String { [L("أقرأ"), L("أفهم ما فيها"), L("أركّب البطاقة"), L("أقفلها"), L("أضعها في مكانها")][rawValue] }
        var did: String { [L("قرأتها"), L("فهمتها"), L("ركّبت البطاقة"), L("قفلتها"), L("وضعتها في خزنة")][rawValue] }
    }
    @Published private(set) var now: Step? = .read
    @Published private(set) var said: [Step: String] = [:]
    @Published private(set) var page: UIImage?
    @Published private(set) var made: [Doc] = []
    @Published private(set) var problem: String?
    /// لم نعرف نوعها: نسألك عنه
    @Published private(set) var unsure = false
    @Published private(set) var open = false        // لا قفل عليها

    private struct Draft { var doc: Doc; var pdf: Data; var kinds = true; var passes: [Data] = [] }
    private var started = false
    private var live: ReadLive?

    func run(_ g: Given, _ vault: Vault) async {
        guard !started else { return }
        started = true
        // تخرج وهو يقرأ: يكمل عمله، وتتابعه في الجزيرة
        let job = Overtime()
        let live = ReadLive()
        self.live = live
        defer { Task { await live.finish(self.made, self.problem); job.end() } }
        let t = Date()
        var l = await drafts(g)
        guard !l.isEmpty else { return fail(L("لم أجد في هذا وثيقة أقرؤها. جرّب صورة أوضح، أو أعطني الملف نفسه.")) }
        await finish(.read, nil, since: t)

        // ٢. الفهم
        unsure = l.contains { !$0.kinds }
        let names = l.map { d in d.kinds ? (d.doc.title.isEmpty ? d.doc.kind.name + (d.doc.kind == .ticket ? " " + route(d.doc) : "") : L(d.doc.title)) : L("وثيقة لم أعرف نوعها") }
        await finish(.grasp, names.prefix(2).joined(separator: L("، و")) + (names.count > 2 ? L("، وغيرهما") : ""))

        // ٣. التركيب
        await finish(.build, l.count == 1 ? parts(l[0].doc) : countText(l.count, two: " بطاقتان", many: " بطاقات", other: "البطاقات: %@"))

        // ٤. القفل
        for i in l.indices where !l[i].kinds { l[i].doc.sensitive = true }     // ما لا نعرفه نقفله احتياطًا
        let locked = l.filter(\.doc.sensitive).count
        open = locked == 0
        said[.lock] = !open ? L("لا تُفتح إلا ببصمة وجهك") : l[0].doc.kind == .ticket ? L("لتفتحها بسرعة في المطار") : L("تقفلها متى شئت من التعديل")
        await finish(.lock, nil)

        // ٥. المكان
        var out: [Doc] = [], note = ""
        for d in l { let (x, n) = put(d, vault); if let x { out.append(x); vault.keep(passes: d.passes, of: x) }; if !n.isEmpty { note = n } }
        guard !out.isEmpty else { return fail(vault.problem ?? L("تعذّر حفظ الوثيقة.")) }
        withAnimation(.spring(duration: 0.55, bounce: 0.18)) { made = out }
        await finish(.place, note.isEmpty ? L("مع بطاقاتك") : note)
        haptic(.success)
    }

    private func fail(_ s: String) { withAnimation { problem = s; now = nil }; haptic(.warning) }

    /// العين تحتاج لحظة لترى كل خطوة
    private func finish(_ s: Step, _ text: String?, since: Date = Date()) async {
        let left = 0.5 - Date().timeIntervalSince(since)
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
        withAnimation(.easeOut(duration: 0.25)) {
            if let text { said[s] = text }
            now = Step(rawValue: s.rawValue + 1)
        }
        if let n = now { live?.show(n.rawValue, said[s].map { s.did + ": " + $0 } ?? n.doing) }
        if UIApplication.shared.applicationState == .active { tap(.soft) }
    }

    private func route(_ d: Doc) -> String { d.rides.first.map { L("من %1$@ إلى %2$@", $0.fromCity, $0.toCity) } ?? "" }
    private func parts(_ d: Doc) -> String {
        var l: [String] = []
        if !d.holder.isEmpty { l.append(L("الاسم")) }
        if !d.number.isEmpty { l.append(d.kind == .ticket || d.kind == .hotel ? L("رقم الحجز") : L("الرقم")) }
        if d.flights?.first?.depart != nil || d.start != nil { l.append(L("الموعد")) }
        if d.expiry != nil, d.kind != .ticket { l.append(d.kind == .hotel ? L("المغادرة") : L("الصلاحية")) }
        if d.codes?.isEmpty == false { l.append(L("الرمز")) }
        return l.isEmpty ? L("بلا بيانات مقروءة، أكملها من التعديل") : l.joined(separator: L("، "))
    }

    // MARK: القراءة

    private func drafts(_ g: Given) async -> [Draft] {
        switch g {
        case .images(let l, let flat): return await images(l, flat)
        case .text(let s): return await text(s)
        case .file(let d, let n): return await file(d, n)
        case .mail(let l, let known): return await mail(l, known)
        case .page(let h, let pdf, let u): return await web(h, pdf, u)
        }
    }

    private func show(_ im: UIImage?) { guard let im else { return }; withAnimation(.easeOut(duration: 0.3)) { page = im } }

    private func images(_ l: [UIImage], _ flat: Bool) async -> [Draft] {
        show(l.first)
        said[.read] = l.count == 1 ? L("صورة واحدة") : countText(l.count, two: " صورتان", many: " صور", other: "الصور: %@")
        var sheets: [Sheet] = [], pages: [DocReader.Page] = []
        for im in l {
            let s = await Task.detached(priority: .userInitiated) { Straighten.run(im, kind: nil, scanned: flat) }.value
            if sheets.isEmpty { show(s.image) }
            sheets.append(s)
            pages.append(await DocReader.look(s.image))
        }
        // وجه البطاقة وظهرها وثيقة واحدة. جواز وتذكرة وثيقتان
        var groups: [[Int]] = [], kinds: [DocKind?] = []
        for i in pages.indices {
            let k = Agent.kind(pages[i])
            if let last = kinds.last, !Agent.apart(last, k, pages, groups.last!, i) { groups[groups.count - 1].append(i); if last == nil { kinds[kinds.count - 1] = k } } else { groups.append([i]); kinds.append(k) }
        }
        var out: [Draft] = []
        for g in groups {
            let r = await DocReader.grasp(g.map { pages[$0] }, hint: nil)
            var mine = g.map { sheets[$0] }
            // عرفنا الآن أنها بطاقة: نقصها على مقاسها
            if let k = r.kind, k.millimeters != nil {
                for (n, i) in g.enumerated() where mine[n].mm == nil {
                    let im = l[i]
                    let s = await Task.detached(priority: .userInitiated) { Straighten.run(im, kind: k, scanned: flat) }.value
                    if s.mm != nil { mine[n] = s }
                }
            }
            let ready = mine
            out.append(Draft(doc: Doc(r), pdf: await Task.detached { Paper.pdf(ready) }.value, kinds: r.kind != nil))
        }
        return out
    }
    nonisolated static func kind(_ p: DocReader.Page) -> DocKind? {
        if let m = p.mrz { return m.kind }
        if p.codes.contains(where: { BoardingCode.parse($0.text) != nil }) || !TicketText.parse(p.lines).flights.isEmpty || RailText.parse(p.lines) != nil { return .ticket }
        return DocReader.kind(p.lines.joined(separator: "\n"))
    }
    /// صفحتان من وثيقتين مختلفتين. نفصل فقط عندما نكون متأكدين
    private static func apart(_ a: DocKind?, _ b: DocKind?, _ pages: [DocReader.Page], _ group: [Int], _ i: Int) -> Bool {
        if let x = group.lazy.compactMap({ pages[$0].mrz }).first, let y = pages[i].mrz { return x.number != y.number }
        guard let a, let b, a != b else { return false }
        let sure: Set<DocKind> = [.passport, .ticket, .residence, .identity, .license, .bank, .transit]
        return sure.contains(a) || sure.contains(b)
    }

    private func text(_ s: String) async -> [Draft] {
        let lines = s.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard s.count > 12 else { return [] }
        said[.read] = L("النص الذي نسخته")
        var r = Booking.text(lines) ?? Reading()
        if r.kind == nil { r = await DocReader.grasp([], hint: nil, text: lines) }
        guard r.kind != nil || !r.isEmpty else { return [] }
        let pdf = Paper.note(lines)
        show(Paper.images(pdf, limit: 1, side: 1200).first)
        return [Draft(doc: Doc(r), pdf: pdf, kinds: r.kind != nil)]
    }

    private func file(_ d: Data, _ name: String) async -> [Draft] {
        let ext = (name as NSString).pathExtension.lowercased(), base = (name as NSString).deletingPathExtension
        if ext == "pkpass" || d.starts(with: [0x50, 0x4B, 3, 4]) {
            guard let r = Pass.read(d) else { return [] }
            said[.read] = L("بطاقة من محفظة")
            let doc = Doc(r)
            return [Draft(doc: doc, pdf: Paper.note([doc.name, doc.holder, doc.number, doc.flights?.first?.number ?? ""].filter { !$0.isEmpty }), passes: [d])]
        }
        if ext == "eml" { return await mail([Mail(raw: d)], nil) }
        if let im = UIImage(data: d) { return await images([im], EditDoc.isScreenshot(d, im)) }
        guard let p = PDFDocument(data: d), p.pageCount > 0 else { return [] }
        if p.isLocked { said[.read] = L("ملف محمي بكلمة سر"); return [] }
        said[.read] = pagesText(p.pageCount)
        show(await Task.detached { Paper.images(d, limit: 1, side: 1400).first }.value)
        let fit = await Task.detached(priority: .userInitiated) { Straighten.refit(d, .other) }.value ?? d
        let ims = await Task.detached { Paper.images(fit, limit: 3, side: 2400) }.value
        let r = await DocReader.read(ims, hint: nil, text: Paper.text(fit))
        var out = fit
        if let k = r.kind, k.millimeters != nil, let x = await Task.detached(priority: .userInitiated, operation: { Straighten.refit(fit, k) }).value { out = x }
        var doc = Doc(r)
        if doc.title.isEmpty, r.kind == nil || r.kind == .other || r.kind == .certificate || r.kind == .contract { doc.title = Agent.tidy(base) }
        return [Draft(doc: doc, pdf: out, kinds: r.kind != nil)]
    }
    /// اسم ملف يصلح عنوانًا، أو فارغ إذا كان أرقامًا وحروفًا بلا معنى
    nonisolated static func tidy(_ s: String) -> String {
        let t = s.replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespaces)
        let words = t.split(whereSeparator: { !$0.isLetter }).filter { $0.count > 2 && !["IMG", "Scan", "scan", "pdf", "PDF", "file", "Document", "document"].contains(String($0)) }
        return words.isEmpty || t.count > 60 || t.wholeMatch(of: #/[0-9A-Fa-f\-]{16,}/#) != nil ? "" : t
    }

    private func mail(_ l: [Mail], _ known: Doc?) async -> [Draft] {
        guard let first = l.first else { return [] }
        let files = l.flatMap(\.files).filter { Mail.isPDF($0) || Pass.fits($0) }
        said[.read] = (l.count == 1 ? L("الرسالة") : L("الرسائل")) + (files.isEmpty ? "" : files.count == 1 ? L(" ومرفقها") : L(" ومرفقاتها"))
        // الرسالة نفسها على ورق
        var pdf = Data(), seen: Html?
        if !first.html.isEmpty {
            let w = WebPage(lasting: false)
            Agent.window?.insertSubview(w.view, at: 0)                 // الرسم خارج الشاشة يحتاج نافذة
            await w.show(first.page)
            show(await w.picture())
            pdf = w.pdf() ?? Data()
            seen = await w.read()
            w.view.removeFromSuperview()
        }
        if pdf.isEmpty { pdf = Paper.note([first.subject] + first.plain.components(separatedBy: .newlines).filter { !$0.isEmpty }.prefix(30)) }

        var docs: [Doc] = []
        for (i, m) in l.enumerated() {
            var h = Html(m.html)
            var r = Booking.read(h, subject: m.subject, now: m.date ?? Date())
            if r.isEmpty, i == 0, let seen { h.lines = seen.lines; r = Booking.read(h, subject: m.subject, now: m.date ?? Date()) }
            for x in r.map(Doc.init) { if let k = docs.firstIndex(where: { $0.same(as: x) }) { docs[k].absorb(x) } else { docs.append(x) } }
        }
        // المرفقات: بطاقة صعود، أو الوثيقة نفسها. لكل مسافر ورقته
        var extra: [(Doc, Data)] = [], papers: [Int: Data] = [:]
        for f in files {
            var d: Doc?
            if Pass.fits(f) { d = Pass.read(f.data).map(Doc.init) }
            else {
                let ims = await Task.detached { Paper.images(f.data, limit: 3, side: 2200) }.value
                let r = await DocReader.read(ims, hint: nil, text: Paper.text(f.data))
                if r.kind != nil || docs.isEmpty { d = Doc(r); if d!.title.isEmpty, r.kind == nil || r.kind == .other { d!.title = Agent.tidy((f.name as NSString).deletingPathExtension) } }
            }
            guard let d else { continue }
            if let k = Doc.owner(of: d, file: f.name, in: docs) {
                docs[k].absorb(d)
                if Mail.isPDF(f) { papers[k] = papers[k].flatMap { Paper.merge($0, f.data) } ?? f.data }
            } else if Mail.isPDF(f), docs.isEmpty || (d.kind != .other && d.kind != docs[0].kind) { extra.append((d, f.data)) }
        }
        // بطاقات محفظة أبل: مرفقة، أو خلف زرها في الرسالة
        var cards = files.filter(Pass.fits).flatMap { Pass.split($0.data) }
        let links = l.flatMap { Seek.passes($0.html) }
        if cards.isEmpty, !links.isEmpty, !Demo.on { cards = await Pass.fetch(links) }
        var mine: [Int: [Data]] = [:]
        for c in cards {
            guard let k = docs.count == 1 ? 0 : docs.firstIndex(where: { Pass.names(c, $0.holder) }) ?? Pass.read(c).flatMap({ Doc.owner(of: Doc($0), in: docs) }) else { continue }
            mine[k, default: []].append(c)
            for x in Pass.read(c)?.codes ?? [] where docs[k].codes?.contains(x) != true { docs[k].codes = (docs[k].codes ?? []) + [x] }
        }
        // التذكرة أولًا ثم الرسالة. ومسافران في رسالة واحدة: لكل واحد ورقته وحدها
        func paper(_ k: Int) -> Data { guard let p = papers[k] else { return pdf }; return docs.count > 1 ? p : Paper.merge(pdf, p) ?? p }
        var pick = Array(docs.indices)
        if let known {
            if let k = docs.firstIndex(where: { $0.same(as: known) }) { pick = [k]; docs[k].absorb(known) } else { docs = [known]; pick = [0]; papers = [:]; mine = [0: cards] }
        }
        var out = pick.map { k in Draft(doc: Doc(copying: docs[k]), pdf: paper(k), passes: mine[k] ?? []) }
        if out.isEmpty { out = extra.map { Draft(doc: $0.0, pdf: $0.1, kinds: $0.0.kind != .other || !$0.0.title.isEmpty) } }
        if out.isEmpty { var d = Doc(kind: .other, title: String(first.subject.prefix(60))); d.sensitive = false; out = [Draft(doc: d, pdf: pdf, kinds: false)] }
        return out
    }

    private func web(_ h: Html, _ pdf: Data?, _ u: URL) async -> [Draft] {
        said[.read] = L("صفحة من الإنترنت")
        let paper = pdf ?? Paper.note([h.title] + h.lines.prefix(30))
        show(await Task.detached { Paper.images(paper, limit: 1, side: 1400).first }.value)
        var l = Booking.read(h)
        if l.isEmpty {
            var r = await DocReader.grasp([], hint: nil, text: h.lines)
            if r.title.isEmpty, r.kind == nil || r.kind == .other { r.title = String(h.title.prefix(50)) }
            l = [r]
        }
        // رمز مرسوم في الصفحة: بطاقة صعود من موقع الشركة
        let ims = await Task.detached { Paper.images(paper, limit: 2, side: 2200) }.value
        for im in ims { for c in await DocReader.look(im).codes where !l[0].codes.contains(c) { l[0].codes.append(c) } }
        return l.map { Draft(doc: Doc($0), pdf: paper, kinds: $0.kind != nil) }
    }

    private static var window: UIWindow? { UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first { $0.isKeyWindow } }.first }

    // MARK: المكان

    private func put(_ d: Draft, _ v: Vault) -> (Doc?, String) {
        guard let old = v.docs.first(where: { d.doc.same(as: $0) }) else { return (v.put(d.doc, pdf: d.pdf, cover: nil) ? v.docs.first { $0.id == d.doc.id } : nil, "") }
        var o = old
        o.absorb(d.doc)
        if o == old, old.kind == .ticket || old.kind == .hotel { return (old, L("هي عندك من قبل، ولا جديد فيها")) }
        // صورة أحدث للبطاقة نفسها تأتي أولًا، والقديمة تبقى بعدها
        let now = try? Data(contentsOf: v.url(old))
        let all = old.kind.shape == .sheet ? Paper.merge(now, d.pdf) : now.flatMap { Paper.merge(d.pdf, $0) }
        return (v.put(o, pdf: all ?? d.pdf, cover: nil) ? v.docs.first { $0.id == o.id } : nil, old.kind == .ticket ? L("أضفت الجديد إلى تذكرتك الموجودة") : L("حدّثت بطاقتك الموجودة"))
    }
}

extension Doc {
    /// النسخة نفسها برقم داخلي جديد، فما في البريد يبقى كما هو
    init(copying d: Doc) { self = d; id = UUID(); added = Date() }
}

extension Mail {
    /// الرسالة جاهزة للعرض: صورها المرفقة داخلها، وبعرض الهاتف
    var page: String {
        var h = html
        for f in files where !f.id.isEmpty { h = h.replacingOccurrences(of: "cid:" + f.id, with: "data:" + f.type + ";base64," + f.data.base64EncodedString()) }
        return h.localizedCaseInsensitiveContains("name=\"viewport\"") ? h : "<meta name=\"viewport\" content=\"width=640\">" + h
    }
}

/// وقت إضافي بعد الخروج من التطبيق. إذا انتهى نتوقف ونكمل عند الرجوع
@MainActor
final class Overtime {
    private var id = UIBackgroundTaskIdentifier.invalid
    init() { id = UIApplication.shared.beginBackgroundTask { [weak self] in self?.end() } }
    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

/// خطوات القارئ في الجزيرة، تظهر فقط إذا خرجت من التطبيق
@MainActor
final class ReadLive {
    private var a: Activity<ReadActivity>?
    private var step = 0

    init() {
        guard Island.allowed else { return }
        a = try? Activity.request(attributes: ReadActivity(began: Date()), content: ActivityContent(state: .init(text: L("لحظات وتصير بطاقة")), staleDate: Date().addingTimeInterval(180), relevanceScore: 80))
    }
    func show(_ n: Int, _ text: String) {
        step = n
        guard let a else { return }
        Task { await a.update(ActivityContent(state: .init(step: n, text: text), staleDate: Date().addingTimeInterval(180), relevanceScore: 80)) }
    }
    /// أنت خارج التطبيق: نقول النتيجة لحظات ثم تختفي
    func finish(_ made: [Doc], _ problem: String?) async {
        guard let a else { return }
        guard UIApplication.shared.applicationState == .background, let text = problem == nil ? made.first?.name : L("افتح خزنة وجرّب مصدرًا آخر") else { await a.end(nil, dismissalPolicy: .immediate); return }
        let ok = problem == nil
        let c = ActivityContent(state: ReadActivity.ContentState(step: ok ? ReadActivity.steps : step, text: text, done: ok, failed: !ok), staleDate: nil, relevanceScore: 80)
        await a.update(c, alertConfiguration: AlertConfiguration(title: LocalizedStringResource(stringLiteral: ok ? L("البطاقة جاهزة") : L("لم تكتمل القراءة")), body: LocalizedStringResource(stringLiteral: text), sound: .default))
        try? await Task.sleep(for: .seconds(7))
        await a.end(c, dismissalPolicy: .after(Date().addingTimeInterval(600)))
    }
    /// بقايا قراءة أغلق النظام التطبيق وهي تعمل
    static func clean() { Task { for a in Activity<ReadActivity>.activities { await a.end(nil, dismissalPolicy: .immediate) } } }
}
