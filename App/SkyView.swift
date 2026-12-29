import SwiftUI

/// الطائرة في السماء. الخريطة والأسماء والحساب كلها في الهاتف، فتعمل في وضع الطيران.
/// قمر الملاحة يعطي المكان الحقيقي، وإذا انقطع أكملنا بالوقت حتى يعود
struct SkyView: View {
    let doc: UUID
    let flight: Flight
    let way: Airway

    private enum Mode { case live, trial, replay }
    @ObservedObject private var day = FlightDay.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var calm
    @AppStorage(TicketInk.store) private var ink = TicketInk.royal
    @State private var mode = Mode.live
    @State private var began = Date()
    @State private var held: Double?            // إصبعك على الرسم: من صفر إلى واحد
    @State private var near = 0.0               // صفر: الطريق كله. واحد: قرب الطائرة
    @State private var pinch = 1.0
    @State private var pinched = 1.0
    @State private var shift = CGSize.zero
    @State private var shifted = CGSize.zero
    @State private var room: CGFloat = 330      // ارتفاع اللوح السفلي
    @State private var stamped = false
    @State private var sights: [Below.Sight] = []
    @State private var trail: [Trail.Dot] = []

    /// التجربة: الرحلة كلها في ثلاثة أرباع الدقيقة
    static let show = 45.0

    private var up: Upcoming { day.next.flatMap { $0.doc == doc && $0.go == flight.depart ? $0 : nil } ?? Upcoming(doc: doc, flight: flight, go: flight.depart ?? Date()) }
    private var live: Live { day.next?.key == up.key ? day.live : Live() }
    private var over: Bool { live.down != nil || flight.over }

    var body: some View {
        TimelineView(.animation(minimumInterval: mode == .live ? 1 : 1 / 60, paused: false)) { t in
            let p = place(t.date)
            ZStack(alignment: .bottom) {
                SkyCanvas(way: way, place: p, trail: mode == .trial ? [] : seen(p), ink: ink, seat: Below.seat(flight.seat), near: near, zoom: pinch, move: shift, room: room, ground: mode == .live && !flying(t.date))
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .gesture(pan.simultaneously(with: magnify))
                    .accessibilityElement()
                    .accessibilityLabel([p.phase == .ground ? L("على الأرض") : Below.line(p.spot), L("بقي %@ كم", grouped(left(p)))].joined(separator: L("، ")))
                    .accessibilityIdentifier("sky-map")
                if stamped { stampView.padding(.bottom, room + 90) }
                panel(p, t.date).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
            }
            .overlay(alignment: .top) { top }
            .onChange(of: p.phase) { _, x in phase(x) }
        }
        .background(ink.halo.ignoresSafeArea())
        .environment(\.colorScheme, ink == .paper ? .light : .dark)
        .task { await begin() }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func begin() async {
        sights = Below.sights(way)
        trail = Trail.dots(up.key)
        day.hear()
        UIApplication.shared.isIdleTimerDisabled = flying(Date())
        try? await Task.sleep(for: .seconds(1.1))
        if flying(Date()) { withAnimation(.smooth(duration: 1.8)) { near = 1 } }
        if ProcessInfo.processInfo.arguments.contains("-fly") { play(.trial) }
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
            return way.place(go.addingTimeInterval(part(t) * way.air * 60), up: go)
        case .replay:
            guard let a = trail.first, let z = trail.last, let d = Trail.at(trail, a.t + part(t) * (z.t - a.t)) else { return way.place(go, up: go) }
            let s = Airway.Spot(lat: d.lat, lon: d.lon), f = max(0, min(1, way.along(s))), m = (d.t - a.t) / 60
            var p = way.place(Date(timeIntervalSince1970: d.t), up: Date(timeIntervalSince1970: d.t - way.minutes(f) * 60))
            p.spot = s; p.done = f; p.height = d.h; p.speed = d.v; p.minute = m; p.real = true
            if part(t) >= 1 { p.phase = .down }
            return p
        }
    }
    /// كم مضى من العرض
    private func part(_ t: Date) -> Double { held ?? max(0, min(1, t.timeIntervalSince(began) / Self.show)) }
    /// ما سُجّل من الطريق حتى الآن
    private func seen(_ p: Airway.Place) -> [Trail.Dot] {
        if mode == .live { return over || flying(Date()) ? Trail.dots(up.key) : [] }
        guard let a = trail.first else { return [] }
        return trail.filter { $0.t <= a.t + p.minute * 60 }
    }
    private func left(_ p: Airway.Place) -> Int { Int((way.km * (1 - p.done)).rounded()) }

