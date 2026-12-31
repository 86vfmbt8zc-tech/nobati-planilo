import SwiftUI

extension Summary {
    static func make(_ docs: [Doc]) -> Summary {
        var s = Summary()
        s.tongue = Lingo.code
        s.items = docs.compactMap { d in d.expiry.map { Item(name: d.name, icon: d.kind.icon, ends: $0) } }.filter { $0.ends > Date().addingTimeInterval(-86400) }.sorted { $0.ends < $1.ends }
        s.items = Array(s.items.prefix(4))
        if let f = docs.flatMap({ $0.flights ?? [] }).filter({ ($0.depart ?? .distantPast) > Date() }).min(by: { $0.depart! < $1.depart! }) {
            s.trip = Trip(from: f.fromCity, to: f.toCity, depart: f.depart!, zone: f.start?.tz.identifier ?? TimeZone.current.identifier)
            if let d = docs.first(where: { $0.flights?.contains(f) == true }), d.packing != nil { s.trip?.left = Packing.left(d).count }
        }
        return s
    }
}

/// الرحلة القادمة فوق البطاقات. يوم السفر تكبر
struct TravelBar: View {
    let doc: Doc
    let action: () -> Void
    private var ink: TicketInk { doc.ink }

    /// أقرب رحلة خلال ثلاثة أشهر
    static func next(_ docs: [Doc]) -> Doc? {
        let l = docs.filter { $0.upcoming.map { $0 < Date().addingTimeInterval(90 * 86400) } ?? false }, mine = l.filter { !Trips.other($0, docs) }
        return (mine.isEmpty ? l : mine).min { $0.upcoming! < $1.upcoming! }
    }
    static func today(_ d: Doc) -> Bool { d.upcoming.map { $0 < Date().addingTimeInterval(86400) } ?? false }

    @ObservedObject private var day = FlightDay.shared

    var body: some View {
        if let f = doc.nextFlight {
            Button(action: action) {
                TimelineView(.periodic(from: .now, by: 30)) { t in line(f, t.date) }
                    .foregroundStyle(ink.text)
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .slab(ink.base)
                    .contentShape(Rectangle())
            }
            .buttonStyle(Squeeze())
            .accessibilityIdentifier("travel-bar")
        }
    }

    /// في الساعات الأخيرة يقول الشريط ما تقوله الجزيرة
    private func line(_ f: Flight, _ now: Date) -> some View {
        let up = day.next.flatMap { $0.doc == doc.id && now > Island.begin(day.live.state($0)) ? $0 : nil }
        let s = up.map { day.live.state($0) }, step = s.map { FlightNow($0, now) }
        return HStack(spacing: 13) {
            Image(systemName: step?.icon ?? "airplane").font(.system(size: 18, weight: .semibold))
                .frame(width: 42, height: 42).background(ink.halo, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                if let up, let s, let step {
                    Text(step.title(up.facts, s, now)).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                    Text(step.line(up.facts, s)).font(.subheadline).opacity(0.85).lineLimit(1).minimumScaleFactor(0.8)
                } else {
                    Text(L("رحلة %@", f.toCity)).font(.headline)
                    Text(f.status(now) ?? "").font(.subheadline).opacity(0.85)
                }
            }
            Spacer(minLength: 6)
            if let s, step?.showsGate == true, !s.gate.isEmpty {
                VStack(spacing: 0) { Text(L("البوابة")).font(.caption).opacity(0.8); Text(digits(s.gate)).font(.title2.bold()).monospacedDigit() }
            } else if TravelBar.today(doc), let d = s?.depart ?? f.boarding ?? f.depart {
                let c = clock(d, f.start?.tz)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(s != nil || f.boarding == nil ? L("الإقلاع") : L("الصعود")).font(.caption).opacity(0.8)
                    Text(c.time).font(.title2.bold()).monospacedDigit()
                }
            } else { Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).opacity(0.7) }
        }
    }
}

/// كل ما تحتاجه في هذه الرحلة في مكان واحد
struct TripView: View {
    @EnvironmentObject private var vault: Vault
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var day = FlightDay.shared
    let id: UUID
    @State private var zoomed = false
    @State private var leg = 0
    @State private var picking = false
    @State private var adding: DocKind?
    @State private var bundle = false
    @State private var boarding = false
    @State private var bag = false
    @State private var sky = false

    private var doc: Doc? { vault.docs.first { $0.id == id } }

