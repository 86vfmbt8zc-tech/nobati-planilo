import CoreLocation
import MapKit
import SwiftUI

/// ضاع جوازك: الرقم والنسخة جاهزان، وأقرب قنصلية، وماذا تفعل بالترتيب
struct LostPassport: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let id: UUID
    @State private var office: Office?
    @State private var looking = true
    @State private var copied = false
    @State private var ticked: Set<Int> = []

    struct Office { var name: String; var line: String; var phone: String?; var far: Double?; var item: MKMapItem? }

    private var doc: Doc? { vault.docs.first { $0.id == id } }
    private var slot: String { "lost-" + id.uuidString }
    private var steps: [(String, String, String)] { [
        (L("بلّغ الشرطة"), L("اطلب محضر الضياع، ولا تخرج من غير نسخة منه."), "shield.lefthalf.filled"),
        (L("اتصل بالقنصلية"), L("خذ موعدًا، واسأل عن الأوراق التي يطلبونها."), "phone.fill"),
        (L("جهّز أوراقك"), L("محضر الضياع، ونسخة الجواز، وصورتان شمسيتان، وبطاقتك الوطنية إن وُجدت."), "folder.fill"),
        (L("سفرك قريب؟"), L("اطلب وثيقة سفر مؤقتة ترجع بها إلى بلدك."), "airplane")
    ] }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let d = doc {
                    VStack(spacing: 18) {
                        VStack(spacing: 6) {
                            Text(L("لا تقلق، كل ما تحتاجه هنا")).font(.title3.weight(.semibold))
                            Text(L("جوازك محفوظ في خزنة، وهذا ما تفعله الآن بالترتيب.")).font(.subheadline).foregroundStyle(.secondary)
                        }
                        .multilineTextAlignment(.center).padding(.top, 6)
                        papers(d)
                        consulate(d)
                        list
                    }
                    .padding(.horizontal, 16).padding(.bottom, 30)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L("ضاع جوازي")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() } } }
            .task { ticked = Set(UserDefaults.standard.array(forKey: slot) as? [Int] ?? []); if let d = doc { office = await Self.nearest(d); looking = false } }
        }
    }

    private func papers(_ d: Doc) -> some View {
        VStack(spacing: 0) {
            if !d.number.isEmpty {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("رقم الجواز")).font(.footnote).foregroundStyle(.secondary)
                        Text(ltr(digits(d.number))).font(.title2.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    }
                    Spacer(minLength: 8)
                    pill(copied ? L("نُسخ") : L("انسخ"), copied ? "checkmark" : "doc.on.doc") {
                        UIPasteboard.general.setItems([["public.utf8-plain-text": d.number]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
                        haptic(.success)
                        withAnimation { copied = true }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                Divider().padding(.leading, 16)
            }
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("نسخة الجواز")).fontWeight(.semibold)
                    Text(L("أرسلها إلى القنصلية أو الشرطة")).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                pill(L("أرسل"), "square.and.arrow.up") { if let b = try? Data(contentsOf: vault.url(d)) { Task { await Send.go(b, d.name, .file) } } }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
        }
        .panel()
    }

    private func consulate(_ d: Doc) -> some View {
        let state = d.nation?.label ?? d.country
        return VStack(alignment: .leading, spacing: 0) {
            if let c = office?.item?.placemark.coordinate { Spotted(at: c, icon: "building.columns.fill").frame(height: 134).clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous)).padding([.horizontal, .top], 11) }
            VStack(alignment: .leading, spacing: 3) {
                Text(state.isEmpty ? L("أقرب قنصلية") : L("أقرب قنصلية: %@", state)).font(.footnote).foregroundStyle(.secondary)
                if let o = office {
                    Text(o.name).fontWeight(.semibold)
                    Text([o.line, o.far.map { L("على بعد %@ كم", digits(Int(($0 / 1000).rounded()))) } ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")).font(.footnote).foregroundStyle(.secondary)
                } else { Text(looking ? L("نبحث عنها...") : L("لم نجدها. ابحث عنها في الخريطة.")).fontWeight(.semibold) }
            }
            .padding(.horizontal, 16).padding(.top, 12)
            HStack(spacing: 10) {
                if let p = office?.phone, let u = URL(string: "tel:" + p.filter { $0.isNumber || $0 == "+" }) { pill(L("اتصال"), "phone.fill") { openURL(u) } }
                pill(L("الخريطة"), "map.fill") { if let m = office?.item { m.openInMaps() } else { Bonding.map(Self.words(d)) } }
                Spacer()
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
        .accessibilityIdentifier("consulate")
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                if i > 0 { Divider().padding(.leading, 66) }
                let on = ticked.contains(i)
                Button {
                    tap(on ? .light : .medium)
                    withAnimation(.spring(duration: 0.35, bounce: 0.3)) { if on { ticked.remove(i) } else { ticked.insert(i) } }
                    UserDefaults.standard.set(Array(ticked), forKey: slot)
                } label: {
                    HStack(alignment: .top, spacing: 13) {
                        Image(systemName: on ? "checkmark" : s.2).font(.system(size: 16, weight: .semibold)).contentTransition(.symbolEffect(.replace))
                            .foregroundStyle(on ? Color.white : Color.accentColor).frame(width: 38, height: 38).background(on ? Color.green : Color.accentColor.opacity(0.13), in: Circle())
                        VStack(alignment: .leading, spacing: 3) {
                            Text(s.0).fontWeight(.semibold).foregroundStyle(on ? .secondary : .primary)
                            Text(s.1).font(.subheadline).foregroundStyle(.secondary)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 13).contentShape(Rectangle())
                }
                .buttonStyle(Squeeze(by: 0.98)).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .panel()
    }

    private func pill(_ t: String, _ icon: String, run: @escaping () -> Void) -> some View {
        Button { tap(.light); run() } label: { Label(t, systemImage: icon).font(.footnote.weight(.semibold)).lineLimit(1).padding(.horizontal, 14).frame(height: 36).background(Color.accentColor.opacity(0.14), in: Capsule()) }
            .buttonStyle(Squeeze(by: 0.95)).foregroundStyle(Color.accentColor).layoutPriority(1)
    }

    static func words(_ d: Doc) -> String { "Consulate of " + (d.nation?.en ?? d.country) }

    /// خرائط أبل تعرف القنصليات. نسأل بلغتين، ونأخذ الأقرب إليك مما اسمه قنصلية أو سفارة
    private static func nearest(_ d: Doc) async -> Office? {
        let here = Demo.on ? nil : await Bonding.here()
        guard !Demo.on, let en = d.nation?.en ?? (d.country.isEmpty ? nil : d.country) else { return Demo.on ? Office(name: "Consolato Generale", line: "Via Esempio 1", phone: nil, far: 212_000, item: nil) : nil }
        var all: [MKMapItem] = []
        for w in ["Consolato " + (Locale(identifier: "it").localizedString(forRegionCode: d.nation?.id ?? "") ?? en), "Consulate " + en, "Embassy " + en] {
            let q = MKLocalSearch.Request()
            q.naturalLanguageQuery = w
            if let c = here?.coordinate { q.region = MKCoordinateRegion(center: c, latitudinalMeters: 900_000, longitudinalMeters: 900_000) }
            all += (try? await MKLocalSearch(request: q).start().mapItems) ?? []
        }
        let known = all.filter { m in let n = Find.fold(m.name ?? ""); return ["consol", "consul", "ambas", "embass", "قنصل", "سفار"].contains { n.contains(Find.fold($0)) } }
        func far(_ m: MKMapItem) -> Double? { here.flatMap { h in m.placemark.location.map { $0.distance(from: h) } } }
        // الاسم فيه اسم البلد، وإلا فهي قنصلية بلد آخر
        let names = ((d.nation?.say ?? []) + [en, d.nation?.name ?? "", d.nation?.he ?? ""]).filter { !$0.isEmpty }.map { String(Find.fold($0).prefix(5)) }
        let own = known.filter { m in let n = Find.fold(m.name ?? ""); return names.contains { n.contains($0) } }
        guard let m = own.min(by: { (far($0) ?? 0) < (far($1) ?? 0) }) else { return nil }
        return Office(name: m.name ?? "", line: m.placemark.title ?? "", phone: m.phoneNumber, far: far(m), item: m)
    }
}
