import Foundation

/// رسالة بريد كما وصلت، مفكوكة إلى نصها ومرفقاتها
struct Mail {
    struct File: Equatable { var name: String; var type: String; var id: String; var data: Data }
    var subject = ""
    var sender = ""             // الاسم المكتوب، أو العنوان إن لم يُكتب اسم
    var date: Date?
    var html = ""
    var plain = ""
    var files: [File] = []

    init(raw: Data) {
        let (h, body) = Mail.split(raw)
        let head = Mail.headers(h)
        subject = Mail.words(head["subject"] ?? "")
        sender = Mail.name(head["from"] ?? "")
        date = Mail.date(head["date"] ?? "")
        part(head, body, 0)
    }

    private mutating func part(_ h: [String: String], _ body: Data, _ depth: Int) {
        let (type, args) = Mail.value(h["content-type"] ?? "text/plain")
        if type.hasPrefix("multipart/"), let b = args["boundary"], depth < 12 {
            for p in Mail.pieces(body, b) { let (x, y) = Mail.split(p); part(Mail.headers(x), y, depth + 1) }
            return
        }
        let (place, more) = Mail.value(h["content-disposition"] ?? "")
        let name = Mail.words(more["filename"] ?? args["name"] ?? "")
        let d = Mail.decode(body, h["content-transfer-encoding"] ?? "")
        if type == "message/rfc822", depth < 12 {           // رسالة أُعيد إرسالها كمرفق
            let m = Mail(raw: d)
            if html.isEmpty { html = m.html }
            if plain.isEmpty { plain = m.plain }
            files += m.files
        } else if type.hasPrefix("text/"), place != "attachment", name.isEmpty || type == "text/html" || type == "text/plain" {
            let t = Mail.text(d, args["charset"])
            if type == "text/html" { html += t } else if type == "text/plain" { plain += t }
        } else if !d.isEmpty {
            files.append(File(name: name, type: type, id: (h["content-id"] ?? "").trimmingCharacters(in: CharacterSet(charactersIn: " <>")), data: d))
        }
    }

    // MARK: الأجزاء

