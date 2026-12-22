import ActivityKit
import CoreLocation
import Foundation
import MapKit
import SwiftUI

// الطريق من البيت للشغل: يحسب وقت الخروج، ينبّهك للتحضير، ويتابعك في الطريق
@MainActor
final class Commute: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = Commute()
    private let mgr = CLLocationManager()
    private let ud = UserDefaults.standard

    @Published var auth: CLAuthorizationStatus = .notDetermined
    @Published var homeSet = false
    @Published var workSet = false
    @Published var leaveAt: Date? = nil      // وقت الخروج المحسوب
    @Published var walkMinutes: Int = 0
    @Published var commuting = false
    @Published var zoneRadius: Double = 100 { didSet { ud.set(zoneRadius, forKey: "zoneRadius"); monitorHome() } }

    private var pendingSet: String? = nil
    private var lastCheck = Date.distantPast
    private var lastKind = -1
    private var commuteStarted = Date.distantPast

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
        if auth == .notDetermined { mgr.requestWhenInUseAuthorization() }
        mgr.desiredAccuracy = kCLLocationAccuracyBest
        if mode == .idle { mgr.requestLocation() }     // وإلا التحديثات شغّالة أصلا
    }

    func monitorHome() {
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
        r.notifyOnEntry = false
        mgr.startMonitoring(for: r)
    }

    // مدة المشي الحقيقية من نقطة لنقطة (خرائط Apple)
    func walkSeconds(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) async -> TimeInterval {
        let req = MKDirections.Request()
        req.source = MKMapItem(placemark: MKPlacemark(coordinate: a))
        req.destination = MKMapItem(placemark: MKPlacemark(coordinate: b))
        req.transportType = .walking
        if let resp = try? await MKDirections(request: req).calculateETA() { return resp.expectedTravelTime }
        let d = CLLocation(latitude: a.latitude, longitude: a.longitude).distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
        return d / 1.15
    }

    // متوسط تأخرك الفعلي عن وقت الخروج (يتعلّم من عاداتك)
    var avgLagMinutes: Double {
        let l = ud.array(forKey: "lagList") as? [Double] ?? []
        guard !l.isEmpty else { return 0 }
        return max(0, min(10, l.reduce(0, +) / Double(l.count)))
    }

    struct Plan { var prep: Date; var leave: Date; var walk: Int; var prepMinutes: Int }

    // خطة نوبة: متى أنبّهك للتحضير ومتى تخرج
    func plan(for shiftStart: Date) async -> Plan? {
        guard let h = home, let w = work else { return nil }
        let secs = await walkSeconds(from: h, to: w)
        let walk = Int((secs / 60).rounded(.up))
        let leave = shiftStart.addingTimeInterval(-secs - 120)       // دقيقتين احتياط
        let prepMin = 5 + Int(avgLagMinutes.rounded())
        return Plan(prep: leave.addingTimeInterval(-Double(prepMin) * 60), leave: leave, walk: walk, prepMinutes: prepMin)
    }

    func refreshNextLeave() async {
        guard configured, let n = Store.shared.nextShift, n.start > Date() else { leaveAt = nil; return }
        if let p = await plan(for: n.start) { leaveAt = p.leave; walkMinutes = p.walk }
    }

    // MARK: الدوائر: خروج من البيت، دخول للشغل
    nonisolated func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        guard region.identifier == "home" else { return }
        Task { @MainActor in self.userLeftHome() }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        guard region.identifier == "work" else { return }
        Task { @MainActor in await self.arrived() }
    }

    func userLeftHome() {
        Store.shared.ensureDays()
        guard configured, mode != .walking, let n = Store.shared.nextShift,
              n.start.timeIntervalSinceNow < 2 * 3600 else { return }
        if n.start <= Date() { followShift(); return }
        if let l = leaveAt {
            var arr = ud.array(forKey: "lagList") as? [Double] ?? []
            arr.append(max(-10, min(20, Date().timeIntervalSince(l) / 60)))
            ud.set(Array(arr.suffix(20)), forKey: "lagList")
        }
        commuteStarted = Date()
        lastKind = -1
        lastCheck = .distantPast
        lastLoc = nil
        run(.walking)
        Task { await Store.shared.askToOpenIfNoIsland() }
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
        followShift()
        Store.shared.startActivityIfNeeded(force: false, skipAlert: true)
    }

    func arrived() async {
        let walked = mode == .walking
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
                  Date().timeIntervalSince(commuteStarted) < 90 * 60 else { endWalk(); return }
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
        if let p = pendingSet, mode == .idle || loc.horizontalAccuracy <= 65 {
            pendingSet = nil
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
            await refreshNextLeave()
            return
        }
        lastLoc = loc
        await tick()
    }

    private func follow(_ loc: CLLocation, shift: Interval) async {
        guard let w = work else { return }
        let dist = loc.distance(from: CLLocation(latitude: w.latitude, longitude: w.longitude))
        // داخل البناء الموقع يضعف، فنوسّع الدائرة حسب دقّته
        if dist < max(90, min(loc.horizontalAccuracy, 140)) { await arrived(); return }
        guard Date().timeIntervalSince(lastCheck) > 45 else { return }
        lastCheck = Date()
        let eta = await walkSeconds(from: loc.coordinate, to: w)
        guard mode == .walking else { return }                             // وصل وإحنا نحسبو
        let margin = shift.start.timeIntervalSince(Date()) - eta          // موجب = تصل بدري
        let mins = Int((abs(margin) / 60).rounded())
        let kind = margin < 0 ? 1 : (margin < 180 ? 3 : 2)
        let text: String
        switch kind {
        case 1: text = "أسرع! بتتأخر " + loc2(mins) + " دقيقة"
        case 3: text = "كمّل بسرعة، الوقت ضيّق"
        default: text = "تمام، تصل قبل النوبة بـ " + loc2(mins) + " دقيقة"
        }
        await Store.shared.commuteStatus(text, kind: kind, shift: shift, alert: kind != lastKind && kind != 2)
        lastKind = kind
    }

    #if DEBUG
    // تجربة المحاكي: شغل على بعد ٤٠٠ متر من البيت، ونوبة تبدأ بعد دقيقة
    func demoWalk() {
        ud.set(46.6180, forKey: "homeLat"); ud.set(10.5900, forKey: "homeLon"); homeSet = true
        ud.set(46.6216, forKey: "workLat"); ud.set(10.5900, forKey: "workLon"); workSet = true
        userLeftHome()
    }
    #endif

    private func loc2(_ n: Int) -> String { loc("\(n)") }
}
