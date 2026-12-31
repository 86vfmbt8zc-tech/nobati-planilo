import SwiftUI

// صور للمشاركة: خزانة أسبوعك، وبدلة يومك، وبطاقة حصاد شهرك. لا مبلغ فيها ولا أسماء زملاء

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

/// أسبوعك على القضيب
struct WeekPoster: View {
    let days: [DayPlan]
    var body: some View {
        let rails = [Array(days.prefix(4)), Array(days.dropFirst(4).prefix(3))].filter { !$0.isEmpty }
        VStack(spacing: 0) {
            VStack(spacing: -4) {
                Text(tr("جدول عملي", "My work schedule", "Mein Dienstplan", "I miei turni")).font(.suit(31, .semi)).foregroundStyle(Ink.chalk)
                if let a = days.first?.date, let b = days.last?.date { Text(dayMonth(a) + tr(" إلى ", " to ", " bis ", " – ") + dayMonth(b)).font(.suit(18)).foregroundStyle(Ink.ash) }
            }
            .padding(.top, 15).padding(.bottom, 9)
            ForEach(Array(rails.enumerated()), id: \.offset) { _, l in
                ZStack(alignment: .top) {
                    LinearGradient(colors: [.white.opacity(0.11), .white.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 110).padding(.top, 6)
                    Rod().frame(height: 6).padding(.top, 10)
                    HStack(alignment: .top, spacing: 0) { ForEach(l) { hung($0) } }
                }
                .frame(height: 189, alignment: .top)
            }
            Spacer(minLength: 0)
        }
        .frame(width: 360, height: 450)
        .background(LinearGradient(colors: [Color(hex: 0x1E1E22), Color(hex: 0x0B0B0D)], startPoint: .top, endPoint: .bottom))
        .dynamicTypeSize(.large)
    }
    private func hung(_ p: DayPlan) -> some View {
        VStack(spacing: -4) {
            Hanging(attire: Attires.shared.of(p), width: 78).padding(.bottom, 6)
            Text(dayNames[rome.component(.weekday, from: p.date) - 1].firstUp).font(.suit(18, .semi)).foregroundStyle(Ink.chalk)
            if p.isRest { Text(restWord).font(.suit(15)).foregroundStyle(Ink.ash) }
            ForEach(p.shifts, id: \.self) { Text(ltr($0.text)).font(.suit(15)).foregroundStyle(Ink.ash) }
        }
        .lineLimit(1).minimumScaleFactor(0.7).frame(width: 86)
    }
}

/// بدلة يوم واحد، وموعده على القميص
struct DayPoster: View {
    let plan: DayPlan
    var body: some View {
        let k = 360.0 / 393, rest = plan.isRest, tall = 780.0
        ZStack(alignment: .top) {
            Shirt().frame(width: 360, height: tall)
            Jacket(cloth: Attires.shared.of(plan)?.cloth ?? .black).frame(width: 360, height: tall)
            if let f = Attires.shared.of(plan)?.flower, f != .none { Rose(open: 1, flower: f, size: 76 * k).position(x: 180 + 157 * k, y: tall * 0.302 + 5) }
            Bow(t: rest ? 0 : 1, width: 360, island: 24)
            VStack(spacing: 0) {
                let name = dayNames[rome.component(.weekday, from: plan.date) - 1].firstUp
                if rest {
                    Text(name + " " + dayMonth(plan.date)).font(.suit(23)).foregroundStyle(Ink.soft)
                    Text(restWord).font(.suit(66, .semi)).foregroundStyle(Ink.ink).padding(.top, 2)
                } else {
                    Text(name).font(.suit(34, .semi)).foregroundStyle(Ink.ink).frame(maxWidth: 150)
                    Text(dayMonth(plan.date)).font(.suit(20)).foregroundStyle(Ink.soft)
                }
                ForEach(plan.shifts, id: \.self) { iv in
                    VStack(spacing: -7) {
                        Text(iv.period.name).font(.suit(20)).foregroundStyle(Ink.wine)
                        Text(ltr(iv.text)).font(.suit(35, .semi)).foregroundStyle(Ink.ink)
                    }
                    .padding(.top, 11)
                }
            }
            .lineLimit(1).minimumScaleFactor(0.6).multilineTextAlignment(.center)
            .frame(width: 196).padding(.top, rest ? 232 : 112)
        }
        .frame(width: 360, height: 450, alignment: .top)
        .clipped()
        .environment(\.layoutDirection, .leftToRight)
        .overlay(alignment: .bottom) { Text(appName).font(.suit(17)).foregroundStyle(Ink.past).padding(.bottom, 9) }
        .dynamicTypeSize(.large)
    }
}

/// حصاد الشهر على بطاقة دعوة
struct HarvestPoster: View {
    let harvest: Harvest
    var body: some View {
        GeometryReader { g in
            let u = g.size.width / 300, name = monthNames[rome.component(.month, from: harvest.date) - 1]
            ZStack(alignment: .top) {
                LinearGradient(colors: [.white, Color(hex: 0xEDEEF1)], startPoint: .top, endPoint: .bottom)
                Rectangle().strokeBorder(Ink.ink.opacity(0.85), lineWidth: 1 * u).padding(11 * u)
                Rectangle().strokeBorder(Ink.ink.opacity(0.4), lineWidth: 0.5 * u).padding(14 * u)
                VStack(spacing: 0) {
                    Stud(size: 20 * u).padding(.bottom, 5 * u)
                    Text(tr("حصاد \(name)", "\(name) recap", "Rückblick \(name)", "Riepilogo di \(name)")).font(.suit(33 * u, .semi)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(loc("\(rome.component(.year, from: harvest.date))")).font(.suit(18 * u)).foregroundStyle(Ink.soft)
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
                        HStack(alignment: .bottom, spacing: 2.8 * u) {
                            let top = max(1, harvest.slip.daily.max() ?? 1), best = harvest.slip.daily.firstIndex(of: harvest.slip.daily.max() ?? 0)
                            ForEach(Array(harvest.slip.daily.enumerated()), id: \.offset) { i, h in Capsule().fill(i == best ? Ink.thread : h > 0 ? Ink.ink : Color(hex: 0xC3C6CD)).frame(height: max(3, 58 * u * CGFloat(h / top))) }
                        }
                        .frame(height: 60 * u, alignment: .bottom)
                    }
                    if let l = harvest.longest { Text(tr("أطول يوم ", "Longest day ", "Längster Tag ", "Giornata più lunga ") + dayMonth(l.day) + comma + hoursLabel(l.hours)).font(.suit(16.5 * u)).foregroundStyle(Ink.soft).padding(.top, 8 * u) }
                }
                .padding(.horizontal, 30 * u).padding(.top, 27 * u).padding(.bottom, 25 * u)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .foregroundStyle(Ink.ink)
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .combine)
    }
    private func stat(_ v: String, _ t: String, _ u: CGFloat) -> some View {
        VStack(spacing: -7 * u) {
            Text(v).font(.suit(50 * u, .semi))
            Text(t).font(.suit(17 * u)).foregroundStyle(Ink.soft)
        }
        .lineLimit(1).fixedSize()
    }
}
