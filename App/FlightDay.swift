import ActivityKit
import BackgroundTasks
import CoreLocation
import MapKit
import SwiftUI
import UserNotifications

/// ما نحتاجه من التذكرة يوم السفر. يُحفظ وحده، لأن الوثائق لا تُقرأ والهاتف مقفل
struct Upcoming: Codable, Equatable {
    var doc: UUID
    var flight: Flight
    var go: Date

    static func next(_ docs: [Doc], _ now: Date = Date()) -> Upcoming? {
        docs.flatMap { d in (d.flights ?? []).compactMap { f in f.depart.map { Upcoming(doc: d.id, flight: f, go: $0) } } }
            .filter { max($0.land, $0.go) > now }.min { $0.go < $1.go }
    }
    var land: Date { flight.arrive ?? go.addingTimeInterval(2 * 3600) }
    var key: String { doc.uuidString + flight.from + flight.number + String(Int(go.timeIntervalSince1970)) }
    var facts: FlightFacts {
        let here = TimeZone.current.identifier
        return FlightFacts(doc: doc, from: flight.fromCity, to: flight.toCity, number: digits(flight.number), fromZone: flight.start?.tz.identifier ?? here, toZone: flight.end?.tz.identifier ?? here, live: Board.has(flight.from))
    }
}

/// آخر ما عرفناه عنها
struct Live: Codable, Equatable {
    var row: Board.Row?
    var at: Date?
    var here = false
    var leave: Date?

    /// التذكرة، وفوقها ما يعلنه المطار
    func state(_ u: Upcoming) -> FlightState {
        let f = u.flight
        // موعد بعيد جدًا عن موعدنا ليس لرحلتنا
        let go = row?.time.flatMap { abs($0.timeIntervalSince(u.go)) < 12 * 3600 ? $0 : nil } ?? u.go
        let shift = go.timeIntervalSince(u.go)
        var s = FlightState(depart: go, arrive: u.land.addingTimeInterval(shift), board: (f.boarding ?? u.go.addingTimeInterval(-40 * 60)).addingTimeInterval(shift), shut: go.addingTimeInterval(-15 * 60))
        if let g = row?.gate, !g.isEmpty { s.gate = g } else { s.gate = f.gate }
        s.seat = f.seat
        s.desks = row?.desks ?? ""
        s.said = row?.said
        s.here = here
        s.leave = leave
        s.late = abs(shift) >= 5 * 60 && row?.said != .left ? u.go : nil
        s.at = row == nil ? nil : at
        return s
    }

    /// ما يستحق أن يهتز له الهاتف، والأهم أولًا
    static func news(_ old: FlightState, _ new: FlightState, _ a: FlightFacts) -> (title: String, body: String)? {
        let gate = new.gate.isEmpty ? "" : L("البوابة %@", ltr(digits(new.gate))), zone = TimeZone(identifier: a.fromZone)
        if new.said != old.said {
            switch new.said {
            case .off: return (L("أُلغيت رحلتك إلى %@", a.to), L("راجع شركة الطيران."))
            case .last: return (L("النداء الأخير لرحلتك"), gate.isEmpty ? L("الإقلاع %@", hourText(new.depart, zone)) : gate)
            case .boarding: return (L("بدأ الصعود إلى الطائرة"), gate.isEmpty ? L("جهّز جوازك وبطاقة الصعود.") : gate)
            default: break
            }
        }
        if !new.gate.isEmpty, new.gate != old.gate { return (old.gate.isEmpty ? gate : L("تغيّرت البوابة: %@", ltr(digits(new.gate))), L("الصعود %@", hourText(new.board, zone))) }
        if abs(new.depart.timeIntervalSince(old.depart)) >= 5 * 60, new.said != .left { return (L("تغيّر موعد رحلتك إلى %@", a.to), L("الإقلاع %@", hourText(new.depart, zone))) }
        if !new.desks.isEmpty, old.desks.isEmpty { return (L("فُتح التسجيل لرحلتك"), L("المكاتب %@", ltr(digits(new.desks)))) }
        return nil
    }
}

enum Ride: String, CaseIterable, Identifiable {
    case car, transit
    var id: String { rawValue }
    var name: String { self == .car ? L("بالسيارة") : L("بالقطار أو الحافلة") }
}

