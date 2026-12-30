import SwiftUI

/// ملف لكل شخص: الأسماء التي على الوثائق نفسها، بلا إضافة يدوية
struct Person: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let docs: Set<UUID>
    let me: Bool
    var short: String { me ? L("أنا") : name.split(separator: " ").first.map(String.init) ?? name }
}

extension People {
    /// كل من له وثيقة شخصية هنا. من معه تذكرة فقط ليس من العائلة
    static func folk(_ docs: [Doc]) -> [Person] {
        let mine = me(docs)
        var groups: [(name: String, docs: [Doc])] = [(mine, [])]
        for d in docs {
            if d.holder.isEmpty { groups[0].docs.append(d); continue }
            if let i = groups.firstIndex(where: { !$0.name.isEmpty && (score($0.name, d.holder) ?? 0) > 0 }) { groups[i].docs.append(d) }
            // اسم بحروف أخرى لا يُقارن: نتركه لصاحب المحفظة حتى لا يصير شخصًا وهميًا
            else if score(mine, d.holder) == nil { groups[0].docs.append(d) } else { groups.append((d.holder, [d])) }
        }
        return groups.enumerated().filter { i, g in i == 0 || g.docs.contains { !$0.kind.travels } }.map { i, g in Person(name: g.name, docs: Set(g.docs.map(\.id)), me: i == 0) }
    }
}

/// «الكل»، ثم أنت، ثم من تحفظ وثائقهم
struct FolkStrip: View {
    let folk: [Person]
    @Binding var pick: String?
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip(L("الكل"), "person.2.fill", nil)
                ForEach(folk) { p in chip(p.short, p.me ? "person.crop.circle.fill" : "person.fill", p.name) }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier("folk")
    }
    private func chip(_ t: String, _ icon: String, _ id: String?) -> some View {
        let on = pick == id
        return Button { tap(.light); withAnimation(.spring(duration: 0.4, bounce: 0.12)) { pick = id } } label: {
            Label(t, systemImage: icon).font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 14).frame(height: 38)
                .foregroundStyle(on ? Color(.systemBackground) : .primary)
                .background(on ? AnyShapeStyle(.primary) : AnyShapeStyle(Color(.secondarySystemFill)), in: Capsule())
        }
        .buttonStyle(Squeeze(by: 0.95)).accessibilityAddTraits(on ? .isSelected : [])
    }
}
