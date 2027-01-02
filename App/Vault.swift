import CoreSpotlight
import Foundation
import PDFKit
import UIKit
import UniformTypeIdentifiers
import UserNotifications

/// مكان الوثائق. المقفلة تبقى داخل التطبيق ولا تظهر في أي مكان آخر،
/// وغير المقفلة ملفات PDF عادية تراها في تطبيق «الملفات» داخل مجلد خزنة
@MainActor
final class Vault: ObservableObject {
    static let shared = Vault()

    @Published private(set) var docs: [Doc] = []
    /// لا نكتب الفهرس أبدًا قبل أن نقرأه، فلا يضيع شيء إذا فُتح التطبيق والهاتف مقفل
    @Published private(set) var loaded = false
    @Published var problem: String?
    /// نص كل صفحة، للبحث داخل الوثائق. يُحسب في الهاتف ويُحفظ مقفلًا
    @Published private(set) var text: [UUID: [String]] = [:]
    @Published private(set) var reading = false
    /// كم مرة تغيّر ملف الوثيقة، لتعيد الشاشة المفتوحة رسمه
    @Published private(set) var edits: [UUID: Int] = [:]
    /// رتّبتها بيدك: يبقى ترتيبك كما هو، والجديدة تأتي في الأمام
    @Published private(set) var manual = false

    let privateDir: URL
    let filesDir: URL
    private var index: URL { privateDir.appendingPathComponent("index.json") }
    private var textFile: URL { privateDir.appendingPathComponent("text.json") }
    private var manualFile: URL { privateDir.appendingPathComponent("manual") }
    private let quiet: Bool        // للتجارب: بلا بحث النظام ولا تنبيهات

    init(privateDir: URL? = nil, filesDir: URL? = nil, quiet: Bool = false) {
        let fm = FileManager.default
        self.privateDir = privateDir ?? fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Vault", isDirectory: true)
        self.filesDir = filesDir ?? fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.quiet = quiet
        try? fm.createDirectory(at: self.privateDir, withIntermediateDirectories: true,
                                attributes: [.protectionKey: FileProtectionType.complete])
        try? fm.createDirectory(at: self.filesDir, withIntermediateDirectories: true)
    }

    // MARK: القراءة والحفظ

    func load() {
        guard !loaded else { adoptDropped(); return }
        if FileManager.default.fileExists(atPath: index.path) {
            guard let d = try? Data(contentsOf: index) else { return }     // الهاتف ما زال مقفلًا
            guard let list = try? JSONDecoder().decode([Doc].self, from: d) else {
                problem = L("تعذّرت قراءة قائمة وثائقك. ملفاتها ما زالت محفوظة، فلا تحذف التطبيق.")
                return
            }
            docs = list
            for i in docs.indices { docs[i].board() }
        }
        loaded = true
        // أغلفتها الجديدة تتبادل وحدها. مرة واحدة: ما تختاره بعدها يبقى
        if !UserDefaults.standard.bool(forKey: "ride-looks") {
            UserDefaults.standard.set(true, forKey: "ride-looks")
            let l = docs.indices.filter { docs[$0].kind == .transit }
            for i in l { docs[i].guise = Guise.transit.rawValue }
            if !l.isEmpty { save() }
        }
        FoilArt.warm(docs.compactMap(\.foil))
        manual = FileManager.default.fileExists(atPath: manualFile.path)
        if let d = try? Data(contentsOf: textFile), let t = try? JSONDecoder().decode([UUID: [String]].self, from: d) { text = t }
        adoptDropped()
        publish()
        if !quiet { Task { await recognize(deep: false); if !Demo.on { await upgrade() }; await readTexts(); await recognize(); await groom() } }
    }

    private var seeing = false
    private var tried: Set<UUID> = []

