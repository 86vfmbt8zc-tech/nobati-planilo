import ActivityKit
import CoreLocation
import Foundation
import MapKit
import SwiftUI

/// كيف تصل إلى العمل
enum Travel: String, CaseIterable {
    case walk, car, transit

    var icon: String {
        switch self {
        case .walk: return "figure.walk"
        case .car: return "car.fill"
        case .transit: return "tram.fill"
        }
    }
    var how: String {
        switch self {
        case .walk: return tr("مشيًا", "on foot", "zu Fuß", "a piedi")
        case .car: return tr("بالسيارة", "by car", "mit dem Auto", "in auto")
        case .transit: return tr("بالنقل العام", "by bus or train", "mit Bus und Bahn", "con i mezzi")
        }
    }
}

// الطريق إلى العمل: يحسب متى تنطلق لتصل قبل النوبة بالقدر الذي تعوّدت عليه، من البيت أو من مكانك الحالي
// إذا كنت أبعد منه، ينبّهك للتحضير، ويتابعك في الطريق
@MainActor
final class Commute: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = Commute()
    private let mgr = CLLocationManager()
    private let ud = UserDefaults.standard

    @Published var auth: CLAuthorizationStatus = .notDetermined
    @Published var homeSet = false
    @Published var workSet = false
    @Published var next: Plan? = nil         // خطة الوصول إلى النوبة القادمة
    @Published var commuting = false
    @Published var onTheWay = false          // تتحرك فعلًا نحو العمل، لا مجرد خروج من البيت
    @Published var arrivedFor: Date? = nil   // بداية النوبة التي وصلت لها
    /// وسيلتك إذا كان الطريق أطول من المشي
    @Published var farTravel: Travel = .car { didSet { ud.set(farTravel.rawValue, forKey: "farTravel"); replan() } }

    /// تصل قبل بداية النوبة بهذا القدر. يتعلّمه من أوقات وصولك الفعلية
    var earlyMinutes: Int { Stays.shared.usualLead }
    /// حتى هذه المسافة نحسب المشي
    static let walkLimit: CLLocationDistance = 2500
    @Published var zoneRadius: Double = 100 { didSet { ud.set(zoneRadius, forKey: "zoneRadius"); monitorHome() } }

    private var pendingSet: String? = nil
    private var lastCheck = Date.distantPast
    private var lastKind = -1
    private var commuteStarted = Date.distantPast
    private var commuteLimit: TimeInterval = 90 * 60
    private var farthest: CLLocationDistance = 0     // أبعد وأقرب مسافة عن العمل منذ الانطلاق
    private var closest: CLLocationDistance = 0
    private var planned: CLLocation?                 // المكان الذي حُسبت منه آخر خطة
    private var setTries = 0
    private var walkCache: [String: TimeInterval] = [:]

    // armed: قبل النوبة، ينتظر خروجك من البيت أو دخولك الفندق. walking: يتابع الطريق.
    // working: أثناء النوبة وحتى خروجك، فيتجدّد المبلغ وتُسجّل ساعات حضورك
    private enum Mode { case idle, armed, walking, working }
    private var mode = Mode.idle
    private var timer: Timer?
    private var lastLoc: CLLocation?
    private var lastTick = Date.distantPast
    private var workUntil = Date.distantPast
    private var spot: Spot?                 // آخر مكان تأكد أنك فيه
    private var tracked: Interval?          // النوبة التي نسجّل حضورك فيها
    private var insideSince: Date?          // منذ متى يضعك الموقع داخل الفندق
    private var awaySince: Date?            // منذ متى يبدو أنك خرجت
    private var wifiLostAt: Date?
    private var settle: TimeInterval = 90    // بُعدك عن الفندق هذه المدة يعني أنك خرجت
    @Published var liveEarnings = true { didSet { ud.set(liveEarnings, forKey: "liveEarnings"); liveEarnings ? followShift() : stopWork() } }

    override init() {
        super.init()
        mgr.delegate = self
        mgr.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        mgr.allowsBackgroundLocationUpdates = true
        mgr.pausesLocationUpdatesAutomatically = false
        auth = mgr.authorizationStatus
        let r = ud.double(forKey: "zoneRadius")
        zoneRadius = r > 0 ? r : 100
        homeSet = ud.object(forKey: "homeLat") != nil
        workSet = ud.object(forKey: "workLat") != nil
        if ud.object(forKey: "liveEarnings") != nil { liveEarnings = ud.bool(forKey: "liveEarnings") }
        if let t = Travel(rawValue: ud.string(forKey: "farTravel") ?? "") { farTravel = t }
        monitorHome()
        Wifi.shared.onChange = { [weak self] id in
            guard let self else { return }
            if id == nil { self.wifiLostAt = Date() }
            Task { await self.check() }
        }
        Wifi.shared.start()
    }

    var configured: Bool { homeSet && workSet }
    /// أنت في الفندق الآن، حسب الشبكة أو آخر مكان تأكد
    var atWork: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-still") { return true }
        #endif
        return wifiSpot == .work || spot == .work
    }
    var home: CLLocationCoordinate2D? {
        guard ud.object(forKey: "homeLat") != nil else { return nil }
        return CLLocationCoordinate2D(latitude: ud.double(forKey: "homeLat"), longitude: ud.double(forKey: "homeLon"))
    }
    var work: CLLocationCoordinate2D? {
        guard ud.object(forKey: "workLat") != nil else { return nil }
        return CLLocationCoordinate2D(latitude: ud.double(forKey: "workLat"), longitude: ud.double(forKey: "workLon"))
    }

    func requestAlways() { mgr.requestAlwaysAuthorization() }

    // نحفظ مكانك الحالي كبيت أو شغل
    func setHere(home isHome: Bool) {
        pendingSet = isHome ? "home" : "work"
        setTries = 0
        if auth == .notDetermined { mgr.requestWhenInUseAuthorization() }
        mgr.desiredAccuracy = kCLLocationAccuracyBest
        if mode == .idle { mgr.requestLocation() }     // وإلا التحديثات شغّالة أصلا
    }

    // آخر مكان معروف لك. يتجدّد كلما انتقلت مئات الأمتار، حتى والتطبيق مغلق
    private(set) var place: CLLocation? {
        get {
            guard ud.object(forKey: "placeLat") != nil else { return nil }
            return CLLocation(coordinate: CLLocationCoordinate2D(latitude: ud.double(forKey: "placeLat"), longitude: ud.double(forKey: "placeLon")),
                              altitude: 0, horizontalAccuracy: ud.double(forKey: "placeAcc"), verticalAccuracy: -1,
                              timestamp: Date(timeIntervalSince1970: ud.double(forKey: "placeAt")))
        }
        set {
            guard let l = newValue else { ud.removeObject(forKey: "placeLat"); return }
            ud.set(l.coordinate.latitude, forKey: "placeLat")
            ud.set(l.coordinate.longitude, forKey: "placeLon")
            ud.set(l.horizontalAccuracy, forKey: "placeAcc")
            ud.set(l.timestamp.timeIntervalSince1970, forKey: "placeAt")
        }
    }

    // عند فتح التطبيق: أين أنت الآن؟
    func locateNow() {
        // طلب الموقع بلا مستمع يوقف التطبيق
        guard mgr.delegate != nil, workSet, mode == .idle, pendingSet == nil,
              auth == .authorizedAlways || auth == .authorizedWhenInUse else { return }
        mgr.desiredAccuracy = kCLLocationAccuracyHundredMeters
        mgr.requestLocation()
    }

    func monitorHome() {
        // يوقظ النظام التطبيق عند كل انتقال كبير، فيُعاد حساب وقت الانطلاق. استهلاكه للبطارية قليل
        if configured, auth == .authorizedAlways, CLLocationManager.significantLocationChangeMonitoringAvailable() {
            mgr.startMonitoringSignificantLocationChanges()
        }
        for r in mgr.monitoredRegions { mgr.stopMonitoring(for: r) }
        if let w = work {
            let r = CLCircularRegion(center: w, radius: 120, identifier: "work")
            r.notifyOnEntry = true
            r.notifyOnExit = false
            mgr.startMonitoring(for: r)
        }
        guard let h = home else { return }
        let r = CLCircularRegion(center: h, radius: max(50, zoneRadius), identifier: "home")
        r.notifyOnExit = true
        r.notifyOnEntry = true
        mgr.startMonitoring(for: r)
    }

    // MARK: مدة الطريق

    struct Trip { var seconds: TimeInterval; var by: Travel }

    private static func meters(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> CLLocationDistance {
        CLLocation(latitude: a.latitude, longitude: a.longitude).distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    // مدة الطريق من خرائط Apple. arrive: متى يجب أن تصل (للزحمة ومواعيد القطار)، وبدونه: تنطلق الآن
    func trip(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D, arrive: Date?, moving: Bool = false) async -> Trip {
        let d = Commute.meters(a, b)
        let by: Travel = d > Commute.walkLimit ? farTravel : (moving ? .car : .walk)
        let key = String(format: "%.4f,%.4f,%.4f,%.4f", a.latitude, a.longitude, b.latitude, b.longitude)
        if by == .walk, let t = walkCache[key] { return Trip(seconds: t, by: .walk) }

        func ask(_ type: MKDirectionsTransportType) async -> MKDirections.ETAResponse? {
            let req = MKDirections.Request()
            req.source = MKMapItem(placemark: MKPlacemark(coordinate: a))
            req.destination = MKMapItem(placemark: MKPlacemark(coordinate: b))
            req.transportType = type
            if let t = arrive, t > Date() { req.arrivalDate = t } else { req.departureDate = Date() }
            return try? await MKDirections(request: req).calculateETA()
        }

        switch by {
        case .walk:
            if let r = await ask(.walking) {
                if arrive != nil { walkCache[key] = r.expectedTravelTime }
                return Trip(seconds: r.expectedTravelTime, by: .walk)
            }
            return Trip(seconds: d * 1.25 / 1.15, by: .walk)
        case .transit:
            if let t = arrive, t > Date(), let r = await ask(.transit) {
                // القطار له مواعيد: قد يلزمك الانطلاق أبكر من مدة الطريق نفسها
                let wait = t.timeIntervalSince(r.expectedDepartureDate)
                return Trip(seconds: wait > r.expectedTravelTime && wait < r.expectedTravelTime + 3 * 3600 ? wait : r.expectedTravelTime, by: .transit)
            }
            // لا مواعيد في هذه المنطقة: مدة السيارة أقرب تقدير
            let secs = await ask(.automobile)?.expectedTravelTime ?? d * 1.35 / 16
            return Trip(seconds: secs, by: arrive == nil ? .transit : .car)
        case .car:
            let secs = await ask(.automobile)?.expectedTravelTime ?? d * 1.35 / 16
            return Trip(seconds: secs, by: .car)
        }
    }

    // MARK: كم يبعد العمل الآن؟ الوسائل الثلاث جنبًا إلى جنب

    struct Route: Identifiable {
        var by: Travel
        var seconds: TimeInterval?      // nil: لا طريق بهذه الوسيلة
        var arrival: Date?              // إذا انطلقت الآن
        var id: String { by.rawValue }
    }
    struct Routes {
        var from: CLLocation
        var at: Date
        var meters: CLLocationDistance
        var list: [Route]
    }
    @Published private(set) var routes: Routes?
    private var askingRoutes = false
    private var waitingLoc: CLLocation?      // وصل مكان أحدث ونحن نحسب

    /// الوسيلة التي يُحسب بها تنبيه الانطلاق من هنا
    var chosen: Travel {
        guard let r = routes, let w = work, Commute.meters(r.from.coordinate, w) > Commute.walkLimit else { return .walk }
        return farTravel
    }

    func refreshRoutes(from loc: CLLocation) async {
        guard let w = work, loc.horizontalAccuracy <= 3000 else { return }
        let straight = Commute.meters(loc.coordinate, w)
        // أنت في العمل: لا طريق نعرضه
        if straight < max(150, min(loc.horizontalAccuracy, 250)) { routes = nil; return }
        // على الطريق السريع يتغيّر المكان كل ثانية: نعيد الحساب كلما قطعت جزءًا محسوسًا من الطريق
        if let r = routes {
            let age = Date().timeIntervalSince(r.at)
            if age < 15 || (age < 110 && loc.distance(from: r.from) < max(150, straight * 0.02)) { return }
        }
        guard !askingRoutes else { waitingLoc = loc; return }
        askingRoutes = true
        defer {
            askingRoutes = false
            if let l = waitingLoc { waitingLoc = nil; Task { await refreshRoutes(from: l) } }
        }

        func ask(_ type: MKDirectionsTransportType) async -> (seconds: TimeInterval, meters: CLLocationDistance, arrival: Date)? {
            let req = MKDirections.Request()
            req.source = MKMapItem(placemark: MKPlacemark(coordinate: loc.coordinate))
            req.destination = MKMapItem(placemark: MKPlacemark(coordinate: w))
            req.transportType = type
            req.departureDate = Date()
            guard let r = try? await MKDirections(request: req).calculateETA(), r.expectedTravelTime > 0 else { return nil }
            return (r.expectedTravelTime, r.distance, r.expectedArrivalDate)
        }
        async let a = ask(.walking)
        async let b = ask(.automobile)
        async let c = ask(.transit)
        let (walk, car, transit) = await (a, b, c)
        // بلا إنترنت: نترك آخر حساب إن وُجد
        guard walk != nil || car != nil || transit != nil else { return }
        let road = straight > Commute.walkLimit ? car?.meters ?? walk?.meters : walk?.meters ?? car?.meters
        routes = Routes(from: loc, at: Date(), meters: max(road ?? 0, straight), list: [
            Route(by: .walk, seconds: walk?.seconds, arrival: walk?.arrival),
            Route(by: .car, seconds: car?.seconds, arrival: car?.arrival),
            Route(by: .transit, seconds: transit?.seconds, arrival: transit?.arrival)
        ])
    }

    // متوسط تأخرك الفعلي عن وقت الخروج (يتعلّم من عاداتك)
    var avgLagMinutes: Double {
        let l = ud.array(forKey: "lagList") as? [Double] ?? []
        guard !l.isEmpty else { return 0 }
        return max(0, min(10, l.reduce(0, +) / Double(l.count)))
    }

    struct Plan {
        var start: Date          // بداية النوبة
        var arrive: Date         // قبلها بالقدر المعتاد
        var leave: Date
        var prep: Date
        var prepMinutes: Int
        var seconds: TimeInterval
        var by: Travel
        var fromHome: Bool
        var sky: Sky?            // ثلج أو مطر وقت الطريق، ومدته محسوبة معه
        var minutes: Int { max(1, Int((seconds / 60).rounded(.up))) }
    }

    // مكانك الحالي إذا كنت خارج منطقة البيت، وللنوبة القادمة فقط
    private func away(for start: Date) -> CLLocationCoordinate2D? {
        guard let h = home, let w = work, let l = place, start == Store.shared.nextStart?.start,
              start.timeIntervalSinceNow < 24 * 3600,
              auth == .authorizedAlways || Date().timeIntervalSince(l.timestamp) < 2 * 3600 else { return nil }
        let out = Commute.meters(l.coordinate, h) > max(300, zoneRadius) + min(max(0, l.horizontalAccuracy), 1000)
        return out && Commute.meters(l.coordinate, w) < 800_000 ? l.coordinate : nil
    }

    // خطة نوبة: متى أنبّهك للتحضير ومتى تنطلق
    func plan(for start: Date) async -> Plan? {
        #if DEBUG
        if Store.sample { return Plan(start: start, arrive: start.addingTimeInterval(-600), leave: start.addingTimeInterval(-1080), prep: start.addingTimeInterval(-1500), prepMinutes: 7, seconds: 480, by: .walk, fromHome: true, sky: nil) }
        #endif
        guard let h = home, let w = work else { return nil }
        let arrive = start.addingTimeInterval(-Double(earlyMinutes) * 60)
        var t = await trip(from: h, to: w, arrive: arrive)
        var fromHome = true
        // المكان الحالي يقدّم وقت الانطلاق ولا يؤخّره أبدًا: موقع قديم أو ضعيف لا يجعلك تتأخر
        if let here = away(for: start) {
            let far = await trip(from: here, to: w, arrive: arrive)
            if far.seconds > t.seconds + 60 { t = far; fromHome = false }
        }
        let sky = Weather.sky(at: arrive.addingTimeInterval(-t.seconds))
        t.seconds *= sky?.slower(t.by) ?? 1
        let leave = arrive.addingTimeInterval(-t.seconds)
        let prepMin = fromHome ? 5 + Int(avgLagMinutes.rounded()) : 15
        return Plan(start: start, arrive: arrive, leave: leave, prep: leave.addingTimeInterval(-Double(prepMin) * 60),
                    prepMinutes: prepMin, seconds: t.seconds, by: t.by, fromHome: fromHome, sky: sky)
    }

    func refreshNextLeave() async {
        guard configured, let n = Store.shared.nextStart else { next = nil; return }
        next = await plan(for: n.start)
    }

    private func replan() {
        guard configured else { return }
        Task { await Store.shared.schedule() }
    }

    // MARK: التنقّل

    // انتقلت إلى مكان آخر: نعيد حساب وقت الانطلاق، ونتابعك إذا حان وقته
    func moved(_ loc: CLLocation) async {
        let before = place
        remember(loc)
        Store.shared.ensureDays()
        guard configured, let w = work, loc.horizontalAccuracy <= 3000, let n = Store.shared.nextStart,
              n.start.timeIntervalSinceNow < 24 * 3600 else { return }
        if let p = planned, loc.distance(from: p) < max(400, min(loc.horizontalAccuracy, 1500)) { return }
        planned = loc
        let bg = UIApplication.shared.beginBackgroundTask(withName: "miqat.plan")
        defer { UIApplication.shared.endBackgroundTask(bg) }
        await refreshNextLeave()
        if mode != .walking, let p = next, !p.fromHome, Date() >= p.leave.addingTimeInterval(-20 * 60) {
            let d = Commute.meters(loc.coordinate, w)
            begin(from: max(d, before.map { Commute.meters($0.coordinate, w) } ?? d), limit: min(4 * 3600, p.seconds * 2 + 1800))
            progress(d)
        }
        await Store.shared.schedule(fresh: true)
    }

    private func remember(_ loc: CLLocation) {
        if let p = place, loc.distance(from: p) < 100, loc.timestamp.timeIntervalSince(p.timestamp) < 60 { return }
        place = loc
    }

    private func begin(from distance: CLLocationDistance, limit: TimeInterval) {
        commuteStarted = Date()
        commuteLimit = limit
        farthest = distance
        closest = distance
        onTheWay = false
        arrivedFor = nil
        lastKind = -1
        lastCheck = .distantPast
        lastLoc = nil
        run(.walking)
        Task { await Store.shared.askToOpenIfNoIsland() }
    }

    // هل تقترب من العمل فعلًا؟ يرجع true إذا تغيّر الجواب
    @discardableResult
    private func progress(_ d: CLLocationDistance) -> Bool {
        farthest = max(farthest, d)
        closest = min(closest, d)
        if onTheWay, d > closest + max(300, farthest * 0.1) {      // رجعت في الاتجاه الآخر
            farthest = d
            closest = d
            onTheWay = false
            return true
        }
        if !onTheWay, farthest - d > min(max(80, farthest * 0.1), 1500) {
            onTheWay = true
            return true
        }
        return false
    }

    private func cameHome() async {
        guard let h = home else { return }
        place = CLLocation(coordinate: h, altitude: 0, horizontalAccuracy: 30, verticalAccuracy: -1, timestamp: Date())
        planned = nil
        arrivedFor = nil
        spot = .home
        awaySince = nil
        if mode == .walking { onTheWay = false; run(.idle); followShift() }
        let bg = UIApplication.shared.beginBackgroundTask(withName: "miqat.home")
        defer { UIApplication.shared.endBackgroundTask(bg) }
        Store.shared.ensureDays()
        await Store.shared.schedule()
    }

    // MARK: الدوائر: خروج من البيت، دخول للشغل
    nonisolated func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        guard region.identifier == "home" else { return }
        Task { @MainActor in self.userLeftHome() }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        let isWork = region.identifier == "work"
        Task { @MainActor in if isWork { self.nearWork() } else { await self.cameHome() } }
    }

    func userLeftHome() {
        Store.shared.ensureDays()
        Store.shared.stopRungAlarm()
        spot = nil
        awaySince = nil
        guard configured, mode != .walking, let n = Store.shared.nextShift,
              n.start.timeIntervalSinceNow < 2 * 3600 else { return }
        if n.start <= Date() { followShift(); return }
        if let p = next, p.fromHome, p.start == n.start {
            let l = p.leave
            var arr = ud.array(forKey: "lagList") as? [Double] ?? []
            arr.append(max(-10, min(20, Date().timeIntervalSince(l) / 60)))
            ud.set(Array(arr.suffix(20)), forKey: "lagList")
        }
        begin(from: home.flatMap { h in work.map { Commute.meters(h, $0) } } ?? 0, limit: 90 * 60)
    }

    private func run(_ m: Mode) {
        mode = m
        commuting = m == .walking
        timer?.invalidate()
        timer = nil
        insideSince = nil
        awaySince = nil
        guard m != .idle else { tracked = nil; mgr.stopUpdatingLocation(); return }
        // من iOS 16.4: فلتر المسافة أو دقة أضعف من ١٠٠ متر يخلّيو النظام يجمّد التطبيق في الخلفية
        mgr.distanceFilter = kCLDistanceFilterNone
        mgr.desiredAccuracy = m == .working ? kCLLocationAccuracyHundredMeters : kCLLocationAccuracyNearestTenMeters
        mgr.startUpdatingLocation()
        let t = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        Store.shared.waitForDue()
    }

    // قبل النوبة بساعة أو أثناءها: نبقى مستيقظين حتى تنتهي وتخرج
    func followShift(within minutes: Double = 60) {
        Store.shared.ensureDays()
        // تعمل بعد وقتك: نبقى معك حتى تخرج
        if liveEarnings, auth == .authorizedAlways, mode == .idle || mode == .armed, let o = Overtime.shared.running {
            spot = .work
            track(o)
            Task { await check(); await tick() }
            return
        }
        guard liveEarnings, mode == .idle, auth == .authorizedAlways,
              let n = Store.shared.nextShift, n.start.timeIntervalSinceNow < minutes * 60 else { return }
        if n.start > Date(), arrivedFor != n.start { run(.armed) } else { track(n) }
        Task { await check(); await tick() }
    }

    private func track(_ shift: Interval) {
        workUntil = shift.planned
        run(.working)
        tracked = shift
    }

    /// أوقفت منبّه الاستيقاظ: من الآن نراقب خروجك من البيت
    func awake() async {
        followShift(within: 150)
        await Store.shared.refresh()
    }

    private func stopWork() { if mode == .working || mode == .armed { run(.idle) } }

    private func endWalk() {
        run(.idle)
        if onTheWay { onTheWay = false; replan() }
        followShift()
        Store.shared.startActivityIfNeeded(force: false, skipAlert: true)
    }

    // MARK: هل أنت داخل الفندق فعلًا؟ شبكة الويفي تقرر، والموقع يؤكد

    /// بُعدك عن المكان حسب آخر موقع حديث، ودقة ذلك الموقع
    private func gps(_ s: Spot) -> (meters: CLLocationDistance, accuracy: CLLocationDistance)? {
        guard let l = lastLoc, Date().timeIntervalSince(l.timestamp) < 180, let c = s == .home ? home : work else { return nil }
        return (Commute.meters(l.coordinate, c), max(0, l.horizontalAccuracy))
    }

    /// المكان الذي تدل عليه الشبكة المتصل بها الآن، إذا لم يكذّبه الموقع
    private var wifiSpot: Spot? {
        let id = Wifi.shared.current
        let h = Spot.home.match(id), w = Spot.work.match(id)
        if h != .none, w != .none {                       // شبكة واحدة في المكانين: الأقرب بالموقع
            guard let a = gps(.home), let b = gps(.work) else { return nil }
            return a.meters < b.meters ? .home : .work
        }
        for (s, m) in [(Spot.work, w), (Spot.home, h)] where m != .none {
            let g = gps(s)
            // بصمة أكيدة تكفي ما لم يقل الموقع إنك بعيد. البصمة الشائعة تحتاج موقعًا يؤكدها
            if m == .strong { return g.map { $0.meters > 120 + min($0.accuracy, 150) } ?? false ? nil : s }
            return g.map { $0.meters <= 150 + min($0.accuracy, 100) } ?? false ? s : nil
        }
        return nil
    }

    // تصل ولا يتصل هاتفك بالويفي: الموقع وحده يحتاج أن يضعك فوق الفندق تمامًا، ولمدة
    private var gpsInsideWork: Bool {
        guard let g = gps(.work) else { return false }
        if g.meters > 45 { insideSince = nil }
        guard g.accuracy <= 30, g.meters <= 25 else { return false }
        let since = insideSince ?? Date()
        insideSince = since
        return Date().timeIntervalSince(since) >= (Spot.work.networks.isEmpty ? 30 : 120)
    }

    private var leftHome: Bool {
        guard wifiSpot != .home else { spot = .home; awaySince = nil; return false }
        let g = gps(.home)
        let cut = spot == .home                          // كنت على شبكة البيت وانقطعت
        let out = g.map { $0.meters > (cut ? 25 : max(zoneRadius, $0.accuracy * 1.5)) } ?? false
        let still = g.map { $0.accuracy <= 20 && $0.meters < 15 } ?? false
        guard out || (cut && !still) else { awaySince = nil; return false }
        let since = awaySince ?? (cut ? wifiLostAt : nil) ?? Date()
        awaySince = since
        return Date().timeIntervalSince(since) >= (cut ? 15 : 40)
    }

    // يتعلّم الشبكات وحده: متصل بالويفي والموقع يضعك في المكان نفسه
    private func learnWifi() {
        guard configured, let id = Wifi.shared.current, let h = gps(.home), let w = gps(.work), min(h.accuracy, w.accuracy) <= 50 else { return }
        let onShift = Store.shared.nextShift.map { $0.start.timeIntervalSinceNow < 0 } ?? false
        let found: Spot? = onShift && w.meters <= 60 && w.meters < h.meters ? .work
            : !onShift && h.meters <= 45 && h.meters < w.meters ? .home : nil
        // قد تكون الشبكة نفسها في السكن والفندق، فتُحفظ للمكانين ويفصل بينهما الموقع
        guard let spot = found, spot.match(id) == .none else { return }
        spot.learn(id)
        objectWillChange.send()
    }

    /// يُستدعى كلما تغيّر الويفي أو الموقع
    private func check() async {
        guard configured else { return }
        learnWifi()
        switch mode {
        case .idle:
            if wifiSpot == .work { await arrived() } else if let s = wifiSpot { spot = s }
        case .armed:
            if wifiSpot == .work || gpsInsideWork { await arrived() } else if leftHome { userLeftHome() }
        case .walking:
            if wifiSpot == .work || gpsInsideWork {
                await arrived()
            } else if wifiSpot == .home, !onTheWay, Date().timeIntervalSince(commuteStarted) > 30 {
                await cameHome()
            }
        case .working:
            await trackStay()
        }
    }

    // قرب الفندق فقط: نستعد لدخولك ولا نعلن شيئًا
    private func nearWork() {
        followShift(within: 120)
        Task { await check() }
    }

    func arrived() async {
        Store.shared.ensureDays()
        guard let n = Store.shared.nextStart, n.start.timeIntervalSinceNow < 2 * 3600 else {
            if mode == .walking { onTheWay = false; run(.idle) }
            followShift()
            return
        }
        guard arrivedFor != n.start else { return }
        Store.shared.stopRungAlarm()
        // لم تخرج بعد النوبة السابقة، أو سجّلنا دخولك قبل أن يعيد النظام تشغيل التطبيق
        let known = spot == .work || Stays.shared.stay(for: n)?.came != nil
        onTheWay = false
        arrivedFor = n.start
        spot = .work
        Stays.shared.came(Date(), for: n)
        if liveEarnings { track(n) } else { run(.idle) }
        replan()
        if !known { await Store.shared.announce(tr("وصلت إلى العمل", "You're at work", "Du bist in der Arbeit", "Sei arrivato al lavoro"), kind: 4) }
    }

    // أثناء النوبة وبعدها: متى خرجت فعلًا؟
    private func trackStay() async {
        guard let s = tracked else { return }
        let now = Date(), at = wifiSpot, g = gps(.work)
        let near = g.map { $0.meters <= 60 } ?? false
        let far = g.map { $0.meters > 90 + min($0.accuracy, 100) } ?? false
        if at == .work || (near && at == nil) {
            spot = .work
            awaySince = nil
            // لم نلاحظ دخولك لكنك هنا والنوبة في بدايتها
            if now < s.start.addingTimeInterval(300) { Stays.shared.came(min(now, s.start), for: s) }
            if Stays.shared.stay(for: s)?.left != nil { Stays.shared.left(nil, for: s) }
            Overtime.shared.here()
        } else if at != .home, !far {
            // موقع ضعيف بلا ويفي: لا دليل على الخروج، فأنت ما زلت هناك
            awaySince = nil
            if spot == .work { Overtime.shared.here() }
        } else {
            let lost = wifiLostAt.flatMap { now.timeIntervalSince($0) < 900 ? $0 : nil }
            let since = awaySince ?? lost ?? Overtime.shared.lastSeen(s) ?? now
            awaySince = since
            // بعد وقتك: دقيقتان في الخارج ليستا خروجًا. شبكة البيت وحدها تكفي
            let over = now >= s.planned
            guard now.timeIntervalSince(since) >= (over && at != .home ? settle * 4 : settle), spot == .work else { return }
            Stays.shared.left(since, for: s)
            spot = at
            guard over else { return }
            tracked = nil                      // مرة واحدة. والموقع يبقى شغّالًا حتى يظهر السؤال، فلا ينام التطبيق قبله
            await Overtime.shared.left(since, s)
            run(.idle)
            followShift()
        }
    }

    private func tick() async {
        guard Date().timeIntervalSince(lastTick) > 10 else { return }
        lastTick = Date()
        switch mode {
        case .idle: break
        case .armed:
            guard let n = Store.shared.nextStart, n.start.timeIntervalSinceNow < 3 * 3600 else { run(.idle); followShift(); return }
            if Store.shared.nextShift != n { run(.idle); followShift() } else { await check() }
        case .walking:
            // النوبة بدأت أو الطريق طال: نرجع للنوبة حتى لو الموقع ما تحرّكش
            guard let n = Store.shared.nextShift, n.start > Date(),
                  Date().timeIntervalSince(commuteStarted) < commuteLimit else { endWalk(); return }
            await check()
            if mode == .walking, let l = lastLoc { await follow(l, shift: n) }
        case .working:
            await Store.shared.heartbeat()
            await trackStay()
            guard mode == .working else { return }
            let left = workUntil.timeIntervalSinceNow
            // حول النهاية بدقة، وبعدها بساعة ونصف كما أثناء النوبة
            mgr.desiredAccuracy = left < 600 && left > -90 * 60 ? kCLLocationAccuracyNearestTenMeters : kCLLocationAccuracyHundredMeters
            if Overtime.shared.running != nil { return }        // حتى تخرج، أو يبلغ الحد فيُغلق وحده
            // انتهت النوبة وأنت ما زلت في الفندق: ننتظر خروجك لنسألك عنه. وإن خرجت قبلها فساعة ونصف، أو حتى تقترب النوبة التالية
            let inside = spot == .work && tracked.map { Stays.shared.stay(for: $0)?.left == nil } ?? false
            let soon = left < 0 && (Store.shared.nextShift?.start.timeIntervalSinceNow ?? .infinity) < 45 * 60
            if left < -(inside ? Overtime.most : 90 * 60) || soon { run(.idle); followShift() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last, loc.horizontalAccuracy >= 0 else { return }
        Task { @MainActor in await self.handle(loc) }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.auth = manager.authorizationStatus
            if self.auth == .authorizedWhenInUse { manager.requestAlwaysAuthorization() }
            self.monitorHome()
            self.followShift()
        }
    }

    private func handle(_ loc: CLLocation) async {
        // موقع ضعيف لا يصلح عنوانًا للبيت أو العمل: نطلبه مرة أخرى
        if pendingSet != nil, mode == .idle, loc.horizontalAccuracy > 150, setTries < 4 {
            setTries += 1
            mgr.requestLocation()
            return
        }
        if let p = pendingSet, mode == .idle || loc.horizontalAccuracy <= 65 {
            pendingSet = nil
            let saving: Spot = p == "home" ? .home : .work
            // انتقلت إلى عنوان جديد: الشبكات القديمة لم تعد صالحة
            if let old = saving == .home ? home : work, Commute.meters(old, loc.coordinate) > 200 { saving.networks = [] }
            if let id = Wifi.shared.current { saving.learn(id) }
            walkCache = [:]
            planned = nil
            place = loc
            if p == "home" {
                ud.set(loc.coordinate.latitude, forKey: "homeLat"); ud.set(loc.coordinate.longitude, forKey: "homeLon")
                homeSet = true
            } else {
                ud.set(loc.coordinate.latitude, forKey: "workLat"); ud.set(loc.coordinate.longitude, forKey: "workLon")
                workSet = true
            }
            monitorHome()
            if mode == .working { mgr.desiredAccuracy = kCLLocationAccuracyHundredMeters }
            await Store.shared.schedule()
            return
        }
        lastLoc = loc
        if UIApplication.shared.applicationState == .active { Task { await refreshRoutes(from: loc) } }
        if mode == .walking {
            remember(loc)
        } else if abs(loc.timestamp.timeIntervalSinceNow) < 300 {
            await moved(loc)
        }
        await check()
        await tick()
    }

    private func follow(_ loc: CLLocation, shift: Interval) async {
        guard let w = work else { return }
        let dist = loc.distance(from: CLLocation(latitude: w.latitude, longitude: w.longitude))
        let turned = progress(dist)
        if turned { lastCheck = .distantPast; lastKind = -1; planned = nil }
        let far = dist > Commute.walkLimit
        mgr.desiredAccuracy = dist > 5000 ? kCLLocationAccuracyHundredMeters : kCLLocationAccuracyNearestTenMeters
        guard Date().timeIntervalSince(lastCheck) > (far ? 90 : 45) else { return }
        lastCheck = Date()
        let t = await trip(from: loc.coordinate, to: w, arrive: nil, moving: loc.speed > 4)
        guard mode == .walking else { return }                             // وصل وإحنا نحسبو
        let margin = shift.start.timeIntervalSince(Date()) - t.seconds     // موجب = تصل قبل البداية
        let mins = Int(abs(margin) / 60)
        var kind = margin < 0 ? 1 : (margin < 180 ? 3 : 2)
        let text: String
        if t.by == .transit, onTheWay {
            // من داخل القطار لا نعرف موعد الوصول بدقة، فلا نخيفك بتأخير غير مؤكد
            kind = 2
            let left = number(max(1, Int((dist / 1000).rounded())))
            text = tr("في الطريق إلى العمل، بقي \(left) كم", "On the way to work, \(left) km to go",
                      "Unterwegs zur Arbeit, noch \(left) km", "In viaggio verso il lavoro, mancano \(left) km")
        } else if kind == 1 {
            let late = minutesText(max(1, mins))
            text = tr("أسرع، ستتأخر \(late)", "Hurry, you'll be \(late) late", "Beeil dich, du kommst \(late) zu spät", "Sbrigati, farai \(late) di ritardo")
        } else if kind == 3 {
            text = tr("أسرع، الوقت ضيّق", "Hurry, time is tight", "Beeil dich, die Zeit ist knapp", "Sbrigati, il tempo stringe")
        } else if !onTheWay {
            let leave = shift.start.addingTimeInterval(-Double(earlyMinutes) * 60 - t.seconds)
            let at = ltr(clockText(leave))
            text = leave > Date() ? tr("انطلق إلى العمل في \(at)", "Set off for work at \(at)", "Um \(at) zur Arbeit aufbrechen", "Parti per il lavoro alle \(at)")
                                  : tr("انطلق إلى العمل الآن", "Set off for work now", "Jetzt zur Arbeit aufbrechen", "Parti ora per il lavoro")
        } else {
            let early = minutesText(mins)
            text = tr("تمام، تصل قبل النوبة بـ \(early)", "On time, you'll be \(early) early", "Alles gut, du bist \(early) vor Beginn da", "Perfetto, arrivi \(early) prima del turno")
        }
        // «انطلق الآن» له تنبيهه الخاص، فلا نكرّره هنا قبل أن تتحرك نحو العمل
        await Store.shared.commuteStatus(text, kind: kind, shift: shift, alert: kind != lastKind && (kind == 1 || (kind == 3 && onTheWay)))
        lastKind = kind
        // تبدّل الاتجاه أو المكان: التنبيهات تتبع مكانك الجديد
        if planned == nil || (!onTheWay && loc.distance(from: planned!) > 400) {
            planned = loc
            place = loc
            await Store.shared.schedule()
        }
    }

    #if DEBUG
    // تجربة «بعيد عن البيت»: نحاكي التنقل بين أماكن حقيقية ونكتب الخطة كل مرة في سجل
    func demoAway() async {
        ud.set(46.6180, forKey: "homeLat"); ud.set(10.5900, forKey: "homeLon"); homeSet = true
        ud.set(46.6216, forKey: "workLat"); ud.set(10.5900, forKey: "workLon"); workSet = true
        mgr.delegate = nil                       // موقع المحاكي لا يتدخل: الأماكن نرسلها بأيدينا
        place = nil; planned = nil; arrivedFor = nil; onTheWay = false
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = rome.timeZone; f.dateFormat = "HH:mm:ss"
        var out = ""
        let store = Store.shared
        func log(_ name: String) async {
            let alerts = await store.reminders().filter { $0.start == store.nextStart?.start }
            let p = next
            out += "\(name) | now \(f.string(from: Date())) start \(p.map { f.string(from: $0.start) } ?? "-") arrive \(p.map { f.string(from: $0.arrive) } ?? "-") leave \(p.map { f.string(from: $0.leave) } ?? "-") min \(p?.minutes ?? -1) by \(p?.by.rawValue ?? "-") home \(p?.fromHome ?? true) onTheWay \(onTheWay) mode \(mode) arrived \(arrivedFor != nil)\n"
            for r in alerts { out += "    \(f.string(from: r.date)) \(r.title)\n" }
            if let l = lastLoc {
                while askingRoutes || waitingLoc != nil { try? await Task.sleep(nanoseconds: 200_000_000) }
                routes = nil
                await refreshRoutes(from: l)
            }
            if let r = routes {
                out += "    routes \(Int(r.meters)) m, chosen \(chosen.rawValue): " + r.list.map { "\($0.by.rawValue) \($0.seconds.map { String(Int($0 / 60)) } ?? "-") min arr \($0.arrival.map { f.string(from: $0) } ?? "-")" }.joined(separator: " | ") + "\n"
            } else { out += "    routes none\n" }
            if let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                try? out.write(to: d.appendingPathComponent("away.log"), atomically: true, encoding: .utf8)
            }
        }
        func go(_ lat: Double, _ lon: Double) async {
            lastTick = .distantPast
            await handle(CLLocation(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon), altitude: 0,
                                    horizontalAccuracy: 60, verticalAccuracy: -1, timestamp: Date()))
        }
        func shift(in minutes: Double) {
            let s = Date(timeIntervalSince1970: (Date().addingTimeInterval(minutes * 60).timeIntervalSince1970 / 300).rounded() * 300)
            store.setDemo(start: s, hours: 4)
            planned = nil
        }
        shift(in: 180)
        await go(46.6181, 10.5901); await log("home, 3h before")
        await go(46.4983, 11.3548); await log("Bolzano, 3h before")
        farTravel = .transit; planned = nil
        await go(46.4984, 11.3549); await log("Bolzano by transit, 3h before")
        farTravel = .car; planned = nil
        await go(46.6713, 11.1594); await log("Merano, 3h before")
        await cameHome(); await log("back home, 3h before")
        shift(in: 60)
        await go(46.4983, 11.3548); await log("Bolzano, 1h before (too late)")
        await go(46.6713, 11.1594); await log("Merano, 1h before (driving to work)")
        await go(46.6200, 10.7000); await log("near Laces, 1h before (driving to work)")
        run(.idle); onTheWay = false
        shift(in: 20)
        await cameHome()
        lastLoc = CLLocation(latitude: 46.6180, longitude: 10.5900)
        await log("home, 20m before")
        userLeftHome(); _ = progress(260); await log("left home on foot, 140 m closer")
        await arrived()
        lastLoc = CLLocation(latitude: 46.6216, longitude: 10.5900)
        await log("arrived at work")
        run(.idle)
        await demoWifi(shift: shift, go: go, log: log)
        // الحالة التي تُصوَّر
        Weather.load(sample: 73, degrees: -3)
        shift(in: 150)
        await go(46.4983, 11.3548); await log("Bolzano, 2h30 before (screenshot)")
    }

    // الويفي يقرر الخروج والوصول: قرب الفندق وحده لا يكفي
    private func demoWifi(shift: (Double) -> Void, go: (Double, Double) async -> Void, log: (String) async -> Void) async {
        let homeNet = WifiID(router6: ["aa"], router4: ["192.168.1.1"], subnet: "192.168.1.0")
        let workNet = WifiID(router6: ["bb"], router4: ["192.168.1.1"], subnet: "192.168.1.0")
        Spot.home.networks = [homeNet]
        Spot.work.networks = [workNet]
        shift(40)
        arrivedFor = nil; spot = nil; place = nil; onTheWay = false
        await go(46.6180, 10.5900)
        Wifi.shared.fake(homeNet)
        followShift()
        await check(); await log("WIFI home, connected")
        Wifi.shared.fake(nil)
        try? await Task.sleep(nanoseconds: 17_000_000_000)
        await go(46.6184, 10.5900); await log("WIFI home cut 17 s ago")
        await go(46.62115, 10.5900); await log("WIFI 50 m from the hotel, not connected")
        Wifi.shared.fake(workNet)
        await check(); await log("WIFI hotel, connected")
        // نهاية النوبة: ينقطع ويفي الفندق وتبتعد
        settle = 3
        shift(200)                                   // النوبة التالية بعيدة، كما بين الصباح والمساء
        let end = Date().addingTimeInterval(-60)
        let done = Interval(start: end.addingTimeInterval(-4 * 3600), end: end, text: "")
        Stays.shared.came(done.start.addingTimeInterval(-480), for: done)
        track(done)
        await check()
        Wifi.shared.fake(nil)
        await go(46.6190, 10.5900)
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        await check()
        let s = Stays.shared.stay(for: done)
        await log("WIFI left the hotel, recorded \(s?.left != nil) hours \(s?.hours ?? -1)")
        settle = 90
        run(.idle)
    }

    // وقتك الحقيقي: كل حالة وحدها مع نتيجتها المتوقعة. الويفي والأماكن بأيدينا، والساعة حقيقية
    func demoEnds() async {
        ud.set(46.6180, forKey: "homeLat"); ud.set(10.5900, forKey: "homeLon"); homeSet = true
        ud.set(46.6216, forKey: "workLat"); ud.set(10.5900, forKey: "workLon"); workSet = true
        mgr.delegate = nil
        auth = .authorizedAlways
        let homeNet = WifiID(router6: ["aa"], router4: ["192.168.1.1"], subnet: "192.168.1.0")
        let workNet = WifiID(router6: ["bb"], router4: ["192.168.1.1"], subnet: "192.168.1.0")
        Spot.home.networks = [homeNet]; Spot.work.networks = [workNet]
        settle = 0.4
        let store = Store.shared, o = Overtime.shared
        var out = ""
        func expect(_ name: String, _ ok: Bool, _ more: String = "") {
            out += (ok ? "OK   " : "BAD  ") + name + (more.isEmpty ? "" : "  | " + more) + "\n"
            if let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first { try? out.write(to: d.appendingPathComponent("away.log"), atomically: true, encoding: .utf8) }
        }
        func hm(_ d: Date) -> String { let c = rome.dateComponents([.hour, .minute], from: d); return String(format: "%02d:%02d", c.hour!, c.minute!) }
        func minute(_ m: Double) -> Date { Date(timeIntervalSinceReferenceDate: (Date().timeIntervalSinceReferenceDate / 60).rounded(.down) * 60 + m * 60) }
        func day(_ s: Date, _ e: Date) -> DayPlan { DayPlan(remote: RemoteDay(date: dayKey(s), off: false, times: [[hm(s), hm(e)]], guestsMorning: nil, guestsEvening: nil))! }
        func at(_ lat: Double) { lastLoc = CLLocation(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: 10.5900), altitude: 0, horizontalAccuracy: 20, verticalAccuracy: -1, timestamp: Date()) }
        func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
        /// نوبة انتهت قبل دقائق وأنت في الفندق
        func scene(ended: Double, next: Double? = nil) async -> Interval {
            run(.idle)
            (spot, arrivedFor, awaySince, wifiLostAt) = (nil, nil, nil, nil)
            for e in Ends.all { Ends.drop(e.start) }
            let e = minute(-ended), s = e.addingTimeInterval(-5 * 3600)
            store.days = [day(s, e)] + (next.map { [day(minute($0), minute($0 + 120))] } ?? [])
            Changes.shared.compare(store.days)
            let iv = store.days[0].intervals[0]
            at(46.6216); Wifi.shared.fake(workNet)
            track(iv)
            await check()
            return iv
        }
        func leave() async { at(46.6190); Wifi.shared.fake(nil); await wait(2.2); at(46.6185); await check(); await wait(0.3) }
        func now(_ iv: Interval) -> Interval? { o.shift(iv.start) }

        var iv = await scene(ended: 33)
        expect("in the hotel after the end: the button is offered", o.mayStay(iv) && atWork)
        await leave()
        let asked = o.late
        expect("left 33 min late: asked", asked?.due == iv.end && asked.map { abs($0.end.timeIntervalSinceNow) < 420 } == true, asked.map { $0.title + " " + $0.line } ?? "nothing")
        expect("hours unchanged before the answer", now(iv)?.hours == 5)
        let known = Changes.shared.all.count
        await o.answer(.yes, iv.start)
        let r = now(iv)
        expect("yes: hours follow", r?.due == iv.end && r?.end == asked?.end && (r?.hours ?? 0) > 5.4 && o.late == nil, "\(r?.hours ?? 0) \(r?.text ?? "") planned \(r?.plannedText ?? "")")
        expect("saved on the phone", Ends.unpack(ud.data(forKey: Ends.key)) == Ends.all && Ends.all.count == 1)
        Changes.shared.compare(store.days)
        expect("not a hotel change", Changes.shared.all.count == known)
        if let r {
            let same = day(r.start, r.end).intervals[0]
            expect("hotel catches up with my end", same.due == nil && same.end == r.end, same.text)
            let moved = day(r.start.addingTimeInterval(900), iv.end).intervals[0]
            expect("hotel moves the start 15 min", moved.end == r.end && moved.due == iv.end, moved.text)
        }
        await o.keep(iv.start, iv.end)
        expect("back to the schedule", now(iv)?.due == nil && now(iv)?.hours == 5 && Ends.all.isEmpty)

        iv = await scene(ended: 6)
        await leave()
        expect("left 6 min late: not asked", o.late == nil && Stays.shared.stay(for: iv)?.left != nil)

        iv = await scene(ended: 41)
        await leave()
        await o.answer(.no, iv.start)
        o.review()
        expect("no: nothing counted, not asked again", o.late == nil && now(iv)?.due == nil && !o.mayStay(iv))

        iv = await scene(ended: 22)
        at(46.6190); Wifi.shared.fake(nil); await wait(0.6); await check()
        expect("a step outside is not leaving", o.late == nil && Stays.shared.stay(for: iv)?.left == nil)
        at(46.6216); Wifi.shared.fake(workNet); await check()
        await o.answer(.stay, iv.start)
        expect("still working: counting", o.running?.start == iv.start && o.running?.due == iv.end && (o.running?.extra ?? 0) >= 22 * 60 - 1, "extra \(Int(o.running?.extra ?? 0) / 60) min, text \(o.running?.text ?? "")")
        if case .over = Moment.of(store.days[0], Date()) { expect("the shirt shows extra time", true) } else { expect("the shirt shows extra time", false) }
        await leave()
        expect("leaving stops the count", o.running == nil && now(iv)?.open == false && (now(iv)?.extra ?? 0) >= 15 * 60 && (now(iv)?.extra ?? 0) <= 23 * 60, "\(now(iv)?.text ?? "") extra \(Int(now(iv)?.extra ?? 0) / 60)")

        iv = await scene(ended: 18)
        await o.answer(.stay, iv.start)
        await o.answer(.done, iv.start)
        let stop = now(iv)?.end ?? .distantFuture
        expect("done means now, never later", o.running == nil && stop <= Date() && Date().timeIntervalSince(stop) < 62, now(iv)?.text ?? "")

        iv = await scene(ended: 50, next: -1)
        Ends.put(RealEnd(start: iv.start, end: minute(-3), open: true, seen: minute(-2)))
        store.rebuild()
        await o.beat()
        expect("the next shift closes it", o.running == nil && abs((now(iv)?.end ?? .distantPast).timeIntervalSince(minute(-1))) <= 300, now(iv)?.text ?? "")

        iv = await scene(ended: 50)
        await o.answer(.stay, iv.start)
        store.days = [DayPlan(raw: RemoteDay(date: "x", off: true, times: nil), date: rome.startOfDay(for: Date()), intervals: [])]
        await o.beat()
        expect("the hotel removes the shift: nothing stays open", Ends.all.isEmpty)

        iv = await scene(ended: 20)
        await o.answer(.stay, iv.start)
        store.days = [day(iv.start, minute(25))]
        expect("the hotel extends the shift: back to the schedule", o.running == nil && now(iv)?.due == nil && now(iv)?.end == minute(25))
        await leave()
        expect("leaving before the new end costs nothing", Ends.all.isEmpty && now(iv)?.due == nil, now(iv)?.text ?? "")

        iv = await scene(ended: -60)
        await o.keep(iv.start, iv.end)
        expect("tape opened during the shift, nothing changed: still asks later", o.mayStay(iv))

        iv = await scene(ended: 130)
        lastTick = .distantPast
        await tick()
        expect("in the hotel 2 h after the end: still watching", mode == .working)
        await leave()
        expect("leaving 2 h late: asked", o.late?.due == iv.end, o.late.map { $0.title } ?? "nothing")
        await o.keep(iv.start, iv.end)
        expect("kept the schedule: answered", o.late == nil && !o.mayStay(iv))

        iv = await scene(ended: 310)
        Ends.put(RealEnd(start: iv.start, end: minute(-20), open: true, seen: nil))
        store.rebuild()
        await o.beat()
        expect("limit with no proof: asks, counts nothing", o.late?.lost == true && o.running == nil && now(iv)?.due == nil, (o.late?.title ?? "") + " " + (o.late?.line ?? ""))
        await o.no()

        iv = await scene(ended: 311)
        Ends.put(RealEnd(start: iv.start, end: minute(-20), open: true, seen: minute(-250)))
        store.rebuild()
        await o.beat()
        expect("forgotten: stops at the last moment in the hotel", o.running == nil && abs((now(iv)?.end ?? .distantPast).timeIntervalSince(minute(-250))) <= 360, now(iv)?.text ?? "")

        iv = await scene(ended: 70)
        run(.idle)
        Ends.put(RealEnd(start: iv.start, end: minute(-31), open: true, seen: minute(-31)))
        store.rebuild()
        (spot, awaySince, wifiLostAt) = (nil, nil, nil)
        at(46.6180); Wifi.shared.fake(homeNet)
        followShift()
        await wait(3)
        expect("relaunched at home: ends when last seen there", o.running == nil && abs((now(iv)?.end ?? .distantPast).timeIntervalSince(minute(-31))) <= 360, now(iv)?.text ?? "")
        settle = 90
        run(.idle)
        out += "DONE\n"
        expect("end of the lab", true)
    }

    // تجربة المحاكي: شغل على بعد ٤٠٠ متر من البيت، ونوبة تبدأ بعد دقيقة
    func demoWalk() {
        ud.set(46.6180, forKey: "homeLat"); ud.set(10.5900, forKey: "homeLon"); homeSet = true
        ud.set(46.6216, forKey: "workLat"); ud.set(10.5900, forKey: "workLon"); workSet = true
        userLeftHome()
    }
    #endif

    private func number(_ n: Int) -> String { loc("\(n)") }

    /// تغيّرت اللغة: رسالة الطريق تُكتب من جديد عند أول موقع قادم
    func retell() { lastCheck = .distantPast }
}
