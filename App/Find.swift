import PDFKit
import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    /// الوثيقة، ورقم الصفحة من واحد أو صفر، والكلمة
    let open: (Doc, Int, String) -> Void
    @State private var q = Demo.query
    @State private var active = !Demo.on

    var body: some View {
        NavigationStack {
            let hits = Find.run(q, docs: vault.docs, text: vault.text)
            List(hits) { h in
                Button { dismiss(); open(h.doc, h.page, q) } label: {
                    HStack(alignment: .top, spacing: 13) {
                        Image(systemName: h.doc.kind.icon).foregroundStyle(h.doc.kind == .passport ? Color.accentColor : h.doc.color).frame(width: 26)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(h.doc.name).foregroundStyle(.primary)
                            if !h.text.isEmpty { Text(SearchView.lit(h.text, q)).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
                            if h.page > 0 {
                                Text((h.doc.sensitive ? "وثيقة مقفلة، " : "") + "صفحة " + digits(h.page)).font(.footnote).foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
                .accessibilityIdentifier("hit")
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

    /// الكلمة التي كتبتها أوضح من بقية السطر
    static func lit(_ t: String, _ q: String) -> AttributedString {
        var a = AttributedString(t)
        for r in Find.marks(t, q) {
            let i = a.characters.index(a.startIndex, offsetBy: r.lowerBound), j = a.characters.index(a.startIndex, offsetBy: r.upperBound)
            a[i..<j].font = .subheadline.weight(.bold)
            a[i..<j].foregroundColor = .primary
            a[i..<j].backgroundColor = Color.yellow.opacity(0.35)
        }
        return a
    }
}

extension Paper {
    /// مكان الكلمة في الصفحة، بالنسب من أعلى اليسار. من النص نفسه إذا كان في الملف، وإلا من صورة الصفحة
    static func find(_ q: String, in u: URL, page i: Int) async -> [CGRect] {
        guard Find.fold(q).count >= 2, let d = PDFDocument(url: u), let p = d.page(at: i) else { return [] }
        let b = p.bounds(for: .cropBox)
        if let t = p.string, t.trimmingCharacters(in: .whitespacesAndNewlines).count > 20 {
            guard p.rotation == 0 else { return [] }
            var out: [CGRect] = []
            for m in Find.marks(t, q).prefix(40) {
                let a = t.index(t.startIndex, offsetBy: m.lowerBound), z = t.index(t.startIndex, offsetBy: m.upperBound)
                guard let r = p.selection(for: NSRange(a..<z, in: t))?.bounds(for: p), r.width > 0.5, r.height > 0.5 else { continue }
                let x: CGFloat = (r.minX - b.minX) / b.width, y: CGFloat = 1 - (r.maxY - b.minY) / b.height
                out.append(CGRect(x: x, y: y, width: r.width / b.width, height: r.height / b.height))
            }
            return out
        }
        let words = await DocReader.boxes(draw(p, side: 2200))
        var out: [CGRect] = []
        for (t, box) in words {
            let n = CGFloat(max(1, t.count)), rtl = Find.arabic(t) * 2 > t.count
            // نقدّر مكان الكلمة داخل السطر من ترتيب حروفها
            for m in Find.marks(t, q) {
                let a = CGFloat(m.lowerBound) / n, w = CGFloat(m.count) / n
                let x: CGFloat = box.minX + box.width * (rtl ? 1 - a - w : a)
                out.append(CGRect(x: x, y: 1 - box.maxY, width: box.width * w, height: box.height))
            }
        }
        return out
    }
}

/// علامة صفراء فوق الكلمة، تظهر بعد فتح الصفحة
struct Highlights: View {
    let spots: [CGRect]
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        GeometryReader { g in
            ForEach(Array(spots.enumerated()), id: \.offset) { _, r in
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Color.yellow.opacity(0.42)).blendMode(.multiply)
                    .overlay { RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(Color.orange.opacity(0.75), lineWidth: 1) }
                    .frame(width: max(8, r.width * g.size.width + 6), height: max(8, r.height * g.size.height + 5))
                    .scaleEffect(on || calm ? 1 : 1.8).opacity(on ? 1 : 0)
                    .position(x: r.midX * g.size.width, y: r.midY * g.size.height)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false).accessibilityElement().accessibilityLabel(spots.isEmpty ? "" : "الكلمة معلّمة في الصفحة").accessibilityIdentifier("marks").accessibilityHidden(spots.isEmpty)
        .onAppear { withAnimation(.spring(duration: 0.5, bounce: 0.25)) { on = true } }
    }
}