    /// من أي بلد كل بطاقة، وما هي بالضبط. من نصها المحفوظ أولًا، ثم من صورتها.
    /// مرة واحدة لكل وثيقة، وما اخترته أنت بيدك لا نلمسه
    /// deep: يقرأ الصورة من جديد وينظر إليها إن لم يكفِ النص المحفوظ
    func recognize(deep: Bool = true) async {
        guard loaded, !seeing else { return }
        seeing = true
        defer { seeing = false }
        func waiting(_ d: Doc) -> Bool { (d.known ?? 0) < Origin.version && [.passport, .identity, .residence, .license, .car, .other, .insurance].contains(d.kind) }
        func lines(_ d: Doc) -> [String] { (text[d.id] ?? []).flatMap { $0.components(separatedBy: "\n") } }
        // ورقة طويلة تذكر «بطاقة الهوية» في وسطها ليست بطاقة هوية
        func short(_ d: Doc) -> Bool { Nation.kinds.contains(d.kind) || (d.pages <= 2 && lines(d).count < 60) }
        correct()
        // أولًا ما يكفيه نصه، فتظهر أغلفتها في لحظة ولا تنتظر واحدة صعبة
        for d in docs where waiting(d) && text[d.id] != nil && short(d) {
            let l = lines(d)
            let o = await Task.detached(priority: .userInitiated) { () -> Doc? in
                let o = Origin.settle(d, l, clues: false)
                return o.nation != nil && Origin.enough(o, l, clues: false) ? o : nil
            }.value
            if let o { adopt(o, over: d, done: true) }
        }
        guard deep else { return }
        while let d = docs.first(where: { waiting($0) && !tried.contains($0.id) }) {
            tried.insert(d.id)
            guard short(d) else { continue }
            let u = url(d), l = lines(d), first = origin(d)
            let (o, done) = await Task.detached(priority: .utility) { () -> (Doc, Bool) in
                let quick = Origin.settle(d, l, clues: false)
                if (quick.nation != nil && Origin.enough(quick, l, clues: false)) || !Nation.kinds.contains(quick.kind) { return (quick, quick.nation != nil) }
                let ims = Paper.images(u, limit: 2, side: 2600)
                let all = l + ims.flatMap { DocReader.words($0) }
                let again = Origin.settle(d, all, clues: !all.isEmpty)
                if again.nation != nil, Origin.enough(again, all, clues: !all.isEmpty) { return (again, true) }
                // الصورة كما التقطتها أنت: الضبط قد يُبهت الكتابة الوردية الفاتحة
                let before = first.map { Paper.images($0, limit: 2, side: 2600) } ?? ims
                var more = all
                for im in before {
                    more += DocReader.harder(im) { Origin.enough(Origin.settle(d, all + $0), all + $0) }
                    let o = Origin.settle(d, more)
                    if o.nation != nil, Origin.enough(o, more) { return (o, true) }
                }
                guard let im = before.first ?? ims.first else { return (again, true) }
                let s = await Smart.soon(im, more)
                return (Origin.settle(d, more, nation: s.nation, kind: s.kind), s.nation != nil || Smart.state != .loading)
            }.value
            adopt(o, over: d, done: done)
        }
    }
    /// ما حُفظ جوازًا أو بطاقة وهو ورقة تذكرها يعود إلى نوعه. يكفيه نصه، فيعمل كلما وصل نص جديد
    private func correct() {
        for d in docs { if let t = text[d.id], let k = Origin.mistaken(d, t.flatMap({ $0.components(separatedBy: "\n") })) { var o = d; o.kind = k; put(o, pdf: nil, cover: nil) } }
    }
    private func adopt(_ o: Doc, over d: Doc, done: Bool) {
        // ربما عدّلتها أنت في هذه الأثناء
        guard var now = docs.first(where: { $0.id == d.id }), now.kind == d.kind, now.country == d.country, now.title == d.title, now.holder == d.holder, now.known == d.known else { return }
        let was = now
        now.kind = o.kind
        now.country = o.country
        now.title = o.title
        now.holder = o.holder
        if done { now.known = Origin.version }
        if now != was { put(now, pdf: nil, cover: nil) }
    }
    /// وثيقتان بالاسم نفسه: يُكتب على كل غلاف اسم صاحبه
    func twin(_ d: Doc) -> Bool { !d.holder.isEmpty && (docs.contains { $0.id != d.id && $0.name == d.name && $0.holder != d.holder } || d.kind.travels && Trips.other(d, docs)) }

