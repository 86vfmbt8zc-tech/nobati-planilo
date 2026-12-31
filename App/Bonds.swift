import CoreLocation
import MapKit
import SwiftUI

/// ما تُربط به الورقة في الحياة، كما تُربط التذكرة بطائرتها: السيارة بمكانها، والإيجار بيوم دفعه، والفاتورة بضمانها
struct Bond: Identifiable {
    enum Act { case none, map(String), remind(String, Date, Bool), write }
    let id: String, icon: String, title: String, value: String
    var note = ""
    var ring: Double?           // كم بقي، من واحد إلى صفر
    var hot = false
    var act = Act.none

    /// اليوم من كل شهر، أقربه القادم
    static func next(day: Int, from now: Date = Date()) -> Date {
        let c = Calendar(identifier: .gregorian), today = c.startOfDay(for: now)
        for m in 0..<3 {
            guard let first = c.date(from: c.dateComponents([.year, .month], from: c.date(byAdding: .month, value: m, to: today) ?? today)), let n = c.range(of: .day, in: .month, for: first)?.count,
                  let d = c.date(byAdding: .day, value: min(day, n) - 1, to: first) else { continue }
            if d >= today { return d }
        }
        return today
    }
    private static func days(_ d: Date) -> Int { let c = Calendar.current; return c.dateComponents([.day], from: c.startOfDay(for: Date()), to: c.startOfDay(for: d)).day ?? 0 }
    private static func left(_ n: Int) -> String { n < 0 ? L("مضى موعده") : n == 0 ? L("اليوم") : L("بعد %@", spanText(days: n)) }

    static func of(_ d: Doc) -> [Bond] {
        var l: [Bond] = []
        func number(_ n: String) -> Int? { d.fact(n).flatMap { Int(String($0.value.compactMap { $0.wholeNumberValue.map { Character(String($0)) } })) } }
        func place(_ name: String, _ icon: String) { if let a = d.fact(Breed.address)?.value, !a.isEmpty { l.append(Bond(id: "place", icon: icon, title: name, value: a, act: .map(a))) } }
        if d.kind == .car {
            if let e = d.fact(Breed.check)?.day { let n = days(e); l.append(Bond(id: "check", icon: "wrench.and.screwdriver.fill", title: L("الفحص القادم"), value: left(n), note: dateText(e), ring: min(1, max(0, Double(n) / 730)), hot: n < 45, act: .remind(L("فحص السيارة"), e, false))) }
            else { l.append(Bond(id: "check", icon: "wrench.and.screwdriver.fill", title: L("الفحص القادم"), value: L("اكتب موعده فنذكّرك به"), act: .write)) }
            l.append(Bond(id: "garage", icon: "car.side.fill", title: L("قريب منك"), value: L("ورشة سيارات"), act: .map("car repair")))
            return l
        }
        if d.kind == .residence { return [Bond(id: "post", icon: "envelope.fill", title: L("يُقدَّم الطلب في"), value: L("أقرب مكتب بريد"), act: .map("post office"))] }
        switch Breed.of(d) {
        case .rent:
            place(L("البيت"), "house.fill")
            if days(d.expiry ?? .distantFuture) >= 0 {
                let t = next(day: number(Breed.payday) ?? 1), n = days(t)
                l.append(Bond(id: "pay", icon: "calendar", title: L("الدفعة القادمة"), value: left(n), note: [dateText(t), d.fact(Breed.rentPay)?.shown ?? ""].filter { !$0.isEmpty }.joined(separator: L("، ")), ring: Double(n) / 31, hot: n < 4, act: .remind(L("دفع الإيجار"), t, true)))
            }
        case .work:
            place(L("مكان العمل"), "briefcase.fill")
            if let n = number(Breed.notice), n > 0 {
                let end = d.fact("النهاية")?.day ?? d.expiry, last = end.flatMap { Calendar.current.date(byAdding: .day, value: -n, to: $0) }
                l.append(Bond(id: "notice", icon: "hand.raised.fill", title: L("مدة الإشعار"), value: spanText(days: n), note: last.map { L("آخر يوم للإشعار %@", dateText($0)) } ?? L("قبل ترك العمل"), act: last.map { .remind(L("آخر يوم لإشعار العمل"), $0, false) } ?? .none))
            }
        case .experience:
            let s = [d.fact(Breed.school)?.value, d.fact(Career.place)?.value ?? d.fact(Career.branch)?.value].compactMap { $0 }.joined(separator: " ")
            if !s.isEmpty { l.append(Bond(id: "school", icon: "building.columns.fill", title: L("مكانه"), value: d.fact(Career.place)?.value ?? s, act: .map(s))) }
        case .receipt, .warranty:
            // الضمان القانوني في أوروبا سنتان من يوم الشراء
            let own = d.fact(Breed.covered)?.day ?? d.expiry, buy = d.fact(Breed.bought)?.day ?? d.dated
            if let e = own ?? buy.flatMap({ Calendar.current.date(byAdding: .year, value: 2, to: $0) }) {
                let n = days(e), all = max(1, buy.map { Calendar.current.dateComponents([.day], from: $0, to: e).day ?? 730 } ?? 730)
                l.append(Bond(id: "warranty", icon: "checkmark.shield.fill", title: L("الضمان"), value: n < 0 ? L("انتهى") : L("باقي %@", spanText(days: n)), note: own == nil ? L("سنتان من الشراء، عدّلها إن اختلفت") : dateText(e), ring: min(1, max(0, Double(n) / Double(all))), hot: n < 45, act: n < 0 ? .none : .remind(L("ينتهي الضمان: %@", d.name), e, false)))
            }
        case .prescription, .health: l.append(Bond(id: "near", icon: "cross.fill", title: L("قريب منك"), value: L("أقرب صيدلية"), act: .map("pharmacy")))
        case .medical: l.append(Bond(id: "near", icon: "stethoscope", title: L("قريب منك"), value: L("أقرب مستشفى"), act: .map("hospital")))
        default: break
        }
        return l
    }
}

