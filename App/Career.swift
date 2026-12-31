import SwiftUI

/// شهادة الخبرة: من أصدرها، ومن متى تعمل فيها، وماذا تعمل، ومن يؤكدها. كله مما كُتب في الورقة
enum Career {
    static let branch = "الفرع", issued = "تاريخ الإصدار", place = "المكان", signer = "الموقّع", duties = "المهام", phone = "الهاتف", mail = "البريد", site = "الموقع", now = "مستمر"
    /// تُعرض في لوحتها، لا مع بقية المعلومات
    static let hidden: Set<String> = [duties, phone, mail, site, now, "البداية", "النهاية", Breed.school, branch]

    private static let houses = ["معهد", "مؤسسة", "شركة", "مدرسة", "جامعة", "مركز", "أكاديمية", "كلية", "فندق", "مطعم", "مستشفى"]
    private static let jobs = ["مدرس", "مدرب", "مسؤول", "مسوول", "مبرمج", "مهندس", "مشرف", "فني", "مطور", "مصمم", "محاسب", "مدير", "طباخ", "نادل", "سائق", "مترجم"]

    /// أرقام المشرق كالمغرب، وبلا تطويل
    private static func plain(_ s: String) -> String { String(s.filter { $0 != "ـ" }.map { c in c.isASCII ? c : c.wholeNumberValue.map { Character(String($0)) } ?? c }) }
    private static func has(_ s: String, _ l: [String]) -> Bool { let t = Find.fold(s); return l.contains { t.contains(Find.fold($0)) } }

