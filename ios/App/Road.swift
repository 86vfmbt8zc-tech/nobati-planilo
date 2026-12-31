import MapKit
import SwiftUI

// الطريق إلى العمل: الخريطة من مكانك إلى الفندق، والكاميرا تطير فوقه.
// اختر الوسيلة فيتبدّل الطريق، وبها تُحسب التنبيهات

struct RoadPage: View {
    @ObservedObject private var commute = Commute.shared
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var line: MKPolyline?
    @State private var camera = MapCameraPosition.automatic
    @State private var flying: Task<Void, Never>?
    @State private var shown = 0.0               // كم رُسم من الطريق
    @State private var by: Travel = .walk

    private var end: CLLocationCoordinate2D? { Self.demo?.1 ?? commute.work }
    private var start: CLLocationCoordinate2D? { Self.demo?.0 ?? commute.routes?.from.coordinate ?? commute.home }

    var body: some View {
        Leaf(title: tr("الطريق إلى العمل", "Way to work", "Arbeitsweg", "Strada per il lavoro")) {
            ZStack(alignment: .bottom) {
                Map(position: $camera) {
                    if let points = drawn, points.count > 1 {
                        MapPolyline(coordinates: points).stroke(Color(hex: 0x0C4555), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
                        MapPolyline(coordinates: points).stroke(Ink.gilt, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                    }
                    if let start { Annotation(tr("أنت", "You", "Du", "Tu"), coordinate: start) { pin("figure.walk", Hue.navy.tone.top.color) } }
                    if let end { Annotation(tr("العمل", "Work", "Arbeit", "Lavoro"), coordinate: end) { pin("building.2.fill", Hue.petrol.tone.top.color) } }
                }
                .mapStyle(.standard(elevation: .realistic, emphasis: .muted, pointsOfInterest: .excludingAll))
                .mapControlVisibility(.hidden)
                .ignoresSafeArea(edges: .bottom)
                board.padding(14)
            }
        }
        .task(id: by) { await draw() }
        .onAppear { by = commute.chosen }
        .onDisappear { flying?.cancel() }
    }

    private var drawn: [CLLocationCoordinate2D]? {
        guard let line else { return nil }
        let all = line.points
        return Array(all.prefix(max(2, Int(Double(all.count) * shown))))
    }
    private func pin(_ icon: String, _ c: Color) -> some View {
        Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.gilt).frame(width: 40, height: 40).background(c, in: Circle()).overlay { Circle().strokeBorder(Ink.gilt, lineWidth: 1.6) }.shadow(color: .black.opacity(0.35), radius: 5, y: 3)
    }

    // MARK: اللوح

    private var board: some View {
        let r = commute.routes, far = commute.chosen != .walk, tone = Hue.petrol.tone
        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(head).font(.title2.bold()).contentTransition(.numericText())
                    if let t = commute.next, !commute.onTheWay, t.leave > Date() { Text(tr("اخرج \(ltr(clockText(t.leave))) لتصل \(ltr(clockText(t.arrive)))", "Leave at \(ltr(clockText(t.leave))) to arrive \(ltr(clockText(t.arrive)))", "Um \(ltr(clockText(t.leave))) los, dann bist du \(ltr(clockText(t.arrive))) da", "Esci alle \(ltr(clockText(t.leave))) per arrivare alle \(ltr(clockText(t.arrive)))")).font(.subheadline).foregroundStyle(Ink.gilt) }
                }
                Spacer()
                if let r { Text(distanceText(r.meters)).font(.system(.headline, design: .rounded)).foregroundStyle(.white.opacity(0.85)) }
            }
            if let r {
                HStack(spacing: 8) {
                    ForEach(r.list) { x in
                        let on = x.by == by, can = x.seconds != nil
                        Button {
                            tap()
                            withAnimation(.snappy(duration: 0.28)) { by = x.by }
                            if far, x.by != .walk { commute.farTravel = x.by }
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: x.by.icon).font(.system(size: 17, weight: .semibold)).frame(height: 22)
                                Text(x.seconds.map { $0 > 86400 ? tr("أكثر من يوم", "Over a day", "Über 1 Tag", "Oltre 1 giorno") : minutesText(max(1, Int(($0 / 60).rounded(.up)))) } ?? tr("لا يوجد", "None", "Keine", "Nessuno")).font(.system(.subheadline, design: .rounded).weight(.bold))
                                Text(x.by.how).font(.caption).opacity(0.85)
                            }
                            .lineLimit(1).minimumScaleFactor(0.65)
                            .foregroundStyle(on ? Color(hex: 0x0A2A34) : .white.opacity(can ? 1 : 0.5))
                            .frame(maxWidth: .infinity).padding(.vertical, 9).padding(.horizontal, 4)
                            .background(on ? AnyShapeStyle(Ink.gilt) : AnyShapeStyle(.white.opacity(0.12)), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }
                        .buttonStyle(Squeeze(by: 0.95)).disabled(!can)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                if far { Text(tr("التنبيهات تُحسب بالوسيلة التي تختارها.", "Alerts use the option you choose.", "Erinnerungen richten sich nach deiner Wahl.", "Gli avvisi usano il mezzo che scegli.")).font(.footnote).foregroundStyle(.white.opacity(0.75)) }
            }
            Button { tap(); fly() } label: {
                Label(tr("طِر فوق الطريق", "Fly over the route", "Über den Weg fliegen", "Sorvola la strada"), systemImage: "airplane").font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 46).background(.white.opacity(0.13), in: Capsule())
            }
            .buttonStyle(Squeeze()).disabled(line == nil).opacity(line == nil ? 0.5 : 1).accessibilityIdentifier("fly")
        }
        .foregroundStyle(.white).padding(17)
        .slab(tone.top.color, tone.body.mix(tone.top, 0.4).color, radius: 28)
        .shadow(color: .black.opacity(0.3), radius: 16, y: 8)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    private var head: String {
        guard let s = commute.routes?.list.first(where: { $0.by == by })?.seconds else { return tr("طريقك إلى العمل", "Your way to work", "Dein Weg zur Arbeit", "La tua strada") }
        return minutesText(max(1, Int((s / 60).rounded(.up)))) + " " + by.how
    }

    // MARK: الرسم والطيران

    private func draw() async {
        guard let a = start, let b = end else { return }
        let req = MKDirections.Request()
        req.source = MKMapItem(placemark: MKPlacemark(coordinate: a))
        req.destination = MKMapItem(placemark: MKPlacemark(coordinate: b))
        req.transportType = by == .walk ? .walking : .automobile      // خرائط أبل لا تعطي خط القطار، فنرسم السيارة
        let got = try? await MKDirections(request: req).calculate().routes.first?.polyline
        if Task.isCancelled { return }
        let new = got ?? MKPolyline(coordinates: [a, b], count: 2)
        line = new
        shown = 0
        whole(new)
        for i in 1...45 {
            try? await Task.sleep(for: .milliseconds(16))
            if Task.isCancelled { return }
            shown = 1 - pow(1 - Double(i) / 45, 2.4)
        }
        shown = 1
    }
    private func whole(_ l: MKPolyline) {
        let r = l.boundingMapRect, pad = max(r.width, r.height, 900) * 0.42
        let box = MKMapRect(x: r.minX - pad, y: r.minY - pad, width: r.width + pad * 2, height: r.height + pad * 3.4)
        withAnimation(calm ? nil : .easeInOut(duration: 0.9)) { camera = .rect(box) }
    }

    /// من أول الطريق إلى آخره، قريبًا من الأرض، ثم يرجع إلى المشهد كله
    private func fly() {
        guard let l = line else { return }
        flying?.cancel()
        let p = l.points, n = 9
        guard p.count > 1, !calm else { return whole(l) }
        let long = zip(p, p.dropFirst()).reduce(0) { $0 + MKMapPoint($1.0).distance(to: MKMapPoint($1.1)) }
        let near = min(3500, max(420, long * 0.35)), beat = min(1.5, max(0.8, long / 1800))
        flying = Task {
            for i in 0...n {
                let at = p[min(p.count - 1, i * (p.count - 1) / n)], to = p[min(p.count - 1, (i + 1) * (p.count - 1) / n)]
                let turn = i == n ? nil : Self.heading(at, to)
                withAnimation(.linear(duration: i == 0 ? 0.9 : beat)) { camera = .camera(MapCamera(centerCoordinate: at, distance: near, heading: turn ?? Self.heading(p[max(0, p.count - 2 - p.count / 9)], at), pitch: 62)) }
                try? await Task.sleep(for: .seconds(i == 0 ? 0.95 : beat))
                if Task.isCancelled { return }
            }
            haptic(.success)
            try? await Task.sleep(for: .seconds(0.9))
            if !Task.isCancelled { whole(l) }
        }
    }
    private static func heading(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let y = sin((b.longitude - a.longitude) * .pi / 180) * cos(b.latitude * .pi / 180)
        let x = cos(a.latitude * .pi / 180) * sin(b.latitude * .pi / 180) - sin(a.latitude * .pi / 180) * cos(b.latitude * .pi / 180) * cos((b.longitude - a.longitude) * .pi / 180)
        return (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }

    #if DEBUG
    /// صور المحاكي للعموم: طريق في مدينة بعيدة لا علاقة لها بك
    private static let demo: (CLLocationCoordinate2D, CLLocationCoordinate2D)? = Store.shots ? (CLLocationCoordinate2D(latitude: 46.4983, longitude: 11.3548), CLLocationCoordinate2D(latitude: 46.4907, longitude: 11.3398)) : nil
    #else
    private static let demo: (CLLocationCoordinate2D, CLLocationCoordinate2D)? = nil
    #endif
}

private extension MKPolyline {
    var points: [CLLocationCoordinate2D] {
        var l = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: pointCount)
        getCoordinates(&l, range: NSRange(location: 0, length: pointCount))
        return l
    }
}
