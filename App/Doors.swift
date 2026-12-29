import SwiftUI

/// أبواب السفر الظاهرة من أول شاشة: تذكرتك، وطريقك في المطار، والطائرة فوق الأرض. كل واحد بلمسة
struct TravelDoors: View {
    let up: Upcoming
    /// في صفحة السفرة التذكرة فوقها أصلًا، فلا نكررها
    var ticket: (() -> Void)?
    var high: CGFloat = 96
    @ObservedObject private var day = FlightDay.shared
    @ObservedObject private var vault = Vault.shared
    private var ink: TicketInk { vault.docs.first { $0.id == up.doc }?.ink ?? .royal }
    @State private var open: Place?
    @State private var spots = Spots()

    /// أين كل باب على الشاشة الآن، فتخرج منه صفحته. لا يعيد الرسم
    private final class Spots { var at: [String: CGRect] = [:] }
    private enum Place: String, Identifiable { case airport, sky; var id: String { rawValue } }
    private var state: FlightState { (day.next?.key == up.key ? day.live : Live()).state(up) }
    private var air: Bool { FlightNow(state) == .air }

    var body: some View {
        HStack(spacing: 10) {
            if let ticket { tile(L("تذكرتي"), L("رمز الصعود"), "door-ticket", ticket) { code } }
            if Terminal.has(up.flight.from), up.flight.depart.map({ $0 > Date() }) ?? true, !air {
                tile(L("المطار"), state.gate.isEmpty ? L("طريقك إلى البوابة") : L("البوابة %@", ltr(digits(state.gate))), ticket == nil ? "airport-map" : "door-airport") { go(.airport) } art: { hall }
            }
            if let w = up.flight.way {
                tile(L("الطائرة"), air ? left(w) : L("أين هي فوق الأرض"), ticket == nil ? "sky-card" : "door-sky") { go(.sky) } art: {
                    EarthShot(way: w, done: air ? day.live.place(up)?.done : nil, foot: high * 0.42)
                }
            }
        }
        .task(id: up.key) {
            // صورة الأرض الكبيرة تُرسم وأنت تنظر إلى الشاشة، فتجدها حاضرة
            try? await Task.sleep(for: .seconds(1.2))
            if !Task.isCancelled, let w = up.flight.way, let z = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.screen.bounds.size }).first { await earth(w).warm(z) }
        }
        .fullScreenCover(item: $open) { p in
            switch p {
            case .airport: Grow(from: spots.at[p.rawValue] ?? .zero, done: { open = nil }) { hall } page: { AirportMap(up: up) }.presentationBackground(.clear)
            case .sky:
                if let w = up.flight.way {
                    Grow(from: spots.at[p.rawValue] ?? .zero, done: { open = nil }) { earth(w) } page: { SkyView(doc: up.doc, flight: up.flight, way: w) }.presentationBackground(.clear)
                }
            }
        }
    }
    private func earth(_ w: Airway) -> EarthShot { EarthShot(way: w, done: air ? day.live.place(up)?.done : nil, foot: 380) }
    private var hall: some View { Image("Terminal").resizable().scaledToFill() }
    /// بلا حركة النظام: الصفحة تكبر من بابها
    private func go(_ p: Place) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { open = p }
    }

    private func left(_ w: Airway) -> String { day.live.place(up).map { L("بقي %@", minutesText(max(1, Int((w.air - $0.minute).rounded(.up))))) } ?? L("في الجو") }

    private var code: some View {
        ZStack {
            ink.halo
            Guilloche(color: ink.line.opacity(0.34), petals: 11)
            Image(systemName: "qrcode").font(.system(size: high * 0.34, weight: .medium)).foregroundStyle(ink.text).padding(.bottom, high * 0.36)
        }
    }

    private func tile<A: View>(_ title: String, _ line: String, _ id: String, _ go: @escaping () -> Void, @ViewBuilder art: @escaping () -> A) -> some View {
        Button { tap(.light); go() } label: {
            Color.clear.frame(height: high).frame(maxWidth: .infinity)
                .overlay { art() }
                .overlay { LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: Color(red: 0.03, green: 0.07, blue: 0.16).opacity(0.93), location: 0.92)], startPoint: .top, endPoint: .bottom) }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                        Text(line).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.86)).lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .padding(.horizontal, 11).padding(.bottom, 9)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.7) }
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(Squeeze(by: 0.95))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { spots.at[id.contains("sky") ? "sky" : id.contains("airport") ? "airport" : id] = $0 }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(id)
    }
}
