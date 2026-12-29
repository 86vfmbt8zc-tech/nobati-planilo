import SwiftUI

enum Gold {
    static let ink = Color(red: 0.96, green: 0.89, blue: 0.68)
    static let ground = Color(red: 0.27, green: 0.01, blue: 0.03)
}
private let gilt = Gold.ink
private let ground = Gold.ground

/// رقم البوابة كما على لافتات المطار
struct GateMark: View {
    let gate: String
    let size: CGFloat
    var body: some View {
        Text(digits(gate)).font(.system(size: size, weight: .heavy, design: .rounded)).monospacedDigit().lineLimit(1)
            .foregroundStyle(ground).padding(.horizontal, size * 0.42).frame(minWidth: size * 1.7, minHeight: size * 1.5)
            .background(gilt, in: RoundedRectangle(cornerRadius: size * 0.4, style: .continuous))
            .accessibilityLabel(L("البوابة %@", gate))
    }
}

/// العدّ يمشي وحده بلا تحديث
struct FlightCount: View {
    let s: FlightState
    let now: FlightNow
    var align = TextAlignment.center
    var body: some View {
        if let g = now.goal(s) {
            Text(timerInterval: min(Date(), g)...max(g, Date().addingTimeInterval(1)), countsDown: true).monospacedDigit().multilineTextAlignment(align).foregroundStyle(gilt)
        } else { Image(systemName: now == .off ? "xmark" : "checkmark").foregroundStyle(gilt) }
    }
}

struct FlightCard: View {
    let a: FlightFacts
    let s: FlightState
    var t = Date()
    var island = false          // حواف الجزيرة مستديرة، فنبتعد عنها
    private var now: FlightNow { FlightNow(s, t) }

    var body: some View {
        Group { if now == .air, let w = a.way { air(w) } else { ground } }
            .foregroundStyle(gilt)
            .environment(\.layoutDirection, Lingo.flow)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    // MARK: على الأرض: ماذا تفعل الآن، وكم بقي

    private var ground: some View {
        VStack(spacing: island ? 9 : 11) {
            HStack(alignment: .center, spacing: 12) {
                if now.showsGate, !s.gate.isEmpty { GateMark(gate: s.gate, size: 24) }
                else { Image(systemName: now.icon).font(.system(size: 20, weight: .semibold)).frame(width: 42, height: 42).background(gilt.opacity(0.16), in: Circle()) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(now.title(a, s, t)).font(.headline).lineLimit(1).minimumScaleFactor(0.72)
                    Text(now.line(a, s)).font(.subheadline).opacity(0.85).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 4)
                if now.goal(s) != nil {
                    VStack(spacing: 0) {
                        FlightCount(s: s, now: now).font(.title3.weight(.bold)).frame(maxWidth: 92)
                        Text(now.goalText(s)).font(.caption2).opacity(0.75).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: 104)
                } else if now == .landed { ArrivalStamp(city: a.to, date: s.arrive, zone: TimeZone(identifier: a.toZone), size: 58, worn: false).rotationEffect(.degrees(-10)) }
            }
            if now == .landed || now == .off { road } else { path.padding(.horizontal, island ? 6 : 0) }
            if !island, a.live, now.showsGate, let t = s.at { source(t) }
        }
    }

    /// خطوات اليوم: ما مضى ممتلئ، والآن مضيء، والباقي ينتظر
    private var path: some View {
        let l = now.steps(a, s)
        return HStack(alignment: .top, spacing: 0) {
            ForEach(Array(l.enumerated()), id: \.offset) { i, x in
                VStack(spacing: 3) {
                    Image(systemName: x.icon).font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(x.state == 1 ? ground0 : gilt)
                        .frame(width: 25, height: 25)
                        .background(gilt.opacity(x.state == 1 ? 1 : x.state == 0 ? 0.34 : 0.13), in: Circle())
                    Text(hourText(x.at, x.zone.flatMap(TimeZone.init(identifier:)))).font(.system(size: 10.5, weight: x.state == 1 ? .bold : .medium)).monospacedDigit()
                        .opacity(x.state == 2 ? 0.75 : x.state == 0 ? 0.55 : 1).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(width: l.count > 5 ? 46 : 52)
                if i < l.count - 1 { Capsule().fill(gilt.opacity(l[i + 1].state < 2 ? 0.6 : 0.2)).frame(height: 2).padding(.top, 11.5).padding(.horizontal, -8) }
            }
        }
    }
    private var ground0: Color { Gold.ground }

    // MARK: في الجو: الخريطة، وما تحتك

    private func air(_ w: [Double]) -> some View {
        let high: CGFloat = island ? 93 : 124
        return HStack(spacing: 13) {
            SkyMap(way: w, sky: s.sky, size: CGSize(width: island ? 100 : 112, height: high))
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(gilt.opacity(0.28), lineWidth: 0.8) }
            VStack(alignment: .leading, spacing: island ? 0 : 2) {
                Text(now.title(a, s, t)).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                Text(now.line(a, s)).font(island ? .footnote : .subheadline).opacity(0.85).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline) {
                    FlightCount(s: s, now: now, align: .leading).font((island ? Font.title3 : .title2).weight(.bold)).frame(maxWidth: 96, alignment: .leading)
                    Spacer(minLength: 2)
                    Text(now.goalText(s)).font(.caption).opacity(0.75).lineLimit(1).minimumScaleFactor(0.7)
                }
                flow.padding(.bottom, 3)
                HStack { Text(a.from); Spacer(minLength: 4); Text(L("%1$@ %2$@", a.to, hourText(s.arrive, TimeZone(identifier: a.toZone)))) }
                    .font(.caption.weight(.medium)).opacity(0.85).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(height: high)
        }
    }
    /// يمتلئ وحده في الجو بلا أي تحديث
    private var flow: some View {
        let from = s.up ?? s.depart
        return ProgressView(timerInterval: from...max(from.addingTimeInterval(60), s.arrive), countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
            .progressViewStyle(.linear).tint(gilt)
    }

    /// المدينتان والطريق بينهما
    private var road: some View {
        HStack(spacing: 10) {
            end(a.from, s.depart, a.fromZone)
            ProgressView(value: now == .landed ? 1 : 0).progressViewStyle(.linear).tint(gilt)
            end(a.to, s.arrive, a.toZone)
        }
    }
    private func end(_ city: String, _ d: Date, _ z: String) -> some View {
        VStack(spacing: 0) {
            Text(city).font(.footnote.weight(.semibold)).lineLimit(1)
            Text(hourText(d, TimeZone(identifier: z))).font(.caption).opacity(0.8).monospacedDigit()
        }
        .fixedSize()
    }
    /// من أين عرفنا ومتى. يتحدّث وحده
    private func source(_ t: Date) -> some View {
        Text(L("من لوحة المطار، %@", hourText(t, nil))).font(.caption2).opacity(0.75).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// حلقة تمتلئ مع الرحلة وفي وسطها طائرة. النظام يحرّكها وحده
struct AirRing: View {
    let s: FlightState
    var size: CGFloat = 23
    var body: some View {
        let from = s.up ?? s.depart
        ZStack {
            ProgressView(timerInterval: from...max(from.addingTimeInterval(60), s.arrive), countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.circular).tint(gilt)
            Image(systemName: "airplane").font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(gilt).environment(\.layoutDirection, Lingo.flow)
        }
        .frame(width: size, height: size)
    }
}
