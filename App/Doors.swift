import SwiftUI

/// أبواب السفر الظاهرة من أول شاشة: تذكرتك، وطريقك في المطار، والطائرة فوق الأرض. كل واحد بلمسة
struct TravelDoors: View {
    let up: Upcoming
    /// في صفحة السفرة التذكرة فوقها أصلًا، فلا نكررها
    var ticket: (() -> Void)?
    var high: CGFloat = 96
    @ObservedObject private var day = FlightDay.shared
    @AppStorage(TicketInk.store) private var ink = TicketInk.royal
    @State private var open: Place?

    private enum Place: String, Identifiable { case airport, sky; var id: String { rawValue } }
    private var state: FlightState { (day.next?.key == up.key ? day.live : Live()).state(up) }
    private var air: Bool { FlightNow(state) == .air }

    var body: some View {
        HStack(spacing: 10) {
            if let ticket { tile(L("تذكرتي"), L("رمز الصعود"), "door-ticket", ticket) { code } }
            if Terminal.has(up.flight.from), up.flight.depart.map({ $0 > Date() }) ?? true, !air {
                tile(L("المطار"), state.gate.isEmpty ? L("طريقك إلى البوابة") : L("البوابة %@", ltr(digits(state.gate))), ticket == nil ? "airport-map" : "door-airport") { open = .airport } art: {
                    Image("Terminal").resizable().scaledToFill()
                }
            }
            if let w = up.flight.way {
                tile(L("الطائرة"), air ? left(w) : L("أين هي فوق الأرض"), ticket == nil ? "sky-card" : "door-sky") { open = .sky } art: {
                    EarthShot(way: w, done: air ? day.live.place(up)?.done : nil, foot: high * 0.42)
                }
            }
        }
        .fullScreenCover(item: $open) { p in
            switch p {
            case .airport: AirportMap(up: up)
            case .sky: if let w = up.flight.way { SkyView(doc: up.doc, flight: up.flight, way: w) }
            }
        }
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
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(id)
    }
}