    /// وثائق أضفتها قبل الضبط، أو ضُبطت بنسخة أقدم منه: تُضبط وحدها، والأصل يبقى. ما أرجعته أنت إلى الأصل لا نلمسه
    func upgrade() async {
        for d in docs where (d.made ?? 0) < Develop.version {
            guard let raw = origin(d) else { continue }
            let stamp = edits[d.id], kind = d.kind, old = d.looks, new = d.made == nil && old == nil
            let (looks, pdf) = await Task.detached(priority: .utility) { () -> ([Look], Data?) in
                let none = [Look](repeating: .raw, count: Develop.pages(raw))
                let l = old ?? (new && Paper.text(raw).isEmpty ? Develop.auto(raw, none, kind) : none)
                return (l, l.contains { $0 != .raw } ? Develop.pdf(raw, l) : nil)
            }.value
            // ربما عدّلتها أنت في هذه الأثناء
            guard var now = docs.first(where: { $0.id == d.id }), now.looks == old, now.made == d.made, edits[d.id] == stamp else { continue }
            now.made = Develop.version
            if pdf != nil { now.looks = looks }
            put(now, pdf: pdf, cover: nil, origin: raw)
        }
    }

    /// يقرأ نص ما لم يُقرأ بعد، وثيقة بعد وثيقة
    func readTexts() async {
        guard loaded, !reading else { return }
        reading = true
        defer { reading = false }
        for d in docs where text[d.id] == nil {
            let u = url(d)
            if let t = await Task.detached(priority: .utility, operation: { (try? Data(contentsOf: u)).flatMap(Paper.quick) }).value { text[d.id] = t }
        }
        while let d = docs.first(where: { text[$0.id] == nil }) {
            while hush { try? await Task.sleep(for: .seconds(0.4)) }
            let u = url(d)
            let t = await Task.detached(priority: .utility) { (try? Data(contentsOf: u)).map(Paper.searchable) }.value
            guard docs.contains(where: { $0.id == d.id }) else { continue }
            text[d.id] = t ?? []
            saveTexts()
        }
        saveTexts()
    }
    private func saveTexts() {
        if let j = try? JSONEncoder().encode(text) { try? j.write(to: textFile, options: [.atomic, .completeFileProtection]) }
    }

    /// ما تعرضه أداة الشاشة الرئيسية: أسماء وتواريخ فقط
    private func publish() {
        guard !quiet else { return }
        Summary.make(docs).save()
        // بالترتيب: التنبيهات تعرف ما تكفّلت به الجزيرة
        Task {
            await FlightDay.shared.set(docs)
            await Island.notes(docs)
            if !Demo.on { await Reminders.schedule(docs) }
        }
    }

    private func save() {
        guard loaded else { return }
        do {
            let d = try JSONEncoder().encode(docs)
            try d.write(to: index, options: [.atomic, .completeFileProtection])
        } catch { problem = L("تعذّر الحفظ. تأكد من وجود مساحة فارغة في الهاتف.") }
        publish()
        if !quiet { Task { await readTexts(); await recognize(); await groom() }; AutoCopy.shared.changed() }
        guard !quiet, !Demo.on else { return }
        reindex()
    }

