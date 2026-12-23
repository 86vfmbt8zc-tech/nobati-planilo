import SwiftUI
import WidgetKit

/// أقرب وثيقة إلى انتهاء صلاحيتها، ورحلتك القادمة
struct SummaryView: View {
    let data: Summary?
    let now: Date
    var wide: Bool

    private func days(_ d: Date) -> Int {
        let c = Calendar.current
        return c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: d)).day ?? 0
    }
    private var gilt: Color { Color(red: 0.96, green: 0.89, blue: 0.68) }

    var body: some View {
        let next = data?.items.first { days($0.ends) >= 0 }
        let trip = data?.trip.flatMap { $0.depart > now ? $0 : nil }
        HStack(spacing: 18) {
            if let trip, wide || days(trip.depart) <= 14 || next == nil { block("airplane", "رحلة " + trip.to, days(trip.depart), day(trip)) }
            if let next, wide || trip == nil || days(trip!.depart) > 14 {
                if wide, trip != nil { Rectangle().fill(gilt.opacity(0.25)).frame(width: 1) }
                block(next.icon, next.name, days(next.ends), "تنتهي " + dateText(next.ends))
            }
            if trip == nil, next == nil {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "lock.fill").font(.title2)
                    Spacer(minLength: 0)
                    Text("خزنة").font(.headline)
                    Text(data == nil ? "افتح التطبيق لتظهر هنا وثائقك" : "لا شيء تنتهي صلاحيته قريبًا").font(.footnote).opacity(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(gilt)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func day(_ t: Summary.Trip) -> String {
        let z = TimeZone(identifier: t.zone), c = clock(t.depart, z)
        return dayText(t.depart, z) + "، " + c.time + (c.mark.isEmpty ? "" : " " + c.mark)
    }

    private func block(_ icon: String, _ name: String, _ n: Int, _ foot: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                Text(name).font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            if n == 0 { Text("اليوم").font(.system(size: 34, weight: .bold)) }
            else {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(digits(n)).font(.system(size: 44, weight: .bold, design: .rounded)).minimumScaleFactor(0.6)
                    Text((3...10).contains(n % 100) ? "أيام" : n % 100 >= 11 ? "يومًا" : "يوم").font(.system(size: 15, weight: .medium)).opacity(0.85)
                }
            }
            Text(foot).font(.system(size: 12)).opacity(0.8).lineLimit(2).minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    static var ground: some View {
        LinearGradient(colors: [Color(red: 0.11, green: 0.16, blue: 0.53), Color(red: 0.05, green: 0.08, blue: 0.32)], startPoint: .top, endPoint: .bottom)
    }
}