/// رواتبك من كشوفها: شهر بجانب شهر
enum Wages {
    struct Month: Identifiable { let id: UUID; let day: Date; let sum: Double; let code: String }
    /// 1.480,00 و1,480.00 المبلغ نفسه
    static func amount(_ s: String) -> Double? {
        let t = String(s.compactMap { c -> Character? in c == "٫" ? "." : c == "٬" ? "," : c.wholeNumberValue.map { Character(String($0)) } ?? (c == "." || c == "," ? c : nil) })
        guard let last = t.lastIndex(where: { $0 == "." || $0 == "," }) else { return Double(t) }
        let tail = t[t.index(after: last)...], head = t[..<last].filter(\.isNumber)
        return tail.count == 3 ? Double(head + tail) : Double(head + "." + tail)
    }
    static func of(_ docs: [Doc]) -> [Month] {
        docs.filter { Breed.of($0) == .salary }.compactMap { d in d.fact(Breed.net).flatMap { f in amount(f.value).map { Month(id: d.id, day: d.dated ?? d.added, sum: $0, code: f.code ?? "EUR") } } }.sorted { $0.day < $1.day }.suffix(6)
    }
    static func text(_ v: Double, _ code: String) -> String { digits(v.formatted(.currency(code: code).precision(.fractionLength(0)).locale(Locale(identifier: Lingo.arabic ? "ar@numbers=latn" : Lingo.code)))) }
}

struct BondsPanel: View {
    @EnvironmentObject private var vault: Vault
    let doc: Doc
    let edit: () -> Void

    static func any(_ d: Doc, _ docs: [Doc]) -> Bool { d.kind == .car || !Bond.of(d).isEmpty || (Breed.of(d) == .salary && !Wages.of(docs).isEmpty) }

    var body: some View {
        let l = Bond.of(doc), pay = Breed.of(doc) == .salary ? Wages.of(vault.docs) : []
        VStack(spacing: 0) {
            if doc.kind == .car { ParkRow(doc: doc); if !l.isEmpty { Divider().padding(.leading, 70) } }
            if !pay.isEmpty { WageChart(months: pay, mine: doc.id) }
            if let b = l.first(where: { $0.id == "place" }) { Spotted(find: b.value, icon: b.icon).frame(height: 122).clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous)).padding(10) }
            ForEach(l) { b in
                if b.id != l.first?.id { Divider().padding(.leading, 70) }
                row(b)
            }
        }
        .glassPlate(old: 14, solid: true)
        .accessibilityIdentifier("bonds")
    }
    private func row(_ b: Bond) -> some View {
        HStack(spacing: 13) {
            BondIcon(icon: b.icon, ring: b.ring, hot: b.hot)
            VStack(alignment: .leading, spacing: 1) {
                Text(b.title).font(.footnote).foregroundStyle(.secondary)
                Text(b.value).fontWeight(.semibold).foregroundStyle(b.hot ? Color.orange : .primary)
                if !b.note.isEmpty { Text(b.note).font(.footnote).foregroundStyle(.secondary) }
            }
            .lineLimit(2).minimumScaleFactor(0.8)
            Spacer(minLength: 6)
            act(b)
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
    }
    @ViewBuilder private func act(_ b: Bond) -> some View {
        switch b.act {
        case .none: EmptyView()
        case .map(let q): pill(L("الخريطة"), "map.fill") { Bonding.map(q) }
        case .remind(let t, let d, let m): pill(L("ذكّرني"), "bell.fill") { Native.remind(t, d, monthly: m) }
        case .write: pill(L("اكتبه"), "square.and.pencil", run: edit)
        }
    }
    private func pill(_ t: String, _ icon: String, run: @escaping () -> Void) -> some View {
        Button { tap(.light); run() } label: { Label(t, systemImage: icon).font(.footnote.weight(.semibold)).lineLimit(1).padding(.horizontal, 12).frame(height: 36).background(Color.accentColor.opacity(0.14), in: Capsule()) }
            .buttonStyle(Squeeze(by: 0.95)).foregroundStyle(Color.accentColor).layoutPriority(1)
    }
}

