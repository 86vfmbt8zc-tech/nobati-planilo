import PDFKit
import SwiftUI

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

struct SearchView: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    let open: (Doc) -> Void
    @State private var q = Demo.query
    @State private var active = !Demo.on

    var body: some View {
        NavigationStack {
            let hits = Find.run(q, docs: vault.docs, text: vault.text)
            List(hits) { h in
                Button { dismiss(); open(h.doc) } label: {
                    HStack(alignment: .top, spacing: 13) {
                        Image(systemName: h.doc.kind.icon).foregroundStyle(h.doc.kind == .passport ? Color.accentColor : h.doc.color).frame(width: 26)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(h.doc.name).foregroundStyle(.primary)
                            if !h.text.isEmpty { Text(h.text).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
                            if h.page > 0 {
                                Text((h.doc.sensitive ? "وثيقة مقفلة، " : "") + "صفحة " + digits(h.page)).font(.footnote).foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
            }
            .overlay {
                if hits.isEmpty {
                    if Find.fold(q).count < 2 { ContentUnavailableView("ابحث داخل وثائقك", systemImage: "text.magnifyingglass", description: Text("اكتب كلمة من عقد أو تأمين أو أي ورقة، ويظهر لك أين هي.")) }
                    else { ContentUnavailableView("لا نتائج", systemImage: "magnifyingglass", description: Text(vault.reading ? "ما زلنا نقرأ بعض الوثائق. جرّب بعد قليل." : "جرّب كلمة أخرى أو بلغة الوثيقة نفسها.")) }
                }
            }
            .searchable(text: $q, isPresented: $active, placement: .navigationBarDrawer(displayMode: .always), prompt: "كلمة داخل الوثائق")
            .navigationTitle("بحث").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } } }
        }
    }
}
