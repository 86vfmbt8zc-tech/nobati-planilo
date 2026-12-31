import SwiftUI
import UIKit

// بطاقة اليوم الحيّة: نافذة على سماء هذه اللحظة. تشرق وتغيب مع الوقت الحقيقي، وتثلج حين تثلج عندك،
// والشمس تمشي على طريقها فوق نوباتك. وتحتها جواب واحد: كم بقي؟

enum LiveSky {
    /// لون السماء الآن، وكم فيها من الليل
    static func at(_ d: Date) -> (tone: Tone, night: Double) {
        let h = dayHour(d, in: d), s = Orb.sun(d)
        let night = Tone(0x07112F, 0x26436F, 0x040B1D), dawn = Tone(0x163E5E, 0xCDBB8E, 0x07202D), day = Tone(0x0F566B, 0x86BDB8, 0x06303B), dusk = Tone(0x15294F, 0xC6B48F, 0x081628)
        let keys: [(at: Double, tone: Tone, night: Double)] = [(s.rise - 1.2, night, 1), (s.rise, dawn, 0.25), (s.rise + 1.2, day, 0), (s.set - 1.2, day, 0), (s.set, dusk, 0.2), (s.set + 1.2, night, 1)]
        guard h > keys[0].at, h < keys[5].at else { return (night, 1) }
        for i in 0..<5 where h < keys[i + 1].at {
            let t = (h - keys[i].at) / (keys[i + 1].at - keys[i].at)
            return (keys[i].tone.mix(keys[i + 1].tone, t), keys[i].night + (keys[i + 1].night - keys[i].night) * t)
        }
        return (night, 1)
    }
}

struct TodayCard: View {
    static func tall(_ w: CGFloat) -> CGFloat { (w * 0.86).rounded() }
    let plan: DayPlan
    let width: CGFloat
    @EnvironmentObject private var store: Store
    @ObservedObject private var commute = Commute.shared
    @ObservedObject private var notes = Notes.shared