/// رمز في مربعه، أو في حلقة تنقص كلما اقترب الموعد
private struct BondIcon: View {
    let icon: String
    let ring: Double?
    let hot: Bool
    @State private var on = 0.0
    var body: some View {
        let c: Color = hot ? .orange : .accentColor
        ZStack {
            if let ring {
                Circle().stroke(.primary.opacity(0.10), lineWidth: 4)
                Circle().trim(from: 0, to: on * ring).stroke(c, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
            } else { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(c.opacity(0.14)) }
            Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(c)
        }
        .frame(width: 43, height: 43)
        .onAppear { withAnimation(.spring(duration: 0.9, bounce: 0.12).delay(0.3)) { on = 1 } }
    }
}

@MainActor enum Bonding {
    /// خرائط أبل: بحث قريب منك، أو عنوان
    static func map(_ q: String) { var c = URLComponents(string: "https://maps.apple.com/")!; c.queryItems = [URLQueryItem(name: "q", value: q)]; if let u = c.url { UIApplication.shared.open(u) } }
    static func walk(_ p: Parked) { if let u = URL(string: "https://maps.apple.com/?daddr=\(p.lat),\(p.lon)&dirflg=w") { UIApplication.shared.open(u) } }

    /// مكانك الآن، مرة واحدة حين تطلبها
    static func here() async -> CLLocation? {
        let m = CLLocationManager()
        if m.authorizationStatus == .notDetermined { m.requestWhenInUseAuthorization() }
        guard m.authorizationStatus != .denied, m.authorizationStatus != .restricted else { return nil }
        let look = Task { () -> CLLocation? in
            var best: CLLocation?
            do {
                for try await u in CLLocationUpdate.liveUpdates(.otherNavigation) {
                    if let l = u.location, l.horizontalAccuracy >= 0, l.horizontalAccuracy < best?.horizontalAccuracy ?? .infinity { best = l }
                    if let b = best, b.horizontalAccuracy <= 20 { return b }
                    if Task.isCancelled { break }
                }
            } catch {}
            return best
        }
        let stop = Task { try? await Task.sleep(for: .seconds(14)); look.cancel() }
        let l = await look.value
        stop.cancel()
        return l
    }
}

/// أين أوقفت السيارة: تُحفظ بلمسة، وترجع إليها مشيًا
private struct ParkRow: View {
    @EnvironmentObject private var vault: Vault
    let doc: Doc
    @State private var busy = false
    @State private var failed = false

    var body: some View {
        VStack(spacing: 0) {
            if let p = doc.parked {
                Spotted(at: CLLocationCoordinate2D(latitude: p.lat, longitude: p.lon), icon: "car.fill").frame(height: 134).clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous)).padding([.horizontal, .top], 10)
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L("سيارتك هنا")).fontWeight(.semibold)
                        Text(p.at, style: .relative).font(.footnote).foregroundStyle(.secondary).environment(\.locale, Locale(identifier: Lingo.arabic && !phoneUsesArabicDigits ? "ar@numbers=latn" : Lingo.code))
                    }
                    Spacer(minLength: 4)
                    Button { tap(.light); keep(nil) } label: { Image(systemName: "xmark").font(.footnote.bold()).frame(width: 36, height: 36).background(.primary.opacity(0.09), in: Circle()) }.accessibilityLabel(L("وصلت إليها، امسح المكان"))
                    Button { tap(.light); Bonding.walk(p) } label: { Label(L("أوصلني إليها"), systemImage: "figure.walk").font(.footnote.weight(.semibold)).padding(.horizontal, 13).frame(height: 36).background(Color.accentColor.opacity(0.14), in: Capsule()) }.foregroundStyle(Color.accentColor)
                }
                .buttonStyle(Squeeze(by: 0.95)).padding(.horizontal, 14).padding(.vertical, 11)
            } else {
                Button(action: park) {
                    HStack(spacing: 13) {
                        BondIcon(icon: "parkingsign.circle.fill", ring: nil, hot: false)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(L("احفظ مكان السيارة")).fontWeight(.semibold).foregroundStyle(.primary)
                            Text(failed ? L("لم نعرف مكانك. اسمح لخزنة بالموقع من إعدادات الهاتف، ثم أعد المحاولة.") : L("المسها حين توقفها، وترجع إليها بالخريطة")).font(.footnote).foregroundStyle(failed ? Color.orange : .secondary)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        if busy { ProgressView() } else { Image(systemName: "mappin.and.ellipse").font(.title3).foregroundStyle(Color.accentColor) }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 11).contentShape(Rectangle())
                }
                .buttonStyle(Squeeze(by: 0.98)).disabled(busy).accessibilityIdentifier("park")
            }
        }
    }
    private func park() {
        busy = true
        Task {
            let l = await Bonding.here()
            busy = false
            guard let l else { haptic(.error); withAnimation { failed = true }; return }
            haptic(.success)
            failed = false
            keep(Parked(lat: l.coordinate.latitude, lon: l.coordinate.longitude))
        }
    }
    private func keep(_ p: Parked?) {
        guard var d = vault.docs.first(where: { $0.id == doc.id }) else { return }
        d.parked = p
        withAnimation(.spring(duration: 0.5, bounce: 0.15)) { _ = vault.put(d, pdf: nil, cover: nil) }
    }
}

