import BackgroundTasks
import CoreSpotlight
import SwiftUI
import UIKit
import UserNotifications

@main
struct KhaznaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var vault = Vault.shared
    @StateObject private var router = Router.shared
    @AppStorage(Lingo.slot) private var tongue = ""

    var body: some Scene {
        WindowGroup {
            Root(open: open)
                .id(tongue)                                 // لغة أخرى: كل شيء يُبنى من جديد بها
                .environmentObject(vault)
                .environmentObject(router)
                .environment(\.layoutDirection, Lingo.flow)
                .preferredColorScheme(Demo.dark ? .dark : nil)
        }
    }

    private func open(_ u: URL) {
        if u.isFileURL { router.target = .file(u); return }
        guard u.scheme == "khazna" else { return }
        // khazna://link?https://… من اختصار أو من تطبيق آخر
        if u.host == "link", let l = u.query(percentEncoded: false).flatMap(Links.first) { router.target = .link(l); return }
        if u.host == "transit" { router.target = .transit; return }
        if u.host == "net" { router.target = .net; return }
        let id = UUID(uuidString: u.lastPathComponent)
        if u.host == "trip", let id { router.target = .trip(id) } else if u.host == "doc", let id { router.target = .doc(id) } else if u.host != "home" { router.target = u.host == "add" ? .add : .passport }
    }
}

/// جذر التطبيق: إذا وُجد تعديل أو حقن، يتوقّف كل شيء عند شاشة التحذير، فلا تُحمَّل الوثائق ولا تُفتح.
/// يُعاد الفحص كلّما عاد التطبيق إلى الواجهة، فيكفي أن يُزال التعديل ليعود كالمعتاد
private struct Root: View {
    @EnvironmentObject private var vault: Vault
    @EnvironmentObject private var router: Router
    @Environment(\.scenePhase) private var phase
    let open: (URL) -> Void
    @State private var tamper = Integrity.check()

    var body: some View {
        Group {
            if tamper != nil {
                TamperBlock()
            } else {
                Tabs()
                    .onAppear { HandOver.shared.resume() }
                    .onOpenURL(perform: open)
                    .onContinueUserActivity(CSSearchableItemActionType) { a in
                        if let s = a.userInfo?[CSSearchableItemActivityIdentifier] as? String, let id = UUID(uuidString: s) { router.target = .doc(id) }
                    }
                    // الباب ينفتح عند الإقلاع أيضًا، من حيث تركته شاشة الإقلاع
                    .onAppear {
                        guard !Demo.still || Demo.door else { return }
                        Lingo.turn()
                        Curtain.drop(force: true)
                        Task { try? await Task.sleep(for: .seconds(0.5)); if UIApplication.shared.applicationState == .active { await Door.shared.come() } }
                    }
                    .task { if Demo.on { await Demo.fill(vault) } else { vault.load() } }
            }
        }
        .onChange(of: phase) { _, p in
            if p == .active { Foley.listen() }
            if p == .active { tamper = Integrity.check() }
            guard tamper == nil else { return }
            if p == .active, !Demo.on { vault.load() }
            if p == .active { FlightDay.shared.appear(); AutoCopy.shared.appear() } else if p == .background { FlightDay.shared.vanish(); FlightDay.shared.schedule(); AutoCopy.shared.vanish() }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Lingo.turn()
        Demo.meter
        BGTaskScheduler.shared.register(forTaskWithIdentifier: FlightDay.task, using: nil) { t in
            let job = Task { @MainActor in
                FlightDay.shared.schedule()
                await FlightDay.shared.background()
                await Inbox.shared.background()
                t.setTaskCompleted(success: true)
            }
            t.expirationHandler = { job.cancel() }
        }
        ReadLive.clean()
        RideDesk.clean()
        // قد يكون النظام أيقظنا لأنك دخلت المطار
        FlightDay.shared.wake()
        // بقايا مشاركة لم تكتمل
        let tmp = FileManager.default.temporaryDirectory
        for f in (try? FileManager.default.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) }
        return true
    }
    func application(_ app: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let i = options.shortcutItem { SceneDelegate.go(i) }
        let c = UISceneConfiguration(name: nil, sessionRole: s.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let i = r.notification.request.content.userInfo, d = i["doc"] as? String, t = i["trip"] as? String
        await MainActor.run {
            if let id = t.flatMap(UUID.init(uuidString:)) { Router.shared.target = .trip(id) } else if let id = d.flatMap(UUID.init(uuidString:)) { Router.shared.target = .doc(id) }
        }
    }
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}

/// الضغط المطوّل على أيقونة التطبيق
final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    @MainActor static func go(_ i: UIApplicationShortcutItem) { Router.shared.target = i.type == "add" ? .add : i.type == "transit" ? .transit : .passport }
    func windowScene(_ w: UIWindowScene, performActionFor i: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        SceneDelegate.go(i)
        completionHandler(true)
    }
}