    enum Moment { case working(Interval), waiting(Interval, first: Bool), finished, rest }
    static func moment(_ p: DayPlan, _ now: Date) -> Moment {
        let l = p.intervals.sorted { $0.start < $1.start }
        guard !l.isEmpty else { return .rest }
        if let c = l.first(where: { $0.start <= now && $0.end > now }) { return .working(c) }
        if let n = l.first(where: { $0.start > now }) { return .waiting(n, first: n.start == l[0].start) }
        return .finished
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 20)) { t in
            card(Demo.hour == nil ? t.date : Demo.now)
        }
        .frame(width: width, height: Self.tall(width))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 0.6) }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func card(_ now: Date) -> some View {
        let sky = LiveSky.at(now), air = Weather.air(at: now), k = width / 361
        return ZStack(alignment: .top) {
            DayScene(art: plan.kind.art, tone: sky.tone, veil: 0.74, lift: 0.13)
            if sky.night > 0.05 { Twinkle().opacity(sky.night * (air?.clear ?? 1)).frame(height: 130 * k) }
            // يخفت قبل أن يصل إلى الكلام في الأسفل
            if let f = air?.falling, f != .none {
                Falling(kind: f).allowsHitTesting(false)
                    .mask(LinearGradient(stops: [.init(color: .black.opacity(0.5), location: 0.12), .init(color: .black, location: 0.32), .init(color: .black, location: 0.5), .init(color: .black.opacity(0.16), location: 0.66)], startPoint: .top, endPoint: .bottom))
            }
            SunPath(intervals: plan.intervals, day: plan.date, now: now, weight: 5).frame(height: 133 * k).padding(.horizontal, 4).padding(.top, 62 * k)
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: Lang.now.rtl ? -2 : 1) {
                        Text(todayWord.firstUp).font(.kufi(30, relativeTo: .title)).foregroundStyle(Ink.gilt)
                        Text(dayNames[rome.component(.weekday, from: plan.date) - 1].firstUp + tr(" ", " ", ", ", " ") + dayMonth(plan.date)).font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.92))
                    }
                    Spacer(minLength: 8)
                    if let air {
                        HStack(spacing: 6) {
                            Image(systemName: air.icon).symbolRenderingMode(.hierarchical)
                            Text(air.heat).font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit()
                        }
                        .font(.subheadline).foregroundStyle(.white).padding(.horizontal, 11).frame(height: 32).background(.black.opacity(0.24), in: Capsule())
                        .accessibilityElement(children: .ignore).accessibilityLabel(air.name + comma + air.heat)
                    }
                }
                Spacer(minLength: 0)
                bottom(now)
            }
            .padding(.horizontal, 18).padding(.top, 13).padding(.bottom, 16)
        }
    }

    // MARK: الجواب

    @ViewBuilder private func bottom(_ now: Date) -> some View {
        let moment = Self.moment(plan, now)
        VStack(spacing: 11) {
            HStack(alignment: .bottom, spacing: 10) {
                switch moment {
                case .working(let iv):
                    count(now, iv.end, tr("حتى نهاية \(iv.period.shift)", "until the \(iv.period.shift) ends", "bis Ende der \(iv.period.shift)", "alla fine del \(iv.period.shift)"))
                    Spacer(minLength: 0)
                    money(now)
                case .waiting(let iv, let first):
                    count(now, iv.start, first ? tr("حتى بداية \(iv.period.shift)", "until the \(iv.period.shift) starts", "bis Beginn der \(iv.period.shift)", "all'inizio del \(iv.period.shift)")
                                                : tr("راحة حتى \(iv.period.shift)", "break until the \(iv.period.shift)", "Pause bis zur \(iv.period.shift)", "pausa fino al \(iv.period.shift)"))
                    Spacer(minLength: 0)
                    if let t = trip(now) { leave(t, now) } else { money(now) }
                case .finished:
                    said(tr("انتهى يومك", "Done for today", "Feierabend", "Per oggi hai finito"), after(now))
                    Spacer(minLength: 0)
                    money(now)
                case .rest:
                    said(restWord, after(now))
                    Spacer(minLength: 0)
                }
            }
            if !plan.isRest { chips(now) }
        }
        .foregroundStyle(.white)
    }

    private func count(_ now: Date, _ to: Date, _ what: String) -> some View {
        VStack(alignment: .leading, spacing: -1) {
            Group {
                if Demo.hour != nil { Text(loc(Self.still(to.timeIntervalSince(now)))) } else { Text(timerInterval: min(now, to)...to, countsDown: true, showsHours: true) }
            }
            .font(.system(size: 43, weight: .bold, design: .rounded)).monospacedDigit().environment(\.layoutDirection, .leftToRight).fixedSize()
            Text(what).font(.subheadline).foregroundStyle(.white.opacity(0.88)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }
    private static func still(_ s: TimeInterval) -> String { let n = Int(max(0, s)); return String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60) }

    private func said(_ big: String, _ line: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(big).font(.kufi(32, relativeTo: .title))
            Text(line).font(.subheadline).foregroundStyle(.white.opacity(0.88)).lineLimit(2).minimumScaleFactor(0.8)
        }
    }

    /// غدًا 7:40 - 12:10
    private func after(_ now: Date) -> String {
        guard let n = store.days.flatMap(\.intervals).filter({ $0.start > now }).min(by: { $0.start < $1.start }) else { return tr("لا نوبات قادمة", "No shifts coming up", "Keine Schichten geplant", "Nessun turno in programma") }
        return tr("نوبتك القادمة ", "Next shift ", "Nächste Schicht ", "Prossimo turno ") + relativeDayName(n.start, from: now) + " " + ltr(clockText(n.start))
    }

    private func worked(_ now: Date) -> Double { plan.intervals.reduce(0) { $0 + max(0, min(now, $1.end).timeIntervalSince($1.start)) } / 3600 }
    /// المبلغ يتوزع على ساعات اليوم كلها، فلا يختلف مجموع النوبتين عن أجر اليوم
    private func money(_ now: Date) -> some View {
        let total = store.earn(plan.hours), done = plan.hours > 0 ? min(1, worked(now) / plan.hours) : 0
        let part = done > 0 && done < 1
        return VStack(alignment: .trailing, spacing: 0) {
            (Text(part ? euros(Double(total) * done) : loc("\(total)")).font(.system(size: 25, weight: .bold, design: .rounded)) + Text(euroMark).font(.system(size: 14, weight: .semibold)))
                .foregroundStyle(Ink.money).contentTransition(.numericText()).animation(.default, value: Int(done * 1000))
            Text(part ? tr("ربحت من \(euroText(total))", "earned of \(euroText(total))", "von \(euroText(total))", "su \(euroText(total))") : done >= 1 ? tr("ربحت اليوم", "earned today", "heute verdient", "guadagnati oggi") : tr("أجر اليوم", "today's pay", "Tagesverdienst", "paga di oggi"))
                .font(.footnote).foregroundStyle(.white.opacity(0.88))
        }
        .lineLimit(1).fixedSize()
        .accessibilityElement(children: .combine)
    }

    private func trip(_ now: Date) -> Commute.Plan? {
        guard let t = commute.next, !commute.onTheWay, commute.arrivedFor != t.start, t.start > now, rome.isDate(t.start, inSameDayAs: plan.date) else { return nil }
        return t
    }
    private func leave(_ t: Commute.Plan, _ now: Date) -> some View {
        let late = t.leave <= now
        return VStack(alignment: .trailing, spacing: 0) {
            HStack(spacing: 5) {
                Image(systemName: t.by.icon).font(.system(size: 16, weight: .semibold))
                Text(late ? tr("الآن", "Now", "Jetzt", "Ora") : ltr(clockText(t.leave))).font(.system(size: 25, weight: .bold, design: .rounded)).monospacedDigit()
            }
            .foregroundStyle(late ? Color(hex: 0xFF9A93) : Ink.gilt)
            Text(t.fromHome ? tr("اخرج من البيت", "leave home", "von zu Hause los", "esci di casa") : tr("انطلق", "set off", "losfahren", "parti")).font(.footnote).foregroundStyle(.white.opacity(0.88))
        }
        .lineLimit(1).fixedSize()
        .accessibilityElement(children: .combine)
    }

    private func chips(_ now: Date) -> some View {
        HStack(spacing: 8) {
            ForEach(plan.intervals.sorted { $0.start < $1.start }, id: \.self) { iv in
                let on = iv.start <= now && iv.end > now, done = iv.end <= now
                HStack(spacing: 6) {
                    Image(systemName: done ? "checkmark" : iv.period.icon).font(.system(size: 12, weight: .bold)).foregroundStyle(on ? Color(hex: 0x0A2A34) : Ink.gilt)
                    Text(ltr(iv.text)).font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
                }
                .foregroundStyle(on ? Color(hex: 0x0A2A34) : .white.opacity(done ? 0.7 : 1))
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).frame(height: 34)
                .background(on ? AnyShapeStyle(Ink.gilt) : AnyShapeStyle(.white.opacity(0.13)), in: Capsule())
                .accessibilityElement(children: .combine)
            }
        }
        .environment(\.layoutDirection, .leftToRight)       // كل نوبة تحت قطعتها من القوس
    }
}

