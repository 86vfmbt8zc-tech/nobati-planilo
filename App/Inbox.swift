import Foundation
import Security
import UserNotifications

/// بريدك في جيميل، للقراءة فقط. الاتصال من هاتفك إلى قوقل مباشرة، بلا وسيط،
/// وكلمة السر الخاصة بالتطبيق تبقى في سلسلة مفاتيح هذا الهاتف وحده
@MainActor
final class Inbox: ObservableObject {
    static let shared = Inbox(opener: Demo.wire)

    /// حجز وجدناه في البريد، والرسائل التي جاء منها. الأولى أكملها
    struct Found: Codable, Identifiable, Equatable { var id: UUID { doc.id }; var doc: Doc; var uids: [Int] }
    private struct Saved: Codable { var seen: Set<Int> = []; var found: [Found] = []; var hidden: Set<String> = []; var at = Date.distantPast; var reader: Int? }
    /// يزيد حين يتعلّم القارئ شيئًا جديدًا، فنعيد قراءة ما مررنا به من قبل مرة واحدة
    private static let reader = 2

    @Published private(set) var user: String?
    @Published private(set) var found: [Found] = []
    @Published private(set) var busy = false
    @Published private(set) var done = 0
    @Published private(set) var total = 0
    @Published private(set) var problem: String?

    private var saved = Saved()
    private let file: URL
    private let opener: () async throws -> Wire
    private static let service = "khazna.mail"
    /// قوقل تصنّف الحجوزات وحدها، لكنها تترك تذاكر القطار والحافلة. نضيفها، ومعها بطاقات الصعود
    static let query = "newer_than:1y -category:promotions {category:reservations filename:pkpass subject:\"boarding pass\" subject:\"carta d'imbarco\" subject:\"carte d'embarquement\" subject:\"e-ticket\" subject:biglietto subject:ticket from:trenitalia from:italotreno from:oebb from:bahn.de from:thetrainline from:omio from:flixbus from:itabus}"

    init(dir: URL? = nil, opener: (() async throws -> Wire)? = nil) {
        file = (dir ?? Vault.shared.privateDir).appendingPathComponent("mail.json")
        self.opener = opener ?? { try await SecureWire.open("imap.gmail.com") }
        user = Keys.read(Inbox.service)?.user
        if let d = try? Data(contentsOf: file), var s = try? JSONDecoder().decode(Saved.self, from: d) {
            if s.reader != Inbox.reader { s.seen = []; s.at = .distantPast; s.reader = Inbox.reader }
            saved = s
        } else { saved.reader = Inbox.reader }
        refresh()
    }

    // MARK: الربط

    func link(_ name: String, _ password: String) async -> Bool {
        let u = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let full = u.contains("@") ? u : u + "@gmail.com"
        busy = true
        problem = nil
        defer { busy = false }
        do {
            let i = Imap(try await opener())
            try await i.login(full, password)
            await i.close()
        } catch { problem = error.localizedDescription; return false }
        guard Keys.write(Inbox.service, user: full, secret: password) else { problem = L("تعذّر حفظ كلمة السر في هذا الهاتف."); return false }
        saved = Saved(reader: Inbox.reader)
        user = full
        return true
    }
    func unlink() {
        Keys.remove(Inbox.service)
        try? FileManager.default.removeItem(at: file)
        saved = Saved(reader: Inbox.reader)
        user = nil
        found = []
    }

    private func enter() async throws -> Imap {
        guard let k = Keys.read(Inbox.service) else { throw Imap.Fail.password }
        let i = Imap(try await opener())
        try await i.login(k.user, k.secret)
        try await i.openAll()
        return i
    }

    // MARK: البحث عن الحجوزات

    /// force: طلبته أنت. وإلا فمرة كل ثلاث ساعات
    func scan(force: Bool) async {
        guard user != nil, !busy, force || Date().timeIntervalSince(saved.at) > 3 * 3600 else { return }
        busy = true
        done = 0
        total = 0
        problem = nil
        defer { busy = false }
        do {
            let i = try await enter()
            let new = try await i.search(Inbox.query, limit: 60).filter { !saved.seen.contains($0) }
            let heads = try await i.heads(new)
            total = heads.count
            // الأقدم أولًا، فآخر رسالة عن الحجز هي التي تبقى
            for h in heads.reversed() {
                if h.size < 9_000_000, let raw = try await i.message(h.uid) {
                    let r = await Task.detached(priority: .userInitiated) { Inbox.understand(raw) }.value
                    take(r, h.uid)
                }
                saved.seen.insert(h.uid)
                done += 1
            }
            await i.close()
            saved.at = Date()
            save()
        } catch { problem = error.localizedDescription }
        refresh()
    }

    /// ما في الرسالة من حجوزات، ورقم الحجز إذا كانت تلغيه
    nonisolated static func understand(_ raw: Data) -> (docs: [Doc], cancelled: String) {
        let m = Mail(raw: raw), h = Html(m.html), lines = h.lines.isEmpty ? m.plain.components(separatedBy: .newlines) : h.lines
        if Booking.dead(m.subject, lines) { return ([], TicketText.booking(lines.map { $0.uppercased() })) }
        var docs = Booking.read(h, subject: m.subject, now: m.date ?? Date()).map(Doc.init)
        if docs.isEmpty, h.lines.isEmpty, let r = Booking.text(lines, subject: m.subject, now: m.date ?? Date()) { docs = [Doc(r)] }
        for f in m.files.prefix(8) {
            var r: Reading?
            if Pass.fits(f) { r = Pass.read(f.data) } else if Mail.isPDF(f) { r = Booking.text(Paper.text(f.data), now: m.date ?? Date()) }
            guard let r, r.kind == .ticket || r.kind == .hotel else { continue }
            let d = Doc(r)
            if let i = Doc.owner(of: d, file: f.name, in: docs) { docs[i].absorb(d) } else if !docs.contains(where: { d.rail != nil && $0.rail?.depart == d.rail?.depart }) { docs.append(d) }
        }
        return (docs, "")
    }

