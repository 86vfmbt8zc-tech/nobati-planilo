import EventKit
import UIKit

// نوباتك في روزنامة الآيفون، داخل روزنامة خاصة اسمها «ميقات». لا يلمس أي موعد لم يكتبه هو
@MainActor
enum PhoneCalendar {
    private static let events = EKEventStore()
    private static let mark = URL(string: "miqat://shift")!
    private static var ud: UserDefaults { .standard }

    static var on: Bool {
        get { ud.object(forKey: "calendarOn") as? Bool ?? true }
        set { ud.set(newValue, forKey: "calendarOn") }
    }

    static func sync(_ days: [DayPlan]) async {
        #if DEBUG
        if Store.sample || Store.endLab || Store.doneDemo != nil { return }
        #endif
        guard on, !days.isEmpty else { return }
        if EKEventStore.authorizationStatus(for: .event) == .notDetermined {
            guard UIApplication.shared.applicationState == .active else { return }
            _ = try? await events.requestFullAccessToEvents()
        }
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
        let today = rome.startOfDay(for: Date())
        let coming = days.filter { $0.date >= today }.flatMap { $0.intervals }
        let signature = coming.map { "\(Int($0.start.timeIntervalSince1970))-\(Int($0.end.timeIntervalSince1970))" }.joined(separator: ",") + "@\(Int(today.timeIntervalSince1970))" + Lang.now.rawValue
        guard ud.string(forKey: "calendarSig") != signature || saved == nil, let cal = saved ?? create() else { return }
        clear(cal, from: today)
        for iv in coming {
            let e = EKEvent(eventStore: events)
            e.calendar = cal
            e.title = iv.period.shift.firstUp
            e.startDate = iv.start
            e.endDate = iv.end
            e.timeZone = rome.timeZone
            e.url = mark
            try? events.save(e, span: .thisEvent, commit: false)
        }
        if (try? events.commit()) != nil { ud.set(signature, forKey: "calendarSig") }
    }

    /// إيقاف الميزة يمسح نوباتها القادمة من الروزنامة
    static func turnOff() {
        on = false
        ud.removeObject(forKey: "calendarSig")
        guard let cal = saved else { return }
        clear(cal, from: rome.startOfDay(for: Date()))
        try? events.commit()
    }

    private static func clear(_ cal: EKCalendar, from: Date) {
        let to = rome.date(byAdding: .day, value: 90, to: from)!
        for e in events.events(matching: events.predicateForEvents(withStart: from, end: to, calendars: [cal])) where e.url == mark {
            try? events.remove(e, span: .thisEvent, commit: false)
        }
    }

    private static var saved: EKCalendar? {
        ud.string(forKey: "calendarID").flatMap { events.calendar(withIdentifier: $0) }
            ?? events.calendars(for: .event).first { $0.title == "ميقات" && $0.allowsContentModifications }
    }

    private static func create() -> EKCalendar? {
        let c = EKCalendar(for: .event, eventStore: events)
        c.title = "ميقات"
        c.cgColor = UIColor.systemGreen.cgColor
        guard let source = events.defaultCalendarForNewEvents?.source ?? events.sources.first(where: { $0.sourceType == .local }) else { return nil }
        c.source = source
        guard (try? events.saveCalendar(c, commit: true)) != nil else { return nil }
        ud.set(c.calendarIdentifier, forKey: "calendarID")
        return c
    }
}
