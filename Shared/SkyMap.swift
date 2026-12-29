import SwiftUI

/// خريطة الرحلة في الجزيرة وعلى شاشة القفل: الساحل الحقيقي، والطريق، والطائرة في مكانها
struct SkyMap: View {
    let way: [Double]
    var sky: Sky?
    let size: CGSize
    var pad: CGFloat = 14
    var sea = Gold.ground
    var land = Color(red: 0.48, green: 0.07, blue: 0.10)
    var line = Gold.ink

    var body: some View {
        if way.count == 4, let w = Airway(.init(lat: way[0], lon: way[1]), .init(lat: way[2], lon: way[3])) {
            let v = Coast.Window.fit(w.a, w.b, size, pad: pad)
            let shore = Coast.land(v, fine: 1.1)
            let f = sky.map { max(0, min(1, w.along(.init(lat: $0.lat, lon: $0.lon)))) } ?? 0
            let here = sky.map { v.point(.init(lat: $0.lat, lon: $0.lon)) }
            ZStack {
                sea.brightness(-0.06)
                shore.fill(land, style: FillStyle(eoFill: true))
                shore.stroke(line.opacity(0.55), lineWidth: 0.7)
                Self.road(w, v, 0, 1).stroke(line.opacity(0.75), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [0.5, 4]))
                if f > 0.01 { Self.road(w, v, 0, f).stroke(line, style: StrokeStyle(lineWidth: 1.8, lineCap: .round)) }
                Circle().fill(line).frame(width: 6).position(v.point(w.a))
                Circle().fill(sea).overlay { Circle().strokeBorder(line, lineWidth: 1.6) }.frame(width: 8).position(v.point(w.b))
                if let here, let sky {
                    PlaneShape().fill(line).frame(width: 21, height: 22).shadow(color: sea, radius: 2)
                        .rotationEffect(.degrees(sky.course)).position(here)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    static func road(_ w: Airway, _ v: Coast.Window, _ a: Double, _ b: Double) -> Path {
        Path { p in for i in 0...24 { let q = v.point(w.spot(a + (b - a) * Double(i) / 24)); i == 0 ? p.move(to: q) : p.addLine(to: q) } }
    }
}

/// ختم الوصول: دائرتان، والمدينة، واليوم. من رسمنا، لا يشبه ختم أي دولة
struct ArrivalStamp: View {
    let city: String
    let date: Date
    let zone: TimeZone?
    var ink: Color = Gold.ink
    var size: CGFloat = 120
    var worn = true             // الحبر لا يصل كاملًا إلى كل مكان

    var body: some View {
        let u = size / 120, c = clock(date, zone)
        ZStack {
            Circle().strokeBorder(ink, lineWidth: 3.2 * u)
            Circle().inset(by: 6.5 * u).strokeBorder(ink, style: StrokeStyle(lineWidth: 1.2 * u, dash: [2.4 * u, 2.6 * u]))
            VStack(spacing: 1 * u) {
                Image(systemName: "airplane.arrival").font(.system(size: 17 * u, weight: .semibold))
                Text(L("وصلت")).font(.system(size: 13 * u, weight: .semibold))
                Text(city).font(.system(size: 21 * u, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.45).padding(.horizontal, 13 * u)
                Text(ltr(c.time) + (c.mark.isEmpty ? "" : " " + c.mark)).font(.system(size: 12 * u, weight: .semibold)).monospacedDigit()
            }
            .foregroundStyle(ink)
        }
        .frame(width: size, height: size)
        .mask {
            Canvas { g, s in
                g.fill(Path(CGRect(origin: .zero, size: s)), with: .color(.white))
                guard worn else { return }
                g.blendMode = .destinationOut
                var r = UInt64(7)
                func next() -> Double { r = r &* 6364136223846793005 &+ 1442695040888963407; return Double(r >> 40) / Double(1 << 24) }
                for _ in 0..<150 { let d = (0.6 + 2.2 * next()) * Double(u); g.fill(Path(ellipseIn: CGRect(x: next() * s.width, y: next() * s.height, width: d, height: d * 0.8)), with: .color(.white.opacity(0.35 + 0.5 * next()))) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("وصلت %@", city))
    }
}
