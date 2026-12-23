import Foundation

/// بحث لا يفرّق بين أ وا، ولا ة وه، ولا الحركات، ولا é وe
enum Find {
    static func fold(_ s: String) -> String {
        let bare = String(String.UnicodeScalarView(s.unicodeScalars.filter { !(0x064B...0x0652).contains($0.value) && $0.value != 0x0670 }))
        var o = bare.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en"))
        for (a, b) in [("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ٱ", "ا"), ("ة", "ه"), ("ى", "ي"), ("ـ", "")] { o = o.replacingOccurrences(of: a, with: b) }
        return String(o.map { c in c.wholeNumberValue.map { Character(String($0)) } ?? c })
    }

    struct Hit: Identifiable { let id = UUID(); let doc: Doc; let page: Int; let text: String }

    /// نتيجة لكل صفحة. ما في الوثائق المقفلة لا يظهر نصه، بل مكانه فقط
    static func run(_ q: String, docs: [Doc], text: [UUID: [String]]) -> [Hit] {
        let f = fold(q.trimmingCharacters(in: .whitespacesAndNewlines))
        guard f.count >= 2 else { return [] }
        var out: [Hit] = []
        for d in docs {
            var named = [d.name, d.kind.name, d.holder].contains { fold($0).contains(f) }
            for (i, p) in (text[d.id] ?? []).enumerated() {
                guard let line = p.split(separator: "\n").first(where: { fold(String($0)).contains(f) }) else { continue }
                out.append(Hit(doc: d, page: i + 1, text: d.sensitive ? "" : clip(String(line), f)))
                named = false
            }
            if named { out.append(Hit(doc: d, page: 0, text: "")) }
        }
        return out
    }
    /// الكلمات القريبة من النتيجة فقط
    private static func clip(_ line: String, _ f: String) -> String {
        let w = line.split(separator: " ").map(String.init)
        guard w.count > 12 else { return line }
        let i = w.firstIndex { fold($0).contains(String(f.split(separator: " ").first ?? "")) } ?? 0
        let a = max(0, i - 5), b = min(w.count, i + 7)
        return (a > 0 ? "… " : "") + w[a..<b].joined(separator: " ") + (b < w.count ? " …" : "")
    }
}
