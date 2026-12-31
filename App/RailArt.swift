import SwiftUI

/// أشكال تذكرة القطار. تبدّلها من التذكرة نفسها، والبطاقة في أول شاشة تتبعها
enum RailLook: Int, CaseIterable, Identifiable {
    case peaks, board, track
    var id: Int { rawValue }
    static let store = "rail-look"
    var name: String { [L("الجبال"), L("اللوحة"), L("السكة")][rawValue] }
}

private func shade(_ h: UInt32) -> Color { Color(red: Double(h >> 16) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }

extension Doc {
    /// لون هذه التذكرة وشكلها. لكل واحدة اختيارها، وما لم تختر لها يبقى كما كان قبل أن تنفصل
    var ink: TicketInk { dye.flatMap { TicketInk(rawValue: $0) } ?? TicketInk(rawValue: UserDefaults.standard.integer(forKey: TicketInk.store)) ?? .royal }
    var look: RailLook { form.flatMap { RailLook(rawValue: $0) } ?? RailLook(rawValue: UserDefaults.standard.integer(forKey: RailLook.store)) ?? .peaks }
}

extension Flight {
    /// أين القطار على الخط: صفر قبل الانطلاق، وواحد بعد الوصول
    func ride(_ now: Date = Date()) -> Double { progress(now) ?? 0 }
}

/// يتبع الوقت وحده، فيمشي القطار وأنت تنظر
struct Riding<V: View>: View {
    let flight: Flight
    @ViewBuilder let view: (Double) -> V
    var body: some View { TimelineView(.periodic(from: .now, by: 15)) { t in view(flight.ride(t.date)) } }
}

// MARK: الجبال

/// قطار يعبر جسرًا أمام الدولوميت. run: كم يبعد عن مكانه، من واحد إلى صفر
struct RailScene: View {
    let sky: RailSky
    let k: CGFloat
    var wide = false
    var run: CGFloat = 0

    var body: some View {
        let h: CGFloat = wide ? 228 : 352, deck: CGFloat = wide ? 200 : 286
        ZStack(alignment: .topLeading) {
            Image("Rail/" + (wide ? "wide-" : "") + sky.rawValue).resizable().frame(width: 361 * k, height: h * k)
            Image("Rail/train-" + sky.rawValue).resizable().frame(width: 524 * k, height: 72 * k)
                .offset(x: (run * 500 - 86) * k, y: (deck - 72) * k)
        }
        .frame(width: 361 * k, height: h * k, alignment: .topLeading)
        .clipped()
        .environment(\.layoutDirection, .leftToRight)
        .scaleEffect(x: Lingo.arabic ? 1 : -1)
        .accessibilityHidden(true)
    }
}

/// المشهد نفسه، والقطار يدخل حين تنفتح التذكرة
private struct RailArrival: View {
    let sky: RailSky
    let k: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var run: CGFloat = 1
    var body: some View {
        RailScene(sky: sky, k: k, run: calm ? 0 : run)
            .task {
                try? await Task.sleep(for: .seconds(0.45))
                withAnimation(.timingCurve(0.10, 0.70, 0.18, 1, duration: 2.3)) { run = 0 }
            }
    }
}

/// سكة صغيرة بدل خط القص
private struct RailTies: View {
    let line: Color
    let tie: Color
    let k: CGFloat
    var body: some View {
        Canvas { c, s in
            var x = 4 * k
            while x < s.width {
                c.fill(Path(roundedRect: CGRect(x: x, y: s.height / 2 - 5 * k, width: 3.2 * k, height: 10 * k), cornerRadius: k), with: .color(tie))
                x += 9 * k
            }
            c.fill(Path(CGRect(x: 0, y: s.height / 2 - 3.3 * k, width: s.width, height: 1.5 * k)), with: .color(line))
            c.fill(Path(CGRect(x: 0, y: s.height / 2 + 1.8 * k, width: s.width, height: 1.5 * k)), with: .color(line))
        }
        .accessibilityHidden(true)
    }
}

/// قطار صغير بين المدينتين، يمشي مع الوقت
private struct RailThread: View {
    let at: Double
    let ink: TicketInk
    let k: CGFloat
    var body: some View {
        Canvas { c, s in
            let red = ink == .royal ? ink.line : Color(red: 0.76, green: 0.13, blue: 0.18)
            let y = s.height / 2, a = 5 * k, b = s.width - 6 * k, x = a + (b - a) * CGFloat(at)
            var rest = Path()
            rest.move(to: CGPoint(x: x, y: y)); rest.addLine(to: CGPoint(x: b, y: y))
            c.stroke(rest, with: .color(ink.line.opacity(0.75)), style: StrokeStyle(lineWidth: 2 * k, lineCap: .round, dash: [0.5 * k, 6 * k]))
            if at > 0 { c.fill(Path(CGRect(x: a, y: y - 1.25 * k, width: x - a, height: 2.5 * k)), with: .color(red)) }
            c.fill(Path(ellipseIn: CGRect(x: a - 4.5 * k, y: y - 4.5 * k, width: 9 * k, height: 9 * k)), with: .color(red))
            let ring = Path(ellipseIn: CGRect(x: b - 4 * k, y: y - 4 * k, width: 8 * k, height: 8 * k))
            c.fill(ring, with: .color(at >= 1 ? red : ink.base))
            c.stroke(ring, with: .color(ink.text), lineWidth: 1.8 * k)
            // القطار: رأسه إلى الأمام
            let n = min(max(x, a + 34 * k), b - 7 * k)
            var t = Path()
            t.move(to: CGPoint(x: n - 28 * k, y: y - 5 * k))
            t.addLine(to: CGPoint(x: n - 13 * k, y: y - 5 * k))
            t.addCurve(to: CGPoint(x: n, y: y + 4 * k), control1: CGPoint(x: n - 6 * k, y: y - 5 * k), control2: CGPoint(x: n - 1.5 * k, y: y - 0.5 * k))
            t.addLine(to: CGPoint(x: n - 2 * k, y: y + 5 * k))
            t.addLine(to: CGPoint(x: n - 28 * k, y: y + 5 * k))
            t.closeSubpath()
            c.stroke(t, with: .color(ink.base), lineWidth: 3 * k)
            c.fill(t, with: .color(red))
            for w in [25.0, 18.0] { c.fill(Path(roundedRect: CGRect(x: n - CGFloat(w) * k, y: y - 2.6 * k, width: 5 * k, height: 3.4 * k), cornerRadius: 0.8 * k), with: .color(ink.base)) }
        }
        .scaleEffect(x: Lingo.arabic ? -1 : 1)
        .accessibilityHidden(true)
    }
}

// MARK: لوحة المحطة

private struct Half: Shape {
    let top: Bool
    func path(in r: CGRect) -> Path { Path(CGRect(x: r.minX, y: top ? r.minY : r.midY, width: r.width, height: r.height / 2)) }
}

/// قلّابة واحدة: تمر على ما قبلها ثم تقف. t: وقت اللوحة كلها من صفر إلى واحد
struct Flap: View, Animatable {
    var t: Double
    var delay = 0.0
    let list: [String]
    let size: CGSize
    let font: Font
    var color = Color(red: 0.965, green: 0.953, blue: 0.918)
    var lift: CGFloat = 0

    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    var body: some View {
        let last = max(0, list.count - 1)
        let u = min(max((t - delay) / 0.62, 0), 1)
        let x = (1 - pow(1 - u, 2.1)) * Double(last)
        let i = min(Int(x), last)
        let f = x - Double(i)
        let now = list[i], next = list[min(i + 1, last)]
        ZStack {
            face(next).clipShape(Half(top: true))
            face(now).clipShape(Half(top: false))
            if f > 0.001, f < 0.5 {
                face(now).overlay(Color.black.opacity(f * 0.9)).clipShape(Half(top: true))
                    .rotation3DEffect(.degrees(-180 * f), axis: (x: 1, y: 0, z: 0), perspective: 0.3)
            } else if f >= 0.5 {
                face(next).overlay(Color.black.opacity((1 - f) * 0.9)).clipShape(Half(top: false))
                    .rotation3DEffect(.degrees(180 * (1 - f)), axis: (x: 1, y: 0, z: 0), perspective: 0.3)
            }
            Rectangle().fill(Color.black.opacity(0.8)).frame(height: max(0.8, size.height * 0.017))
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: size.height * 0.085, style: .continuous))
    }

    private func face(_ s: String) -> some View {
        ZStack {
            LinearGradient(stops: [.init(color: Color(white: 0.21), location: 0), .init(color: Color(white: 0.155), location: 0.495), .init(color: Color(white: 0.085), location: 0.505), .init(color: Color(white: 0.125), location: 1)], startPoint: .top, endPoint: .bottom)
            Text(s).font(font).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.4).padding(.horizontal, size.width * 0.05).offset(y: lift)
            LinearGradient(stops: [.init(color: .clear, location: 0.5), .init(color: .black.opacity(0.34), location: 0.505), .init(color: .clear, location: 0.9)], startPoint: .top, endPoint: .bottom)
        }
        .frame(width: size.width, height: size.height)
    }

    /// ما يمر على القلّابة قبل رقمها أو حرفها
    static func roll(_ c: Character, _ turns: Int) -> [String] {
        guard let n = c.wholeNumberValue else { return [" ", String(c)] }
        return (0...turns).map { digits(String((n + 20 - turns + $0) % 10)) }
    }
}

