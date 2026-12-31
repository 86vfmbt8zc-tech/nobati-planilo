import SwiftUI

// صور للمشاركة: يوم، وأسبوع، وحصاد شهر. لا مبلغ فيها ولا أسماء زملاء

@MainActor
enum Poster {
    static let size = CGSize(width: 360, height: 450)

    static func shareWeek() {
        let days = Store.shared.coming(7)
        guard !days.isEmpty else { return haptic(.warning) }
        send(WeekPoster(days: days))
    }
    static func share(day: DayPlan) { send(DayPoster(plan: day)) }
    static func share(harvest h: Harvest) { send(HarvestPoster(harvest: h)) }

    static func image(_ v: some View) -> UIImage? {
        let r = ImageRenderer(content: v.frame(width: size.width, height: size.height)
            .environment(\.layoutDirection, Lang.now.rtl ? .rightToLeft : .leftToRight).environment(\.locale, Lang.now.locale).environment(\.colorScheme, .dark))
        r.scale = 3
        r.isOpaque = true
        return r.uiImage
    }
    private static func send(_ v: some View) {
        guard let im = image(v) else { return haptic(.error) }
        Native.share([im])
    }
}

/// إطار ذهبي مزدوج كغلاف كتاب
private struct Frame: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Ink.gilt.opacity(0.9), lineWidth: 1.4).padding(12)
            RoundedRectangle(cornerRadius: 16.5, style: .continuous).strokeBorder(Ink.gilt.opacity(0.5), lineWidth: 0.6).padding(15.5)
        }
    }
}
private struct Signature: View {
    var body: some View {
        HStack(spacing: 6) {
            Image("CrestBare").resizable().frame(width: 26, height: 26)
            Text(appName).font(.kufi(15)).foregroundStyle(Ink.gilt)
        }
    }
}

struct WeekPoster: View {
    let days: [DayPlan]
    var body: some View {
        ZStack {
            Image("Cloth").resizable().scaledToFill().frame(width: 360, height: 450).clipped()
            Rays(middle: UnitPoint(x: 0.5, y: 0.10), color: Ink.gilt.opacity(0.10))
            Frame()
            VStack(spacing: 0) {
                Image("Crest").resizable().frame(width: 84, height: 84)
                Text(tr("جدول عملي", "My work schedule", "Mein Dienstplan", "I miei turni")).font(.kufi(25)).foregroundStyle(Ink.gilt)
                if let a = days.first?.date, let b = days.last?.date {
                    Text(dayMonth(a) + tr(" إلى ", " to ", " bis ", " – ") + dayMonth(b)).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.88))
                }
                VStack(spacing: 0) {
                    ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                        if i > 0 { Rectangle().fill(Ink.gilt.opacity(0.22)).frame(height: 0.6) }
                        HStack(spacing: 8) {
                            Text(dayNames[rome.component(.weekday, from: d.date) - 1].firstUp).font(.kufi(16)).foregroundStyle(Ink.gilt)
                            Text(loc("\(rome.component(.day, from: d.date))")).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.7))
                            Spacer(minLength: 4)
                            if d.isRest {
                                Text(restWord).font(.kufi(15)).foregroundStyle(Color(hex: 0xA9DDBE))
                            } else {
                                HStack(spacing: 12) {
                                    ForEach(d.intervals.sorted { $0.start < $1.start }, id: \.self) { iv in
                                        HStack(spacing: 4) {
                                            Image(systemName: iv.period.icon).font(.system(size: 9, weight: .semibold)).foregroundStyle(Ink.gilt)
                                            Text(ltr(iv.text)).font(.system(size: 13.5, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(.white)
                                        }
                                    }
                                }
                                .fixedSize()
                            }
                        }
                        .frame(height: 33)
                    }
                }
                .padding(.top, 9)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 32).padding(.top, 24)
        }
    }
}