    private func take(_ r: (docs: [Doc], cancelled: String), _ uid: Int) {
        if !r.cancelled.isEmpty { saved.found.removeAll { $0.doc.number.uppercased() == r.cancelled } }
        for d in r.docs {
            guard let i = saved.found.firstIndex(where: { $0.doc.same(as: d) }) else { saved.found.append(Found(doc: d, uids: [uid])); continue }
            // الرسالة التي فيها رقم الحجز هي الأساس
            let better = saved.found[i].doc.number.isEmpty && !d.number.isEmpty
            saved.found[i].doc.absorb(d)
            if better { saved.found[i].uids.insert(uid, at: 0) } else { saved.found[i].uids.append(uid) }
        }
    }

    /// القادم فقط، والأقرب أولًا
    private func refresh() {
        found = saved.found.filter { Inbox.when($0.doc).map { $0 > Date().addingTimeInterval(-6 * 3600) } ?? false }
            .sorted { (Inbox.when($0.doc) ?? .distantFuture) < (Inbox.when($1.doc) ?? .distantFuture) }
    }
    static func when(_ d: Doc) -> Date? { d.upcoming ?? (d.flights == nil ? d.start ?? d.expiry : nil) }

    /// ما ليس عندك بعد، ولم تقل عنه لا
    func fresh(_ docs: [Doc]) -> [Found] {
        found.filter { f in !saved.hidden.contains(Inbox.name(f.doc)) && (docs.first { $0.same(as: f.doc) }.map(f.doc.adds) ?? true) }
    }

    /// في الخلفية: حجز وصل للتو يستحق تنبيهًا
    func background() async {
        guard user != nil else { return }
        let old = Set(saved.found.map { Inbox.name($0.doc) })
        await scan(force: false)
        for f in found where !old.contains(Inbox.name(f.doc)) {
            let n = UNMutableNotificationContent()
            n.title = L("وصل حجز جديد: %@", f.doc.name)
            n.body = [MailView.line(f.doc), L("افتح خزنة لتضيفه.")].filter { !$0.isEmpty }.joined(separator: "\n")
            n.sound = .default
            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "mail-" + Inbox.name(f.doc), content: n, trigger: nil))
        }
    }
    func hide(_ f: Found) { saved.hidden.insert(Inbox.name(f.doc)); save(); objectWillChange.send() }
    private static func name(_ d: Doc) -> String { [d.kind.rawValue, d.number, Find.fold(d.holder), d.flights?.first.map { $0.from + $0.to } ?? d.rail.map { $0.from + $0.to + String(Int($0.depart?.timeIntervalSince1970 ?? 0)) } ?? d.title].joined(separator: "|") }

    private func save() { if let j = try? JSONEncoder().encode(saved) { try? j.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) } }

    // MARK: رسالة بعينها

    func search(_ q: String) async throws -> [Imap.Head] {
        // كلمتك بلغتك، ورسائلك بلغاتها: نجرّب من الأدق إلى الأوسع حتى نجد
        let i = try await enter()
        var l: [Imap.Head] = []
        for x in Seek.queries(q) where l.isEmpty { l = try await i.heads(try await i.search(x, limit: 40)) }
        await i.close()
        return l
    }
    func messages(_ uids: [Int]) async throws -> [Mail] {
        let i = try await enter()
        var out: [Mail] = []
        for u in uids.prefix(4) { if let d = try await i.message(u) { out.append(await Task.detached { Mail(raw: d) }.value) } }
        await i.close()
        return out
    }
}

extension Mail {
    static func isPDF(_ f: File) -> Bool { f.type == "application/pdf" || f.name.lowercased().hasSuffix(".pdf") }
}
extension Pass {
    static func fits(_ f: Mail.File) -> Bool { f.type.contains("pkpass") || f.name.lowercased().hasSuffix(".pkpass") }
}

/// سلسلة المفاتيح
enum Keys {
    /// للتجارب في المحاكي فقط
    @MainActor static var fake: [String: (user: String, secret: String)]? = Demo.on ? [:] : nil

    @MainActor static func read(_ service: String) -> (user: String, secret: String)? {
        if let fake { return fake[service] }
        var r: CFTypeRef?
        let q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecReturnAttributes: true, kSecReturnData: true]
        guard SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess, let d = r as? [CFString: Any],
              let u = d[kSecAttrAccount] as? String, let s = (d[kSecValueData] as? Data).flatMap({ String(data: $0, encoding: .utf8) }) else { return nil }
        return (u, s)
    }
    @MainActor static func write(_ service: String, user: String, secret: String) -> Bool {
        if fake != nil { fake![service] = (user, secret); return true }
        remove(service)
        return SecItemAdd([kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: user, kSecValueData: Data(secret.utf8),
                    kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly] as [CFString: Any] as CFDictionary, nil) == errSecSuccess
    }
    @MainActor static func remove(_ service: String) { if fake != nil { fake![service] = nil; return }; SecItemDelete([kSecClass: kSecClassGenericPassword, kSecAttrService: service] as [CFString: Any] as CFDictionary) }
}
