import Foundation

/// صفحة أو رسالة كما تراها العين: كل صف في سطر، وخلايا الجدول الواحد متجاورة.
/// ومعها البيانات التي تخفيها شركات الطيران والفنادق داخل رسائلها ليقرأها البريد
struct Html {
    var title = ""
    var lines: [String] = []
    var links: [(text: String, url: String)] = []
    var data: [[String: Any]] = []          // schema.org: من JSON-LD ومن خصائص الصفحة معًا
    private var all = false                 // يقرأ المخفي أيضًا

    init(_ s: String) {
        let root = Tree.parse(s)
        var b = Block()
        walk(root, &b)
        lines = b.done()
        collect(root)
    }

    // MARK: ترتيب الأسطر

    private struct Block {
        var out: [String] = []
        var cur = ""
        mutating func text(_ s: String) { cur += s }
        mutating func cut() {
            let t = cur.split(whereSeparator: { $0.isWhitespace || $0 == "\u{200C}" || $0 == "\u{FEFF}" || $0 == "\u{034F}" }).joined(separator: " ")
            if !t.isEmpty { out.append(t) }
            cur = ""
        }
        mutating func done() -> [String] { cut(); return out }
    }

    private static let inline: Set<String> = ["a", "span", "b", "strong", "i", "em", "font", "u", "small", "sup", "sub", "label", "time", "abbr", "code", "mark", "s", "o:p", "big", "bdi", "bdo", "ins", "tt", "cite", "q", "data", "output", "#root"]
    private static let silent: Set<String> = ["script", "style", "head", "title", "noscript", "template", "svg", "select", "option", "iframe", "object", "video", "audio", "canvas", "map"]

    private func walk(_ n: Tree, _ b: inout Block) {
        for k in n.kids {
            if k.tag == "#text" { b.text(k.text); continue }
            if Html.silent.contains(k.tag) || (k.hidden && !all) { continue }
            switch k.tag {
            case "br", "hr": b.cut()
            case "table": b.cut(); b.out += table(k)
            default:
                let block = !Html.inline.contains(k.tag) && k.tag != "img"
                if block { b.cut() }
                walk(k, &b)
                if block { b.cut() }
            }
        }
    }
    private func table(_ t: Tree) -> [String] {
        var out: [String] = []
        for r in rows(t) {
            let cells = r.kids.filter { ($0.tag == "td" || $0.tag == "th") && (all || !$0.hidden) }.map { c -> [String] in var b = Block(); walk(c, &b); return b.done() }.filter { !$0.isEmpty }
            guard cells.count > 1 else { out += cells.first ?? []; continue }
            for i in 0..<cells.map(\.count).max()! { out.append(cells.compactMap { i < $0.count ? $0[i] : nil }.joined(separator: "   ")) }
        }
        return out
    }
    private func rows(_ t: Tree) -> [Tree] { t.kids.flatMap { k in k.hidden && !all ? [] : k.tag == "tr" ? [k] : ["tbody", "thead", "tfoot", "form", "center"].contains(k.tag) ? rows(k) : [] } }

    /// سطر في لوحة: عنصر قائمة أو صف جدول فيه ما نريد، أو أكبر مربع ليس فيه غيره. ومعه آخر تاريخ كُتب قبله.
    /// اللوحات تخفي بقية صفحاتها، فنقرأ المخفي أيضًا
    static func rows(_ s: String, _ mine: (String) -> Bool, alone: (String) -> Bool) -> [(lines: [String], day: DateComponents?)] {
        var out: [(lines: [String], day: DateComponents?)] = [], day: DateComponents?
        func text(_ n: Tree) -> [String] { var h = Html(""); h.all = true; var b = Block(); h.walk(n, &b); return b.done() }
        func nested(_ n: Tree) -> Bool { n.kids.contains { k in (["li", "tr", "article"].contains(k.tag) && mine(text(k).joined(separator: "\n"))) || nested(k) } }
        func go(_ n: Tree) {
            for k in n.kids where !silent.contains(k.tag) {
                if k.tag == "#text" { continue }
                let l = text(k), w = l.joined(separator: "\n")
                guard mine(w) else { if let d = l.lazy.reversed().compactMap({ Days.find($0).last }).first { day = d }; continue }
                if !nested(k), ["li", "tr", "article"].contains(k.tag) || alone(w) { out.append((l, day)) } else { go(k) }
            }
        }
        go(Tree.parse(s))
        return out
    }

    // MARK: البيانات المخفية والروابط

