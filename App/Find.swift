import PDFKit
import SwiftUI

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
