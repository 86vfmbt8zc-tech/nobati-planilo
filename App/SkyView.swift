import CoreMotion
import SwiftUI

/// الطائرة في السماء فوق صور الأرض الحقيقية. الصور والأسماء والحساب كلها في الهاتف، فتعمل في وضع الطيران.
/// قمر الملاحة يعطي المكان الحقيقي، وإذا انقطع أكملنا بالوقت حتى يعود
struct SkyView: View {
    let doc: UUID
    let flight: Flight
    let way: Airway

    /// trial للتصوير في المحاكي وحده. في الهاتف: رحلتك الآن، أو رحلتك كما سُجّلت
    private enum Mode { case live, trial, replay }
    @ObservedObject private var day = FlightDay.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.leave) private var leave
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var calm
    @ObservedObject private var vault = Vault.shared
    private var ink: TicketInk { vault.docs.first { $0.id == doc }?.ink ?? .royal }
    @State private var mode = Mode.live
    @State private var began = Date()
    @State private var held: Double?            // إصبعك على الرسم: من صفر إلى واحد
    @State private var look = EarthLook.route
    @State private var home = 0
    @State private var ready = false
    @State private var free = false             // حرّكت الخريطة بإصبعك
    @State private var room: CGFloat = 330      // ارتفاع اللوح السفلي
    @State private var stamped = false
    @State private var sights: [Below.Sight] = []
    @State private var trail: [Trail.Dot] = []
    @State private var setup = ""

    /// الإعادة: الرحلة كلها في ثلاثة أرباع الدقيقة
    static let show = 45.0

    private var up: Upcoming { day.next.flatMap { $0.doc == doc && $0.go == flight.depart ? $0 : nil } ?? Upcoming(doc: doc, flight: flight, go: flight.depart ?? Date()) }
    private var mine: Bool { day.next?.key == up.key }
    private var live: Live { mine ? day.live : Live() }
    private var over: Bool { live.down != nil || flight.over }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: mode == .live ? 1 : 1 / 60, paused: false)) { t in
                let p = place(t.date)
                ZStack(alignment: .bottom) {
                    if !setup.isEmpty {
                        EarthWeb(plan: plan(p, t.date, geo.safeAreaInsets), ready: $ready, free: $free)
                            .ignoresSafeArea()
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel([p.phase == .ground ? L("على الأرض") : Below.line(p.spot), L("بقي %@ كم", grouped(left(p)))].joined(separator: L("، ")))
                            .accessibilityIdentifier(ready ? "sky-map" : "sky-loading")
                    }
                    ZStack { if !ready { EarthShot(way: way, done: nil, foot: 380).ignoresSafeArea().transition(.opacity) } }.animation(.easeOut(duration: 0.4), value: ready).allowsHitTesting(false)
                    if stamped { stampView.padding(.bottom, room + 90) }
                    panel(p, t.date).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
                }
                .overlay(alignment: .top) { top }
                .onChange(of: p.phase) { _, x in changed(x) }
            }
        }
        .background(Color(red: 10 / 255, green: 23 / 255, blue: 48 / 255).ignoresSafeArea())
        .environment(\.colorScheme, ink == .paper ? .light : .dark)
        .preference(key: PageReady.self, value: ready)
        .task { await begin() }
        .onChange(of: phase) { _, x in if x == .active { trail = Trail.dots(up.key) } }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func begin() async {
        sights = Below.sights(way)
        trail = Trail.dots(up.key)
        look = flying(Date()) ? .follow : .route
        setup = EarthPlan.setup(way, flight)
        UIApplication.shared.isIdleTimerDisabled = flying(Date())
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fly") {
            while !ready { try? await Task.sleep(for: .seconds(0.2)) }
            try? await Task.sleep(for: .seconds(2.5))
            play(.trial)
        }
        #endif
    }

    private func plan(_ p: Airway.Place, _ t: Date, _ safe: EdgeInsets) -> EarthPlan {
        let up = p.phase != .ground && p.phase != .down
        return EarthPlan(setup: setup, now: EarthPlan.now(p, clock: when(p, t), air: up, pure: mode == .trial || mode == .live && live.fix == nil), trail: EarthPlan.trail(mode == .trial ? [] : mode == .replay || over || flying(t) ? trail : []),
                         ends: [time(false, p), time(true, p)], look: look, home: home, top: Int(safe.top) + 48, bottom: Int(room + max(safe.bottom, 6)) + 4)
    }

    // MARK: أين هي

    private func flying(_ t: Date) -> Bool { !over && FlightNow(live.state(up), t) == .air }
    private func place(_ t: Date) -> Airway.Place {
        let go = live.took(up)
        switch mode {
        case .live:
            if over { return way.place(go.addingTimeInterval(way.air * 60), up: go) }
            return live.place(up, flying(t) ? t : min(t, go)) ?? way.place(t, up: go)
        case .trial:
            var p = way.place(go.addingTimeInterval(part(t) * way.air * 60), up: go)
            if part(t) >= 1 { p.phase = .down }
            return p
        case .replay:
            guard let a = trail.first, let z = trail.last, let d = Trail.at(trail, a.t + part(t) * (z.t - a.t)) else { return way.place(go, up: go) }
            let s = Airway.Spot(lat: d.lat, lon: d.lon), f = max(0, min(1, way.along(s))), m = (d.t - a.t) / 60
            var p = way.place(Date(timeIntervalSince1970: d.t), up: Date(timeIntervalSince1970: d.t - way.minutes(f) * 60))
            p.spot = s; p.done = f; p.height = d.h; p.speed = d.v; p.minute = m; p.real = true
            if part(t) >= 1 { p.phase = .down }
            return p
        }
    }
    /// ساعة المشهد: منها ضوء الشمس على الأرض
    private func when(_ p: Airway.Place, _ t: Date) -> Date {
        switch mode {
        case .live: return over ? live.down ?? flight.arrive ?? t : flying(t) ? t : flight.depart ?? t
        case .trial: return live.took(up).addingTimeInterval(p.minute * 60)
        case .replay: return trail.first.map { Date(timeIntervalSince1970: $0.t + p.minute * 60) } ?? t
        }
    }
    /// كم مضى من العرض
    private func part(_ t: Date) -> Double { held ?? max(0, min(1, t.timeIntervalSince(began) / Self.show)) }
    private func left(_ p: Airway.Place) -> Int { Int((way.km * (1 - p.done)).rounded()) }

    private func play(_ m: Mode) {
        stamped = false
        held = nil
        began = Date().addingTimeInterval(m == .live ? 0 : 0.9)
        mode = m
        look = m == .live ? (flying(Date()) ? .follow : .route) : .follow
        home += 1
        tap(.light)
    }
    private func changed(_ x: Airway.Phase) {
        if x == .down, mode != .live || live.down != nil {
            look = .route
            Task {
                try? await Task.sleep(for: .seconds(calm ? 0.1 : 1.6))
                withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.34, bounce: 0.2)) { stamped = true }
                try? await Task.sleep(for: .seconds(0.16))
                tap(.heavy)
            }
        } else if x != .down { stamped = false }
        // أقلعت وأنت تنظر: الخريطة تتبع الطائرة وحدها
        if x == .climb, mode == .live { look = .follow; UIApplication.shared.isIdleTimerDisabled = true }
        if x == .cruise || x == .descent { tap(.soft) }
    }

    // MARK: الأعلى

    private var top: some View {
        HStack {
            Button { if let leave { leave() } else { dismiss() } } label: { Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).frame(width: 30, height: 30) }
                .glassy(.circle).accessibilityLabel(L("إغلاق"))
            Spacer()
            Text(L("من %1$@ إلى %2$@", flight.fromCity, flight.toCity)).font(.headline).foregroundStyle(.white).shadow(color: .black.opacity(0.7), radius: 4).lineLimit(1).minimumScaleFactor(0.7)
            Spacer()
            Button { home += 1; tap(.light) } label: { Image(systemName: "location.fill").font(.system(size: 15, weight: .semibold)).frame(width: 30, height: 30) }
                .glassy(.circle).accessibilityLabel(L("ارجع إلى الطائرة")).opacity(free ? 1 : 0).disabled(!free).animation(.easeOut(duration: 0.2), value: free)
        }
        .tint(.white)
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 26)
        .background { LinearGradient(colors: [Color(red: 0.02, green: 0.05, blue: 0.12).opacity(0.72), .clear], startPoint: .top, endPoint: .bottom).ignoresSafeArea(edges: .top).allowsHitTesting(false) }
    }

    // MARK: اللوح السفلي

    private func panel(_ p: Airway.Place, _ t: Date) -> some View {
        let air = p.phase != .ground && p.phase != .down
        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(head(p, t)).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.65).contentTransition(.opacity).monospacedDigit()
                        .accessibilityIdentifier("sky-head")
                    Text(under(p, t)).font(.subheadline).opacity(0.86).lineLimit(2, reservesSpace: air).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                chip(p, t)
            }
            if air || mode != .live {
                graph(p)
                HStack(alignment: .top) {
                    stat(L("الارتفاع"), L("%@ متر", grouped(Int((p.height / 10).rounded()) * 10)))
                    Spacer()
                    stat(L("السرعة"), L("%@ كم/س", digits(Int(p.speed.rounded()))))
                    Spacer()
                    stat(L("إلى %@", flight.toCity), L("%@ كم", grouped(left(p))))
                }
            } else if !over { needs }
            Picker(L("كيف تنظر إليها"), selection: $look) { ForEach(EarthLook.allCases) { Text($0.name).tag($0) } }
                .pickerStyle(.segmented).accessibilityIdentifier("sky-look")
            buttons(p, t)
        }
        .foregroundStyle(ink.text)
        .padding(18)
        .background(ink.base.opacity(0.95), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(ink.line.opacity(0.28), lineWidth: 0.8) }
        .padding(.horizontal, 10).padding(.bottom, 6)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// أهم ما تريده وأنت في الجو: كم بقي
    private func head(_ p: Airway.Place, _ t: Date) -> String {
        if p.phase == .down { return L("وصلت إلى %@", flight.toCity) }
        if p.phase == .ground { return flight.depart.map { L("الإقلاع %@", hourText($0, flight.start?.tz)) } ?? L("على الأرض") }
        return L("بقي %@", span(Int((way.air - p.minute).rounded(.up))))
    }
    private func span(_ m: Int) -> String {
        if m < 91 { return minutesText(max(1, m)) }
        return m % 60 == 0 ? hoursText(m / 60) : L("%1$@ و%2$@", hoursText(m / 60), minutesText(m % 60))
    }
    private func under(_ p: Airway.Place, _ t: Date) -> String {
        if p.phase == .down { return mode == .live ? L("الحمد لله على السلامة") : L("هذه رحلتك من أولها إلى آخرها") }
        if p.phase == .ground, flying(t) || soon(t) { return L("ننتظر الإقلاع. تبدأ وحدها لحظة تركت الأرض.") }
        if p.phase == .ground { return L("تبدأ وحدها لحظة الإقلاع، وتكمل بلا إنترنت حتى %@.", flight.toCity) }
        // أين نحن الآن، ثم ما ستراه من النافذة بعد قليل
        let now = Below.line(p.spot)
        if let s = sights.first(where: { $0.minute > p.minute + 0.4 && !now.contains($0.mark.name) }) {
            let m = max(1, Int((s.minute - p.minute).rounded()))
            let line = L("بعد %1$@ %2$@: %3$@", minutesText(m), s.place, s.mark.name)
            return now + L("، ") + (Below.seat(flight.seat) == s.at ? line + " " + L("(من نافذتك)") : line)
        }
        return now + L("، ") + L("تبدأ النزول إلى %@", flight.toCity)
    }
    /// قريبة من موعدها أو تأخرت، وما زالت على الأرض
    private func soon(_ t: Date) -> Bool { mode == .live && !over && live.up == nil && mine && t > live.state(up).depart.addingTimeInterval(-15 * 60) }

    private func chip(_ p: Airway.Place, _ t: Date) -> some View {
        var text = L("بلا إنترنت"), color = Color.green
        if mode == .replay { text = L("مسجّلة") } else if mode == .live, flying(t) {
            text = p.real ? L("موقعك الآن") : L("حساب بالوقت")
            color = p.real ? .green : .orange
        }
        return HStack(spacing: 6) { Circle().fill(color).frame(width: 7); Text(text).font(.caption.weight(.semibold)).lineLimit(1).fixedSize() }
            .padding(.horizontal, 10).padding(.vertical, 6).background(ink.text.opacity(0.10), in: Capsule())
            .accessibilityIdentifier("sky-chip")
    }
    private func stat(_ a: String, _ b: String) -> some View {
        VStack(alignment: .leading, spacing: 1) { Text(a).font(.caption).opacity(0.7); Text(b).font(.headline).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7) }
    }

    // MARK: قبل الرحلة: ما الذي جُهّز، وما الذي ينقص

    private struct Need: Identifiable { var id: String; var name: String; var ok: Bool; var fix: () -> Void }
    private var list: [Need] {
        let settings = { openURL(URL(string: UIApplication.openSettingsURLString)!) }
        let ear = CMAltimeter.authorizationStatus(), able = CMAltimeter.isRelativeAltitudeAvailable()
        return [
            Need(id: "map", name: L("صور الأرض كلها في هاتفك"), ok: EarthPack.shared.count > 0) {},
            Need(id: "place", name: L("الموقع «دائمًا»، ولو كان الهاتف في جيبك"), ok: day.follow && day.auth == .authorizedAlways) { if day.denied || day.auth == .authorizedWhenInUse && day.follow { settings() } else { day.setFollow(true) } },
            Need(id: "air", name: L("ضغط المقصورة، به نعرف الإقلاع والنزول"), ok: !able || ear == .authorized) { if ear == .notDetermined { day.hear() } else { settings() } },
            Need(id: "island", name: L("الجزيرة وشاشة القفل"), ok: Island.allowed, fix: settings)
        ]
    }
    private var needs: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(list) { n in
                HStack(spacing: 10) {
                    Image(systemName: n.ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill").foregroundStyle(n.ok ? Color.green : .orange)
                    Text(n.name).font(.subheadline).lineLimit(2).minimumScaleFactor(0.8)
                    Spacer(minLength: 6)
                    if !n.ok { Button(L("اسمح"), action: n.fix).font(.subheadline.weight(.semibold)).buttonStyle(.plain).padding(.horizontal, 14).padding(.vertical, 6).background(ink.text.opacity(0.14), in: Capsule()).accessibilityIdentifier("need-" + n.id) }
                }
                .frame(minHeight: 26)
                .accessibilityElement(children: n.ok ? .combine : .contain)
            }
            // رخصة الصور تطلب ذكر أصحابها
            Button { openURL(URL(string: "https://s2maps.eu")!) } label: { Text(L("صور الأرض: سنتينل ٢ من إي أو إكس، والبحر من ناسا").westernIfNeeded).font(.caption2).opacity(0.6) }.buttonStyle(.plain)
        }
    }

    /// صعود وسفر ونزول. في الإعادة اسحب عليها لتتنقل
    private func graph(_ p: Airway.Place) -> some View {
        let f = max(0, min(1, p.minute / way.air))
        return VStack(spacing: 5) {
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                let hill = Path { q in for i in 0...70 { let k = Double(i) / 70, y = h - 4 - way.height(k * way.air) / way.top * (h - 20); i == 0 ? q.move(to: CGPoint(x: 0, y: h - 4)) : q.addLine(to: CGPoint(x: k * w, y: y)) } }
                let fill = Path { q in q.addPath(hill); q.addLine(to: CGPoint(x: w, y: h)); q.addLine(to: CGPoint(x: 0, y: h)); q.closeSubpath() }
                let y = h - 4 - min(1.05, p.height / way.top) * (h - 20)
                ZStack {
                    fill.fill(LinearGradient(colors: [ink.line.opacity(0.26), ink.line.opacity(0.04)], startPoint: .top, endPoint: .bottom))
                    fill.fill(ink.line.opacity(0.34)).mask(alignment: .leading) { Rectangle().frame(width: f * w) }
                    hill.stroke(ink.line.opacity(0.5), lineWidth: 1.4)
                    hill.trimmedPath(from: 0, to: 1).stroke(ink.text, style: StrokeStyle(lineWidth: 2.2, lineCap: .round)).mask(alignment: .leading) { Rectangle().frame(width: f * w) }
                    Image(systemName: "airplane").font(.system(size: 17, weight: .bold))
                        .rotationEffect(.degrees(p.phase == .climb ? -16 : p.phase == .descent ? 12 : 0))
                        .shadow(color: ink.base, radius: 3)
                        .position(x: f * w, y: max(9, y - 8))
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                    guard mode != .live else { return }
                    held = max(0, min(1, v.location.x / w))
                }.onEnded { _ in
                    guard let x = held else { return }
                    began = Date().addingTimeInterval(-x * Self.show)
                    held = nil
                })
            }
            .frame(height: 62)
            .environment(\.layoutDirection, .leftToRight)
            HStack {
                Text(ends(false, p)); Spacer(); Text(ends(true, p))
            }
            .font(.caption.weight(.medium)).opacity(0.85).monospacedDigit()
            .environment(\.layoutDirection, .leftToRight)
        }
        .accessibilityHidden(true)
    }
    private func time(_ last: Bool, _ p: Airway.Place) -> String {
        let z = last ? flight.end?.tz : flight.start?.tz, d = last ? (live.down ?? (flying(Date()) ? p.lands : flight.arrive)) : (live.up ?? flight.depart)
        return d.map { hourText($0, z) } ?? ""
    }
    private func ends(_ last: Bool, _ p: Airway.Place) -> String { (last ? flight.toCity : flight.fromCity) + " " + time(last, p) }

    @ViewBuilder private func buttons(_ p: Airway.Place, _ t: Date) -> some View {
        if mode != .live {
            HStack(spacing: 10) {
                Button { play(mode) } label: { Label(L("من أولها"), systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity, minHeight: 34) }.glassy()
                Button { play(.live) } label: { Text(L("تم")).frame(maxWidth: .infinity, minHeight: 34) }.glassy().accessibilityIdentifier("sky-stop")
            }
        } else if soon(t) {
            // إذا لم يعرفها الهاتف وحده: لمسة منك تضبط العد كله
            Button { day.rise(); tap(.medium) } label: { Label(L("أقلعنا الآن"), systemImage: "airplane.departure").frame(maxWidth: .infinity, minHeight: 36) }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(ink.line).foregroundStyle(ink.base).fontWeight(.semibold)
                .accessibilityIdentifier("sky-rise")
        } else if !flying(t) {
            if trail.count > 8 {
                Button { play(.replay) } label: { Label(L("أعد رحلتك كما طارت"), systemImage: "play.fill").frame(maxWidth: .infinity, minHeight: 36) }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(ink.line).foregroundStyle(ink.base).fontWeight(.semibold)
                    .accessibilityIdentifier("sky-play")
            }
        } else if !p.real {
            Text(L("نحسب المكان من وقت الإقلاع. قرّب الهاتف من النافذة لحظة فنأخذ مكانك الحقيقي.")).font(.footnote).opacity(0.8)
        }
    }
    private var stampView: some View {
        ArrivalStamp(city: flight.toCity, date: live.down ?? flight.arrive ?? Date(), zone: flight.end?.tz, ink: ink.text, size: 168)
            .background(Circle().fill(ink.base.opacity(0.86)))
            .rotationEffect(.degrees(-13))
            .transition(.scale(scale: 2.4).combined(with: .opacity))
            .allowsHitTesting(false)
    }
}