    func url(_ d: Doc) -> URL {
        if !d.sensitive, let n = d.fileName { return filesDir.appendingPathComponent(n) }
        return privateDir.appendingPathComponent(d.id.uuidString + ".pdf")
    }
    func coverURL(_ d: Doc) -> URL { privateDir.appendingPathComponent(d.id.uuidString + ".cover.jpg") }
    /// الصفحات كما صُوّرت، قبل الضبط
    func originURL(_ d: Doc) -> URL { privateDir.appendingPathComponent(d.id.uuidString + ".origin.pdf") }
    /// بطاقات الصعود الأصلية كما أرسلتها الشركة، لتدخل محفظة أبل
    func passesURL(_ d: Doc) -> URL { privateDir.appendingPathComponent(d.id.uuidString + ".passes") }
    func passes(_ d: Doc) -> [Data] { (try? Data(contentsOf: passesURL(d))).flatMap { try? PropertyListDecoder().decode([Data].self, from: $0) } ?? [] }
    /// نسخة أحدث من البطاقة نفسها تأخذ مكان القديمة
    func keep(passes new: [Data], of d: Doc) {
        guard !new.isEmpty, docs.contains(where: { $0.id == d.id }) else { return }
        var all = passes(d)
        for p in new { if let i = all.firstIndex(where: { $0 == p || (Pass.serial($0) != nil && Pass.serial($0) == Pass.serial(p)) }) { all[i] = p } else { all.append(p) } }
        if let j = try? PropertyListEncoder().encode(all) { try? j.write(to: passesURL(d), options: [.atomic, .completeFileProtection]) }
    }
    func origin(_ d: Doc) -> Data? { (d.looks == nil ? nil : try? Data(contentsOf: originURL(d))) ?? (try? Data(contentsOf: url(d))) }
    func cover(_ d: Doc) -> UIImage? { d.hasCover && d.kind != .passport ? UIImage(contentsOfFile: coverURL(d).path) : nil }
    func fileExists(_ d: Doc) -> Bool { FileManager.default.fileExists(atPath: url(d).path) }

    // MARK: التعديل

    /// يضيف وثيقة أو يحدّثها. pdf فارغ: الملف لم يتغيّر. origin: الصفحات قبل الضبط
    @discardableResult
    func put(_ doc: Doc, pdf: Data?, cover: UIImage?, origin: Data? = nil) -> Bool {
        guard loaded else { return false }
        let fm = FileManager.default
        var new = doc
        new.board()
        let old = docs.first { $0.id == doc.id }
        let oldURL = old.map { url($0) }
        // الملف لم يتغيّر: ما يصفه يبقى كما في الخزنة، ولو كانت عندك نسخة أقدم من البيانات
        if pdf == nil, let old { new.looks = old.looks; new.pages = old.pages; new.made = max(new.made ?? 0, old.made ?? 0) == 0 ? nil : max(new.made ?? 0, old.made ?? 0) }
        new.fileName = new.sensitive ? nil : freeName(for: new, keeping: old?.fileName)
        let dest = url(new)
        do {
            if let pdf {
                // الأصل أولًا: إذا امتلأت الذاكرة لم نفقد شيئًا
                if let origin, new.looks != nil { try origin.write(to: originURL(new), options: [.atomic, .completeFileProtection]) } else { new.looks = nil }
                try pdf.write(to: dest, options: new.sensitive ? [.atomic, .completeFileProtection] : [.atomic])
                if let o = oldURL, o != dest { try? fm.removeItem(at: o) }
                if new.looks == nil { try? fm.removeItem(at: originURL(new)) }
                new.pages = PDFDocument(data: pdf)?.pageCount ?? 1
                text[new.id] = nil
                edits[new.id, default: 0] += 1
            } else if let o = oldURL, o != dest {
                try fm.moveItem(at: o, to: dest)
                try? fm.setAttributes([.protectionKey: new.sensitive ? FileProtectionType.complete : .completeUntilFirstUserAuthentication], ofItemAtPath: dest.path)
            }
            if let cover, new.kind != .passport, let j = cover.jpegData(compressionQuality: 0.86) {
                try j.write(to: coverURL(new), options: [.atomic, .completeFileProtection])
                new.hasCover = true
            } else if !new.hasCover {
                try? fm.removeItem(at: coverURL(new))
            }
        } catch {
            problem = L("تعذّر حفظ الوثيقة. تأكد من وجود مساحة فارغة في الهاتف.")
            return false
        }
        if let i = docs.firstIndex(where: { $0.id == new.id }) { docs[i] = new } else { docs.append(new) }
        if !manual { docs = Vault.sorted(docs) }
        save()
        return true
    }