struct DayPoster: View {
    let plan: DayPlan
    var body: some View {
        ZStack(alignment: .top) {
            DayScene(kind: plan.kind, veil: 0.86)
            if !plan.isRest { SunPath(intervals: plan.intervals, day: plan.date, labels: true, weight: 6).frame(height: 180).padding(.horizontal, 26).padding(.top, 130) }
            Frame()
            VStack(alignment: .leading, spacing: 0) {
                Text(dayNames[rome.component(.weekday, from: plan.date) - 1].firstUp).font(.kufi(42)).foregroundStyle(Ink.gilt)
                Text(dayMonth(plan.date)).font(.system(size: 17, weight: .medium)).foregroundStyle(.white.opacity(0.92))
                Spacer()
                if plan.isRest { Text(restWord).font(.kufi(44)).foregroundStyle(.white) }
                ForEach(plan.intervals.sorted { $0.start < $1.start }, id: \.self) { iv in
                    HStack {
                        Label(iv.period.name, systemImage: iv.period.icon).font(.system(size: 16, weight: .medium)).foregroundStyle(Ink.gilt)
                        Spacer()
                        Text(ltr(iv.text)).font(.system(size: 25, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(.white)
                    }
                }
                Signature().padding(.top, 10)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(34)
        }
    }
}

struct HarvestPoster: View {
    let harvest: Harvest
    var body: some View {
        GeometryReader { g in
            let u = g.size.width / 300
            ZStack(alignment: .top) {
                DayScene(art: "whole", tone: Hue.petrol.tone, veil: 0.99, ink: 0.5)
                Frame()
                VStack(spacing: 0) {
                    Image("Crest").resizable().frame(width: 84 * u, height: 84 * u)
                    Text(tr("حصاد \(monthNames[rome.component(.month, from: harvest.date) - 1])", "\(monthNames[rome.component(.month, from: harvest.date) - 1]) recap", "Rückblick \(monthNames[rome.component(.month, from: harvest.date) - 1])", "Riepilogo di \(monthNames[rome.component(.month, from: harvest.date) - 1])")).font(.kufi(25 * u)).foregroundStyle(Ink.gilt).lineLimit(1).minimumScaleFactor(0.6)
                    Text(loc("\(rome.component(.year, from: harvest.date))")).font(.system(size: 13 * u, weight: .medium)).foregroundStyle(.white.opacity(0.85))
                    Spacer(minLength: 0)
                    HStack(alignment: .top, spacing: 0) {
                        stat(loc("\(harvest.worked)"), tr("يوم عمل", "days worked", "Arbeitstage", "giorni"), u)
                        Spacer(minLength: 4)
                        stat(hoursText(harvest.slip.hours), tr("ساعة", "hours", "Stunden", "ore"), u)
                        Spacer(minLength: 4)
                        stat(loc("\(harvest.rest)"), tr("يوم راحة", "days off", "freie Tage", "di riposo"), u)
                    }
                    Spacer(minLength: 0)
                    if !harvest.slip.daily.isEmpty {
                    HStack(alignment: .bottom, spacing: 2.6 * u) {
                        let top = max(1, harvest.slip.daily.max() ?? 1)
                        ForEach(Array(harvest.slip.daily.enumerated()), id: \.offset) { _, h in Capsule().fill(h > 0 ? Ink.gilt : .white.opacity(0.25)).frame(height: max(3, 52 * u * CGFloat(h / top))) }
                    }
                    .frame(height: 54 * u, alignment: .bottom)
                    }
                    if let l = harvest.longest { Text(tr("أطول يوم ", "Longest day ", "Längster Tag ", "Giornata più lunga ") + dayMonth(l.day) + comma + hoursLabel(l.hours)).font(.system(size: 12 * u, weight: .medium)).foregroundStyle(.white.opacity(0.88)).padding(.top, 9 * u) }
                }
                .padding(.horizontal, 32 * u).padding(.top, 25 * u).padding(.bottom, 30 * u)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .foregroundStyle(.white)
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .combine)
    }
    private func stat(_ v: String, _ t: String, _ u: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text(v).font(.system(size: 33 * u, weight: .bold, design: .rounded)).foregroundStyle(Ink.pale)
            Text(t).font(.system(size: 12.5 * u, weight: .medium)).foregroundStyle(.white.opacity(0.88))
        }
        .lineLimit(1).fixedSize()
    }
}