    private func play(_ m: Mode) {
        stamped = false
        held = nil
        began = Date().addingTimeInterval(m == .live ? 0 : 0.9)
        withAnimation(.smooth(duration: 1.6)) { mode = m; near = m == .live ? (flying(Date()) ? 1 : 0) : 1; pinch = 1; pinched = 1; shift = .zero; shifted = .zero }
        tap(.light)
    }
    private func phase(_ x: Airway.Phase) {
        if x == .down, mode != .live || live.down != nil {
            withAnimation(.smooth(duration: 1.4)) { near = 0; pinch = 1; pinched = 1; shift = .zero; shifted = .zero }
            Task {
                try? await Task.sleep(for: .seconds(calm ? 0.1 : 1.0))
                withAnimation(calm ? .easeOut(duration: 0.2) : .spring(duration: 0.34, bounce: 0.2)) { stamped = true }
                try? await Task.sleep(for: .seconds(0.16))
                tap(.heavy)
            }
        } else if x != .down { stamped = false }
        if x == .cruise || x == .descent { tap(.soft) }
    }

    // MARK: الأصابع

    private var pan: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { v in shift = CGSize(width: shifted.width + v.translation.width, height: shifted.height + v.translation.height) }
            .onEnded { _ in shifted = shift }
    }
    private var magnify: some Gesture {
        MagnifyGesture().onChanged { v in pinch = max(0.35, min(6, pinched * v.magnification)) }.onEnded { _ in pinched = pinch }
    }
    private var strayed: Bool { shift != .zero || pinch != 1 }

    // MARK: الأعلى

    private var top: some View {
        HStack {
            Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).frame(width: 30, height: 30) }
                .glassy(.circle).accessibilityLabel(L("إغلاق"))
            Spacer()
            Text(L("من %1$@ إلى %2$@", flight.fromCity, flight.toCity)).font(.headline).foregroundStyle(ink.text).lineLimit(1).minimumScaleFactor(0.7)
            Spacer()
            Button {
                withAnimation(.smooth(duration: 0.9)) { if strayed { pinch = 1; pinched = 1; shift = .zero; shifted = .zero } else { near = near > 0.5 ? 0 : 1 } }
                tap(.light)
            } label: { Image(systemName: strayed ? "location.fill" : near > 0.5 ? "arrow.down.right.and.arrow.up.left" : "plus.magnifyingglass").font(.system(size: 15, weight: .semibold)).frame(width: 30, height: 30) }
                .glassy(.circle).accessibilityLabel(strayed ? L("ارجع إلى الطائرة") : near > 0.5 ? L("الطريق كله") : L("قرب الطائرة"))
        }
        .tint(ink.text)
        .padding(.horizontal, 16).padding(.top, 8)
    }

    // MARK: اللوح السفلي

    private func panel(_ p: Airway.Place, _ t: Date) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(head(p, t)).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.65).contentTransition(.opacity)
                    Text(under(p, t)).font(.subheadline).opacity(0.82).lineLimit(2).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                chip(p, t)
            }
            graph(p)
            HStack(alignment: .top) {
                stat(L("الارتفاع"), L("%@ متر", grouped(Int((p.height / 10).rounded()) * 10)))
                Spacer()
                stat(L("السرعة"), L("%@ كم/س", digits(Int(p.speed.rounded()))))
                Spacer()
                stat(L("بقي"), L("%@ كم", grouped(left(p))))
            }
            buttons(t)
        }
        .foregroundStyle(ink.text)
        .padding(18)
        .background(ink.base.opacity(0.94), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(ink.line.opacity(0.28), lineWidth: 0.8) }
        .padding(.horizontal, 10).padding(.bottom, 6)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func head(_ p: Airway.Place, _ t: Date) -> String {
        if p.phase == .down { return L("وصلت إلى %@", flight.toCity) }
        if p.phase == .ground { return flight.depart.map { L("الإقلاع %@", hourText($0, flight.start?.tz)) } ?? L("على الأرض") }
        return Below.line(p.spot)
    }
    private func under(_ p: Airway.Place, _ t: Date) -> String {
        if p.phase == .down { return mode == .live ? L("الحمد لله على السلامة") : L("هذه رحلتك من أولها إلى آخرها") }
        if p.phase == .ground, flying(t) { return L("ننتظر الإقلاع") }
        if mode == .live, !flying(t) { return L("في الجو تراها هنا على الخريطة، حتى في وضع الطيران.") }
        // ما ستراه من النافذة بعد قليل
        let now = Below.line(p.spot)
        if let s = sights.first(where: { $0.minute > p.minute + 0.4 && !now.contains($0.mark.name) }) {
            let m = max(1, Int((s.minute - p.minute).rounded()))
            let line = L("بعد %1$@ %2$@: %3$@", minutesText(m), s.place, s.mark.name)
            return Below.seat(flight.seat) == s.at ? line + " " + L("(من نافذتك)") : line
        }
        return L("تبدأ النزول إلى %@", flight.toCity)
    }
    private func chip(_ p: Airway.Place, _ t: Date) -> some View {
        var text = L("بلا إنترنت"), color = ink.line
        if mode == .trial { text = L("تجربة") } else if mode == .replay { text = L("مسجّلة") } else if flying(t) {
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

    /// صعود وسفر ونزول. في التجربة اسحب عليها لتتنقل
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
    private func ends(_ last: Bool, _ p: Airway.Place) -> String {
        let z = last ? flight.end?.tz : flight.start?.tz, d = last ? (live.down ?? (flying(Date()) ? p.lands : flight.arrive)) : (live.up ?? flight.depart)
        return (last ? flight.toCity : flight.fromCity) + (d.map { " " + hourText($0, z) } ?? "")
    }

    @ViewBuilder private func buttons(_ t: Date) -> some View {
        if mode != .live {
            HStack(spacing: 10) {
                Button { play(mode) } label: { Label(L("من أولها"), systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity, minHeight: 34) }.glassy()
                Button { play(.live) } label: { Text(L("إنهاء التجربة")).frame(maxWidth: .infinity, minHeight: 34) }.glassy().accessibilityIdentifier("sky-stop")
            }
        } else if !flying(t) {
            let mine = trail.count > 8
            Button { play(mine ? .replay : .trial) } label: { Label(mine ? L("أعد رحلتك كما طارت") : L("جرّبها الآن"), systemImage: "play.fill").frame(maxWidth: .infinity, minHeight: 36) }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(ink.line).foregroundStyle(ink.base).fontWeight(.semibold)
                .accessibilityIdentifier("sky-play")
        } else if !place(t).real {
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

/// الخريطة نفسها. تُرسم من الساحل المحفوظ في التطبيق، فتُكبَّر بلا إنترنت ولا ضباب
private struct SkyCanvas: View, Animatable {
    let way: Airway
    let place: Airway.Place
    let trail: [Trail.Dot]
    let ink: TicketInk
    let seat: Below.Sight.Where?
    var near: Double
    var zoom: Double
    var move: CGSize
    var room: CGFloat
    let ground: Bool

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, CGSize.AnimatableData> {
        get { AnimatablePair(AnimatablePair(near, zoom), move.animatableData) }
        set { near = newValue.first.first; zoom = newValue.first.second; move.animatableData = newValue.second }
    }

    /// الساحل حول الطريق، مرة واحدة لكل رحلة
    private final class Shore {
        let path: Path, mid: SIMD2<Double>, zoom: Double, side: Double
        init(_ w: Airway, _ close: Double) {
            let p = Coast.flat(w.a.lon, w.a.lat), q = Coast.flat(w.b.lon, w.b.lat)
            mid = (p + q) / 2
            // هامش يكفي للتحريك والتصغير حول المدينتين
            let span = max(abs(p.x - q.x), abs(p.y - q.y)) + 0.16
            zoom = min(close, 5200 / span)
            side = span * zoom * 1.9
            path = Coast.land(Coast.Window(mid: mid, zoom: zoom, size: CGSize(width: side, height: side)), fine: 0.9)
        }
    }
    private static var kept: (key: String, shore: Shore)?
    private func shore(_ close: Double) -> Shore {
        let key = "\(way.a)-\(way.b)"
        if let k = Self.kept, k.key == key { return k.shore }
        let s = Shore(way, close)
        Self.kept = (key, s)
        return s
    }

    var body: some View {
        Canvas { g, size in
            let open = CGSize(width: size.width, height: max(200, size.height - room))
            // الطريق كله، والقريب: نحو 330 كيلومترًا في عرض الشاشة
            let all = Coast.Window.fit(way.a, way.b, CGSize(width: open.width, height: open.height - 130), pad: 54)
            let here = Coast.flat(place.spot.lon, place.spot.lat)
            let close = Double(size.width) / (330 / (Airway.earth * cos(place.spot.lat * .pi / 180)))
            let z = exp(log(all.zoom) + (log(max(close, all.zoom)) - log(all.zoom)) * near) * zoom
            let mid = all.mid + (here - all.mid) * near
            // المركز في وسط ما يظهر فوق اللوح
            let cx = size.width / 2 + move.width, cy = 70 + (open.height - 40) / 2 + move.height
            func pt(_ m: SIMD2<Double>) -> CGPoint { CGPoint(x: (m.x - mid.x) * z + cx, y: (m.y - mid.y) * z + cy) }
            func pt(_ s: Airway.Spot) -> CGPoint { pt(Coast.flat(s.lon, s.lat)) }

            g.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [Color(uiColor: ink.ui(1)), Color(uiColor: ink.ui(0))]), center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: size.height * 0.75))

            // اليابسة
            let s = shore(close), k = z / s.zoom, o = pt(s.mid)
            let side = s.side
            let t = CGAffineTransform(translationX: o.x, y: o.y).scaledBy(x: k, y: k).translatedBy(x: -side / 2, y: -side / 2)
            let land = s.path.applying(t)
            g.stroke(land, with: .color(ink.line.opacity(0.07)), style: StrokeStyle(lineWidth: 22, lineJoin: .round))
            g.stroke(land, with: .color(ink.line.opacity(0.12)), style: StrokeStyle(lineWidth: 8, lineJoin: .round))
            g.fill(land, with: .color(Color(uiColor: ink.ui(2))), style: FillStyle(eoFill: true))
            g.stroke(land, with: .color(ink.line.opacity(0.9)), lineWidth: 1.1)

            names(&g, size, z, close, pt)

            // الطريق: ما بقي منقّط، وما مضى متصل. وما سجّله القمر يُرسم كما كان
            func road(_ a: Double, _ b: Double) -> Path { Path { p in for i in 0...60 { let q = pt(way.spot(a + (b - a) * Double(i) / 60)); i == 0 ? p.move(to: q) : p.addLine(to: q) } } }
            let me = pt(place.spot)
            var ahead = Path()
            ahead.move(to: me)
            for i in 1...50 { let f = place.done + (1 - place.done) * Double(i) / 50; ahead.addLine(to: pt(way.spot(f, off: way.side(place.spot) * (1 - Double(i) / 50)))) }
            g.stroke(ahead, with: .color(ink.text.opacity(0.75)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, dash: [0.6, 7]))
            if trail.count > 2 {
                var past = Path()
                past.addLines(trail.map { pt(Airway.Spot(lat: $0.lat, lon: $0.lon)) } + [me])
                g.stroke(past, with: .color(ink.text), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            } else if place.done > 0.002 { g.stroke(road(0, place.done), with: .color(ink.text), style: StrokeStyle(lineWidth: 3, lineCap: .round)) }

            // لا يزاحم الخريطة عنوانها
            g.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 134)), with: .linearGradient(Gradient(stops: [.init(color: ink.base.opacity(0.94), location: 0), .init(color: ink.base.opacity(0.86), location: 0.68), .init(color: ink.base.opacity(0), location: 1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 134)))

            for (c, end) in [(way.a, false), (way.b, true)] {
                let q = pt(c), r = CGRect(x: q.x - 7, y: q.y - 7, width: 14, height: 14)
                g.fill(Path(ellipseIn: r.insetBy(dx: -5, dy: -5)), with: .color(ink.text.opacity(0.18)))
                g.fill(Path(ellipseIn: r), with: .color(end ? ink.base : ink.text))
                if end { g.stroke(Path(ellipseIn: r.insetBy(dx: 1.4, dy: 1.4)), with: .color(ink.text), lineWidth: 2.8) }
            }

            // الطائرة وظلها على الأرض: كلما ارتفعت ابتعد عنها
            let size0 = 34 + 12 * near, h = place.height / way.top
            func craft(_ at: CGPoint, _ scale: Double) -> Path {
                PlaneShape().path(in: CGRect(x: -size0 / 2, y: -size0 * 0.53, width: size0, height: size0 * 1.06))
                    .applying(CGAffineTransform(translationX: at.x, y: at.y).rotated(by: place.course * .pi / 180).scaledBy(x: scale, y: scale))
            }
            var dark = g
            dark.addFilter(.blur(radius: 2 + 4 * h))
            dark.fill(craft(CGPoint(x: me.x + 5 + 17 * h, y: me.y + 6 + 22 * h), 0.86), with: .color(.black.opacity(0.42)))
            if !ground { g.stroke(Path(ellipseIn: CGRect(x: me.x - 33, y: me.y - 33, width: 66, height: 66)), with: .color(ink.text.opacity(0.34)), style: StrokeStyle(lineWidth: 1.4, dash: place.real ? [] : [4, 5])) }
            g.stroke(craft(me, 1), with: .color(ink.halo), lineWidth: 5)
            g.fill(craft(me, 1), with: .color(ink.text))
        }
    }

    /// الأسماء على الخريطة، بعيدة عن الطريق، والأكبر أولًا
    private func names(_ g: inout GraphicsContext, _ size: CGSize, _ z: Double, _ close: Double, _ pt: (Airway.Spot) -> CGPoint) {
        var used: [CGRect] = []
        let box = CGRect(x: 10, y: 118, width: size.width - 20, height: max(0, size.height - 178)), deep = z > close * 0.62
        for m in Below.all.sorted(by: { ($0.see, $0.under) > ($1.see, $1.under) }) {
            let q = pt(m.spot)
            guard box.contains(q) else { continue }
            if m.kind == .sea {
                guard m.under < 900, m.under * z / (Airway.earth * cos(m.spot.lat * .pi / 180)) > 90 else { continue }
                let r = g.resolve(Text(m.name).font(.system(size: 15, weight: .medium)).foregroundStyle(ink.line.opacity(0.62)))
                let s = r.measure(in: size), f = CGRect(x: q.x - s.width / 2, y: q.y - s.height / 2, width: s.width, height: s.height)
                guard !used.contains(where: { $0.intersects(f) }) else { continue }
                used.append(f)
                g.draw(r, in: f)
                continue
            }
            guard deep ? m.under >= 12 : m.see >= 90 else { continue }
            let near = min(Airway.km(m.spot, way.a), Airway.km(m.spot, way.b)) < 22
            let big = m.kind == .island && m.under >= 45 || near
            let r = g.resolve(Text(m.name).font(.system(size: near ? 19 : big ? 17 : 14, weight: near ? .bold : .semibold)).foregroundStyle(ink.text.opacity(near ? 1 : 0.88)))
            let s = r.measure(in: size)
            var f: CGRect
            if big, !near { f = CGRect(x: q.x - s.width / 2, y: q.y - s.height / 2, width: s.width, height: s.height) } else {
                // إلى الجهة التي لا يمر بها الطريق
                let road = pt(way.spot(max(0.02, min(0.98, way.along(m.spot))))), right = q.x >= road.x
                f = CGRect(x: right ? q.x + 11 : q.x - 11 - s.width, y: q.y - s.height / 2, width: s.width, height: s.height)
                g.fill(Path(ellipseIn: CGRect(x: q.x - 2.6, y: q.y - 2.6, width: 5.2, height: 5.2)), with: .color(ink.text.opacity(near ? 0 : 0.8)))
            }
            guard !used.contains(where: { $0.intersects(f.insetBy(dx: -4, dy: -1)) }) else { continue }
            used.append(f)
            var soft = g
            soft.addFilter(.shadow(color: Color(uiColor: ink.ui(1)), radius: 3))
            soft.draw(r, in: f)
        }
    }
}

/// بابها في صفحة يوم السفر: خريطة صغيرة حية
struct SkyCard: View {
    let up: Upcoming
    let sky: Sky?
    let open: () -> Void
    var body: some View {
        if let w = up.facts.way {
            Button(action: open) {
                HStack(spacing: 14) {
                    SkyMap(way: w, sky: sky, size: CGSize(width: 92, height: 92), pad: 13).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(sky?.name ?? L("تتبّع الطائرة في السماء")).font(.headline).foregroundStyle(Gold.ink)
                        Text(sky?.line ?? L("تعرف أين أنت وما تحتك، بلا إنترنت. جرّبها الآن.")).font(.subheadline).foregroundStyle(.white.opacity(0.84)).multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(Gold.ink.opacity(0.7))
                }
                .padding(13)
                .background(Gold.ground, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityIdentifier("sky-card")
        }
    }
}