    /// العناوين ثم سطر فارغ ثم المحتوى
    private static func split(_ d: Data) -> (Data, Data) {
        for sep in [Data([13, 10, 13, 10]), Data([10, 10])] {
            if let r = d.range(of: sep) { return (Data(d[d.startIndex..<r.lowerBound]), Data(d[r.upperBound...])) }
        }
        return (d, Data())
    }
    static func headers(_ d: Data) -> [String: String] {
        var out: [String: String] = [:], last = ""
        for l in String(decoding: d, as: UTF8.self).replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            if let c = l.first, c == " " || c == "\t" { if !last.isEmpty { out[last]! += " " + l.trimmingCharacters(in: .whitespaces) }; continue }
            guard let i = l.firstIndex(of: ":") else { last = ""; continue }
            last = l[..<i].lowercased()
            if out[last] != nil { last = ""; continue }
            out[last] = l[l.index(after: i)...].trimmingCharacters(in: .whitespaces)
        }
        return out
    }
    private static func pieces(_ d: Data, _ b: String) -> [Data] {
        let mark = Data(("--" + b).utf8)
        var at: [Range<Data.Index>] = [], from = d.startIndex
        while let r = d.range(of: mark, in: from..<d.endIndex) {
            if r.lowerBound == d.startIndex || d[r.lowerBound - 1] == 10 { at.append(r) }
            from = r.upperBound
        }
        return zip(at, at.dropFirst()).compactMap { a, z in
            guard let nl = d[a.upperBound..<z.lowerBound].firstIndex(of: 10) else { return nil }
            var end = z.lowerBound - 1                                   // السطر الذي قبل العلامة ليس من المحتوى
            if end > nl, d[end - 1] == 13 { end -= 1 }
            return nl + 1 <= end ? Data(d[(nl + 1)..<end]) : Data()
        }
    }
    /// text/html; charset="utf-8"
    private static func value(_ s: String) -> (String, [String: String]) {
        var parts: [String] = [], cur = "", quoted = false
        for c in s { if c == "\"" { quoted.toggle() }; if c == ";", !quoted { parts.append(cur); cur = "" } else { cur.append(c) } }
        parts.append(cur)
        var args: [String: String] = [:], long: [String: [(Int, String)]] = [:]
        for p in parts.dropFirst() {
            guard let i = p.firstIndex(of: "=") else { continue }
            var k = p[..<i].trimmingCharacters(in: .whitespaces).lowercased()
            var v = p[p.index(after: i)...].trimmingCharacters(in: .whitespaces)
            if v.count > 1, v.hasPrefix("\""), v.hasSuffix("\"") { v = String(v.dropFirst().dropLast()) }
            if k.hasSuffix("*") {                                        // filename*=UTF-8''%D8%AA
                k.removeLast()
                if let q = v.range(of: "''") { v = String(v[q.upperBound...]) }
                v = v.removingPercentEncoding ?? v
            }
            if let star = k.lastIndex(of: "*"), let n = Int(k[k.index(after: star)...]) { long[String(k[..<star]), default: []].append((n, v)) } else { args[k] = v }
        }
        for (k, l) in long { args[k] = l.sorted { $0.0 < $1.0 }.map(\.1).joined() }
        return (parts[0].trimmingCharacters(in: .whitespaces).lowercased(), args)
    }

    // MARK: الترميز

    private static func decode(_ d: Data, _ how: String) -> Data {
        switch how.trimmingCharacters(in: .whitespaces).lowercased() {
        case "base64": return Data(base64Encoded: d, options: .ignoreUnknownCharacters) ?? Data()
        case "quoted-printable": return quoted(d)
        default: return d
        }
    }
    static func quoted(_ d: Data, word: Bool = false) -> Data {
        let b = [UInt8](d)
        var out = Data(capacity: b.count), i = 0
        func hex(_ c: UInt8) -> UInt8? { c >= 48 && c <= 57 ? c - 48 : c >= 65 && c <= 70 ? c - 55 : c >= 97 && c <= 102 ? c - 87 : nil }
        while i < b.count {
            if b[i] == 61 {
                if i + 2 < b.count, let x = hex(b[i + 1]), let y = hex(b[i + 2]) { out.append(x << 4 | y); i += 3; continue }
                if i + 1 < b.count, b[i + 1] == 10 { i += 2; continue }
                if i + 2 < b.count, b[i + 1] == 13, b[i + 2] == 10 { i += 3; continue }
            }
            out.append(word && b[i] == 95 ? 32 : b[i])
            i += 1
        }
        return out
    }
    static func text(_ d: Data, _ charset: String?) -> String {
        let c = (charset ?? "utf-8").lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
        if c == "utf-8" || c == "utf8" || c == "us-ascii" { return String(decoding: d, as: UTF8.self) }
        return encoding(c).flatMap { String(data: d, encoding: $0) } ?? String(data: d, encoding: .utf8) ?? String(decoding: d, as: UTF8.self)
    }
    private static func encoding(_ c: String) -> String.Encoding? {
        #if canImport(Darwin)
        let e = CFStringConvertIANACharSetNameToEncoding(c as CFString)
        return e == kCFStringEncodingInvalidId ? nil : String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(e))
        #else
        return ["iso-8859-1": .isoLatin1, "iso-8859-15": .isoLatin1, "windows-1252": .windowsCP1252, "iso-8859-2": .isoLatin2, "windows-1250": .windowsCP1250][c]
        #endif
    }
    /// =?UTF-8?B?2KrYsA==?=
    static func words(_ s: String) -> String {
        let one = #/=\?([^?\s]+)\?([bBqQ])\?([^?]*)\?=/#
        // كلمتان مرمّزتان متتاليتان: الفراغ بينهما ليس من النص
        let s = s.replacing(#/\?=\s+=\?/#, with: "?==?")
        return s.replacing(one) { m in
            let d = Data(m.3.utf8)
            return text(m.2.lowercased() == "b" ? decode(d, "base64") : quoted(d, word: true), String(m.1).components(separatedBy: "*").first)
        }.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    /// "Nouvelair" <a@b.c> ← Nouvelair
    static func name(_ s: String) -> String {
        guard let i = s.lastIndex(of: "<") else { return words(s) }
        let n = words(s[..<i].trimmingCharacters(in: CharacterSet(charactersIn: " \"\t")))
        return n.isEmpty ? s[i...].trimmingCharacters(in: CharacterSet(charactersIn: "<> ")) : n.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
    }
    static func date(_ s: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        let s = s.replacing(#/\s*\(.*\)\s*$/#, with: "").trimmingCharacters(in: .whitespaces)
        for p in ["EEE, d MMM yyyy HH:mm:ss Z", "d MMM yyyy HH:mm:ss Z", "EEE, d MMM yyyy HH:mm Z", "EEE, d MMM yyyy HH:mm:ss zzz"] { f.dateFormat = p; if let d = f.date(from: s) { return d } }
        return nil
    }
}