    /// مظهر وثيقة واحدة: شكلها ولونها ورمزها واسمها. الملف نفسه لا يُمس
    func wear(_ d: Doc, since old: Doc) {
        guard loaded, let i = docs.firstIndex(where: { $0.id == d.id }) else { return }
        var new = docs[i]
        new.wear(d, since: old)
        new.board()
        guard new != docs[i] else { return }
        docs[i] = new
        save()
    }

    /// صفحة المشاركة تبحث الآن: لا نقرأ شيئًا آخر معها
    var hush = false
    private var grooming = false
    private var combed: Set<UUID> = []
    /// اسم قصير ورمز ولون لكل وثيقة عادية، من نصها وصورتها
    func groom() async {
        guard loaded else { return }
        correct()
        guard !grooming else { return }
        grooming = true
        defer { grooming = false }
        while let d = docs.first(where: { Groom.kinds.contains($0.kind) && ($0.groomed ?? 0) < Groom.version && text[$0.id] != nil && !combed.contains($0.id) }) {
            while hush { try? await Task.sleep(for: .seconds(0.4)) }
            combed.insert(d.id)
            let u = url(d), l = (text[d.id] ?? []).flatMap { $0.components(separatedBy: "\n") }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }, me = People.me(docs)
            var f = await Task.detached(priority: .utility) { Groom.look(d, l, Paper.images(u, limit: 1, side: 2000).first, me: me) }.value
            let smart = Demo.on ? nil : await Smart.dress(l)
            if Lingo.arabic, !Demo.on, let u = f.unit, Find.arabic(u) == 0, let a = await Smart.arabic(u) { f.unit = a }
            guard let i = docs.firstIndex(where: { $0.id == d.id }) else { continue }
            docs[i].groom(f, smart)
            save()
        }
    }

    /// لون تذكرة واحدة أو شكلها. الملف نفسه لا يُمس
    func dress(_ id: UUID, ink: TicketInk? = nil, look: RailLook? = nil, air: AirLook? = nil) {
        guard loaded, let i = docs.firstIndex(where: { $0.id == id }) else { return }
        if let ink { docs[i].dye = ink.rawValue }
        if let look { docs[i].form = look.rawValue }
        if let air { docs[i].form = air.rawValue }
        save()
    }

    /// ترتيبك بالإصبع
    func arrange(_ ids: [UUID]) {
        let place = Dictionary(ids.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        docs = docs.enumerated().sorted { (place[$0.element.id] ?? .max, $0.offset) < (place[$1.element.id] ?? .max, $1.offset) }.map(\.element)
        manual = true
        try? Data().write(to: manualFile)
        save()
    }

    func remove(_ doc: Doc) {
        try? FileManager.default.removeItem(at: url(doc))
        try? FileManager.default.removeItem(at: coverURL(doc))
        try? FileManager.default.removeItem(at: originURL(doc))
        try? FileManager.default.removeItem(at: passesURL(doc))
        Trail.remove(doc.id)
        docs.removeAll { $0.id == doc.id }
        text[doc.id] = nil
        save()
    }

    // الجواز أولًا ثم بقية الأنواع بترتيبها، والأقدم إضافة قبل الأحدث
    static func sorted(_ l: [Doc]) -> [Doc] {
        let order = Dictionary(uniqueKeysWithValues: DocKind.allCases.enumerated().map { ($1, $0) })
        return l.sorted { (order[$0.kind]!, $0.added) < (order[$1.kind]!, $1.added) }
    }

    private func freeName(for d: Doc, keeping: String?) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.newlines).union(.controlCharacters)
        var base = d.name.components(separatedBy: bad).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        if base.isEmpty || base.hasPrefix(".") { base = d.kind.name }
        base = String(base.prefix(80))
        var n = base + ".pdf", i = 2
        while n != keeping, FileManager.default.fileExists(atPath: filesDir.appendingPathComponent(n).path) {
            n = "\(base) \(i).pdf"; i += 1
        }
        return n
    }

    /// ملف وضعته بنفسك في مجلد خزنة داخل «الملفات» يظهر هنا وحده
    private func adoptDropped() {
        let known = Set(docs.compactMap(\.fileName))
        let found = (try? FileManager.default.contentsOfDirectory(at: filesDir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        var changed = false
        for u in found where !known.contains(u.lastPathComponent) {
            let ext = u.pathExtension.lowercased()
            var d = Doc(kind: .other, title: u.deletingPathExtension().lastPathComponent, sensitive: false)
            if ext == "pdf", let p = PDFDocument(url: u) {
                // غيّرت اسم ملف نعرفه: نتبعه بدل أن نضيفه مرتين
                if let i = docs.firstIndex(where: { !$0.sensitive && $0.fileName != nil && !fileExists($0) && $0.pages == p.pageCount }) {
                    docs[i].fileName = u.lastPathComponent
                    docs[i].title = d.title
                    changed = true
                    continue
                }
                d.fileName = u.lastPathComponent
                d.pages = p.pageCount
            } else if ["jpg", "jpeg", "png", "heic"].contains(ext), let im = UIImage(contentsOfFile: u.path) {
                d.fileName = freeName(for: d, keeping: nil)
                guard (try? Paper.pdf([im]).write(to: filesDir.appendingPathComponent(d.fileName!), options: .atomic)) != nil else { continue }
                try? FileManager.default.removeItem(at: u)
            } else { continue }
            docs.append(d)
            changed = true
        }
        if changed { if !manual { docs = Vault.sorted(docs) }; save() }
    }

    // MARK: البحث في الهاتف (الاسم والنوع فقط، بلا أرقام ولا أسماء أشخاص)

    private func reindex() {
        let items = docs.map { d -> CSSearchableItem in
            let a = CSSearchableItemAttributeSet(contentType: .pdf)
            a.title = d.name
            a.contentDescription = L("%@ في خزنة", d.kind.name)
            a.keywords = [d.name, d.kind.name, L("خزنة")]
            return CSSearchableItem(uniqueIdentifier: d.id.uuidString, domainIdentifier: "docs", attributeSet: a)
        }
        let s = CSSearchableIndex.default()
        s.deleteSearchableItems(withDomainIdentifiers: ["docs"]) { _ in s.indexSearchableItems(items) }
    }

    // MARK: النسخة الاحتياطية

    func makeBackup(password: String) async throws -> Data {
        try await makeBackup(lock: Task.detached(priority: .userInitiated) { Backup.Lock(password: password) }.value)
    }
    /// ملف حذفته بنفسك من تطبيق الملفات لا يوقف النسخة، وتبقى بيانات وثيقته فيها
    func makeBackup(lock: Backup.Lock) async throws -> Data {
        let want = docs.filter(fileExists).map { d in
            (id: d.id.uuidString, file: url(d), cover: d.hasCover ? coverURL(d) : nil, origin: d.looks == nil ? nil : originURL(d), passes: passesURL(d))
        }
        let all = docs, order = manual
        return try await Task.detached(priority: .userInitiated) {
            var files: [String: Data] = [:]
            for w in want {
                files[w.id] = try Data(contentsOf: w.file)
                if let c = w.cover, let d = try? Data(contentsOf: c) { files[w.id + ".cover"] = d }
                if let o = w.origin, let d = try? Data(contentsOf: o) { files[w.id + ".origin"] = d }
                if let d = try? Data(contentsOf: w.passes) { files[w.id + ".passes"] = d }
            }
            return try Backup.seal(Backup(docs: all, files: files, manual: order), lock: lock)
        }.value
    }

    /// يضيف ما في النسخة إلى الموجود. الوثيقة نفسها لا تتكرر
    func restore(_ data: Data, password: String) async throws -> Int {
        let b = try await Task.detached(priority: .userInitiated) { try Backup.open(data, password: password) }.value
        var n = 0
        for d in b.docs {
            guard let f = b.files[d.id.uuidString] else { continue }
            if put(d, pdf: f, cover: b.files[d.id.uuidString + ".cover"].flatMap(UIImage.init(data:)), origin: b.files[d.id.uuidString + ".origin"]) {
                n += 1
                if let p = b.files[d.id.uuidString + ".passes"], let l = try? PropertyListDecoder().decode([Data].self, from: p) { keep(passes: l, of: d) }
            }
        }
        if b.manual == true, !manual { arrange(b.docs.map(\.id)) }
        return n
    }
}

/// تنبيه قبل انتهاء الصلاحية
enum Reminders {
    static var on: Bool { UserDefaults.standard.object(forKey: "reminders") as? Bool ?? true }

    static func schedule(_ docs: [Doc]) async {
        let c = UNUserNotificationCenter.current()
        c.removeAllPendingNotificationRequests()
        guard on, docs.contains(where: { ($0.daysLeft ?? -1) > 0 || $0.upcoming != nil || $0.start != nil }) else { return }
        guard (try? await c.requestAuthorization(options: [.alert, .sound, .badge])) == true else { return }
        var list: [(Date, UNNotificationRequest)] = []
        for d in docs {
            let island = await Island.has(d.id)
            if let p = Packing.reminder(d) {
                let n = UNMutableNotificationContent()
                n.title = p.title
                n.body = p.body
                n.sound = .default
                n.userInfo = ["trip": d.id.uuidString]
                list.append((p.at, UNNotificationRequest(identifier: "\(d.id)-bag", content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: p.at.timeIntervalSinceNow, repeats: false))))
            }
            for f in d.flights ?? [] {
                guard let go = f.depart else { continue }
                let c = clock(go, f.start?.tz), time = c.time + (c.mark.isEmpty ? "" : " " + c.mark)
                for (h, title, body) in [(24.0, L("غدًا رحلتك إلى %@", f.toCity), L("الإقلاع %@. سجّل للرحلة إن لم تفعل، وأضف بطاقة الصعود إلى التذكرة.", time)),
                                         (3.0, L("رحلتك إلى %@ بعد 3 ساعات", f.toCity), L("الإقلاع %@. التذكرة والجواز جاهزان في خزنة.", time))] {
                    let at = go.addingTimeInterval(-h * 3600)
                    // الجزيرة تنبّهك بنفسها قبلها
                    guard at > Date(), h > 3 || !island else { continue }
                    let n = UNMutableNotificationContent()
                    n.title = title
                    n.body = body
                    n.sound = .default
                    n.userInfo = ["trip": d.id.uuidString]
                    let t = UNTimeIntervalNotificationTrigger(timeInterval: at.timeIntervalSinceNow, repeats: false)
                    list.append((at, UNNotificationRequest(identifier: "\(d.id)-\(f.number)-\(Int(h))", content: n, trigger: t)))
                }
            }
            if let t = d.start, d.flights?.isEmpty ?? true, let at = Calendar.current.date(byAdding: .day, value: -1, to: t), at > Date() {
                let n = UNMutableNotificationContent()
                n.title = L("غدًا: %@", d.name)
                n.body = (d.kind == .hotel ? L("الدخول من %@", hourText(t, nil)) : d.kind == .ticket ? L("الانطلاق %@", hourText(t, nil)) : L("الموعد %@", hourText(t, nil))) + (d.place.map { $0.isEmpty ? "" : L("، %@", $0) } ?? "")
                n.sound = .default
                n.userInfo = ["doc": d.id.uuidString]
                list.append((at, UNNotificationRequest(identifier: "\(d.id)-start", content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: at.timeIntervalSinceNow, repeats: false))))
            }
            guard let e = d.expiry else { continue }
            for before in (d.kind == .passport ? [180, 90, 30, 7] : d.kind == .residence ? [90, 60, 30, 7] : [90, 30, 7]) {
                guard let day = Calendar.current.date(byAdding: .day, value: -before, to: e),
                      let at = Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: day), at > Date() else { continue }
                let n = UNMutableNotificationContent()
                n.title = d.name
                n.body = L("تنتهي الصلاحية بعد %1$@%2$@", spanText(days: before), (before == 180 ? L("، ودول كثيرة تطلب جوازًا صالحًا ستة أشهر.") : d.kind == .residence && before >= 60 ? L(". هذا وقت طلب التجديد، وملفه جاهز في خزنة.") : Renewal.applies(d.kind) && before >= 30 ? L(". ملف التجديد في خزنة يقول لك ما ينقص.") : "."))
                n.sound = .default
                n.userInfo = ["doc": d.id.uuidString]
                let t = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: at), repeats: false)
                list.append((at, UNNotificationRequest(identifier: "\(d.id)-\(before)", content: n, trigger: t)))
            }
        }
        // النظام يقبل ٦٤ تنبيهًا على الأكثر
        for (_, r) in list.sorted(by: { $0.0 < $1.0 }).prefix(58) { try? await c.add(r) }
        await flightDay()
    }

    /// تنبيها يوم السفر: الانطلاق والصعود. يتبدلان كلما تغيّر الموعد أو البوابة
    @MainActor static func flightDay() async {
        let c = UNUserNotificationCenter.current(), day = FlightDay.shared
        c.removePendingNotificationRequests(withIdentifiers: ["go-leave", "go-board", "go-train", "go-walk"])
        guard on, let u = day.next else { return }
        let s = day.live.state(u)
        var l: [(String, Date, String, String)] = []
        if day.follow, !s.here, let t = s.leave { l.append(("go-leave", t, s.rail == nil ? L("انطلق الآن إلى المطار") : L("انطلق الآن إلى المحطة"), s.rail.map { L("قطارك إلى %1$@ %2$@", $0.to, hourText($0.go, nil)) } ?? L("لتكون هناك قبل الإقلاع بساعتين."))) }
        if !s.here, let r = s.rail {
            let seat = [r.coach.isEmpty ? "" : L("العربة %@", ltr(digits(r.coach))), r.seat.isEmpty ? "" : L("المقعد %@", ltr(digits(r.seat)))].filter { !$0.isEmpty }.joined(separator: L("، "))
            l.append(("go-train", r.go.addingTimeInterval(-15 * 60), L("قطارك إلى %@ بعد ربع ساعة", r.to), seat.isEmpty ? L("التذكرة جاهزة في خزنة.") : seat))
        }
        // من iOS 26 تهزّك البطاقة نفسها في وقتها
        if #available(iOS 26.0, *), Island.has(u.doc) {} else if [.early, .station, .riding, .link, .airport].contains(FlightNow(s, Date())) {
            l.append(("go-walk", s.walk, s.gate.isEmpty ? L("امشِ الآن إلى بوابتك") : L("امشِ الآن إلى البوابة %@", ltr(digits(s.gate))), L("الصعود %@", hourText(s.board, TimeZone(identifier: u.facts.fromZone)))))
        }
        // إذا أعلن المطار الصعود قبل موعده فقد قلناه
        if FlightNow(s, Date()) != .off, ![.boarding, .last, .closed, .left].contains(s.said) {
            let where_ = [s.gate.isEmpty ? "" : L("البوابة %@", ltr(digits(s.gate))), s.seat.isEmpty ? "" : L("المقعد %@", ltr(digits(s.seat)))].filter { !$0.isEmpty }
            l.append(("go-board", s.board, L("موعد الصعود إلى الطائرة"), where_.isEmpty ? L("جهّز جوازك وبطاقة الصعود.") : where_.joined(separator: L("، "))))
        }
        for (id, at, title, body) in l where at > Date().addingTimeInterval(5) {
            let n = UNMutableNotificationContent()
            n.title = title
            n.body = body
            n.sound = .default
            n.userInfo = ["trip": u.doc.uuidString]
            try? await c.add(UNNotificationRequest(identifier: id, content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: at.timeIntervalSinceNow, repeats: false)))
        }
    }
}
