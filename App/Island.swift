import ActivityKit
import Foundation

/// يبدأ عرض الرحلة قبل الإقلاع بثلاث ساعات. في iOS 26 يبدأ وحده ولو كان التطبيق مغلقًا
@MainActor
enum Island {
    static func sync(_ docs: [Doc]) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        var next: (Doc, Flight, Date)?
        for d in docs { for f in d.flights ?? [] where !f.over {
            if let go = f.depart, go.timeIntervalSinceNow > -12 * 3600, next == nil || go < next!.2 { next = (d, f, go) }
        } }
        guard let (doc, f, go) = next else {
            for a in Activity<FlightActivity>.activities { await a.end(nil, dismissalPolicy: .immediate) }
            return
        }
        let end = f.arrive ?? go.addingTimeInterval(2 * 3600)
        func text(_ d: Date, _ z: TimeZone?) -> String { let c = clock(d, z); return c.time + (c.mark.isEmpty ? "" : " " + c.mark) }
        let at = FlightActivity(doc: doc.id, from: f.fromCity, to: f.toCity, fromCode: f.from, toCode: f.to, number: digits(f.number), depart: go, arrive: end,
                                departText: text(go, f.start?.tz), arriveText: f.arrive.map { text($0, f.end?.tz) } ?? "")
        let state = ActivityContent(state: FlightActivity.ContentState(gate: digits(f.gate), seat: digits(f.seat), boarding: f.boarding), staleDate: end)
        for a in Activity<FlightActivity>.activities {
            let same = a.attributes.doc == doc.id && a.attributes.depart == go && a.attributes.arrive == end && a.attributes.to == at.to
            if same, a.activityState != .ended, a.activityState != .dismissed { await a.update(state); return }
            await a.end(nil, dismissalPolicy: .immediate)
        }
        let start = go.addingTimeInterval(-3 * 3600)
        if start.timeIntervalSinceNow < 30 {
            _ = try? Activity.request(attributes: at, content: state)
        } else if #available(iOS 26.0, *) {
            _ = try? Activity.request(attributes: at, content: state, pushType: nil, style: .standard,
                                      alertConfiguration: AlertConfiguration(title: "رحلتك اليوم", body: "الإقلاع بعد 3 ساعات", sound: .default), start: start)
        }
    }
}
