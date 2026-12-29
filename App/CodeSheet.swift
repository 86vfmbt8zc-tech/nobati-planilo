import SwiftUI

/// الرمز كبيرًا على أبيض، والشاشة بأقصى إضاءة حتى يقرأه أي ماسح
struct CodeSheet: View {
    let doc: Doc
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var pick = 0
    @State private var before: CGFloat?

    private struct Item { let name: String; let code: DocCode; let note: String }
    private var items: [Item] {
        var l: [Item] = []
        for (i, c) in (doc.codes ?? []).enumerated() {
            l.append(Item(name: (doc.codes?.count ?? 0) > 1 ? L("الأصلي %@", digits(i + 1)) : L("الأصلي"), code: c, note: L("الرمز المطبوع على الوثيقة نفسها.")))
        }
        if let c = CodeArt.card(doc) { l.append(Item(name: L("بياناتي"), code: c, note: L("الاسم والرقم والصلاحية. أي هاتف يقرؤها بالكاميرا."))) }
        if let c = CodeArt.bars(doc) { l.append(Item(name: L("الرقم"), code: c, note: L("الرقم وحده، لقارئ الخطوط."))) }
        return l
    }
    static func has(_ d: Doc) -> Bool { d.codes?.isEmpty == false || CodeArt.card(d) != nil }

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                if items.count > 1 {
                    Picker(L("الرمز"), selection: $pick) { ForEach(items.indices, id: \.self) { Text(items[$0].name).tag($0) } }.pickerStyle(.segmented)
                }
                Spacer(minLength: 0)
                if items.indices.contains(pick) {
                    let it = items[pick]
                    if let im = CodeArt.image(it.code) {
                        Image(uiImage: im).interpolation(.none).resizable().scaledToFit()
                            .frame(maxWidth: 300, maxHeight: it.code.shape == .bars || it.code.shape == .pdf417 ? 150 : 300)
                            .padding(22)
                            .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .accessibilityLabel(L("رمز %@", it.name)).accessibilityIdentifier("code")
                    } else { ContentUnavailableView(L("تعذّر رسم الرمز"), systemImage: "qrcode") }
                    Text(it.note).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                Spacer(minLength: 0)
                Text(L("للتعبئة السريعة فقط. لا يحل محل الوثيقة نفسها.")).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(20)
            .navigationTitle(doc.name).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() } } }
        }
        .presentationDetents([.large])
        .onAppear { bright(true) }
        .onDisappear { bright(false) }
        .onChange(of: phase) { _, p in bright(p == .active) }
    }

    private func bright(_ on: Bool) {
        if on, before == nil { before = UIScreen.main.brightness; UIScreen.main.brightness = 1 }
        if !on, let b = before { UIScreen.main.brightness = b; before = nil }
    }
}
