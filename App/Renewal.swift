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
                    Need(title: "الرقم الجبائي"), Need(title: "شهادة السكن"), Need(title: "كشوف الراتب أو تصريح الدخل"), Need(title: "وصولات الدفع والطابع")] + later
        }
    }
    /// أوراق للإقامة زدناها بعد أول نسخة: تظهر أيضًا لمن حفظ قائمته قبلها
    private static let later = [Need(title: "إشعار العقد من صاحب العمل"), Need(title: "استمارة الطلب"), Need(title: "أربع صور شمسية")]
    static let version = 2
    static func needs(_ d: Doc) -> [Need] {
        guard let l = d.needs else { return start(d.kind) }
        return d.kind == .residence && (d.needed ?? 1) < version ? l + later.filter { x in !l.contains { $0.title == x.title } } : l
    }
    /// من أين تأتي كل ورقة، ورسمتها
    static func hint(_ t: String) -> String? {
        [
            "جواز سفر صالح": L("نسخة من صفحة البيانات وصفحات التأشيرات"), "بطاقة الإقامة الحالية": L("نسخة من الوجهين"), "عقد العمل": L("أحدث عقد موقّع"),
            "الرقم الجبائي": L("مكتوب على بطاقتك الصحية"), "شهادة السكن": L("عقد الإيجار، أو تصريح ممن يسكنك"), "كشوف الراتب أو تصريح الدخل": L("آخر التصاريح السنوية من صاحب العمل"),
            "وصولات الدفع والطابع": L("الطابع من محل التبغ، والحوالة من مكتب البريد"), "إشعار العقد من صاحب العمل": L("يسمّى يونيلاف، واطلبه من صاحب العمل"),
            "استمارة الطلب": L("في الظرف الأصفر من مكتب البريد"), "أربع صور شمسية": L("تحملها إلى موعد البصمات"),
            "الجواز القديم": L("الأصل ونسخة من صفحة البيانات"), "بطاقة التسجيل القنصلي": L("من القنصلية نفسها"), "مطلب الجواز": L("استمارة تملؤها في القنصلية"), "وصل دفع المعلوم": L("يُدفع في القنصلية"),
            "الرخصة الحالية": L("نسخة من الوجهين"), "موعد الفحص الطبي": L("عند طبيب معتمد للرخص"), "وثيقة تثبت العنوان": L("عقد الإيجار أو فاتورة باسمك")
        ][t]
    }
    static func art(_ n: Need) -> String {
        let t = n.title
        func has(_ l: [String]) -> Bool { l.contains { t.contains($0) } }
        if has(["صور", "صورة"]) { return "photos" }
        if has(["جواز"]), !has(["مطلب"]) { return "passport" }
        if has(["الرقم الجبائي", "الصحية"]) { return "tax" }
        if has(["سكن", "العنوان"]) { return "house" }
        if has(["راتب", "دخل"]) { return "pay" }
        if has(["وصل", "دفع", "طابع"]) { return "receipt" }
        if has(["استمارة", "مطلب", "موعد"]) { return "form" }
        if has(["عقد"]) { return "contract" }
        if has(["بطاقة", "رخصة", "الإقامة"]) { return "card" }
        return "paper"
    }
    /// ورقة عندك باسم آخر تكفي: البطاقة الصحية عليها الرقم الجبائي، وعقد الإيجار يثبت السكن
    private static func suits(_ t: String, _ d: Doc) -> Bool {
        let b = Breed.of(d)
        switch t {
        case "الرقم الجبائي": return b == .health || d.title.contains("الجبائي")
        case "شهادة السكن", "وثيقة تثبت العنوان": return b == .rent || d.title.contains("سكن")
        case "كشوف الراتب أو تصريح الدخل": return b == .salary || b == .tax
        case "إشعار العقد من صاحب العمل": return d.title.contains("إشعار العقد")
        default: return false
        }
    }
    /// آخر يوم لنبدأ، وكم بقي إليه
    static func due(_ d: Doc) -> (last: Date, left: Int, must: Bool)? {
        guard let e = d.expiry else { return nil }
        let c = Calendar.current, last = c.date(byAdding: .day, value: -lead(d.kind).days, to: e) ?? e
        return (last, c.dateComponents([.day], from: c.startOfDay(for: Date()), to: c.startOfDay(for: last)).day ?? 0, d.kind == .residence)
    }
    /// الوثيقة التي نجدّدها تُقبل ولو انتهت، وغيرها يجب أن تكون صالحة
    static func match(_ n: Need, _ d: Doc, _ docs: [Doc]) -> Doc? {
        if let x = docs.first(where: { $0.id == n.doc }) { return x }
        if let k = n.kind {
            if k == d.kind { return docs.first { $0.id == d.id } }
            // عقد العمل لا يسد مكانه عقد إيجار أو زواج
            return docs.first { $0.kind == k && ($0.daysLeft ?? 0) >= 0 && (k != .contract || ![.rent, .marriage].contains(Breed.of($0))) }
        }
        return docs.first { suits(n.title, $0) && ($0.daysLeft ?? 0) >= 0 }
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
        d.needed = Renewal.version
        withAnimation { _ = vault.put(d, pdf: nil, cover: nil) }
    }
}

