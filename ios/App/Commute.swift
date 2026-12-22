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
        case .walk: return "مشيًا"
        case .car: return "بالسيارة"
        case .transit: return "بالنقل العام"
        }
    }
}

// الطريق إلى العمل: يحسب متى تنطلق لتصل قبل النوبة بخمس دقائق، من البيت أو من مكانك الحالي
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

    /// تصل قبل بداية النوبة بهذا القدر
    static let earlyMinutes = 5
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

    // walking: يتابع الطريق. working: يبقى صاحي أثناء النوبة باش المبلغ يتجدّد في الجزيرة
    private enum Mode { case idle, walking, working }
    private var mode = Mode.idle
    private var timer: Timer?
    private var lastLoc: CLLocation?
    private var lastTick = Date.distantPast
    private var workUntil = Date.distantPast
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
    }

    var configured: Bool { homeSet && workSet }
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
        var arrive: Date         // قبلها بخمس دقائق
        var leave: Date
        var prep: Date
        var prepMinutes: Int
        var seconds: TimeInterval
        var by: Travel
        var fromHome: Bool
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
        guard let h = home, let w = work else { return nil }
        let arrive = start.addingTimeInterval(-Double(Commute.earlyMinutes) * 60)
        var t = await trip(from: h, to: w, arrive: arrive)
        var fromHome = true
        // المكان الحالي يقدّم وقت الانطلاق ولا يؤخّره أبدًا: موقع قديم أو ضعيف لا يجعلك تتأخر
        if let here = away(for: start) {
            let far = await trip(from: here, to: w, arrive: arrive)
            if far.seconds > t.seconds + 60 { t = far; fromHome = false }
        }
        let leave = arrive.addingTimeInterval(-t.seconds)
        let prepMin = fromHome ? 5 + Int(avgLagMinutes.rounded()) : 15
        return Plan(start: start, arrive: arrive, leave: leave, prep: leave.addingTimeInterval(-Double(prepMin) * 60),
                    prepMinutes: prepMin, seconds: t.seconds, by: t.by, fromHome: fromHome)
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
        Task { @MainActor in if isWork { await self.arrived() } else { await self.cameHome() } }
    }

    func userLeftHome() {
        Store.shared.ensureDays()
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
        guard m != .idle else { mgr.stopUpdatingLocation(); return }
        // من iOS 16.4: فلتر المسافة أو دقة أضعف من ١٠٠ متر يخلّيو النظام يجمّد التطبيق في الخلفية
        mgr.distanceFilter = kCLDistanceFilterNone
        mgr.desiredAccuracy = m == .walking ? kCLLocationAccuracyNearestTenMeters : kCLLocationAccuracyHundredMeters
        mgr.startUpdatingLocation()
        let t = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // قبل النوبة بـ ٤٥ دقيقة أو أثناءها: نبقاو صاحيين لين تكمل
    func followShift(within minutes: Double = 45) {
        Store.shared.ensureDays()
        guard liveEarnings, mode == .idle, auth == .authorizedAlways,
              let n = Store.shared.nextShift, n.start.timeIntervalSinceNow < minutes * 60 else { return }
        workUntil = n.end
        run(.working)
        Task { await tick() }
    }

    private func stopWork() { if mode == .working { run(.idle) } }

    private func endWalk() {
        run(.idle)
        if onTheWay { onTheWay = false; replan() }
        followShift()
        Store.shared.startActivityIfNeeded(force: false, skipAlert: true)
    }

    func arrived() async {
        let walked = mode == .walking
        onTheWay = false
        // وصلت: لا داعي لتنبيه الانطلاق لهذه النوبة
        Store.shared.ensureDays()
        // إذا كان البيت بجانب العمل فدخول الدائرة وحده لا يكفي: ربما رجعت إلى البيت
        let apart = home.flatMap { h in work.map { Commute.meters(h, $0) } } ?? 0
        if walked || apart > 400, let n = Store.shared.nextStart, n.start.timeIntervalSinceNow < 45 * 60, arrivedFor != n.start {
            arrivedFor = n.start
            replan()
        }
        if walked { run(.idle) }
        followShift(within: 120)
        guard walked else { return }
        await Store.shared.announce("وصلت للشغل", kind: 4)
    }

    private func tick() async {
        guard Date().timeIntervalSince(lastTick) > 10 else { return }
        lastTick = Date()
        switch mode {
        case .idle: break
        case .walking:
            // النوبة بدأت أو الطريق طال: نرجع للنوبة حتى لو الموقع ما تحرّكش
            guard let n = Store.shared.nextShift, n.start > Date(),
                  Date().timeIntervalSince(commuteStarted) < commuteLimit else { endWalk(); return }
            if let l = lastLoc { await follow(l, shift: n) }
        case .working:
            await Store.shared.heartbeat()
            if Date() >= workUntil { run(.idle) }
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
        await tick()
    }

    private func follow(_ loc: CLLocation, shift: Interval) async {
        guard let w = work else { return }
        let dist = loc.distance(from: CLLocation(latitude: w.latitude, longitude: w.longitude))
        // داخل البناء الموقع يضعف، فنوسّع الدائرة حسب دقّته
        if dist < max(90, min(loc.horizontalAccuracy, 140)) { await arrived(); return }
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
            text = "في الطريق إلى العمل، بقي " + loc2(max(1, Int((dist / 1000).rounded()))) + " كم"
        } else if kind == 1 {
            text = "أسرع، ستتأخر " + minutesText(max(1, mins))
        } else if kind == 3 {
            text = "أسرع، الوقت ضيّق"
        } else if !onTheWay {
            let leave = shift.start.addingTimeInterval(-Double(Commute.earlyMinutes) * 60 - t.seconds)
            text = leave > Date() ? "انطلق إلى العمل في " + ltr(clockText(leave)) : "انطلق إلى العمل الآن"
        } else {
            text = "تمام، تصل قبل النوبة بـ " + minutesText(mins)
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
            out += "\(name) | now \(f.string(from: Date())) start \(p.map { f.string(from: $0.start) } ?? "-") arrive \(p.map { f.string(from: $0.arrive) } ?? "-") leave \(p.map { f.string(from: $0.leave) } ?? "-") min \(p?.minutes ?? -1) by \(p?.by.rawValue ?? "-") home \(p?.fromHome ?? true) onTheWay \(onTheWay) commuting \(commuting) arrived \(arrivedFor != nil)\n"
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
        // الحالة التي تُصوَّر
        shift(in: 150)
        await go(46.4983, 11.3548); await log("Bolzano, 2h30 before (screenshot)")
    }

    // تجربة المحاكي: شغل على بعد ٤٠٠ متر من البيت، ونوبة تبدأ بعد دقيقة
    func demoWalk() {
        ud.set(46.6180, forKey: "homeLat"); ud.set(10.5900, forKey: "homeLon"); homeSet = true
        ud.set(46.6216, forKey: "workLat"); ud.set(10.5900, forKey: "workLon"); workSet = true
        userLeftHome()
    }
    #endif

    private func loc2(_ n: Int) -> String { loc("\(n)") }
}
