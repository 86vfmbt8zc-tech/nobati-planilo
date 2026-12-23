import SwiftUI

extension Summary {
    static func make(_ docs: [Doc]) -> Summary {
        var s = Summary()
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
    @AppStorage(TicketInk.store) private var ink = TicketInk.royal

    /// أقرب رحلة خلال ثلاثة أشهر
    static func next(_ docs: [Doc]) -> Doc? {
        docs.filter { $0.upcoming.map { $0 < Date().addingTimeInterval(90 * 86400) } ?? false }.min { $0.upcoming! < $1.upcoming! }
    }
    static func today(_ d: Doc) -> Bool { d.upcoming.map { $0 < Date().addingTimeInterval(86400) } ?? false }

    @ObservedObject private var day = FlightDay.shared

    var body: some View {
        if let f = doc.nextFlight {
            Button(action: action) {
                TimelineView(.periodic(from: .now, by: 30)) { t in line(f, t.date) }
                    .foregroundStyle(ink.text)
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .background(ink.base, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("travel-bar")
        }
    }

    /// في الساعات الأخيرة يقول الشريط ما تقوله الجزيرة
    private func line(_ f: Flight, _ now: Date) -> some View {
        let up = day.next.flatMap { $0.doc == doc.id && $0.go.timeIntervalSince(now) < Island.lead ? $0 : nil }
        let s = up.map { day.live.state($0) }, step = s.map { FlightNow($0, now) }
        return HStack(spacing: 13) {
            Image(systemName: step?.icon ?? "airplane").font(.system(size: 18, weight: .semibold))
                .frame(width: 42, height: 42).background(ink.halo, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                if let up, let s, let step {
                    Text(step.title(up.facts, s, now)).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                    Text(step.line(up.facts, s)).font(.subheadline).opacity(0.85).lineLimit(1).minimumScaleFactor(0.8)
                } else {
                    Text("رحلة " + f.toCity).font(.headline)
                    Text(f.status(now) ?? "").font(.subheadline).opacity(0.85)
                }
            }
            Spacer(minLength: 6)
            if let s, step?.showsGate == true, !s.gate.isEmpty {
                VStack(spacing: 0) { Text("البوابة").font(.caption).opacity(0.8); Text(digits(s.gate)).font(.title2.bold()).monospacedDigit() }
            } else if TravelBar.today(doc), let d = s?.depart ?? f.boarding ?? f.depart {
                let c = clock(d, f.start?.tz)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(s != nil || f.boarding == nil ? "الإقلاع" : "الصعود").font(.caption).opacity(0.8)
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
    @AppStorage(TicketInk.store) private var ink = TicketInk.royal
    @State private var zoomed = false
    @State private var leg = 0
    @State private var picking = false
    @State private var adding: DocKind?
    @State private var bundle = false
    @State private var boarding = false
    @State private var bag = false

    private var doc: Doc? { vault.docs.first { $0.id == id } }

    var body: some View {
        NavigationStack {
            GeometryReader { g in
                ScrollView {
                    if let doc {
                        VStack(spacing: 18) {
                            TicketPager(doc: doc, width: g.size.width - 32, leg: $leg, zoomed: $zoomed) { boarding = true }
                            InkPicker(ink: $ink)
                            if let u = day.current(doc) { DayPlan(up: u) }
                            suitcase(doc)
                            pack(doc)
                            Button { bundle = true } label: { Label("كل وثائق الرحلة في ملف واحد", systemImage: "doc.on.doc").frame(maxWidth: .infinity, minHeight: 34) }
                                .buttonStyle(.bordered).buttonBorderShape(.roundedRectangle(radius: 14))
                        }
                        .padding(16)
                    }
                }
                .scrollIndicators(.hidden)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(doc?.nextFlight.map { "رحلة " + $0.toCity } ?? "رحلة").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم") { dismiss() } } }
        }
        .modifier(FullBright(on: zoomed))
        .onAppear { if let d = doc { leg = d.flights?.firstIndex { !$0.over } ?? 0 } }
        .sheet(item: $adding) { k in EditDoc(doc: Doc(kind: k), isNew: true, saved: link) }
        .sheet(isPresented: $picking) { picker }
        .sheet(isPresented: $bag) { PackingView(id: id) }
        .sheet(isPresented: $bundle) { if let doc { OneFile(chosen: Trips.pack(doc, vault.docs).map(\.id) + [doc.id], title: "وثائق رحلة " + (doc.nextFlight?.toCity ?? "")) } }
        .modifier(BoardingAdder(shown: $boarding, id: id))
        .onChange(of: vault.docs.contains { $0.id == id }) { _, here in if !here { dismiss() } }
    }

    // MARK: الحقيبة

    private func suitcase(_ t: Doc) -> some View {
        let n = Packing.count(t), done = n.all > 0 && n.ready == n.all
        return Button { bag = true } label: {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 14) {
                    Image(systemName: done ? "suitcase.fill" : "suitcase").foregroundStyle(done ? Color.green : Color.accentColor).frame(width: 28)
                    Text("قائمة السفر").fontWeight(.medium)
                    Spacer()
                    Text(done ? "جاهزة" : digits(n.ready) + " من " + digits(n.all)).foregroundStyle(.secondary).monospacedDigit()
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                ProgressView(value: Double(n.ready), total: Double(max(1, n.all))).tint(done ? .green : .accentColor)
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("suitcase")
    }

    // MARK: الوثائق

    private func pack(_ t: Doc) -> some View {
        let all = Trips.pack(t, vault.docs)
        let missing = [DocKind.passport, .hotel, .insurance].filter { k in !all.contains { $0.kind == k } }
        return VStack(alignment: .leading, spacing: 8) {
            Text("معك في هذه الرحلة").font(.headline).padding(.horizontal, 4)
            VStack(spacing: 0) {
                ForEach(Array(all.enumerated()), id: \.element.id) { i, d in
                    if i > 0 { Divider().padding(.leading, 56) }
                    row(d, t)
                }
                ForEach(missing) { k in
                    if k != missing.first || !all.isEmpty { Divider().padding(.leading, 56) }
                    Button { adding = k } label: {
                        HStack(spacing: 14) {
                            Image(systemName: k.icon).foregroundStyle(.tertiary).frame(width: 28)
                            Text(k.name).foregroundStyle(.secondary)
                            Spacer()
                            Text("أضف").foregroundStyle(Color.accentColor)
                        }
                        .padding(.horizontal, 14).frame(minHeight: 54).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Divider().padding(.leading, 56)
                Button { picking = true } label: {
                    HStack(spacing: 14) { Image(systemName: "plus").frame(width: 28); Text("وثيقة أخرى"); Spacer() }
                        .foregroundStyle(Color.accentColor).padding(.horizontal, 14).frame(minHeight: 54).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func row(_ d: Doc, _ t: Doc) -> some View {
        let s = Trips.state(d, on: t.flights?.last?.depart)
        return Button { open(d) } label: {
            HStack(spacing: 14) {
                Image(systemName: d.kind.icon).foregroundStyle(d.color).frame(width: 28)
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
        .contextMenu { if t.with?.contains(d.id) == true { Button("أخرجها من الرحلة", systemImage: "minus.circle") { unlink(d) } } }
    }

    private var picker: some View {
        NavigationStack {
            let mine = doc.map { Trips.pack($0, vault.docs).map(\.id) } ?? []
            let rest = vault.docs.filter { !mine.contains($0.id) && $0.id != id }
            List(rest) { d in
                Button { link(d); picking = false } label: { Label(d.name, systemImage: d.kind.icon) }.foregroundStyle(.primary)
            }
            .overlay { if rest.isEmpty { ContentUnavailableView("كل وثائقك في الرحلة", systemImage: "checkmark.circle") } }
            .navigationTitle("أضف إلى الرحلة").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { picking = false } }
                ToolbarItem(placement: .confirmationAction) { Button("وثيقة جديدة") { picking = false; Task { try? await Task.sleep(for: .seconds(0.5)); adding = .other } } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func link(_ d: Doc) {
        guard var t = doc else { return }
        t.with = (t.with ?? []).filter { $0 != d.id } + [d.id]
        vault.put(t, pdf: nil, cover: nil)
    }
    private func unlink(_ d: Doc) {
        guard var t = doc else { return }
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
        var out = docs.filter { $0.kind == .passport || $0.kind == .residence }
        out += docs.filter { t.with?.contains($0.id) == true && !out.contains($0) }
        if !out.contains(where: { $0.kind == .insurance }) {
            let l = docs.filter { $0.kind == .insurance && ($0.daysLeft ?? 0) >= 0 }
            if l.count == 1 { out += l }
        }
        return out.filter { $0.id != t.id }
    }

    /// هل تصلح الوثيقة يوم السفر
    static func state(_ d: Doc, on day: Date?) -> (text: String, bad: Bool) {
        guard let e = d.expiry else { return ("", false) }
        let day = day ?? Date()
        if e < day { return ("تنتهي الصلاحية قبل السفر", true) }
        if d.kind == .passport, e < day.addingTimeInterval(180 * 86400) { return ("أقل من ستة أشهر بعد السفر، ودول كثيرة لا تقبله", true) }
        return ("الصلاحية حتى " + dateText(e), false)
    }
}

/// تذكرة برحلة واحدة، أو ذهاب وعودة تقلّب بينهما
struct TicketPager: View {
    let doc: Doc
    let width: CGFloat
    @Binding var leg: Int
    @Binding var zoomed: Bool
    var addCode: (() -> Void)?
    @AppStorage(TicketInk.store) private var ink = TicketInk.royal

    var body: some View {
        let l = doc.flights ?? []
        VStack(spacing: 12) {
            TabView(selection: $leg) {
                ForEach(Array(l.enumerated()), id: \.offset) { i, f in
                    TicketView(flight: f, holder: doc.holder, booking: doc.number, code: TicketPager.code(doc, i), width: width, ink: ink, zoomed: $zoomed, addCode: addCode).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(width: width, height: width * TicketView.ratio)
            if l.count > 1 {
                Picker("الرحلة", selection: $leg.animation()) { ForEach(l.indices, id: \.self) { i in Text(l.count == 2 ? ["الذهاب", "العودة"][i] : "رحلة " + digits(i + 1)).tag(i) } }
                    .pickerStyle(.segmented).frame(maxWidth: 260)
            }
        }
    }

    /// رمز هذه الرحلة بالذات. رمز واحد قد يحمل رحلتين
    static func code(_ d: Doc, _ i: Int) -> DocCode? {
        guard let f = d.flights?[i] else { return nil }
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
                .accessibilityLabel("لون " + t.name).accessibilityAddTraits(ink == t ? .isSelected : []).accessibilityIdentifier("ink-\(t.rawValue)")
            }
        }
    }
}