    private mutating func collect(_ n: Tree) {
        for k in n.kids where k.tag != "#text" {
            switch k.tag {
            case "title": if title.isEmpty { title = k.words }
            case "script" where (k.attrs["type"] ?? "").contains("ld+json"):
                if let j = try? JSONSerialization.jsonObject(with: Data(k.text.utf8), options: [.fragmentsAllowed]) { data += Html.flat(j) }
            case "a":
                if let h = k.attrs["href"], h.hasPrefix("http") { links.append((k.words, h)) }
                collect(k)
            default:
                if k.attrs["itemscope"] != nil, k.attrs["itemprop"] == nil { data.append(Html.item(k)) } else { collect(k) }
            }
        }
    }
    private static func flat(_ j: Any) -> [[String: Any]] {
        if let l = j as? [Any] { return l.flatMap(flat) }
        guard let d = j as? [String: Any] else { return [] }
        return (d["@graph"] as? [Any])?.flatMap(flat) ?? [d]
    }
    private static func item(_ n: Tree) -> [String: Any] {
        var d: [String: Any] = ["@type": (n.attrs["itemtype"] ?? "").split(separator: "/").last.map(String.init) ?? ""]
        func look(_ n: Tree) {
            for k in n.kids where k.tag != "#text" {
                if let p = k.attrs["itemprop"] {
                    if k.attrs["itemscope"] != nil { d[p] = item(k); continue }
                    d[p] = d[p] ?? k.attrs["content"] ?? k.attrs["datetime"] ?? k.attrs["href"] ?? k.attrs["src"] ?? k.words
                }
                look(k)
            }
        }
        look(n)
        return d
    }
}

/// شجرة الصفحة. تتسامح مع الوسوم الناقصة، فرسائل البريد مليئة بها
final class Tree {
    let tag: String
    var attrs: [String: String] = [:]
    var kids: [Tree] = []
    var text = ""
    init(_ t: String) { tag = t }