/// ساعة المحطة: وقتها الآن، وعقرب الثواني أحمر
private struct StationClock: View {
    let zone: TimeZone?
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { t in
            let c = parts(t.date)
            Canvas { g, s in
                let r = min(s.width, s.height) / 2, m = CGPoint(x: s.width / 2, y: s.height / 2)
                g.fill(Path(ellipseIn: CGRect(x: m.x - r, y: m.y - r, width: 2 * r, height: 2 * r)), with: .color(shade(0x0A1A38)))
                g.fill(Path(ellipseIn: CGRect(x: m.x - r * 0.88, y: m.y - r * 0.88, width: r * 1.76, height: r * 1.76)), with: .color(shade(0xFBFAF5)))
                let dark = GraphicsContext.Shading.color(shade(0x15171C)), red = GraphicsContext.Shading.color(shade(0xD3222E))
                for i in 0..<60 {
                    let big = i % 5 == 0
                    g.fill(Self.bar(from: 0.80, to: big ? 0.60 : 0.70, wide: big ? 0.065 : 0.028, turn: Double(i) / 60, r, m), with: dark)
                }
                g.fill(Self.bar(from: 0.50, to: -0.14, wide: 0.115, turn: c.hour, r, m), with: dark)
                g.fill(Self.bar(from: 0.74, to: -0.16, wide: 0.08, turn: c.minute, r, m), with: dark)
                g.fill(Self.bar(from: 0.58, to: -0.22, wide: 0.035, turn: c.second, r, m), with: red)
                let tip = CGPoint(x: m.x + sin(c.second * 2 * .pi) * r * 0.56, y: m.y - cos(c.second * 2 * .pi) * r * 0.56)
                g.fill(Path(ellipseIn: CGRect(x: tip.x - r * 0.09, y: tip.y - r * 0.09, width: r * 0.18, height: r * 0.18)), with: red)
            }
        }
        .accessibilityHidden(true)
    }
    private static func bar(from a: CGFloat, to b: CGFloat, wide: CGFloat, turn: Double, _ r: CGFloat, _ m: CGPoint) -> Path {
        Path(CGRect(x: -wide * r / 2, y: -a * r, width: wide * r, height: (a - b) * r))
            .applying(CGAffineTransform(rotationAngle: CGFloat(turn * 2 * .pi)))
            .applying(CGAffineTransform(translationX: m.x, y: m.y))
    }
    private func parts(_ d: Date) -> (hour: Double, minute: Double, second: Double) {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone ?? .current
        let h = Double(c.component(.hour, from: d) % 12), m = Double(c.component(.minute, from: d)), s = Double(c.component(.second, from: d))
        return ((h + m / 60) / 12, m / 60, s / 60)
    }
}