/// يرافقك يوم السفر: يسأل المطار عن البوابة، ويعرف وصولك إليه، ويحدّث الجزيرة
@MainActor
final class FlightDay: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = FlightDay()
    static let task = "com.dh4hr1.khazna.refresh"

    @Published private(set) var next: Upcoming?
    @Published private(set) var live = Live()
    @Published private(set) var asking = false
    /// سألنا المطار ولم نجد الرحلة أو لم نصل إليه
    @Published private(set) var missed = false
    @Published private(set) var auth = CLAuthorizationStatus.notDetermined
    @Published private(set) var follow = false
    @Published var ride = Ride.car { didSet { ud.set(ride.rawValue, forKey: "ride"); Task { await road() } } }

    private let ud = UserDefaults.standard
    private var mgr: CLLocationManager?
    private var loop: Task<Void, Never>?
    private var place: CLLocation?
    private var front = false

    override init() {
        super.init()
        guard !Demo.on else { return }
        if let d = ud.data(forKey: "flight"), let u = try? JSONDecoder().decode(Upcoming.self, from: d) { next = u }
        if let d = ud.data(forKey: "flight-live"), let l = try? JSONDecoder().decode(Live.self, from: d) { live = l }
        follow = ud.bool(forKey: "follow")
        ride = Ride(rawValue: ud.string(forKey: "ride") ?? "") ?? .car
    }

    /// عند فتح التطبيق أو إيقاظه: نكمل من حيث كنا
    func wake() {
        if follow { locate() }
        arm()
    }

    /// تغيّرت الوثائق
    func set(_ docs: [Doc]) async {
        // رحلة تأخرت تبقى هي رحلتك، ولو مرّ موعد وصولها الأصلي
        let u = kept(docs) ?? Upcoming.next(docs)
        if u?.key != next?.key { live = Demo.live ?? Live(); missed = false }
        next = u
        offer()
        keep()
        arm()
        await Island.flight(next, live)
    }
    /// عندك رحلة: نطلب المرافقة مرة واحدة، فبها يتحدّث كل شيء وحده. رفضها أو إطفاؤها يبقى كما اخترت
    private func offer() {
        guard !Demo.on, front, next != nil, ud.object(forKey: "follow") == nil else { return }
        setFollow(true)
    }
    private func kept(_ docs: [Doc]) -> Upcoming? {
        guard let old = next, live.state(old).arrive > Date(), let f = docs.first(where: { $0.id == old.doc })?.flights?.first(where: { $0.from == old.flight.from && $0.depart == old.go }) else { return nil }
        return Upcoming(doc: old.doc, flight: f, go: old.go)
    }
    /// رحلة هذه التذكرة: التي نتابعها، أو القادمة فيها
    func current(_ d: Doc) -> Upcoming? { next.flatMap { $0.doc == d.id ? $0 : nil } ?? Upcoming.next([d]) }
    private func keep() {
        guard !Demo.on else { return }
        ud.set(try? JSONEncoder().encode(next), forKey: "flight")
        ud.set(try? JSONEncoder().encode(live), forKey: "flight-live")
    }

    /// من ست ساعات قبل الإقلاع إلى ما بعده بنصف ساعة
    private var today: Bool { left.map { $0 < Island.lead && $0 > -1800 } ?? false }
    /// كم بقي على الإقلاع بموعده الأخير. فارغ إذا أقلعت أو أُلغيت
    private var left: TimeInterval? {
        guard let u = next else { return nil }
        let s = live.state(u)
        return s.said == .left || s.said == .off ? nil : s.depart.timeIntervalSinceNow
    }
    /// متى نسأل المطار مرة أخرى
    private var pace: TimeInterval {
        guard let u = next else { return 600 }
        let s = live.state(u), left = s.board.timeIntervalSinceNow
        return s.gate.isEmpty ? (left < 5400 ? 120 : 300) : left < 1800 ? 90 : 240
    }

    // MARK: لوحة المطار

    /// quiet: بلا تنبيه، لأنك تنظر إلى التطبيق
    func refresh(quiet: Bool = false) async {
        guard !Demo.on, let u = next, Board.has(u.flight.from), !asking else { return }
        asking = true
        asked = Date()
        defer { asking = false }
        let r = await Board.ask(u.flight)
        guard next?.key == u.key else { return }
        missed = r == nil
        guard let r else { return }
        await take(r, quiet: quiet)
    }

    /// من الموقع، أو من صورة الشاشة، أو بيدك
    func take(_ r: Board.Row, quiet: Bool = true) async {
        guard let u = next else { return }
        let old = live.state(u)
        var row = r
        // اللوحة قد تُفرغ خانة البوابة بعد الإعلان
        if row.gate.isEmpty { row.gate = live.row?.gate ?? "" }
        if row.time == nil { row.time = live.row?.time }
        live.row = row
        live.at = Date()
        missed = false
        keep()
        let s = live.state(u)
        await Island.flight(u, live, news: quiet ? nil : Live.news(old, s, u.facts))
        if s.gate != old.gate || s.board != old.board || s.said != old.said { await Reminders.flightDay() }
    }
    func showAgain() async { await Island.flight(next, live, again: true); objectWillChange.send() }

    // MARK: المتابعة

    func appear() {
        front = true
        wake()
        Task { if today { await refresh(quiet: true) }; await road() }
    }
    /// في الخلفية، حين يعطينا النظام لحظات
    func background() async {
        wake()
        if today { await refresh() }
        await road()
    }
    func vanish() { front = false; arm() }

    private func arm() {
        guard !Demo.on else { return }
        watch()
        loop?.cancel()
        loop = nil
        guard next != nil else { return }
        // ما دام التطبيق حيًّا، أمامك أو بالموقع: نسأل ونبدّل البطاقات في وقتها
        if today {
            loop = Task { [weak self] in
                while !Task.isCancelled {
                    guard let self, let u = self.next else { return }
                    let turn = Island.turn(self.live.state(u)).map { $0.timeIntervalSinceNow + 3 } ?? .infinity
                    try? await Task.sleep(for: .seconds(max(5, min(self.pace, turn))))
                    guard !Task.isCancelled else { return }
                    if turn <= self.pace { await Island.flight(self.next, self.live) } else { await self.refresh(quiet: self.front) }
                    if !self.today { self.arm(); return }
                }
            }
        }
    }

    /// مهمة الخلفية التالية، يختار النظام وقتها بالضبط
    func schedule() {
        guard !Demo.on else { return }
        let q = BGAppRefreshTaskRequest(identifier: FlightDay.task)
        let wait = next.map { max(15 * 60, $0.go.timeIntervalSinceNow - Island.lead) } ?? 6 * 3600
        q.earliestBeginDate = Date().addingTimeInterval(min(wait, 6 * 3600))
        try? BGTaskScheduler.shared.submit(q)
    }

    // MARK: وصولك إلى المطار

    var allowed: Bool { auth == .authorizedAlways || auth == .authorizedWhenInUse }
    var denied: Bool { auth == .denied || auth == .restricted }

    func setFollow(_ on: Bool) {
        follow = on
        ud.set(on, forKey: "follow")
        if on {
            locate()
            if auth == .notDetermined { mgr?.requestWhenInUseAuthorization() } else if auth == .authorizedWhenInUse { mgr?.requestAlwaysAuthorization() }
        }
        arm()
        if on { Task { await road() } }
    }
    private func locate() {
        guard mgr == nil else { return }
        let m = CLLocationManager()
        m.delegate = self
        m.desiredAccuracy = kCLLocationAccuracyHundredMeters
        m.pausesLocationUpdatesAutomatically = false
        m.allowsBackgroundLocationUpdates = true
        mgr = m
        auth = m.authorizationStatus
    }

    /// يوقظنا النظام حين تدخل محيط المطار، ثم نبقى معك فيه حتى الإقلاع فقط
    private func watch() {
        guard let m = mgr else { return }
        let port = next?.flight.start
        let want = follow && allowed ? port : nil
        for r in m.monitoredRegions where r.identifier != want?.code { m.stopMonitoring(for: r) }
        if let a = want, auth == .authorizedAlways, !m.monitoredRegions.contains(where: { $0.identifier == a.code }) {
            let r = CLCircularRegion(center: CLLocationCoordinate2D(latitude: a.lat, longitude: a.lon), radius: 2500, identifier: a.code)
            r.notifyOnExit = false
            m.startMonitoring(for: r)
        }
        // في الطريق: يوقظنا النظام كلما تحركت مسافة، فنسأل المطار ولو كان التطبيق مغلقًا
        if want != nil, auth == .authorizedAlways, let left, left < 86400, left > -1200 { m.startMonitoringSignificantLocationChanges() } else { m.stopMonitoringSignificantLocationChanges() }
        let near = left.map { $0 < 4 * 3600 && $0 > -1200 } ?? false
        if want != nil, near, live.here || front { m.startUpdatingLocation() } else { m.stopUpdatingLocation() }
    }

    /// أين أنت الآن، مرة واحدة
    private var waiting: CheckedContinuation<Void, Never>?
    private func spot() async -> CLLocation? {
        if let p = place, p.timestamp.timeIntervalSinceNow > -900 { return p }
        guard let m = mgr, allowed, waiting == nil else { return place }
        await withCheckedContinuation { c in
            waiting = c
            m.requestLocation()
            Task { try? await Task.sleep(for: .seconds(12)); self.found() }
        }
        return place
    }
    private func found() { waiting?.resume(); waiting = nil }

    /// كم الطريق إلى المطار، ومتى تنطلق لتصل قبل الإقلاع بساعتين
    private func road() async {
        guard follow, allowed, !live.here, let u = next, let a = u.flight.start, let left, left < 36 * 3600, left > FlightNow.ahead, let p = await spot(), !live.here, next?.key == u.key else { return }
        let be = live.state(u).depart.addingTimeInterval(-FlightNow.ahead)
        let q = MKDirections.Request()
        q.source = MKMapItem(placemark: MKPlacemark(coordinate: p.coordinate))
        q.destination = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: a.lat, longitude: a.lon)))
        q.transportType = ride == .car ? .automobile : .transit
        q.arrivalDate = be
        guard let r = try? await MKDirections(request: q).calculateETA(), next?.key == u.key else { return }
        // القطار له مواعيد: وقت انطلاقه أدق من مدة الطريق
        let t = ride == .transit ? min(r.expectedDepartureDate, be.addingTimeInterval(-r.expectedTravelTime)) : be.addingTimeInterval(-r.expectedTravelTime)
        guard t > Date().addingTimeInterval(-3600) else { return }
        let m = Date(timeIntervalSince1970: (t.timeIntervalSince1970 / 300).rounded(.down) * 300)
        guard live.leave != m else { return }
        live.leave = m
        keep()
        await Island.flight(u, live)
        await Reminders.flightDay()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        let s = m.authorizationStatus
        Task { @MainActor in
            let old = self.auth
            self.auth = s
            // بعد الموافقة الأولى نطلب الدائم، فبه وحده نعرف وصولك والتطبيق مغلق
            if self.follow, old == .notDetermined, s == .authorizedWhenInUse { self.mgr?.requestAlwaysAuthorization() }
            self.arm()
            await self.road()
        }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        guard let p = l.last else { return }
        Task { @MainActor in
            self.place = p
            self.found()
            if let a = self.next?.flight.start, p.distance(from: CLLocation(latitude: a.lat, longitude: a.lon)) < 2500 { await self.arrive() }
            await self.moved()
        }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didEnterRegion r: CLRegion) {
        Task { @MainActor in if r.identifier == self.next?.flight.from { await self.arrive() } }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) { Task { @MainActor in self.found() } }

    /// تحركت والتطبيق في الخلفية: نغتنم اللحظة ونسأل، لكن ليس أكثر من مرة كل خمس دقائق
    private var asked = Date.distantPast
    private func moved() async {
        guard !front, today, asked.timeIntervalSinceNow < -300 else { return }
        let job = Overtime()
        defer { job.end() }
        await refresh()
        await road()
    }

    /// دخلت المطار: نسأل عن البوابة فورًا
    private func arrive() async {
        guard let u = next, !live.here, let left, left < 5 * 3600, left > 0 else { return }
        live.here = true
        keep()
        let job = Overtime()
        defer { job.end() }
        arm()
        let old = live.state(u)
        let r = await Board.ask(u.flight)
        if let r { await take(r) }
        let s = live.state(u), now = FlightNow(s)
        // قلها له حين يدخل، لا حين يفتح التطبيق
        await Island.flight(u, live, news: front ? nil : Live.news(old, s, u.facts) ?? (now.title(u.facts, s), now.line(u.facts, s)))
    }
}