/// صورة خريطة ساكنة وعليها دبوس يسقط في مكانه
struct Spotted: View {
    var at: CLLocationCoordinate2D?
    var find: String?
    let icon: String
    @Environment(\.colorScheme) private var scheme
    @State private var map: UIImage?
    @State private var down = false

    var body: some View {
        GeometryReader { g in
            ZStack {
                Color(.tertiarySystemFill)
                if let map { Image(uiImage: map).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped().transition(.opacity) }
                ZStack {
                    Image(systemName: "drop.fill").resizable().scaledToFit().rotationEffect(.degrees(180)).frame(width: 40, height: 46).foregroundStyle(Ink.wine)
                    Image(systemName: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(.white).offset(y: -6)
                }
                .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
                .offset(y: down ? -22 : -90).opacity(down ? 1 : 0)
            }
            .task(id: "\(scheme)\(find ?? "")\(at?.latitude ?? 0)") { await draw(g.size) }
        }
        .accessibilityHidden(true)
    }
    private func draw(_ s: CGSize) async {
        var c = at
        if c == nil, let find { c = try? await CLGeocoder().geocodeAddressString(find).first?.location?.coordinate }
        guard let c, s.width > 0 else { return }
        let o = MKMapSnapshotter.Options()
        o.region = MKCoordinateRegion(center: c, latitudinalMeters: 420, longitudinalMeters: 420)
        o.size = s
        o.traitCollection = UITraitCollection(userInterfaceStyle: scheme == .dark ? .dark : .light)
        let im = try? await MKMapSnapshotter(options: o).start().image
        withAnimation(.easeOut(duration: 0.3)) { map = im }
        withAnimation(.spring(duration: 0.55, bounce: 0.35).delay(0.1)) { down = true }
    }
}

private struct WageChart: View {
    let months: [Wages.Month]
    let mine: UUID
    @State private var on = false

    var body: some View {
        let i = months.firstIndex { $0.id == mine } ?? months.count - 1, m = months[i], top = months.map(\.sum).max() ?? 1, d = i > 0 ? m.sum - months[i - 1].sum : 0
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("راتبك")).font(.footnote).foregroundStyle(.secondary)
                    Text(Wages.text(m.sum, m.code)).font(.title2.bold()).monospacedDigit()
                }
                Spacer()
                if abs(d) >= 1 { Label(Wages.text(abs(d), m.code), systemImage: d > 0 ? "arrow.up.right" : "arrow.down.right").font(.footnote.weight(.semibold)).foregroundStyle(d > 0 ? Color.green : .orange).padding(.horizontal, 10).frame(height: 28).background((d > 0 ? Color.green : .orange).opacity(0.13), in: Capsule()) }
            }
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(months.enumerated()), id: \.element.id) { k, x in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 7, style: .continuous).fill(x.id == m.id ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.accentColor.opacity(0.28))).frame(height: on ? max(10, 84 * x.sum / top) : 4)
                            .animation(.spring(duration: 0.6, bounce: 0.22).delay(0.2 + Double(k) * 0.05), value: on)
                        Text(monthText(x.day)).font(.caption2).foregroundStyle(x.id == m.id ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: 52)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .bottom)
            if months.count < 2 { Text(L("أضف كشوف الأشهر الأخرى فترى الفرق بينها.")).font(.footnote).foregroundStyle(.secondary) }
        }
        .padding(16)
        .onAppear { on = true }
    }
    private func monthText(_ d: Date) -> String { digits(d.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: Lingo.arabic ? "ar_TN" : Lingo.code)))) }
}