/// الساعة على القلّابات. flat: على الغلاف، بلا حركة
struct FlapTime: View {
    let date: Date
    let zone: TimeZone?
    var t = 1.0
    var delay = 0.0
    let tall: CGFloat
    private static let sun = Color(red: 1, green: 0.827, blue: 0.29)

    /// كم يأخذ من العرض، فيُعطى الباقي لاسم المدينة
    static func width(_ d: Date, _ z: TimeZone?, _ tall: CGFloat) -> CGFloat {
        let c = clock(d, z), n = CGFloat(c.time.filter { $0.wholeNumberValue != nil }.count)
        return n * tall * 0.52 + tall * 0.15 + n * tall * 0.045 + (c.mark.isEmpty ? 0 : tall * 0.25)
    }
    var body: some View {
        let c = clock(date, zone)
        HStack(spacing: tall * 0.045) {
            if Lingo.arabic, !c.mark.isEmpty { mark(c.mark) }
            ForEach(Array(c.time.enumerated()), id: \.offset) { i, x in
                if x.wholeNumberValue == nil {
                    Text(":").font(.system(size: tall * 0.44, weight: .bold)).foregroundStyle(Self.sun).frame(width: tall * 0.15).offset(y: -tall * 0.04)
                } else {
                    Flap(t: t, delay: delay + Double(i) * 0.04, list: Flap.roll(x, 5 + i), size: CGSize(width: tall * 0.52, height: tall), font: .system(size: tall * 0.60, weight: .semibold).monospacedDigit(), color: Self.sun)
                }
            }
            if !Lingo.arabic, !c.mark.isEmpty { mark(c.mark) }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
    private func mark(_ s: String) -> some View { Text(s).font(.system(size: tall * 0.2, weight: .semibold)).foregroundStyle(Self.sun.opacity(0.85)).frame(width: tall * 0.24, height: tall * 0.86, alignment: .bottom) }
}

/// أعلى تذكرة اللوحة: الساعة، والمدينتان ووقتاهما، والعربة والمقعد
private struct RailBoardFace: View {
    let flight: Flight
    let k: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var t = 0.0

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2 * k) {
                    Text(L("المغادرة")).font(.custom("KhaznaKufi-SemiBold", fixedSize: 27 * k)).foregroundStyle(.white)
                    if let d = flight.depart { Text(dayText(d, flight.start?.tz)).font(.system(size: 14.5 * k, weight: .medium)).foregroundStyle(shade(0xB9C8E6)) }
                }
                Spacer(minLength: 8 * k)
                StationClock(zone: flight.start?.tz).frame(width: 60 * k, height: 60 * k)
            }
            VStack(spacing: 9 * k) {
                row(flight.fromCity, flight.depart, flight.start, 0)
                row(flight.toCity, flight.arrive, flight.end, 1)
            }
            .modifier(Slot(k: k)).padding(.top, 14 * k)
            let l = small
            if !l.isEmpty {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(Array(l.enumerated()), id: \.offset) { i, c in
                        if i > 0 { Spacer(minLength: 6 * k) }
                        VStack(alignment: .leading, spacing: 5 * k) {
                            Text(c.0).font(.system(size: 12.5 * k, weight: .medium)).foregroundStyle(Color(white: 0.64))
                            value(c.1, i)
                        }
                    }
                }
                .modifier(Slot(k: k)).padding(.top, 10 * k)
            }
            HStack(spacing: 7 * k) {
                lamps
                Text([flight.airline, ltr(digits(flight.number))].filter { !$0.isEmpty }.joined(separator: " ")).font(.system(size: 14.5 * k, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 6 * k)
                if let s = flight.status() { Text(s).font(.system(size: 14 * k, weight: .medium)).foregroundStyle(shade(0xB9C8E6)) }
            }
            .foregroundStyle(.white).padding(.top, 16 * k)
        }
        .task {
            guard !calm else { t = 1.6; return }
            try? await Task.sleep(for: .seconds(0.4))
            withAnimation(.linear(duration: 2.1)) { t = 1.6 }
            for _ in 0..<5 { try? await Task.sleep(for: .seconds(0.19)); if Task.isCancelled { return }; tap(.soft) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(says)
    }

    private var says: String {
        var l = [L("من %1$@ إلى %2$@", flight.fromCity, flight.toCity)]
        if let d = flight.depart { l.append(L("الانطلاق %@", hourText(d, flight.start?.tz))) }
        return (l + small.map { $0.0 + " " + $0.1 }).joined(separator: L("، "))
    }
    private var small: [(String, String)] {
        var l: [(String, String)] = []
        if !flight.gate.isEmpty { l.append((L("العربة"), digits(flight.gate))) }
        if !flight.seat.isEmpty { l.append((L("المقعد"), digits(flight.seat))) }
        if let a = flight.depart, let b = flight.arrive { l.append((L("المدة"), lengthText(a, b))) }
        return l
    }
    /// الاسم على قلّابة عريضة، وقبله أسماء محطات أخرى تمر كما في المحطة
    private func row(_ city: String, _ d: Date?, _ p: Airport?, _ i: Int) -> some View {
        let tall = 72 * k, w = 301 * k - (d.map { FlapTime.width($0, p?.tz, tall) + 9 * k } ?? 0)
        let others = ["S-Rome", "S-Milan", "S-Verona", "S-Venice"].compactMap { Stations.get($0)?.city }.filter { $0 != city }
        return HStack(spacing: 9 * k) {
            Flap(t: t, delay: 0.04 + Double(i) * 0.16, list: others + [city], size: CGSize(width: w, height: tall), font: .custom("KhaznaKufi-SemiBold", fixedSize: 31 * k), lift: Lingo.arabic ? -2 * k : 0)
            if let d { FlapTime(date: d, zone: p?.tz, t: t, delay: 0.10 + Double(i) * 0.18, tall: tall) }
        }
    }
    /// حرف لكل قلّابة، وإذا طال النص فقلّابة واحدة له
    private func value(_ s: String, _ i: Int) -> some View {
        let tall = 45 * k, l = s.count <= 3 ? s.map { String($0) } : [s]
        return HStack(spacing: 2.5 * k) {
            ForEach(Array(l.enumerated()), id: \.offset) { j, x in
                Flap(t: t, delay: 0.42 + Double(i) * 0.12 + Double(j) * 0.05, list: x.count == 1 ? Flap.roll(Character(x), 4) : [" ", x], size: CGSize(width: x.count == 1 ? 28 * k : CGFloat(max(4, min(x.count, 9))) * 14 * k + 18 * k, height: tall), font: .system(size: 26 * k, weight: .semibold).monospacedDigit())
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
    /// مصباحان يتبادلان الضوء حين يقترب الانطلاق، كما في المحطة
    private var lamps: some View {
        TimelineView(.periodic(from: .now, by: 0.6)) { t in
            let soon = flight.depart.map { $0.timeIntervalSince(t.date) < 15 * 60 && $0 > t.date } ?? false
            let odd = Int(t.date.timeIntervalSince1970 / 0.6) % 2 == 1
            HStack(spacing: 6 * k) { ForEach(0..<2, id: \.self) { i in lamp(on: soon ? (i == 1) == odd : i == 0) } }
        }
    }
    private func lamp(on: Bool) -> some View {
        Circle().fill(on ? shade(0xFFB81F) : shade(0x5A4310)).frame(width: 11 * k, height: 11 * k).shadow(color: on ? shade(0xFFB81F) : .clear, radius: 5 * k)
    }
    private struct Slot: ViewModifier {
        let k: CGFloat
        func body(content: Content) -> some View {
            content.padding(10 * k).frame(maxWidth: .infinity)
                .background(shade(0x0A0B0E), in: RoundedRectangle(cornerRadius: 12 * k, style: .continuous))
                .overlay(alignment: .bottom) { RoundedRectangle(cornerRadius: 12 * k, style: .continuous).strokeBorder(.white.opacity(0.10), lineWidth: 0.8) }
        }
    }
}

// MARK: السكة

/// لافتة المحطة الزرقاء
private struct RailSign: View {
    let text: String
    let k: CGFloat
    var body: some View {
        Text(text).font(.custom("KhaznaKufi-SemiBold", fixedSize: 24 * k)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.5)
            .padding(.horizontal, 10 * k).frame(width: 140 * k, height: 41 * k)
            .overlay { RoundedRectangle(cornerRadius: 3 * k, style: .continuous).strokeBorder(.white, lineWidth: 2.2 * k) }
            .padding(3 * k)
            .background(shade(0x0D3F94), in: RoundedRectangle(cornerRadius: 5 * k, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 6 * k, y: 4 * k)
    }
}

/// السكة من فوق: القطار يقف في محطتك، ويوم السفر يمشي على الخط مع الوقت
private struct RailTrackFace: View {
    let flight: Flight
    let k: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var far: CGFloat = 1

    var body: some View {
        Riding(flight: flight) { f in
            let y = 126 + 266 * CGFloat(f)
            ZStack(alignment: .topLeading) {
                Image("Rail/track").resizable().frame(width: 361 * k, height: 400 * k)
                ForEach(Array(RailLines.between(flight.from, flight.to).enumerated()), id: \.offset) { _, s in
                    HStack(spacing: 8 * k) {
                        Circle().fill(.white).frame(width: 7 * k, height: 7 * k)
                        Rectangle().fill(.white.opacity(0.32)).frame(height: 1)
                        Text(s.name).font(.system(size: 15 * k, weight: .semibold)).foregroundStyle(.white).fixedSize()
                    }
                    .frame(width: 238 * k, height: 20 * k)
                    .offset(x: 101 * k, y: (min(max(126 + 266 * CGFloat(s.at), 150), 282) - 10) * k)
                }
                Image("Rail/above").resizable().frame(width: 44 * k, height: 434 * k)
                    .offset(x: 52 * k, y: (y - (calm ? 0 : far) * 200 - 426) * k)
                if f > 0, f < 1 {
                    Text(L("هنا الآن")).font(.system(size: 12.5 * k, weight: .bold)).foregroundStyle(.white)
                        .padding(.horizontal, 10 * k).padding(.vertical, 4 * k).background(shade(0xB51F2C), in: Capsule())
                        .offset(x: 108 * k, y: (y - 26) * k)
                }
            }
            .frame(width: 361 * k, height: 400 * k, alignment: .topLeading)
            .overlay(alignment: .topTrailing) { stop(flight.fromCity, flight.depart, flight.start).padding(.top, 45 * k) }
            .overlay(alignment: .topTrailing) { stop(flight.toCity, flight.arrive, flight.end).padding(.top, 299 * k) }
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 8 * k) {
                if !flight.airline.isEmpty { Text(flight.airline).fontWeight(.semibold) }
                if let d = flight.depart { Text(dayText(d, flight.start?.tz)).opacity(0.92) }
            }
            .font(.system(size: 14 * k, weight: .medium)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            .shadow(color: .black.opacity(0.6), radius: 3 * k)
            .frame(width: 235 * k, alignment: Lingo.arabic ? .leading : .trailing)
            .environment(\.layoutDirection, Lingo.flow)
            .padding(.top, 15 * k).padding(.trailing, 20 * k)
        }
        .frame(width: 361 * k, height: 396 * k, alignment: .top).clipped()
        .environment(\.layoutDirection, .leftToRight)
        .task {
            try? await Task.sleep(for: .seconds(0.45))
            withAnimation(.timingCurve(0.12, 0.72, 0.2, 1, duration: 1.9)) { far = 0 }
        }
        .accessibilityElement(children: .combine)
    }

    private func stop(_ t: String, _ d: Date?, _ p: Airport?) -> some View {
        VStack(alignment: .trailing, spacing: 5 * k) {
            RailSign(text: t, k: k)
            if let d {
                let c = clock(d, p?.tz)
                HStack(alignment: .firstTextBaseline, spacing: 5 * k) {
                    Text(ltr(c.time)).font(.system(size: 23 * k, weight: .bold)).monospacedDigit()
                    if !c.mark.isEmpty { Text(c.mark).font(.system(size: 16 * k, weight: .medium)).opacity(0.85) }
                }
                .foregroundStyle(.white).shadow(color: .black.opacity(0.6), radius: 3 * k)
                .environment(\.layoutDirection, Lingo.flow)
            }
        }
        .padding(.trailing, 20 * k)
    }
}

// MARK: التذكرة

/// تنقلب التذكرة على جنبها حين تبدّل شكلها
private struct Turned: ViewModifier {
    let by: Double
    func body(content: Content) -> some View { content.rotation3DEffect(.degrees(by), axis: (x: 0, y: 1, z: 0), perspective: 0.45).opacity(abs(by) > 89 ? 0 : 1) }
}
extension AnyTransition {
    static var turned: AnyTransition {
        .asymmetric(insertion: .modifier(active: Turned(by: -90), identity: Turned(by: 0)).animation(.easeOut(duration: 0.30).delay(0.19)),
                    removal: .modifier(active: Turned(by: 90), identity: Turned(by: 0)).animation(.easeIn(duration: 0.19)))
    }
}

extension TicketView {
    /// تذكرة القطار بالشكل الذي اخترته
    func train(_ look: RailLook) -> some View {
        ZStack(alignment: .top) {
            Group {
                switch look {
                case .peaks: peaks
                case .board: board
                case .track: rails
                }
            }
            .frame(width: width, height: 586 * k)
            .clipShape(RoundedRectangle(cornerRadius: 24 * k, style: .continuous))
            .id(look)
            .transition(.turned)
            big.clipShape(RoundedRectangle(cornerRadius: 24 * k, style: .continuous))
        }
        .animation(.easeOut(duration: 0.3), value: look)
        .frame(width: width, height: 586 * k)
        .dynamicTypeSize(.large)
    }

    private var peaks: some View {
        VStack(spacing: 0) {
            RailArrival(sky: RailSky(flight), k: k)
                .overlay(alignment: .top) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(flight.airline.isEmpty ? L("تذكرة قطار") : flight.airline).font(.system(size: 15 * k, weight: .semibold))
                        Spacer()
                        if let d = flight.depart { Text(dayText(d, flight.start?.tz)).font(.system(size: 14 * k, weight: .medium)) }
                    }
                    .foregroundStyle(.white).shadow(color: .black.opacity(0.35), radius: 3 * k)
                    .padding(.horizontal, 22 * k).padding(.top, 19 * k)
                }
                .frame(height: 344 * k, alignment: .top).clipped()
            RailTies(line: ink.text.opacity(0.8), tie: ink.line.opacity(0.75), k: k).frame(height: 16 * k).background(ink.line.opacity(0.17))
            HStack(alignment: .top, spacing: 6 * k) {
                town(flight.fromCity, flight.depart, flight.start, .leading)
                VStack(spacing: 4 * k) {
                    if let a = flight.depart, let b = flight.arrive { Text(ltr(lengthText(a, b))).font(.system(size: 13 * k, weight: .semibold)).monospacedDigit().opacity(0.72) }
                    Riding(flight: flight) { RailThread(at: $0, ink: ink, k: k) }.frame(height: 22 * k)
                }
                .frame(minWidth: 86 * k, maxWidth: .infinity).padding(.top, 14 * k)
                town(flight.toCity, flight.arrive, flight.end, .trailing)
            }
            .padding(.horizontal, 22 * k).padding(.top, 3 * k)
            Spacer(minLength: 0)
            row(facts(length: false)).padding(.horizontal, 22 * k)
            Spacer(minLength: 0)
            HStack(alignment: .bottom) { rider; Spacer(minLength: 10 * k); tile(66) }.padding(.horizontal, 22 * k).padding(.bottom, 17 * k)
        }
        .foregroundStyle(ink.text)
        .frame(width: width, height: 586 * k)
        .background(ink.base)
    }
    private func town(_ t: String, _ d: Date?, _ p: Airport?, _ side: HorizontalAlignment) -> some View {
        VStack(alignment: side, spacing: -3 * k) {
            Text(t).font(.custom("KhaznaKufi-SemiBold", fixedSize: 29 * k)).lineLimit(1).minimumScaleFactor(0.55)
            if let d { hour(d, p, 17 * k) }
        }
        .layoutPriority(1)
    }

    private var board: some View {
        VStack(spacing: 0) {
            RailBoardFace(flight: flight, k: k)
            Spacer(minLength: 0)
            HStack(alignment: .bottom) { rider; Spacer(minLength: 10 * k); tile() }.foregroundStyle(.white)
        }
        .padding(20 * k)
        .frame(width: width, height: 586 * k)
        .background { LinearGradient(colors: [shade(0x16386F), shade(0x0C2349)], startPoint: .top, endPoint: .bottom) }
    }

    private var rails: some View {
        ZStack(alignment: .top) {
            ink.base
            RailTrackFace(flight: flight, k: k)
            // حافة الرصيف مكان خط القص
            VStack(spacing: 0) { shade(0xC9C5BA).frame(height: 4 * k); shade(0xF7C600).frame(height: 5 * k); shade(0xB7B2A6).frame(height: 6 * k) }.offset(y: 396 * k)
            stub.frame(width: width - 44 * k, height: 142 * k, alignment: .top).offset(y: 425 * k)
        }
        .frame(width: width, height: 586 * k)
    }

    private var rider: some View {
        VStack(alignment: .leading, spacing: 2 * k) {
            if !holder.isEmpty {
                Text(L("المسافر")).font(.system(size: 12.5 * k)).opacity(0.7)
                Text(holder).font(.system(size: 17.5 * k, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.75)
            }
            if look != .board, let s = flight.status() { Text(s).font(.system(size: 13 * k)).opacity(0.72) }
        }
    }
}

// MARK: الغلاف

/// صورة كل شكل بلا كلام: لوجه البطاقة، ولأزرار الاختيار
struct RailBack: View {
    let look: RailLook
    let flight: Flight
    let k: CGFloat

    var body: some View {
        Group {
            switch look {
            case .peaks: RailScene(sky: RailSky(flight), k: k, wide: true)
            case .board: times
            case .track: line
            }
        }
        .frame(width: 361 * k, height: 228 * k)
        .clipped()
        .accessibilityHidden(true)
    }
    private var times: some View {
        ZStack {
            LinearGradient(colors: [shade(0x16386F), shade(0x0C2349)], startPoint: .top, endPoint: .bottom)
            HStack(spacing: 0) {
                if let d = flight.depart { FlapTime(date: d, zone: flight.start?.tz, tall: 58 * k) }
                Spacer(minLength: 4 * k)
                Image(systemName: Lingo.arabic ? "arrow.left" : "arrow.right").font(.system(size: 20 * k, weight: .bold)).foregroundStyle(.white.opacity(0.7))
                Spacer(minLength: 4 * k)
                if let d = flight.arrive { FlapTime(date: d, zone: flight.end?.tz, tall: 58 * k) }
            }
            .padding(12 * k)
            .background(shade(0x0A0B0E), in: RoundedRectangle(cornerRadius: 12 * k, style: .continuous))
            .padding(.horizontal, 17 * k).padding(.top, 14 * k)
        }
    }
    private var line: some View {
        let nose = 257 - 237 * CGFloat(flight.ride())
        return ZStack {
            Image("Rail/wide-track").resizable()
            Image("Rail/above").resizable().frame(width: 44 * k, height: 434 * k).rotationEffect(.degrees(90)).position(x: (nose + 209) * k, y: 122 * k)
        }
        .environment(\.layoutDirection, .leftToRight)
        .scaleEffect(x: Lingo.arabic ? 1 : -1)
    }
}

/// وجه تذكرة القطار في كومة البطاقات
struct RailFace: View {
    let doc: Doc
    let flight: Flight
    let look: RailLook
    let twin: Bool

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .top) {
                RailBack(look: look, flight: flight, k: g.size.width / 361)
                VStack(alignment: .leading, spacing: 0) {
                    FaceTitle(flight: flight, who: twin ? doc.holder : "")
                    if look == .peaks { foot.padding(.top, 13) }
                    Spacer(minLength: 0)
                    if look != .peaks { foot.padding(.bottom, 13) }
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.4), radius: 3)
                .padding(.horizontal, 17)
            }
        }
    }
    private var foot: some View {
        HStack(alignment: .firstTextBaseline) {
            Text([flight.airline, ltr(digits(flight.number))].filter { !$0.isEmpty }.joined(separator: " ")).font(.subheadline.weight(.medium))
            Spacer(minLength: 6)
            if let s = flight.status() { Text(s).font(.footnote).opacity(0.9) }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }
}