    /// فارغ: ليست شهادة خبرة
    static func read(_ raw: [String]) -> [Fact]? {
        let rows = raw.map(plain), cells = rows.flatMap { $0.components(separatedBy: "   ") }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard cells.contains(where: { has($0, ["شهادة خبرة", "شهادة عمل", "work experience certificate", "certificate of employment", "attestato di servizio", "attestation de travail", "arbeitszeugnis"]) }) else { return nil }
        var out: [Fact] = []
        func add(_ n: String, _ v: String, day: Date? = nil) { if !out.contains(where: { $0.name == n }), day != nil || !v.isEmpty { out.append(Fact(name: n, value: v, day: day)) } }

        // من أصدرها: أول اسم مؤسسة في أعلى الورقة، وفرعها بين قوسين
        for c in cells.prefix(10) {
            let bare = c.replacing(#/\(.*?\)/#, with: "").trimmingCharacters(in: .whitespaces)
            guard houses.contains(where: { bare.hasPrefix($0) }), (6...46).contains(bare.count) else { continue }
            add(Breed.school, bare)
            if let m = c.firstMatch(of: #/\((.*?)\)/#) { add(branch, String(m.1).replacingOccurrences(of: "فرع", with: "").trimmingCharacters(in: .whitespaces)) }
            break
        }
        // كل تاريخ بما قبله من كلام
        var rest: [(Date, Int)] = []
        for (i, c) in cells.enumerated() {
            guard let d = DocReader.dates(c).first else { continue }
            if has(c, ["مولود", "ميلاد", "born", "nato", "né le", "geboren"]) { continue }
            if has(c, ["بدءا", "ابتداء", "اعتبارا", "منذ", "من تاريخ", "من التاريخ", "since", "dal ", "depuis", "seit"]) { add("البداية", "", day: d) }
            else if has(c, ["حتى تاريخ", "إلى غاية", "لغاية", "until", "fino al", "jusqu", "bis zum"]) { add("النهاية", "", day: d) }
            else { rest.append((d, i)) }
        }
        if let last = rest.last { add(issued, "", day: last.0) }
        if out.contains(where: { $0.name == "البداية" }), !out.contains(where: { $0.name == "النهاية" }), has(rows.joined(separator: " "), ["ما يزال", "لا يزال", "ما زال", "مازال", "حتى الآن", "الوقت الحالي", "currently", "tuttora", "à ce jour"]) { add(now, "1") }
        // المدينة والبلد أسفل الورقة، ثم من وقّعها
        for c in cells.suffix(12) { if let m = c.firstMatch(of: #/^(\p{Arabic}{3,14}) ?[\-–،,] ?(\p{Arabic}{3,14})$/#) { add(place, "\(m.1)، \(m.2)"); break } }
        if let i = cells.lastIndex(where: { has($0, ["المدير العام", "المدير", "الرئيس", "رئيس المؤسسة"]) && $0.count < 24 }) {
            for c in cells[(i + 1)...].prefix(3) where c.wholeMatch(of: #/\p{Arabic}{2,14}(?: \p{Arabic}{2,14}){1,3}/#) != nil { add(signer, c); break }
        }
        // المهام المكتوبة نقطة نقطة
        var l: [String] = []
        for c in cells {
            var t = c.trimmingCharacters(in: CharacterSet(charactersIn: "•·●▪◦-–*. :،"))
            guard jobs.contains(where: { t.hasPrefix($0 + " ") }), t.count > 9 else { continue }
            // الاسم اللاتيني الطويل يُختصر إلى رمزه
            t = t.replacing(#/[A-Za-z][A-Za-z+ ]{7,}/#) { m in let w = m.0.split(separator: " ").first.map(String.init) ?? ""; return w.count > 1 && w == w.uppercased() ? w : "" }
            t = t.replacing(#/\(.*?\)/#, with: "").split(separator: " ").joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " .:،"))
            if !l.contains(t) { l.append(String(t.prefix(64))) }
        }
        if !l.isEmpty { add(duties, l.prefix(9).joined(separator: " • ")) }
        // من تتصل به لتتأكد منها
        let all = rows.joined(separator: " ")
        if let m = all.firstMatch(of: #/\(?\+\(?\d{1,3}\)?[\d \-]{6,14}\d/#) { add(phone, String(m.0).filter { $0.isNumber || $0 == "+" }) }
        if let m = all.firstMatch(of: #/[\w.\-]+@[\w\-]+\.[A-Za-z.]{2,}/#) { add(mail, String(m.0).lowercased()) }
        if let m = all.firstMatch(of: #/[Ww]{3}\.[\w\-]+\.[A-Za-z.]{2,}/#) { add(site, String(m.0).lowercased()) }
        return out
    }
}

extension Doc {
    var career: Bool { fact(Career.duties) != nil || (fact(Breed.school) != nil && fact("البداية")?.day != nil) }
    var duties: [String] { fact(Career.duties)?.value.components(separatedBy: " • ").filter { !$0.isEmpty } ?? [] }
}

/// خبرتك من الورقة: كم هي، وماذا تعمل، ومن يؤكدها
struct CareerPanel: View {
    let doc: Doc
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var on = false
    @State private var wide = false
    @State private var copied = false

    private var start: Date? { doc.fact("البداية")?.day }
    private var end: Date? { doc.fact("النهاية")?.day ?? doc.fact(Career.issued)?.day }
    private var still: Bool { doc.fact(Career.now) != nil }
    private func days(_ a: Date, _ b: Date) -> Int { max(0, Calendar.current.dateComponents([.day], from: a, to: b).day ?? 0) }

    var body: some View {
        VStack(spacing: 0) {
            if let s = doc.fact(Breed.school)?.value {
                HStack(spacing: 13) {
                    Image(systemName: "building.columns.fill").font(.system(size: 17)).foregroundStyle(Color.accentColor).frame(width: 42, height: 42).background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L(Breed.school)).font(.footnote).foregroundStyle(.secondary)
                        Text(s).fontWeight(.semibold).lineLimit(2).minimumScaleFactor(0.8)
                        if let b = doc.fact(Career.branch)?.value { Text(L("فرع %@", b)).font(.footnote).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16).padding(.vertical, 13)
                Divider().padding(.leading, 16)
            }
            if let start, let end, end > start { time(start, end); Divider().padding(.leading, 16) }
            if !doc.duties.isEmpty { work; Divider().padding(.leading, 16) }
            proof
        }
        .glassPlate(old: 14, solid: true)
        .accessibilityIdentifier("career")
        .onAppear { withAnimation(calm || Demo.still ? nil : .spring(duration: 1.1, bounce: 0.05).delay(0.25)) { on = true } }
    }

    /// خط من يوم بدأت إلى يوم صدرت، ثم إلى اليوم إن كنت ما زلت فيها
    private func time(_ a: Date, _ b: Date) -> some View {
        let full = max(1, days(a, still ? Date() : b)), part = CGFloat(min(1, Double(days(a, b)) / Double(full)))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("الخبرة المكتوبة في الشهادة")).font(.footnote).foregroundStyle(.secondary)
                    Text(spanText(days: days(a, b))).font(.title2.weight(.bold))
                }
                Spacer(minLength: 8)
                if still, days(b, Date()) > 15 {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(L("وحتى اليوم")).font(.footnote).foregroundStyle(.secondary)
                        Text(spanText(days: full)).fontWeight(.semibold)
                    }
                }
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.10))
                    Capsule().fill(Color.accentColor.opacity(0.35)).frame(width: on ? g.size.width : 0)
                    Capsule().fill(Color.accentColor).frame(width: on ? g.size.width * part : 0)
                    if still { Circle().fill(.background).frame(width: 12, height: 12).overlay { Circle().strokeBorder(Color.accentColor, lineWidth: 3) }.offset(x: max(0, g.size.width * part - 6)).opacity(on ? 1 : 0) }
                }
            }
            .frame(height: 8)
            HStack { Text(dateText(a)); Spacer(); Text(dateText(b)) }.font(.footnote).foregroundStyle(.secondary)
        }
        .padding(16)
    }

    private var work: some View {
        let l = doc.duties
        return VStack(alignment: .leading, spacing: 11) {
            Text(L("ماذا تعمل")).font(.footnote).foregroundStyle(.secondary)
            ForEach(Array((wide ? l : Array(l.prefix(4))).enumerated()), id: \.offset) { i, t in
                HStack(alignment: .firstTextBaseline, spacing: 11) {
                    Image(systemName: Self.icon(t)).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.accentColor).frame(width: 22)
                    Text(t).font(.subheadline)
                }
                .opacity(on ? 1 : 0).offset(y: on ? 0 : 8)
                .animation(calm || Demo.still ? nil : .easeOut(duration: 0.35).delay(0.3 + Double(min(i, 5)) * 0.06), value: on)
            }
            if l.count > 4 {
                Button { tap(.light); withAnimation(.smooth(duration: 0.3)) { wide.toggle() } } label: { Text(wide ? L("أقل") : L("كل المهام")).font(.footnote.weight(.semibold)).frame(minHeight: 30) }.foregroundStyle(Color.accentColor)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
    }
    static func icon(_ t: String) -> String {
        for (w, i) in [("شبك", "network"), ("بيانات", "cylinder.split.1x2.fill"), ("صيانة", "wrench.and.screwdriver.fill"), ("مبرمج", "chevron.left.forwardslash.chevron.right"), ("مطور", "chevron.left.forwardslash.chevron.right"), ("رخصة", "checkmark.seal.fill"), ("مدرس", "person.wave.2.fill"), ("مدرب", "person.wave.2.fill"), ("طباخ", "fork.knife")] where t.contains(w) { return i }
        return "briefcase.fill"
    }

    /// من يسألك عنها يتأكد بنفسه. وسطر جاهز لسيرتك
    private var proof: some View {
        VStack(alignment: .leading, spacing: 11) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                if let p = doc.fact(Career.phone)?.value, let u = URL(string: "tel:" + p) { pill(L("اتصال"), "phone.fill") { openURL(u) } }
                if let m = doc.fact(Career.mail)?.value, let u = URL(string: "mailto:" + m) { pill(L("بريد"), "envelope.fill") { openURL(u) } }
                if let s = doc.fact(Career.site)?.value, let u = URL(string: "https://" + s) { pill(L("الموقع"), "globe") { openURL(u) } }
                pill(copied ? L("نُسخ") : L("للسيرة الذاتية"), copied ? "checkmark" : "doc.on.doc") {
                    UIPasteboard.general.string = line
                    haptic(.success)
                    withAnimation { copied = true }
                    Task { try? await Task.sleep(for: .seconds(1.8)); withAnimation { copied = false } }
                }
            }
            Text(L("لمن يريد أن يتأكد من الشهادة. وزر السيرة الذاتية ينسخ سطرًا جاهزًا منها.")).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
    }
    /// ما في الورقة وحده: العمل، ثم المكان، ثم المدة
    private var line: String {
        let where_ = [doc.fact(Breed.school)?.value, doc.fact(Career.branch).map { L("فرع %@", $0.value) }].compactMap { $0 }.joined(separator: "، ")
        let when = start.map { a in still ? L("من %@ حتى الآن", dateText(a)) : end.map { L("من %1$@ إلى %2$@", dateText(a), dateText($0)) } ?? dateText(a) }
        return [doc.duties.first, where_.isEmpty ? nil : where_, when].compactMap { $0 }.joined(separator: "، ")
    }
    private func pill(_ t: String, _ icon: String, run: @escaping () -> Void) -> some View {
        Button { tap(.light); run() } label: { Label(t, systemImage: icon).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 11).frame(maxWidth: .infinity).frame(height: 36).background(Color.accentColor.opacity(0.14), in: Capsule()) }
            .buttonStyle(Squeeze(by: 0.95)).foregroundStyle(Color.accentColor)
    }
}