    var body: some View {
        NavigationStack {
            GeometryReader { g in
                ScrollView {
                    if let doc {
                        VStack(spacing: 18) {
                            TicketPager(legs: Trips.legs(doc, vault.docs), width: g.size.width - 32, leg: $leg, zoomed: $zoomed) { boarding = true }
                            if at(doc)?.flight.rail == true { TicketStyles(leg: at(doc)) }
                            if let u = up(doc) {
                                TravelDoors(up: u, high: 124)
                                DayPlan(up: u) { sky = true }
                            }
                            suitcase(doc)
                            pack(doc)
                            Button { bundle = true } label: { Label(L("كل وثائق الرحلة في ملف واحد"), systemImage: "doc.on.doc").frame(maxWidth: .infinity, minHeight: 34) }
                                .glassy()
                            if at(doc)?.flight.rail != true { VStack(spacing: 4) { Text(L("شكل التذكرة")).font(.footnote).foregroundStyle(.secondary); TicketStyles(leg: at(doc)) } }
                        }
                        .padding(16)
                    }
                }
                .scrollIndicators(.hidden)
            }
            .background(Color(.systemGroupedBackground))
            // الشريط صلب: ما يمر تحته لا يُقرأ نصفه
            .toolbarBackground(Color(.systemGroupedBackground), for: .navigationBar).toolbarBackground(.visible, for: .navigationBar)
            .navigationTitle(doc?.nextFlight.map { L("رحلة %@", $0.toCity) } ?? L("رحلة")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() } } }
        }
        .modifier(FullBright(on: zoomed))
        .onAppear {
            guard let d = doc else { return }
            // يوم السفر تبدأ بما أمامك الآن، وقبله بالرحلة التي لمستها
            let l = Trips.legs(d, vault.docs), first = l.firstIndex { !$0.flight.over } ?? 0
            leg = l.indices.contains(first) && l[first].flight.depart.map { $0 < Date().addingTimeInterval(86400) } == true ? first : Trips.own(d, l)
            // في الجو تفتح على السماء مباشرة
            if let u = up(d), FlightNow(day.live.state(u)) == .air, day.next?.key == u.key, u.flight.way != nil { sky = true }
        }
        .fullScreenCover(isPresented: $sky) { if let f = doc.flatMap({ up($0)?.flight ?? $0.nextFlight }), let w = f.way { SkyView(doc: id, flight: f, way: w) } }
        .sheet(item: $adding) { k in EditDoc(doc: Doc(kind: k), isNew: true, saved: link) }
        .sheet(isPresented: $picking) { picker }
        .sheet(isPresented: $bag) { PackingView(id: id) }
        .sheet(isPresented: $bundle) { if let doc { OneFile(chosen: Trips.pack(doc, vault.docs).map(\.id) + [doc.id], title: L("وثائق رحلة %@", (doc.nextFlight?.toCity ?? ""))) } }
        .modifier(BoardingAdder(shown: $boarding, id: id))
        .onChange(of: vault.docs.contains { $0.id == id }) { _, here in if !here { dismiss() } }
    }

    /// الجزء الذي تنظر إليه الآن من السفرة
    private func at(_ d: Doc) -> Trips.Leg? { let l = Trips.legs(d, vault.docs); return l.indices.contains(leg) ? l[leg] : l.first }
    /// الرحلة التي نعرض يومها، ومعها قطارها
    private func up(_ d: Doc) -> Upcoming? { day.current(d)?.with(vault.docs) }

    // MARK: الحقيبة

    private func suitcase(_ t: Doc) -> some View {
        let n = Packing.count(t), done = n.all > 0 && n.ready == n.all
        return Button { bag = true } label: {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 14) {
                    Image(systemName: done ? "suitcase.fill" : "suitcase").foregroundStyle(done ? Color.green : Color.accentColor).frame(width: 28)
                    Text(L("قائمة السفر")).fontWeight(.medium)
                    Spacer()
                    Text(done ? L("جاهزة") : L("%1$@ من %2$@", digits(n.ready), digits(n.all))).foregroundStyle(.secondary).monospacedDigit()
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                ProgressView(value: Double(n.ready), total: Double(max(1, n.all))).tint(done ? .green : .accentColor)
            }
            .padding(14)
            .panel(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("suitcase")
    }

    // MARK: الوثائق

    private func pack(_ t: Doc) -> some View {
        let all = Trips.pack(t, vault.docs)
        let missing = [DocKind.passport, .hotel, .insurance].filter { k in !all.contains { $0.kind == k } }
        return VStack(alignment: .leading, spacing: 8) {
            Text(L("معك في هذه الرحلة")).font(.headline).padding(.horizontal, 4)
            VStack(spacing: 0) {
                ForEach(Array(all.enumerated()), id: \.element.id) { i, d in
                    if i > 0 { Divider().padding(.leading, 56) }
                    row(d, t)
                }
                ForEach(Trips.crew(t, vault.docs)) { m in
                    Divider().padding(.leading, 56)
                    mate(m)
                }
                ForEach(missing) { k in
                    if k != missing.first || !all.isEmpty { Divider().padding(.leading, 56) }
                    Button { adding = k } label: {
                        HStack(spacing: 14) {
                            Image(systemName: k.icon).foregroundStyle(.tertiary).frame(width: 28)
                            Text(k.name).foregroundStyle(.secondary)
                            Spacer()
                            Text(L("أضف")).foregroundStyle(Color.accentColor)
                        }
                        .padding(.horizontal, 14).frame(minHeight: 54).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Divider().padding(.leading, 56)
                Button { picking = true } label: {
                    HStack(spacing: 14) { Image(systemName: "plus").frame(width: 28); Text(L("وثيقة أخرى")); Spacer() }
                        .foregroundStyle(Color.accentColor).padding(.horizontal, 14).frame(minHeight: 54).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .panel(16)
        }
    }

    /// مسافر معك: تذكرته وحدها، ولمسها يفتحها
    private func mate(_ m: Doc) -> some View {
        Button { open(m) } label: {
            HStack(spacing: 14) {
                Image(systemName: "person.2.fill").foregroundStyle(Color.accentColor).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.holder).foregroundStyle(.primary)
                    Text(Trips.seat(m)).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14).frame(minHeight: 60).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("trip-mate")
    }

    private func row(_ d: Doc, _ t: Doc) -> some View {
        let s = Trips.state(d, on: t.flights?.last?.depart)
        return Button { open(d) } label: {
            HStack(spacing: 14) {
                Image(systemName: d.symbol).foregroundStyle(d.color).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.name).foregroundStyle(.primary)
                    if !s.text.isEmpty { Text(s.text).font(.footnote).foregroundStyle(s.bad ? Color.orange : .secondary) }
                }
                Spacer(minLength: 6)
                Image(systemName: s.bad ? "exclamationmark.triangle.fill" : "checkmark.circle.fill").foregroundStyle(s.bad ? Color.orange : .green)
            }
            .padding(.horizontal, 14).frame(minHeight: 60).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("trip-" + d.kind.rawValue)
        .contextMenu { if d.rail != nil { Button(L("ليس من هذه السفرة"), systemImage: "minus.circle") { split(d) } } else if t.with?.contains(d.id) == true { Button(L("أخرجها من الرحلة"), systemImage: "minus.circle") { unlink(d) } } }
    }

    private var picker: some View {
        NavigationStack {
            let mine = doc.map { Trips.pack($0, vault.docs).map(\.id) } ?? []
            let rest = vault.docs.filter { !mine.contains($0.id) && $0.id != id }
            List(rest) { d in
                Button { link(d); picking = false } label: { Label(d.name, systemImage: d.kind.icon) }.foregroundStyle(.primary)
            }
            .overlay { if rest.isEmpty { ContentUnavailableView(L("كل وثائقك في الرحلة"), systemImage: "checkmark.circle") } }
            .navigationTitle(L("أضف إلى الرحلة")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("إغلاق")) { picking = false } }
                ToolbarItem(placement: .confirmationAction) { Button(L("وثيقة جديدة")) { picking = false; Task { try? await Task.sleep(for: .seconds(0.5)); adding = .other } } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func link(_ d: Doc) {
        guard var t = doc else { return }
        t.with = (t.with ?? []).filter { $0 != d.id } + [d.id]
        t.apart?.removeAll { $0 == d.id }
        vault.put(t, pdf: nil, cover: nil)
    }
    private func unlink(_ d: Doc) {
        guard var t = doc else { return }
        t.with?.removeAll { $0 == d.id }
        vault.put(t, pdf: nil, cover: nil)
    }
    private func split(_ d: Doc) {
        guard var t = doc else { return }
        t.apart = (t.apart ?? []) + [d.id]
        t.with?.removeAll { $0 == d.id }
        vault.put(t, pdf: nil, cover: nil)
    }
    private func open(_ d: Doc) {
        dismiss()
        Task {
            try? await Task.sleep(for: .seconds(0.55))
            router.target = .doc(d.id)
        }
    }
}

enum Trips {
    /// الجواز والإقامة معك دائمًا، ثم ما أضفته أنت، ثم الحجز أو التأمين إذا كان عندك واحد فقط صالح
    static func pack(_ t: Doc, _ docs: [Doc]) -> [Doc] {
        let papers = docs.filter { $0.kind == .passport || $0.kind == .residence }, his = papers.filter { !People.differ($0.holder, t.holder) }
        var out = his.isEmpty ? papers : his
        // القطار المربوط بالسفرة من تاريخه
        out += legs(t, docs).map(\.doc).filter { $0.id != t.id && !out.contains($0) }
        out += docs.filter { t.with?.contains($0.id) == true && !out.contains($0) }
        if !out.contains(where: { $0.kind == .insurance }) {
            let l = docs.filter { $0.kind == .insurance && ($0.daysLeft ?? 0) >= 0 }
            if l.count == 1 { out += l }
        }
        return out.filter { $0.id != t.id }
    }

    /// هل تصلح الوثيقة يوم السفر
    static func state(_ d: Doc, on day: Date?) -> (text: String, bad: Bool) {
        if let t = d.rail?.depart { return (L("%1$@، %2$@", dayText(t, d.rail?.start?.tz), hourText(t, d.rail?.start?.tz)), false) }
        guard let e = d.expiry else { return ("", false) }
        let day = day ?? Date()
        if e < day { return (L("تنتهي الصلاحية قبل السفر"), true) }
        if d.kind == .passport, e < day.addingTimeInterval(180 * 86400) { return (L("أقل من ستة أشهر بعد السفر، ودول كثيرة لا تقبله"), true) }
        return (L("الصلاحية حتى %@", dateText(e)), false)
    }
}

/// تذكرة برحلة واحدة، أو السفرة كلها تقلّب بين أجزائها: القطار والطائرة والعودة
struct TicketPager: View {
    let legs: [Trips.Leg]
    let width: CGFloat
    @Binding var leg: Int
    @Binding var zoomed: Bool
    var addCode: (() -> Void)?

    var body: some View {
        let l = legs
        VStack(spacing: 12) {
            TabView(selection: $leg) {
                ForEach(Array(l.enumerated()), id: \.element.id) { i, x in
                    TicketView(flight: x.flight, holder: x.doc.holder, booking: x.doc.number, code: TicketPager.code(x.doc, x.n), width: width, ink: x.doc.ink, look: x.flight.rail && x.doc.rail?.bus != true ? x.doc.look : nil, shape: x.doc.air, zoomed: $zoomed, addCode: x.flight.rail ? nil : addCode).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(width: width, height: width * TicketView.ratio)
            if l.count > 1 {
                Picker(L("الرحلة"), selection: $leg.animation()) { ForEach(l.indices, id: \.self) { i in Text(name(i)).tag(i) } }
                    .pickerStyle(.segmented).frame(maxWidth: l.count > 2 ? 330 : 260).accessibilityIdentifier("legs")
            }
        }
    }

    private func name(_ i: Int) -> String {
        let f = legs[i].flight, planes = legs.filter { !$0.flight.rail }
        if f.rail { return legs[i].doc.rail?.bus == true ? L("الحافلة") : L("القطار") }
        if planes.count == 1 { return L("الطائرة") }
        let n = legs[...i].filter { !$0.flight.rail }.count
        return planes.count == 2 ? (n == 1 ? L("الذهاب") : L("العودة")) : L("الرحلة %@", digits(n))
    }

    /// رمز هذه الرحلة بالذات. رمز واحد قد يحمل رحلتين
    static func code(_ d: Doc, _ i: Int) -> DocCode? {
        if d.rail != nil { return d.codes?.first }
        guard let l = d.flights, l.indices.contains(i) else { return nil }
        let f = l[i]
        return d.codes?.first { c in BoardingCode.parse(c.text)?.flights.contains { $0.from == f.from && $0.to == f.to } ?? false }
    }
}

struct InkPicker: View {
    @Binding var ink: TicketInk
    var body: some View {
        HStack(spacing: 16) {
            ForEach(TicketInk.allCases) { t in
                Button { withAnimation { ink = t }; tap(.light) } label: {
                    Circle().fill(t.halo).overlay { Circle().trim(from: 0.25, to: 0.75).fill(t.line) }
                        .frame(width: 28, height: 28).padding(5)
                        .overlay { Circle().strokeBorder(ink == t ? Color.accentColor : .clear, lineWidth: 2) }
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("لون %@", t.name)).accessibilityAddTraits(ink == t ? .isSelected : []).accessibilityIdentifier("ink-\(t.rawValue)")
            }
        }
    }
}