/// سطر المدينتين في أعلى الغلاف، وتحته اسم المسافر إذا كان معه غيره في الرحلة نفسها
struct FaceTitle: View {
    let flight: Flight
    let who: String
    var body: some View {
        VStack(alignment: .leading, spacing: -2) {
            HStack(spacing: 9) {
                Text(flight.fromCity)
                Image(systemName: flight.rail ? "tram.fill" : "airplane").font(.system(size: 14))
                Text(flight.toCity)
                Spacer(minLength: 8)
                if let d = flight.depart { Text(dayText(d, flight.start?.tz)).font(.system(size: 13.5, weight: .medium)).opacity(0.92) }
            }
            .font(.kufi(who.isEmpty ? 21 : 20)).lineLimit(1).minimumScaleFactor(0.7)
            if !who.isEmpty { Text(who).font(.system(size: 11.5, weight: .semibold)).opacity(0.92).lineLimit(1) }
        }
        .frame(height: 52)
    }
}

// MARK: الاختيار

/// شكل التذكرة ولونها، حسب ما تنظر إليه الآن
struct TicketStyles: View {
    let leg: Trips.Leg?
    @EnvironmentObject private var vault: Vault
    private var ink: TicketInk { leg?.doc.ink ?? .royal }
    private var look: RailLook { leg?.doc.look ?? .peaks }
    private var plane: Flight? { leg.flatMap { $0.doc.rail == nil && !$0.flight.rail ? $0.flight : nil } }
    private var train: Flight? { leg.flatMap { $0.flight.rail && $0.doc.rail?.bus != true ? $0.flight : nil } }

