import SwiftUI
import WidgetKit

/// أقرب وثيقة إلى انتهاء صلاحيتها، ورحلتك القادمة
struct SummaryView: View {
    let data: Summary?
    let now: Date
    var wide: Bool

    private func days(_ d: Date) -> Int { Summary.days(now, d) }
    private var gilt: Color { Color(red: 0.96, green: 0.89, blue: 0.68) }

    var body: some View {
        let next = data?.items.first { days($0.ends) >= 0 }
        let trip = data?.trip.flatMap { $0.depart > now ? $0 : nil }
        HStack(spacing: 18) {
            if let trip, wide || days(trip.depart) <= 14 || next == nil { block("airplane", L("رحلة %@", trip.to), days(trip.depart), trip.foot(now)) }
            if let next, wide || trip == nil || days(trip!.depart) > 14 {
                if wide, trip != nil { Rectangle().fill(gilt.opacity(0.25)).frame(width: 1) }
                block(next.icon, next.name, days(next.ends), L("حتى %@", dateText(next.ends)))
            }
            if trip == nil, next == nil {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "lock.fill").font(.title2)
                    Spacer(minLength: 0)
                    Text(L("خزنة")).font(.headline)
                    Text(data == nil ? L("افتح التطبيق لتظهر هنا وثائقك") : L("لا شيء تنتهي صلاحيته قريبًا")).font(.footnote).opacity(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(gilt)
        .environment(\.layoutDirection, Lingo.flow)
    }

    private func block(_ icon: String, _ name: String, _ n: Int, _ foot: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                Text(name).font(.system(size: 14, weight: .semibold)).lineLimit(Lingo.arabic ? 1 : 2).minimumScaleFactor(0.75)
            }
            Spacer(minLength: 4)
            if n == 0 { Text(L("اليوم")).font(.system(size: 34, weight: .bold)) }
            else {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(digits(n)).font(.system(size: 44, weight: .bold, design: .rounded)).minimumScaleFactor(0.6)
                    Text(Summary.dayWord(n)).font(.system(size: 15, weight: .medium)).opacity(0.85)
                }
            }
            Text(foot).font(.system(size: 12)).opacity(0.8).lineLimit(2).minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    static var ground: some View {
        LinearGradient(colors: [Color(red: 0.52, green: 0.06, blue: 0.08), Color(red: 0.25, green: 0.01, blue: 0.03)], startPoint: .top, endPoint: .bottom)
    }
}

extension Summary {
    static func days(_ now: Date, _ d: Date) -> Int {
        let c = Calendar.current
        return c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: d)).day ?? 0
    }
    static func dayWord(_ n: Int) -> String { !Lingo.arabic ? dayWordText(n) : (3...10).contains(n % 100) ? "أيام" : n % 100 >= 11 ? "يومًا" : "يوم" }
    /// اليوم، غدًا، بعد يومين، ٥ أيام
    static func span(_ n: Int) -> String { n <= 0 ? L("اليوم") : n == 1 ? L("غدًا") : !Lingo.arabic ? spanText(days: n) : n == 2 ? "يومان" : digits(n) + " " + dayWord(n) }
    /// الأهم الآن: رحلة خلال أسبوعين، وإلا أقرب صلاحية، وإلا أي رحلة
    func first(_ now: Date) -> (icon: String, name: String, days: Int, foot: String, trip: Bool)? {
        let t = trip.flatMap { $0.depart > now ? $0 : nil }, i = items.first { Summary.days(now, $0.ends) >= 0 }
        if let t, i == nil || Summary.days(now, t.depart) <= 14 { return ("airplane", L("رحلة %@", t.to), Summary.days(now, t.depart), t.foot(now), true) }
        return i.map { ($0.icon, $0.name, Summary.days(now, $0.ends), L("حتى %@", dateText($0.ends)), false) }
    }
}
extension Summary.Trip {
    var when: String {
        let z = TimeZone(identifier: zone), c = clock(depart, z)
        return L("%1$@، %2$@%3$@", dayText(depart, z), c.time, (c.mark.isEmpty ? "" : " " + c.mark))
    }
    /// في الأيام الأخيرة تذكّرك بالحقيبة إذا بقي فيها شيء
    func foot(_ now: Date) -> String {
        guard let left, left > 0, Summary.days(now, depart) <= 3 else { return when }
        return L("الحقيبة: باقي %@", digits(left))
    }
}

