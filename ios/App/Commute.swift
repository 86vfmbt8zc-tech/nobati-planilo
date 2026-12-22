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
        mgr.requestLocation()
    }

    func monitorHome() {
        for r in mgr.monitoredRegions { mgr.stopMonitoring(for: r) }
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

    // MARK: خروج من منطقة البيت
    nonisolated func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        Task { @MainActor in self.userLeftHome() }
    }

    func userLeftHome() {
        guard configured, let n = Store.shared.nextShift,
              n.start.timeIntervalSinceNow < 4 * 3600, n.end > Date() else { return }
        if let l = leaveAt {
            var arr = ud.array(forKey: "lagList") as? [Double] ?? []
            arr.append(max(-10, min(20, Date().timeIntervalSince(l) / 60)))
            ud.set(Array(arr.suffix(20)), forKey: "lagList")
        }
        commuting = true
        commuteStarted = Date()
        lastKind = -1
        lastCheck = .distantPast
        mgr.distanceFilter = 15
        mgr.startUpdatingLocation()
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in await self.handle(loc) }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.auth = manager.authorizationStatus
            if self.auth == .authorizedWhenInUse { manager.requestAlwaysAuthorization() }
            self.monitorHome()
        }
    }

    private func handle(_ loc: CLLocation) async {
        if let p = pendingSet {
            pendingSet = nil
            if p == "home" {
                ud.set(loc.coordinate.latitude, forKey: "homeLat"); ud.set(loc.coordinate.longitude, forKey: "homeLon")
                homeSet = true; monitorHome()
            } else {
                ud.set(loc.coordinate.latitude, forKey: "workLat"); ud.set(loc.coordinate.longitude, forKey: "workLon")
                workSet = true
            }
            await Store.shared.schedule()
            await refreshNextLeave()
            return
        }
        guard commuting, let w = work, let shift = Store.shared.nextShift else { return }
        // النوبة بدأت: ما عاد في طريق، نرجع لحالة الشغل (المبلغ والوقت الباقي)
        if shift.start <= Date() { finish(); return }
        if Date().timeIntervalSince(commuteStarted) > 90 * 60 { finish(); return }
        let dist = loc.distance(from: CLLocation(latitude: w.latitude, longitude: w.longitude))
        if dist < 90 {
            finish()
            await Store.shared.announce("وصلت للشغل ✅")
            return
        }
        guard Date().timeIntervalSince(lastCheck) > 45 else { return }
        lastCheck = Date()
        let eta = await walkSeconds(from: loc.coordinate, to: w)
        let margin = shift.start.timeIntervalSince(Date()) - eta          // موجب = تصل بدري
        let mins = Int((abs(margin) / 60).rounded())
        let kind = margin < 0 ? 1 : (margin < 180 ? 3 : 2)
        let text: String
        switch kind {
        case 1: text = "أسرع! بتتأخر " + loc2(mins) + " دقيقة"
        case 3: text = "كمّل بسرعة، الوقت ضيّق"
        default: text = "تمام، تصل قبل النوبة بـ " + loc2(mins) + " دقيقة"
        }
        await Store.shared.commuteStatus(text, kind: kind, until: shift.start, alert: kind != lastKind && kind != 2)
        lastKind = kind
    }

    private func loc2(_ n: Int) -> String { loc("\(n)") }

    func finish() {
        commuting = false
        mgr.stopUpdatingLocation()
        Store.shared.startActivityIfNeeded(force: false, skipAlert: true)
    }
}
