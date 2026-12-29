import SwiftUI

private extension DocKind {
    var renewed: String { [.passport: L("الجواز"), .residence: L("الإقامة"), .license: L("الرخصة"), .identity: L("البطاقة")][self] ?? short }
    /// «الجواز ينتهي 3 مايو»
    func ends(_ d: String) -> String { self == .passport ? L("%1$@ ينتهي %2$@", renewed, d) : L("%1$@ تنتهي %2$@", renewed, d) }
}

/// ملف التجديد: ما هو جاهز وما ينقص، ومتى آخر أجل
struct Renewal: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var new = ""
    @State private var bundle = false

    private var doc: Doc? { vault.docs.first { $0.id == id } }

    static func applies(_ k: DocKind) -> Bool { [.passport, .residence, .identity, .license].contains(k) }
    /// أول قائمة لكل نوع. تعدّلها أنت، فالأوراق تختلف من مكتب إلى آخر
    static func start(_ k: DocKind) -> [Need] {
        switch k {
        case .passport:
            return [Need(title: "الجواز القديم", kind: .passport), Need(title: "بطاقة التسجيل القنصلي"), Need(title: "بطاقة الإقامة", kind: .residence), Need(title: "بطاقة التعريف", kind: .identity),
                    Need(title: "صور شمسية بخلفية بيضاء، ٣٫٥ × ٤٫٥ سم".westernIfNeeded), Need(title: "مطلب الجواز"), Need(title: "وصل دفع المعلوم")]
        case .license:
            return [Need(title: "الرخصة الحالية", kind: .license), Need(title: "جواز أو بطاقة هوية صالحة", kind: .passport), Need(title: "الرقم الجبائي"), Need(title: "صورة شمسية حديثة"),
                    Need(title: "وصل دفع معاليم الرخصة"), Need(title: "موعد الفحص الطبي")]
        case .identity:
            return [Need(title: "البطاقة الحالية", kind: .identity), Need(title: "صور شمسية حديثة"), Need(title: "وثيقة تثبت العنوان"), Need(title: "وصل الدفع أو الطابع")]
        default:
            return [Need(title: "جواز سفر صالح", kind: .passport), Need(title: "بطاقة الإقامة الحالية", kind: .residence), Need(title: "عقد العمل", kind: .contract),
                    Need(title: "الرقم الجبائي"), Need(title: "شهادة السكن"), Need(title: "كشوف الراتب أو تصريح الدخل"), Need(title: "وصولات الدفع والطابع")]
        }
    }
    static func needs(_ d: Doc) -> [Need] { d.needs ?? start(d.kind) }
    /// الوثيقة التي نجدّدها تُقبل ولو انتهت، وغيرها يجب أن تكون صالحة
    static func match(_ n: Need, _ d: Doc, _ docs: [Doc]) -> Doc? {
        docs.first { $0.id == n.doc } ?? n.kind.flatMap { k in k == d.kind ? docs.first { $0.id == d.id } : docs.first { $0.kind == k && ($0.daysLeft ?? 0) >= 0 } }
    }
    static func ready(_ d: Doc, _ docs: [Doc]) -> (Int, Int) { let l = needs(d); return (l.filter { $0.done || match($0, d, docs) != nil }.count, l.count) }

    /// كم يومًا قبل الانتهاء نبدأ، ولماذا
    static func lead(_ k: DocKind) -> (days: Int, why: String) {
        switch k {
        case .passport: return (210, L("دول كثيرة لا تقبل جوازًا بقي له أقل من ستة أشهر، فابدأ قبلها بشهر."))
        case .residence: return (60, L("في إيطاليا يُطلب التجديد قبل ستين يومًا على الأقل من انتهاء الإقامة."))
        default: return (60, L("شهران يكفيان للموعد والأوراق."))
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let doc {
                    if let e = doc.expiry { deadline(e, doc.kind) }
                    let n = Renewal.ready(doc, vault.docs)
                    Section {
                        ForEach(Renewal.needs(doc)) { need in row(need, doc) }
                            .onDelete { i in change { $0.remove(atOffsets: i) } }
                        HStack {
                            TextField(L("أضف ورقة أخرى"), text: $new).onSubmit(add)
                            if !new.isEmpty { Button(action: add) { Image(systemName: "plus.circle.fill").font(.title3) }.buttonStyle(.borderless).accessibilityLabel(L("أضف")) }
                        }
                    } header: { Text(L("جاهز %1$@ من %2$@", digits(n.0), digits(n.1))) } footer: {
                        Text(L("قائمة للبداية، عدّلها كما تحب. %@", (doc.kind == .passport ? L("الأوراق تختلف من قنصلية إلى أخرى، فتأكد منها من قنصليتك قبل الموعد.") : doc.kind == .residence ? L("الأوراق المطلوبة تختلف حسب نوع الإقامة، فتأكد منها من مكتب البريد أو مكتب الهجرة.") : L("الأوراق تختلف من بلد إلى آخر، فتأكد منها من المكتب الذي يصدرها."))))
                    }
                    Section {
                        Button { bundle = true } label: { Label(L("اجمع الجاهز في ملف واحد"), systemImage: "doc.on.doc") }
                            .disabled(Renewal.needs(doc).allSatisfy { Renewal.match($0, doc, vault.docs) == nil })
                    }
                }
            }
            .navigationTitle(L("ملف التجديد")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() } } }
        }
        .sheet(isPresented: $bundle) {
            if let doc {
                let l = Renewal.needs(doc).compactMap { Renewal.match($0, doc, vault.docs)?.id }
                OneFile(chosen: l.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }, title: L("ملف تجديد %@", doc.kind.renewed))
            }
        }
    }

    private func deadline(_ e: Date, _ k: DocKind) -> some View {
        let lead = Renewal.lead(k), last = Calendar.current.date(byAdding: .day, value: -lead.days, to: e) ?? e
        let left = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: last)).day ?? 0
        let must = k == .residence
        return Section {
            VStack(alignment: .leading, spacing: 4) {
                Text(left < 0 ? (must ? L("قدّم الطلب الآن") : L("ابدأ التجديد الآن")) : (must ? L("قدّم الطلب قبل %@", dateText(last)) : L("ابدأ التجديد قبل %@", dateText(last)))).font(.title3.weight(.semibold)).foregroundStyle(left < 30 ? Color.orange : .primary)
                Text(left > 0 ? L("باقي %1$@، و%2$@", spanText(days: left), k.ends(dateText(e))) : k.ends(dateText(e))).font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        } footer: { Text(lead.why) }
    }

    private func row(_ n: Need, _ d: Doc) -> some View {
        let m = Renewal.match(n, d, vault.docs), ok = n.done || m != nil
        return HStack(spacing: 13) {
            Button { change { l in if let i = l.firstIndex(where: { $0.id == n.id || $0.title == n.title }) { l[i].done.toggle() } } } label: {
                Image(systemName: ok ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(ok ? Color.green : Color(.tertiaryLabel)).contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.borderless).disabled(m != nil).accessibilityLabel(ok ? L("جاهزة") : L("ناقصة"))
            VStack(alignment: .leading, spacing: 2) {
                Text(L(n.title))
                if let m, m.name != n.title { Text(m.name).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer()
            if m == nil {
                Menu {
                    ForEach(vault.docs.filter { $0.kind != .ticket }) { x in
                        Button(x.name, systemImage: x.kind.icon) { change { l in if let i = l.firstIndex(where: { $0.id == n.id || $0.title == n.title }) { l[i].doc = x.id } } }
                    }
                } label: { Image(systemName: "link").frame(width: 34, height: 34) }.accessibilityLabel(L("اربطها بوثيقة"))
            }
        }
    }

    private func add() {
        let t = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        change { $0.append(Need(title: t)) }
        new = ""
    }
    private func change(_ f: (inout [Need]) -> Void) {
        guard var d = doc else { return }
        var l = Renewal.needs(d)
        f(&l)
        d.needs = l
        withAnimation { _ = vault.put(d, pdf: nil, cover: nil) }
    }
}