/// ملف التجديد تحت الصلاحية مباشرة: ما ينقص أولًا، ثم الجاهز. مفتوح حين يقترب الأجل، وقبلها سطر واحد
struct RenewalPanel: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.accessibilityReduceMotion) private var calm
    let id: UUID
    let edit: () -> Void
    @State private var open: Bool?
    @State private var bundle = false
    @State private var fill = 0.0
    @Namespace private var space

    private var doc: Doc? { vault.docs.first { $0.id == id } }

    var body: some View {
        if let doc {
            let l = Renewal.needs(doc), n = Renewal.ready(doc, vault.docs), on = open ?? (doc.validity?.warn == true)
            VStack(alignment: .leading, spacing: 0) {
                head(doc, n, on)
                if on {
                    list(doc, l).transition(.opacity.combined(with: .offset(y: -10)))
                    buttons(doc, l).padding(.top, 14)
                    Text(note(doc.kind)).font(.caption).foregroundStyle(.secondary).padding(.top, 11).padding(.horizontal, 4)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPlate(old: 14, solid: true)
            .onAppear { withAnimation(calm ? nil : .spring(duration: 0.9, bounce: 0.15).delay(0.25)) { fill = part(n) } }
            .onChange(of: part(n)) { _, v in withAnimation(.spring(duration: 0.6, bounce: 0.2)) { fill = v } }
            .sheet(isPresented: $bundle) {
                let have = l.compactMap { Renewal.match($0, doc, vault.docs)?.id }
                OneFile(chosen: have.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }, title: L("ملف تجديد %@", doc.kind.short))
            }
        }
    }
    private func part(_ n: (Int, Int)) -> Double { n.1 == 0 ? 0 : Double(n.0) / Double(n.1) }

    // MARK: الرأس: حلقة وآخر أجل

    private func head(_ d: Doc, _ n: (Int, Int), _ on: Bool) -> some View {
        let full = n.0 == n.1, tint: Color = full ? .green : .orange
        return Button { tap(.light); withAnimation(.spring(duration: 0.45, bounce: 0.14)) { open = !on } } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(.primary.opacity(0.10), lineWidth: 6)
                    Circle().trim(from: 0, to: fill).stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                    if full { Image(systemName: "checkmark").font(.title3.bold()).foregroundStyle(.green).transition(.scale.combined(with: .opacity)) }
                    else {
                        VStack(spacing: -2) {
                            Text(digits(n.0)).font(.headline).monospacedDigit().contentTransition(.numericText())
                            Text(L("من %@", digits(n.1))).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("ملف التجديد")).font(.headline).foregroundStyle(.primary)
                    if let u = Renewal.due(d) {
                        Text(u.left < 0 ? (u.must ? L("قدّم الطلب الآن") : L("ابدأ التجديد الآن")) : u.must ? L("قدّم الطلب قبل %@", dateText(u.last)) : L("ابدأ التجديد قبل %@", dateText(u.last))).font(.subheadline.weight(.semibold)).foregroundStyle(u.left < 60 ? Color.orange : .secondary)
                        Text(full ? L("ملفك كامل") : u.left > 0 ? L("باقي %1$@، وتنقصك %2$@", spanText(days: u.left), papers(n.1 - n.0)) : L("تنقصك %@", papers(n.1 - n.0))).font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Text(full ? L("ملفك كامل") : L("تنقصك %@", papers(n.1 - n.0))).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).rotationEffect(.degrees(on ? 180 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("renewal-head")
    }
    private func papers(_ n: Int) -> String { Lingo.arabic ? (n == 1 ? "ورقة واحدة" : n == 2 ? "ورقتان" : digits(n) + (n < 11 ? " أوراق" : " ورقة")) : digits(n) }

    // MARK: القائمة

    @ViewBuilder private func list(_ d: Doc, _ l: [Need]) -> some View {
        let miss = l.filter { !ok($0, d) }, done = l.filter { ok($0, d) }
        VStack(alignment: .leading, spacing: 0) {
            if !miss.isEmpty { title(L("الناقص"), miss.count, .orange); ForEach(miss, id: \.title) { n in row(n, d, last: n.title == miss.last?.title) } }
            if !done.isEmpty { title(L("الجاهز"), done.count, .green); ForEach(done, id: \.title) { n in row(n, d, last: n.title == done.last?.title) } }
        }
    }
    private func ok(_ n: Need, _ d: Doc) -> Bool { n.done || Renewal.match(n, d, vault.docs) != nil }
    private func title(_ t: String, _ n: Int, _ c: Color) -> some View {
        HStack(spacing: 7) {
            Circle().fill(c).frame(width: 7, height: 7)
            Text(t).foregroundStyle(.secondary)
            Text(digits(n)).monospacedDigit().contentTransition(.numericText())
        }
        .font(.footnote.weight(.semibold)).padding(.top, 17).padding(.bottom, 4).padding(.horizontal, 3)
        .accessibilityAddTraits(.isHeader)
    }
    private func row(_ n: Need, _ d: Doc, last: Bool) -> some View {
        let m = Renewal.match(n, d, vault.docs), on = n.done || m != nil
        return HStack(spacing: 12) {
            Image("Needs/" + Renewal.art(n)).resizable().frame(width: 44, height: 44)
                .frame(width: 50, height: 50)
                .background((on ? Color.green : .orange).opacity(on ? 0.10 : 0.13), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.orange.opacity(on ? 0 : 0.28), lineWidth: 1) }
                .scaleEffect(on ? 1 : 0.98)
            VStack(alignment: .leading, spacing: 1) {
                Text(L(n.title)).fontWeight(.semibold).foregroundStyle(.primary)
                if let s = m.map({ $0.id == d.id ? L("هذه الوثيقة") : $0.name }) ?? (n.done ? L("علّمتها جاهزة") : Renewal.hint(n.title)) { Text(s).font(.footnote).foregroundStyle(.secondary) }
            }
            .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            Image(systemName: on ? "checkmark.circle.fill" : "circle.dashed").font(.system(size: 25)).foregroundStyle(on ? Color.green : .orange).contentTransition(.symbolEffect(.replace)).symbolEffect(.bounce, value: on)
        }
        .frame(minHeight: 66)
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(.primary.opacity(0.07)).frame(height: 0.7).padding(.leading, 62) } }
        .contentShape(Rectangle())
        .matchedGeometryEffect(id: n.title, in: space)
        .onTapGesture { if let m, m.id != d.id { tap(.light); Router.shared.target = .doc(m.id) } else if m == nil { toggle(n) } }
        .contextMenu {
            if m == nil {
                Menu(L("اربطها بوثيقة"), systemImage: "link") { ForEach(vault.docs.filter { $0.kind != .ticket }) { x in Button(x.name, systemImage: x.kind.icon) { change(n) { $0.doc = x.id } } } }
            } else if n.doc != nil { Button(L("افصلها"), systemImage: "link.badge.plus") { change(n) { $0.doc = nil } } }
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .accessibilityValue(on ? L("جاهزة") : L("ناقصة")).accessibilityIdentifier("need-" + n.title)
    }
    private func toggle(_ n: Need) {
        if n.done { tap(.light) } else { haptic(.success) }
        change(n) { $0.done.toggle() }
    }
    private func change(_ n: Need, _ f: (inout Need) -> Void) {
        guard var d = doc else { return }
        var l = Renewal.needs(d)
        guard let i = l.firstIndex(where: { $0.title == n.title }) else { return }
        f(&l[i])
        d.needs = l
        d.needed = Renewal.version
        withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.55, bounce: 0.18)) { _ = vault.put(d, pdf: nil, cover: nil) }
    }

    private func buttons(_ d: Doc, _ l: [Need]) -> some View {
        HStack(spacing: 10) {
            Button { tap(.light); bundle = true } label: { face(L("اجمع الجاهز في ملف واحد")).foregroundStyle(.white).background(Ink.wine, in: RoundedRectangle(cornerRadius: 15, style: .continuous)) }
                .disabled(l.allSatisfy { Renewal.match($0, d, vault.docs) == nil })
            Button { tap(.light); edit() } label: { face(L("عدّل القائمة")).foregroundStyle(.primary).background(.primary.opacity(0.09), in: RoundedRectangle(cornerRadius: 15, style: .continuous)) }
                .accessibilityIdentifier("door-renewal")
        }
        .buttonStyle(Squeeze(by: 0.97))
    }
    private func face(_ t: String) -> some View { Text(t).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.65).padding(.horizontal, 9).frame(maxWidth: .infinity, minHeight: 46) }
    private func note(_ k: DocKind) -> String {
        k == .passport ? L("الأوراق تختلف من قنصلية إلى أخرى، فتأكد منها من قنصليتك قبل الموعد.") : k == .residence ? L("الأوراق المطلوبة تختلف حسب نوع الإقامة، فتأكد منها من مكتب البريد أو مكتب الهجرة.") : L("الأوراق تختلف من بلد إلى آخر، فتأكد منها من المكتب الذي يصدرها.")
    }
}
