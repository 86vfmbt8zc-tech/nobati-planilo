import SwiftUI
import UIKit
import UserNotifications

extension Lingo {
    /// تختار لغة، أو فارغ لتتبع الهاتف. الباب ينزل لحظة، ثم ينفتح على خزنة بلغتها الجديدة
    @MainActor static func choose(_ id: String?) {
        let d = UserDefaults.standard
        guard (id ?? "") != (d.string(forKey: slot) ?? "") else { return }
        Curtain.drop(force: true)
        if let id { d.set([id], forKey: "AppleLanguages") } else { d.removeObject(forKey: "AppleLanguages") }
        code = id ?? match(Locale.preferredLanguages)
        turn()
        d.set(id ?? "", forKey: slot)
        // ما كُتب من قبل بلغة أخرى: الأداة والتنبيهات
        let docs = Vault.shared.docs
        Summary.make(docs).save()
        Task {
            guard await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized else { return }
            await Reminders.schedule(docs)
        }
    }
    /// أشرطة النظام تتبع لغة الإقلاع. إذا اخترت لغة من الاتجاه الآخر نديرها معها
    @MainActor static func turn() {
        guard turned || (UIApplication.shared.userInterfaceLayoutDirection == .rightToLeft) != arabic else { return }
        turned = true
        UIView.appearance().semanticContentAttribute = arabic ? .forceRightToLeft : .forceLeftToRight
        // والنوافذ التي تصعد فوق القائمة تأخذ اتجاهها من الشاشة، لا من الصفحة التي فتحتها
        for s in UIApplication.shared.connectedScenes { (s as? UIWindowScene)?.traitOverrides.layoutDirection = arabic ? .rightToLeft : .leftToRight }
    }
    @MainActor private static var turned = false
}

/// لغة خزنة: كل لغة مكتوبة باسمها هي، فتعرف لغتك ولو كنت في غيرها
struct TonguePage: View {
    @AppStorage(Lingo.slot) private var mine = ""
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                VStack(spacing: 0) {
                    row("", L("مثل الهاتف"))
                    ForEach(Lingo.all) { t in
                        Divider().padding(.leading, 16)
                        row(t.id, t.name)
                    }
                }
                .buttonStyle(PortalPress()).panel()
                Text(L("وثائقك تبقى بلغتها كما هي. تتغيّر كتابة خزنة فقط.")).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 14)
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("اللغة")).navigationBarTitleDisplayMode(.inline)
    }
    private func row(_ id: String, _ name: String) -> some View {
        Button { tap(.light); Lingo.choose(id.isEmpty ? nil : id) } label: {
            HStack {
                Text(name)
                Spacer(minLength: 8)
                if mine == id { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.accentColor) }
            }
            .padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
        }
        .accessibilityIdentifier("tongue-" + (id.isEmpty ? "phone" : id)).accessibilityAddTraits(mine == id ? .isSelected : [])
    }
}