/// المقاس الكبير: الرحلة فوق، وكل ما تقترب نهايته تحتها
struct SummaryLarge: View {
    let data: Summary?
    let now: Date
    private var gilt: Color { Color(red: 0.96, green: 0.89, blue: 0.68) }

    var body: some View {
        let trip = data?.trip.flatMap { $0.depart > now ? $0 : nil }, list = (data?.items ?? []).filter { Summary.days(now, $0.ends) >= 0 }.prefix(trip == nil ? 5 : 4)
        VStack(alignment: .leading, spacing: 0) {
            if let trip {
                let n = Summary.days(now, trip.depart)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 7) { Text(trip.from); Image(systemName: "airplane").font(.system(size: 13)); Text(trip.to) }.font(.system(size: 19, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(trip.when).font(.system(size: 13)).opacity(0.85)
                    }
                    Spacer(minLength: 8)
                    Text(Summary.span(n)).font(.system(size: 19, weight: .bold, design: .rounded)).lineLimit(1)
                }
                if let left = trip.left {
                    HStack(spacing: 7) {
                        Image(systemName: left == 0 ? "checkmark.circle.fill" : "suitcase.fill")
                        Text(left == 0 ? L("الحقيبة جاهزة") : L("الحقيبة: باقي %@", digits(left)))
                    }
                    .font(.system(size: 13, weight: .medium)).padding(.horizontal, 11).padding(.vertical, 6).background(gilt.opacity(0.14), in: Capsule()).padding(.top, 10)
                }
                Rectangle().fill(gilt.opacity(0.22)).frame(height: 1).padding(.vertical, 13)
            }
            if list.isEmpty {
                Text(data == nil ? L("افتح التطبيق لتظهر هنا وثائقك") : L("لا شيء تنتهي صلاحيته قريبًا")).font(.system(size: 14)).opacity(0.85)
            } else {
                ForEach(Array(list.enumerated()), id: \.offset) { i, d in
                    let n = Summary.days(now, d.ends)
                    HStack(spacing: 11) {
                        Image(systemName: d.icon).font(.system(size: 14, weight: .semibold)).frame(width: 30, height: 30).background(gilt.opacity(0.14), in: Circle())
                        VStack(alignment: .leading, spacing: 1) {
                            Text(d.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                            Text(L("حتى %@", dateText(d.ends))).font(.system(size: 11.5)).opacity(0.75)
                        }
                        Spacer(minLength: 6)
                        Text(n > 60 ? spanText(days: n) : Summary.span(n)).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(n <= 60 ? Color(red: 1, green: 0.72, blue: 0.40) : gilt)
                    }
                    .frame(maxHeight: 44)
                    .padding(.top, i == 0 ? 0 : 11)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(gilt)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.layoutDirection, Lingo.flow)
    }
}

/// شاشة القفل: سطران
struct SummaryLockWide: View {
    let data: Summary?
    let now: Date
    var body: some View {
        HStack(spacing: 8) {
            if let f = data?.first(now) {
                VStack(alignment: .leading, spacing: 1) {
                    Label(f.name, systemImage: f.icon).font(.headline).lineLimit(1).minimumScaleFactor(0.75).widgetAccentable()
                    Text(f.trip ? Summary.span(f.days) : f.days < 2 ? L("تنتهي %@", Summary.span(f.days)) : L("باقي %@", spanText(days: f.days))).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(f.foot).font(.caption).opacity(0.8).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            } else { Label(L("خزنة"), systemImage: "lock.fill").font(.headline) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.layoutDirection, Lingo.flow)
    }
}
/// شاشة القفل: دائرة فيها عدد الأيام
struct SummaryLockRound: View {
    let data: Summary?
    let now: Date
    var body: some View {
        if let f = data?.first(now) {
            // الدائرة تفرغ كلما اقترب الموعد: شهر للرحلة، وسنة للصلاحية
            Gauge(value: Double(min(f.days, f.trip ? 30 : 365)), in: 0...(f.trip ? 30 : 365)) { Image(systemName: f.icon) } currentValueLabel: {
                Text(f.days == 0 ? L("اليوم") : digits(f.days)).font(.system(size: f.days == 0 ? 13 : 20, weight: .bold, design: .rounded)).minimumScaleFactor(0.5)
            }
            .gaugeStyle(.accessoryCircular).widgetAccentable()
        } else { Image(systemName: "lock.fill").font(.title2) }
    }
}