    var words: String {
        var s = ""
        func go(_ n: Tree) { if n.tag == "#text" { s += n.text } else if n.tag == "title" { s += n.text }; n.kids.forEach { go($0); if $0.tag == "br" { s += " " } } }
        go(self)
        return s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
    var hidden: Bool {
        if attrs["hidden"] != nil { return true }
        guard let s = attrs["style"]?.lowercased() else { return false }
        return s.filter { !$0.isWhitespace }.contains("display:none")
    }

    private static let void: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr", "param"]
    private static let raw: Set<String> = ["script", "style", "title", "textarea"]
    /// وسم جديد يقفل ما قبله من نوعه، ولا يتجاوز الحد
    private static let shuts: [String: (Set<String>, Set<String>)] = [
        "td": (["td", "th"], ["tr", "table"]), "th": (["td", "th"], ["tr", "table"]), "tr": (["tr", "td", "th"], ["table"]),
        "tbody": (["tbody", "thead", "tfoot", "tr", "td", "th"], ["table"]), "tfoot": (["tbody", "thead", "tr", "td", "th"], ["table"]),
        "li": (["li"], ["ul", "ol", "table"]), "p": (["p"], ["td", "th", "div", "table"]), "option": (["option"], ["select"]), "dt": (["dt", "dd"], ["dl"]), "dd": (["dt", "dd"], ["dl"])
    ]

    static func parse(_ s: String) -> Tree {
        let b = Array(s.utf8), n = b.count
        let root = Tree("#root")
        var stack = [root], i = 0
        func str(_ a: Int, _ z: Int) -> String { a < z ? String(decoding: b[a..<z], as: UTF8.self) : "" }
        func find(_ w: String, _ from: Int) -> Int? {       // بلا فرق بين الحروف الكبيرة والصغيرة
            let w = Array(w.utf8)
            var k = from
            while k + w.count <= n {
                if (0..<w.count).allSatisfy({ (b[k + $0] | (b[k + $0] >= 65 && b[k + $0] <= 90 ? 32 : 0)) == w[$0] }) { return k }
                k += 1
            }
            return nil
        }
        func isName(_ c: UInt8) -> Bool { (c >= 97 && c <= 122) || (c >= 65 && c <= 90) || (c >= 48 && c <= 57) || c == 45 || c == 58 || c == 95 }
        while i < n {
            guard b[i] == 60 else {
                var j = i
                while j < n, b[j] != 60 { j += 1 }
                let t = Tree("#text"); t.text = entities(str(i, j)); stack.last!.kids.append(t)
                i = j
                continue
            }
            if i + 3 < n, b[i + 1] == 33 {                   // تعليق أو تعريف
                if b[i + 2] == 45, b[i + 3] == 45 { i = find("-->", i + 4).map { $0 + 3 } ?? n } else { i = b[i...].firstIndex(of: 62).map { $0 + 1 } ?? n }
                continue
            }
            if i + 1 < n, b[i + 1] == 47 {                   // إغلاق
                let z = b[i...].firstIndex(of: 62) ?? n
                let name = str(i + 2, z).trimmingCharacters(in: .whitespaces).lowercased()
                if let k = stack.lastIndex(where: { $0.tag == name }), k > 0 { stack.removeSubrange(k...) }
                i = min(n, z + 1)
                continue
            }
            var j = i + 1
            while j < n, isName(b[j]) { j += 1 }
            guard j > i + 1 else {                           // علامة أصغر في نص عادي
                let t = Tree("#text"); t.text = "<"; stack.last!.kids.append(t)
                i += 1
                continue
            }
            let e = Tree(str(i + 1, j).lowercased())
            var closed = false
            while j < n, b[j] != 62 {                        // الخصائص
                if b[j] == 47 { closed = true; j += 1; continue }
                if b[j] <= 32 { j += 1; continue }
                closed = false
                let a = j
                while j < n, b[j] > 32, b[j] != 61, b[j] != 62, b[j] != 47 { j += 1 }
                if j == a { j += 1; continue }
                let key = str(a, j).lowercased()
                while j < n, b[j] <= 32 { j += 1 }
                guard j < n, b[j] == 61 else { e.attrs[key] = ""; continue }
                j += 1
                while j < n, b[j] <= 32 { j += 1 }
                if j < n, b[j] == 34 || b[j] == 39 {
                    let q = b[j], v = j + 1
                    j = b[min(v, n)...].firstIndex(of: q) ?? n
                    e.attrs[key] = entities(str(v, j))
                    j = min(n, j + 1)
                } else {
                    let v = j
                    while j < n, b[j] > 32, b[j] != 62 { j += 1 }
                    e.attrs[key] = entities(str(v, j))
                }
            }
            i = min(n, j + 1)
            if let (same, wall) = shuts[e.tag] {
                var k = stack.count - 1, cut: Int?
                while k > 0, !wall.contains(stack[k].tag) { if same.contains(stack[k].tag) { cut = k }; k -= 1 }
                if let cut { stack.removeSubrange(cut...) }
            }
            stack.last!.kids.append(e)
            if raw.contains(e.tag) {
                let z = find("</" + e.tag, i) ?? n
                e.text = e.tag == "title" || e.tag == "textarea" ? entities(str(i, z)) : str(i, z)
                i = b[z...].firstIndex(of: 62).map { $0 + 1 } ?? n
            } else if !void.contains(e.tag), !(closed && e.tag.contains(":")) { stack.append(e) }
        }
        return root
    }

    private static let names: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "copy": "©", "reg": "®", "euro": "€", "deg": "°", "hellip": "…", "ndash": "–", "mdash": "—", "middot": "·", "bull": "•",
        "rsquo": "’", "lsquo": "‘", "rdquo": "”", "ldquo": "“", "laquo": "«", "raquo": "»", "rarr": "→", "larr": "←", "zwnj": "", "zwj": "", "shy": "", "ensp": " ", "emsp": " ", "thinsp": " ", "times": "×",
        "agrave": "à", "aacute": "á", "acirc": "â", "auml": "ä", "ccedil": "ç", "egrave": "è", "eacute": "é", "ecirc": "ê", "euml": "ë", "igrave": "ì", "iacute": "í", "icirc": "î", "iuml": "ï", "ntilde": "ñ",
        "ograve": "ò", "oacute": "ó", "ocirc": "ô", "ouml": "ö", "ugrave": "ù", "uacute": "ú", "ucirc": "û", "uuml": "ü", "szlig": "ß", "oelig": "œ", "ordm": "º", "ordf": "ª",
        "Agrave": "À", "Aacute": "Á", "Auml": "Ä", "Ccedil": "Ç", "Egrave": "È", "Eacute": "É", "Ecirc": "Ê", "Igrave": "Ì", "Ograve": "Ò", "Ouml": "Ö", "Ugrave": "Ù", "Uuml": "Ü"
    ]
    static func entities(_ s: String) -> String {
        guard s.contains("&") else { return s }
        var out = "", rest = Substring(s)
        while let a = rest.firstIndex(of: "&") {
            out += rest[..<a]
            let tail = rest[rest.index(after: a)...]
            guard let z = tail.prefix(12).firstIndex(of: ";") else { out += "&"; rest = tail; continue }
            let n = String(tail[..<z])
            var hit: String?
            if n.hasPrefix("#x") || n.hasPrefix("#X") { hit = UInt32(n.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) } }
            else if n.hasPrefix("#") { hit = UInt32(n.dropFirst()).flatMap(Unicode.Scalar.init).map { String(Character($0)) } }
            else { hit = names[n] }
            if let hit { out += hit; rest = tail[tail.index(after: z)...] } else { out += "&"; rest = tail }
        }
        return out + rest
    }
}
