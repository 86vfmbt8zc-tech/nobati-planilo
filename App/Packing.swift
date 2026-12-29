import SwiftUI

/// قائمة السفر: ما تضعه في حقيبتك قبل الرحلة. ما تضيفه وتحذفه يبقى لرحلتك القادمة
enum Packing {
    static let store = "packing"
    static let start = ["ملابس", "أدوية", "أدوات النظافة", "شاحن الهاتف", "البطارية المتنقلة في حقيبة اليد", "سماعات", "نقود وبطاقة البنك", "مفاتيح البيت", "هدايا للعائلة"]

    /// أشكال المقابس: أوروبا وشمال أفريقيا واحدة تقريبًا، وبريطانيا والخليج غيرها، وأمريكا واليابان غيرها
    private static func plug(_ a: Airport) -> Int {
        let z = a.tz.identifier
        if ["Europe/London", "Europe/Dublin", "Europe/Malta", "Asia/Nicosia", "Asia/Dubai", "Asia/Qatar", "Asia/Kuwait", "Asia/Bahrain", "Asia/Muscat", "Asia/Riyadh", "Asia/Hong_Kong", "Asia/Singapore", "Asia/Kuala_Lumpur"].contains(z) { return 1 }
        if ["Asia/Tokyo", "Asia/Taipei"].contains(z) || (z.hasPrefix("America/") && !["Argentina", "Santiago", "Sao_Paulo", "Montevideo", "Asuncion"].contains { z.contains($0) }) { return 2 }
        return 0
    }

    /// قائمة رحلة جديدة: قائمتك المعتادة، ومعها محوّل الكهرباء إذا اختلفت المقابس هناك
    static func fresh(_ d: Doc, usual: [String]? = UserDefaults.standard.stringArray(forKey: store)) -> [PackItem] {
        var l = usual ?? start
        if let f = d.flights?.first, let a = f.start, let b = f.end, plug(a) != plug(b), !l.contains(where: { $0.contains("محوّل") }) { l.insert("محوّل كهرباء", at: min(4, l.count)) }
        return l.map { PackItem(title: $0) }
    }
    static func items(_ d: Doc) -> [PackItem] { d.packing ?? fresh(d) }
    static func left(_ d: Doc) -> [PackItem] { items(d).filter { !$0.done } }
    static func count(_ d: Doc) -> (ready: Int, all: Int) { let l = items(d); return (l.filter(\.done).count, l.count) }

    /// ليلة السفر، السابعة مساءً. فارغ: القائمة جاهزة أو فات الوقت
    static func reminder(_ d: Doc, now: Date = Date()) -> (at: Date, title: String, body: String)? {
        guard d.kind == .ticket, let f = d.flights?.first, let go = f.depart, go > now else { return nil }
        let l = left(d), c = Calendar.current
        guard !l.isEmpty, let eve = c.date(byAdding: .day, value: -1, to: go), let at = c.date(bySettingHour: 19, minute: 0, second: 0, of: eve), at > now else { return nil }
        let names = l.prefix(3).map { L($0.title) }.joined(separator: L("، "))
        return (at, L("حقيبتك إلى %@", f.toCity), L("باقي %1$@: %2$@%3$@.", things(l.count), names, (l.count > 3 ? L(" وغيرها") : "")))
    }
    static func things(_ n: Int) -> String {
        guard Lingo.arabic else { return digits(n) }
        return n == 1 ? "غرض واحد" : n == 2 ? "غرضان" : digits(n) + ((3...10).contains(n % 100) ? " أغراض" : " غرضًا")
    }
}

struct PackingView: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var new = ""
    @FocusState private var typing: Bool

    private var doc: Doc? { vault.docs.first { $0.id == id } }

    var body: some View {
        NavigationStack {
            List {
                if let doc {
                    let l = Packing.items(doc), n = Packing.count(doc)
                    Section { header(n) }
                    Section {
                        ForEach(l) { row($0) }
                            .onDelete { i in change(habit: true) { $0.remove(atOffsets: i) } }
                            .onMove { a, b in change(habit: true) { $0.move(fromOffsets: a, toOffset: b) } }
                        HStack {
                            TextField(L("أضف غرضًا"), text: $new).focused($typing).submitLabel(.done).onSubmit(add).accessibilityIdentifier("pack-new")
                            if !new.isEmpty { Button(action: add) { Image(systemName: "plus.circle.fill").font(.title3) }.buttonStyle(.borderless).accessibilityLabel(L("أضف")) }
                        }
                    } footer: { Text(L("اسحب الغرض جانبًا لتحذفه، واضغط عليه مطوّلًا لتغيّر مكانه. ما تغيّره هنا يبقى لرحلتك القادمة.")) }
                    if n.ready > 0 {
                        Section { Button(L("ابدأ من جديد")) { change(habit: false) { l in for i in l.indices { l[i].done = false } } } }
                    }
                }
            }
            .navigationTitle(L("قائمة السفر")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() } } }
        }
        // القائمة تُحفظ مع التذكرة من أول فتح، فلا تتبدّل إذا تغيّرت عاداتك بعدها
        .task { if doc?.packing == nil { change(habit: false) { _ in } } }
    }

    private func header(_ n: (ready: Int, all: Int)) -> some View {
        let done = n.all > 0 && n.ready == n.all
        return HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Color(.tertiarySystemFill), lineWidth: 6)
                Circle().trim(from: 0, to: n.all == 0 ? 0 : Double(n.ready) / Double(n.all)).stroke(done ? Color.green : Color.accentColor, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                Image(systemName: done ? "checkmark" : "suitcase.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(done ? Color.green : Color.accentColor).contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(done ? L("حقيبتك جاهزة") : L("جاهز %1$@ من %2$@", digits(n.ready), digits(n.all))).font(.title3.weight(.semibold)).monospacedDigit()
                if let f = doc?.nextFlight, let s = f.status() { Text(L("رحلة %1$@، %2$@", f.toCity, s)).font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .padding(.vertical, 6)
        .animation(.spring(duration: 0.4), value: n.ready)
        .accessibilityElement(children: .combine).accessibilityIdentifier("pack-count")
    }

    private func row(_ p: PackItem) -> some View {
        Button { change(habit: false) { l in if let i = l.firstIndex(where: { $0.id == p.id || $0.title == p.title }) { l[i].done.toggle() } }; tap(.light) } label: {
            HStack(spacing: 13) {
                Image(systemName: p.done ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(p.done ? Color.green : Color(.tertiaryLabel)).contentTransition(.symbolEffect(.replace))
                Text(L(p.title)).foregroundStyle(p.done ? .secondary : .primary).strikethrough(p.done, color: .secondary)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(p.done ? L("جاهز") : L("ناقص"))
    }

    private func add() {
        let t = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        change(habit: true) { if !$0.contains(where: { Find.fold($0.title) == Find.fold(t) }) { $0.append(PackItem(title: t)) } }
        new = ""
        typing = true
    }
    /// habit: يتغيّر ما تأخذه عادة، لا هذه الرحلة وحدها
    private func change(habit: Bool, _ f: (inout [PackItem]) -> Void) {
        guard var d = doc else { return }
        var l = Packing.items(d)
        f(&l)
        d.packing = l
        withAnimation { _ = vault.put(d, pdf: nil, cover: nil) }
        if habit { UserDefaults.standard.set(l.map(\.title).filter { !$0.contains("محوّل") }, forKey: Packing.store) }
    }
}