    var body: some View {
        VStack(spacing: 8) {
            if let train { looks(train).transition(.opacity) }
            if let plane { shapes(plane).transition(.opacity) }
            // لوحة المحطة لها ألوانها
            if plane != nil ? leg?.doc.air == .map : train == nil || look != .board { InkPicker(ink: Binding(get: { ink }, set: { x in if let d = leg?.doc { vault.dress(d.id, ink: x) } })).transition(.opacity) }
        }
        .animation(.easeOut(duration: 0.22), value: look)
        .animation(.easeOut(duration: 0.22), value: train == nil)
    }
    private func shapes(_ f: Flight) -> some View {
        let now = leg?.doc.air ?? .map
        return ScrollViewReader { r in
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(AirLook.allCases) { l in
                        Button { if let d = leg?.doc { withAnimation { vault.dress(d.id, air: l) } }; tap(.light); withAnimation { r.scrollTo(l.id, anchor: .center) } } label: {
                            VStack(spacing: 5) {
                                Group { if l == .map { MapThumb(flight: f, ink: ink) } else { AirBack(look: l, flight: f, k: 104.0 / 361) } }
                                    .frame(width: 104, height: 104 * 228 / 361)
                                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(now == l ? Color.accentColor : .clear, lineWidth: 2.5).padding(-4) }
                                Text(l.name).font(.caption.weight(now == l ? .semibold : .regular)).foregroundStyle(now == l ? Color.primary : .secondary).lineLimit(1).minimumScaleFactor(0.7).frame(width: 104)
                            }
                            .padding(.top, 5).contentShape(Rectangle())
                        }
                        .buttonStyle(Squeeze(by: 0.95)).id(l.id)
                        .accessibilityLabel(L("شكل %@", l.name)).accessibilityAddTraits(now == l ? .isSelected : []).accessibilityIdentifier("look-air-\(l.rawValue)")
                    }
                }
                .padding(.horizontal, 18).padding(.bottom, 4)
            }
            .scrollIndicators(.hidden)
            .task { r.scrollTo(now.id, anchor: .center) }
        }
    }
    private func looks(_ f: Flight) -> some View {
        HStack(spacing: 10) {
            ForEach(RailLook.allCases) { l in
                Button { if let d = leg?.doc { withAnimation { vault.dress(d.id, look: l) } }; tap(.light) } label: {
                    VStack(spacing: 5) {
                        Color.clear.aspectRatio(CardFace.ratio, contentMode: .fit)
                            .overlay { GeometryReader { g in RailBack(look: l, flight: f, k: g.size.width / 361) } }
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(look == l ? Color.accentColor : .clear, lineWidth: 2.5).padding(-4) }
                        Text(l.name).font(.caption.weight(look == l ? .semibold : .regular)).foregroundStyle(look == l ? Color.primary : .secondary)
                    }
                    .padding(.top, 4).contentShape(Rectangle())
                }
                .buttonStyle(Squeeze(by: 0.95))
                .accessibilityLabel(L("شكل %@", l.name)).accessibilityAddTraits(look == l ? .isSelected : []).accessibilityIdentifier("look-rail-\(l.rawValue)")
            }
        }
        .padding(.horizontal, 6)
    }
}