// MARK: السماء تتحرك

/// ثلاث طبقات من النجوم تخفت وتضيء كل واحدة على مهلها. الحركة على المعالج الرسومي وحده
private struct Twinkle: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var on = false
    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Stars(seed: UInt64(11 + i * 17)).opacity(on ? 1 : 0.35)
                    .animation(calm || Demo.still ? nil : .easeInOut(duration: 1.9 + Double(i) * 0.8).repeatForever(autoreverses: true).delay(Double(i) * 0.5), value: on)
            }
        }
        .allowsHitTesting(false)
        .onAppear { on = true }
    }
}

/// ثلج أو مطر ينزل على البطاقة. يرسمه النظام، فلا يشغل التطبيق
struct Falling: UIViewRepresentable {
    let kind: Air.Falling
    func makeUIView(context: Context) -> Sheet { let v = Sheet(); v.kind = kind; return v }
    func updateUIView(_ v: Sheet, context: Context) { if v.kind != kind { v.kind = kind; v.build() } }

    final class Sheet: UIView {
        var kind = Air.Falling.snow
        override class var layerClass: AnyClass { CAEmitterLayer.self }
        private var made = CGSize.zero
        override func layoutSubviews() {
            super.layoutSubviews()
            clipsToBounds = true
            if made != bounds.size, bounds.width > 0 { made = bounds.size; build() }
        }
        func build() {
            guard let e = layer as? CAEmitterLayer, !UIAccessibility.isReduceMotionEnabled else { return }
            let snow = kind == .snow
            e.emitterShape = .line
            e.emitterPosition = CGPoint(x: bounds.midX, y: -12)
            e.emitterSize = CGSize(width: bounds.width * 1.3, height: 1)
            e.emitterCells = (snow ? [0.9, 0.55, 0.3] : [0.6, 0.35]).map { size in
                let c = CAEmitterCell()
                c.contents = Self.drop(snow).cgImage
                c.contentsScale = 3
                c.birthRate = Float(snow ? 3.4 / size : 24)
                c.lifetime = Float(snow ? 14 : 2.2)
                c.velocity = CGFloat(snow ? 34 * size + 14 : 330 * size + 130)
                c.velocityRange = snow ? 9 : 40
                c.emissionLongitude = .pi
                c.emissionRange = snow ? 0.5 : 0.02
                c.xAcceleration = snow ? 1.4 : -10
                c.scale = CGFloat(size)
                c.scaleRange = 0.12
                c.spin = snow ? 0.4 : 0
                c.alphaRange = 0.25
                c.color = UIColor.white.withAlphaComponent(snow ? 0.4 + size * 0.5 : 0.34).cgColor
                return c
            }
            e.beginTime = CACurrentMediaTime() - (snow ? 14 : 3)      // كأنه ينزل من قبل أن تفتح التطبيق
        }
        private static func drop(_ snow: Bool) -> UIImage {
            let s = snow ? CGSize(width: 7, height: 7) : CGSize(width: 1.4, height: 17)
            return UIGraphicsImageRenderer(size: s).image { c in
                if snow {
                    let g = CGGradient(colorsSpace: nil, colors: [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0.85).cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 0.45, 1])!
                    c.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 3.5, y: 3.5), startRadius: 0, endCenter: CGPoint(x: 3.5, y: 3.5), endRadius: 3.5, options: [])
                } else {
                    UIColor.white.setFill()
                    UIBezierPath(roundedRect: CGRect(origin: .zero, size: s), cornerRadius: 0.7).fill()
                }
            }
        }
    }
}
