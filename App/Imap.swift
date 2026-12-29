import Foundation

/// خط مع خادم البريد
protocol Wire: AnyObject {
    func send(_ d: Data) async throws
    func read() async throws -> Data
    func close()
}

/// قراءة البريد فقط: لا إرسال ولا حذف ولا تعليم رسالة كمقروءة
actor Imap {
    enum Fail: LocalizedError, Equatable {
        case password, appPassword, refused(String), cut
        var errorDescription: String? {
            switch self {
            case .password: return L("كلمة السر غير صحيحة. انسخها من صفحة قوقل كما هي، ستة عشر حرفًا.")
            case .appPassword: return L("هذه كلمة سر حسابك. قوقل تطلب كلمة سر خاصة بالتطبيق، من الصفحة التي في الخطوة الأولى.")
            case .refused(let s): return L("رفض خادم البريد الطلب: %@", s)
            case .cut: return L("انقطع الاتصال بالبريد. تأكد من الإنترنت ثم أعد المحاولة.")
            }
        }
    }
    struct Head: Equatable { var uid: Int; var subject: String; var sender: String; var date: Date?; var size: Int }
    private typealias Reply = (text: String, parts: [Data])

    private let wire: Wire
    private var buf = Data()
    private var at = 0
    private var n = 0
    init(_ w: Wire) { wire = w }

    // MARK: الأوامر

    func login(_ user: String, _ password: String) async throws {
        _ = try await reply()                               // ترحيب الخادم
        let p = String(password.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) && $0.value != 0xA0 }.map(Character.init))
        do { _ = try await run("LOGIN " + quote(user) + " " + quote(p)) } catch Fail.refused(let s) {
            if s.localizedCaseInsensitiveContains("application-specific") { throw Fail.appPassword }
            throw Fail.password
        }
    }
    /// صندوق «كل البريد» اسمه مترجم حسب لغة الحساب، فنعرفه من صفته لا من اسمه
    func openAll() async throws {
        var box = "INBOX"
        for r in try await run("LIST \"\" \"*\"") where r.text.contains("\\All") {
            if let p = r.parts.first { box = String(decoding: p, as: UTF8.self) }
            else if let m = r.text.firstMatch(of: #/"((?:[^"\\]|\\.)*)"\s*$/#) { box = String(m.1).replacingOccurrences(of: "\\\"", with: "\"").replacingOccurrences(of: "\\\\", with: "\\") }
        }
        _ = try await run("EXAMINE " + quote(box))
    }
    /// بحث جيميل نفسه. الأحدث أولًا
    func search(_ q: String, limit: Int) async throws -> [Int] {
        let r = q.allSatisfy { $0.isASCII && $0 != "\r" && $0 != "\n" }
            ? try await run("UID SEARCH X-GM-RAW " + quote(q))
            : try await run("UID SEARCH CHARSET UTF-8 X-GM-RAW {\(q.utf8.count)+}\r\n" + q)
        let all = r.filter { $0.text.hasPrefix("* SEARCH") }.flatMap { $0.text.split(separator: " ").compactMap { Int($0) } }
        return Array(all.sorted(by: >).prefix(limit))
    }
    func heads(_ l: [Int]) async throws -> [Head] {
        guard !l.isEmpty else { return [] }
        let r = try await run("UID FETCH " + l.map(String.init).joined(separator: ",") + " (UID RFC822.SIZE BODY.PEEK[HEADER.FIELDS (SUBJECT FROM DATE)])")
        return r.compactMap { x -> Head? in
            guard let u = number("UID", x.text), let p = x.parts.first else { return nil }
            let h = Mail.headers(p)
            return Head(uid: u, subject: Mail.words(h["subject"] ?? ""), sender: Mail.name(h["from"] ?? ""), date: Mail.date(h["date"] ?? ""), size: number("RFC822.SIZE", x.text) ?? 0)
        }.sorted { $0.uid > $1.uid }
    }
    func message(_ uid: Int) async throws -> Data? {
        try await run("UID FETCH \(uid) (UID BODY.PEEK[])").first { $0.text.contains("FETCH") }?.parts.first
    }
    func close() async {
        try? await wire.send(Data("z LOGOUT\r\n".utf8))
        wire.close()
    }

    // MARK: الحديث مع الخادم

    private func number(_ k: String, _ s: String) -> Int? { s.range(of: k + " ").flatMap { Int(s[$0.upperBound...].prefix { $0.isNumber }) } }
    private func quote(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }

    private func run(_ c: String) async throws -> [Reply] {
        n += 1
        let tag = "a\(n) "
        try await wire.send(Data((tag + c + "\r\n").utf8))
        var out: [Reply] = []
        while true {
            let r = try await reply()
            guard r.text.hasPrefix(tag) else { out.append(r); continue }
            let s = String(r.text.dropFirst(tag.count))
            if s.hasPrefix("OK") { return out }
            throw Fail.refused(String(s.prefix(160)))
        }
    }
    /// سطر كامل. ما يسبقه طوله بين قوسين يُقرأ كما هو ولو كان فيه أسطر
    private func reply() async throws -> Reply {
        var text = "", parts: [Data] = []
        while true {
            let l = try await line()
            guard let m = l.firstMatch(of: #/\{(\d+)\+?\}$/#), let k = Int(m.1) else { return (text + l, parts) }
            text += l[..<m.range.lowerBound]
            parts.append(try await bytes(k))
        }
    }
    private func line() async throws -> String {
        var from = at
        while true {
            if let i = buf[(buf.startIndex + from)...].firstIndex(of: 10) {
                let k = i - buf.startIndex
                var s = buf[(buf.startIndex + at)..<i]
                if s.last == 13 { s = s.dropLast() }
                at = k + 1
                return String(decoding: s, as: UTF8.self)
            }
            from = buf.count
            let before = at
            try await more()
            from -= before - at
        }
    }
    private func bytes(_ k: Int) async throws -> Data {
        while buf.count - at < k { try await more() }
        let s = buf.startIndex + at
        defer { at += k }
        return Data(buf[s..<(s + k)])
    }
    private func more() async throws {
        if at > 0 { buf = Data(buf[(buf.startIndex + at)...]); at = 0 }
        let d = try await wire.read()
        if d.isEmpty { throw Fail.cut }
        buf.append(d)
    }
}

#if canImport(Network)
import Network

/// اتصال مشفّر بخادم البريد مباشرة، بلا وسيط
final class SecureWire: Wire {
    private let c: NWConnection
    private init(_ c: NWConnection) { self.c = c }

    static func open(_ host: String, _ port: UInt16 = 993) async throws -> SecureWire {
        let p = NWParameters(tls: NWProtocolTLS.Options(), tcp: { let o = NWProtocolTCP.Options(); o.connectionTimeout = 15; return o }())
        let c = NWConnection(host: .init(host), port: .init(rawValue: port)!, using: p)
        try await withCheckedThrowingContinuation { (k: CheckedContinuation<Void, Error>) in
            var done = false
            c.stateUpdateHandler = { s in
                guard !done else { return }
                switch s {
                case .ready: done = true; k.resume()
                case .failed, .cancelled, .waiting: done = true; c.cancel(); k.resume(throwing: Imap.Fail.cut)
                default: break
                }
            }
            c.start(queue: DispatchQueue(label: "khazna.mail"))
        }
        return SecureWire(c)
    }
    func send(_ d: Data) async throws {
        try await withCheckedThrowingContinuation { (k: CheckedContinuation<Void, Error>) in
            c.send(content: d, completion: .contentProcessed { e in if e != nil { k.resume(throwing: Imap.Fail.cut) } else { k.resume() } })
        }
    }
    func read() async throws -> Data {
        try await withCheckedThrowingContinuation { (k: CheckedContinuation<Data, Error>) in
            c.receive(minimumIncompleteLength: 1, maximumLength: 1 << 17) { d, _, end, e in
                if let d, !d.isEmpty { k.resume(returning: d) } else if e != nil || end { k.resume(throwing: Imap.Fail.cut) } else { k.resume(returning: Data()) }
            }
        }
    }
    func close() { c.cancel() }
}
#endif
