import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    @AppStorage("reminders") private var reminders = true
    @AppStorage(Shield.slot) private var shield = true
    @AppStorage(Door.slot) private var minutes = 15
    @AppStorage(Lookout.slot) private var lookout = true
    @AppStorage(Lookout.people) private var peek = true
    @AppStorage(Ear.slot) private var hears = true
    @AppStorage(Foley.slot) private var foley = true
    @AppStorage(Gilded.slot) private var gilded = true
    @State private var exporting = false
    @State private var restoring: Data?
    @State private var password = ""
    @State private var busy = false
    @State private var note: String?
    @ObservedObject private var inbox = Inbox.shared
    @ObservedObject private var copy = AutoCopy.shared
    @State private var began = false
    @State private var part = PortalPart.services
    var restore = false         // من الشاشة الفارغة: يبدأ باختيار النسخة

    /// حال ذكاء أبل في هذا الهاتف
    private var smart: (String, String) {
        switch Smart.state {
        case .on: return (L("مع ذكاء أبل"), L("خزنة تقرأ بنفسها، وتستعين بذكاء أبل داخل الهاتف للوثائق التي لا تعرفها."))
        case .off: return (L("بلا ذكاء أبل"), L("شغّل ذكاء أبل من إعدادات الهاتف لتفهم خزنة أيضًا الوثائق التي لا تعرفها. القراءة تبقى داخل الهاتف."))
        case .loading: return (L("ذكاء أبل يُنزَّل"), L("سيعمل وحده عندما يكتمل تنزيله."))
        case .no: return (L("داخل الهاتف"), L("خزنة تقرأ الجوازات والبطاقات والتذاكر والحجوزات بنفسها."))
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    PortalHead()
                    Ribbon()
                    PortalTabs(part: $part).padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 16)
                    ZStack(alignment: .top) {
                        switch part {
                        case .services: services.transition(.opacity)
                        case .copies: copies.transition(.opacity)
                        case .tastes: tastes.transition(.opacity)
                        case .about: about.transition(.opacity)
                        }
                    }
                    .padding(.horizontal, 20)
                    foot
                }
            }
            .background(Color(.systemGroupedBackground))
            .headless()
            .task {
                guard restore, !began else { return }
                began = true
                part = .copies
                try? await Task.sleep(for: .seconds(0.7))       // حتى تستقر الشاشة، ثم تظهر الملفات فوقها
                await pick()
            }
            .navigationTitle(L("الإعدادات"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }     // الاسم على القماش، فلا يتكرر فوقه
                ToolbarItem(placement: .confirmationAction) { done }
            }
            .overlay { if busy { ProgressView().controlSize(.large).padding(26).glassPlate() } }
            .alert(L("كلمة سر للنسخة"), isPresented: $exporting) {
                SecureField(L("ستة أحرف على الأقل"), text: $password)
                Button(L("حفظ")) { Task { await export() } }
                Button(L("إلغاء"), role: .cancel) {}
            }
            .alert(L("كلمة سر النسخة"), isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } })) {
                SecureField(L("كلمة السر"), text: $password)
                Button(L("استرجاع")) { if let d = restoring { Task { await bring(d) } } }
                Button(L("إلغاء"), role: .cancel) {}
            }
            .alert(L("خزنة"), isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button(L("حسنًا")) {} } message: { Text(note ?? "") }
        }
    }

    private func pick() async {
        guard let u = await Native.file([.data]) else { return }
        let open = u.startAccessingSecurityScopedResource()
        defer { if open { u.stopAccessingSecurityScopedResource() } }
        password = ""
        if let d = try? Data(contentsOf: u) { restoring = d } else { note = L("تعذّر فتح الملف.") }
    }

    @ViewBuilder private var done: some View {
        if #available(iOS 26.0, *) { Button(L("تم")) { dismiss() } }
        else { Button { dismiss() } label: { Text(L("تم")).foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 6).background(Ink.wine, in: Capsule()).overlay { Capsule().strokeBorder(Ink.gilt.opacity(0.6), lineWidth: 1) } } }
    }

    // MARK: التبويبات

    private var state: (String, Color) { copy.plan == nil ? (L("متوقف"), .secondary) : copy.plan?.trouble == nil ? (L("يعمل"), .green) : (L("توقّف"), .orange) }

    private var services: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                PortalTile(icon: "hand.tap", title: L("الجواز بنقرتين"), line: L("على ظهر الهاتف")) {
                    GuidePage(title: L("الجواز بنقرتين"), steps: [
                        L("افتح إعدادات الهاتف، ثم «تسهيلات الاستخدام»، ثم «اللمس»."),
                        L("في آخر الصفحة اختر «النقر على الخلف»، ثم «نقر مزدوج»."),
                        L("اختر اختصار «افتح الجواز». إن لم تجده، أضفه أولًا من تطبيق الاختصارات.")
                    ], foot: L("«افتح الجواز» موجود أيضًا لزر الإجراءات، ومركز التحكم، وشاشة القفل، وبالضغط المطوّل على أيقونة خزنة."))
                }
                .accessibilityIdentifier("tile-tap")
                PortalTile(icon: "lock.iphone", title: L("وضع التسليم"), line: L("سلّم هاتفك وهو مقفل")) {
                    GuidePage(title: L("وضع التسليم"), steps: [
                        L("افتح إعدادات الهاتف، ثم «تسهيلات الاستخدام»، ثم «الوصول الموجه»، وشغّله."),
                        L("افتح وضع التسليم، ثم اضغط الزر الجانبي ثلاث مرات وابدأ الجلسة. لا يخرج أحد من خزنة حتى تنهيها أنت.")
                    ], foot: L("تجده داخل كل وثيقة مفتوحة. وحده يقفل خزنة على وثيقة واحدة، لكن من يمسك الهاتف يستطيع الرجوع إلى الشاشة الرئيسية. هاتان الخطوتان تمنعان ذلك أيضًا."))
                }
                .accessibilityIdentifier("tile-hand")
            }
            GridRow {
                PortalTile(icon: "arrow.triangle.2.circlepath", title: L("النسخ التلقائي"), line: state.0, tint: state.1) { AutoCopyView() }.accessibilityIdentifier("tile-copy")
                PortalTile(icon: "square.grid.2x2", title: L("أداة الشاشة"), line: L("الرئيسية وشاشة القفل")) { WidgetPage(data: Summary.make(vault.docs)) }.accessibilityIdentifier("tile-widget")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var copies: some View {
        group {
            NavigationLink { AutoCopyView() } label: { PortalRow(icon: "arrow.triangle.2.circlepath", title: L("النسخ التلقائي")) { Text(state.0).foregroundStyle(state.1); PortalMore() } }.accessibilityIdentifier("auto-copy")
            rule
            Button { password = ""; exporting = true } label: { PortalRow(icon: "arrow.up.doc", title: L("احفظ نسخة احتياطية")) { PortalMore() } }.disabled(vault.docs.isEmpty).opacity(vault.docs.isEmpty ? 0.45 : 1)
            rule
            Button { Task { await pick() } } label: { PortalRow(icon: "arrow.down.doc", title: L("استرجع من نسخة")) { PortalMore() } }
        } note: { L("ملف واحد مشفّر بكلمة سر تختارها، ولا يفتحه أحد بدونها. حذف خزنة يحذف وثائقك معها، فشغّل النسخ التلقائي.") }
    }

    private var tastes: some View {
        VStack(spacing: 20) { guards; habits }
    }
    /// ما يحمي الوثيقة وهي مفتوحة
    private var guards: some View {
        group {
            PortalRow(icon: "faceid", title: L("اسأل عن بصمتي بعد")) {
                Picker("", selection: $minutes) { ForEach(Door.choices, id: \.self) { m in Text(m == 0 ? L("كل مرة") : m == 60 ? L("ساعة") : minutesText(m)).tag(m) } }.labelsHidden().tint(.secondary)
            }
            .accessibilityIdentifier("gate-minutes")
            rule
            Toggle(isOn: $shield) { HStack(spacing: 13) { PortalBadge(icon: "eye.slash"); Text(L("امنع لقطة الشاشة")) } }
                .tint(.green).padding(.horizontal, 14).padding(.vertical, 10).accessibilityIdentifier("shield")
            rule
            Toggle(isOn: $lookout) { HStack(spacing: 13) { PortalBadge(icon: "camera.metering.unknown"); Text(L("نبّهني إذا صُوّرت شاشتي")) } }
                .tint(.green).padding(.horizontal, 14).padding(.vertical, 10).accessibilityIdentifier("lookout")
            if lookout {
                rule
                Toggle(isOn: $peek) { HStack(spacing: 13) { PortalBadge(icon: "eye"); Text(L("نبّهني إذا نظر شخص معي")) } }
                    .tint(.green).padding(.horizontal, 14).padding(.vertical, 10).accessibilityIdentifier("peek")
                rule
                Toggle(isOn: $hears) { HStack(spacing: 13) { PortalBadge(icon: "ear"); Text(L("انتبه أكثر إذا سمعت أحدًا قريبًا")) } }
                    .tint(.green).padding(.horizontal, 14).padding(.vertical, 10).accessibilityIdentifier("ear")
                rule
                NavigationLink { GuardPage() } label: { PortalRow(icon: "list.bullet.rectangle", title: L("سجل الحارس")) { PortalMore() } }.accessibilityIdentifier("guard-log")
            }
        } note: { lookout && Lookout.blocked ? L("اسمح لخزنة بالكاميرا من إعدادات الهاتف، وإلا فلن ترى من يصوّرك.") : L("الكاميرا الأمامية تعمل فقط ووثيقة مقفلة مفتوحة أمامك. تبحث عن هاتف أو كاميرا أو شخص ينظر معك، ولا تحفظ صورة.") + (hears ? " " + L("والميكروفون ينتبه إلى كلام أو خطوات أو باب قريب، ولا يسجّل شيئًا.") : "") }
    }
    private var habits: some View {
        group {
            Toggle(isOn: $reminders) { HStack(spacing: 13) { PortalBadge(icon: "bell"); Text(L("نبّهني قبل انتهاء الصلاحية")) } }
                .tint(.green).padding(.horizontal, 14).padding(.vertical, 10)
                .onChange(of: reminders) { _, _ in Task { await Reminders.schedule(vault.docs) } }
            rule
            Toggle(isOn: $foley) { HStack(spacing: 13) { PortalBadge(icon: "speaker.wave.2"); Text(L("صوت الغلاف حين ينفتح")) } }
                .tint(.green).padding(.horizontal, 14).padding(.vertical, 10).accessibilityIdentifier("foley")
                .onChange(of: foley) { _, on in if on { Foley.play(.metal) } }
            rule
            Toggle(isOn: $gilded) { HStack(spacing: 13) { PortalBadge(icon: "sparkles"); Text(L("ذهب الأغلفة يلمع مع يدك")) } }
                .tint(.green).padding(.horizontal, 14).padding(.vertical, 10).accessibilityIdentifier("gilded")
            rule
            NavigationLink { TonguePage() } label: { PortalRow(icon: "globe", title: L("اللغة")) { Text(Lingo.all.first { $0.id == Lingo.code }?.name ?? "").foregroundStyle(.secondary); PortalMore() } }.accessibilityIdentifier("tongue")
            rule
            PortalRow(icon: "text.viewfinder", title: L("القارئ")) { Text(smart.0).foregroundStyle(.secondary) }
            if let u = inbox.user {
                rule
                PortalRow(icon: "envelope", title: u) { Button(L("افصل"), role: .destructive) { inbox.unlink() }.buttonStyle(.borderless).foregroundStyle(.red) }.lineLimit(1)
            }
        } note: { smart.1 }
    }

    private var about: some View {
        VStack(spacing: 16) {
            group {
                HStack(alignment: .top, spacing: 13) {
                    PortalBadge(icon: "lock.shield")
                    Text(L("لا حساب ولا خادم وسيط. وثائقك لا تغادر هاتفك إلا إذا شاركتها أنت، أو شغّلت النسخ التلقائي فتخرج مشفّرة إلى مجلدك. الإنترنت فقط لما تطلبه: رابط تفتحه، بريدك إذا ربطته، ولوحة المطار يوم رحلتك.")).frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14)
            } note: { nil }
            group {
                NavigationLink { MakerView() } label: { HStack { MakerRow(); Spacer(minLength: 8); PortalMore() }.padding(.horizontal, 14).padding(.vertical, 6).contentShape(Rectangle()) }.accessibilityIdentifier("maker-row")
            } note: { nil }
        }
    }

    private var foot: some View {
        VStack(spacing: 3) {
            Image("Ministry").resizable().scaledToFit().frame(width: 112, height: 112).padding(.bottom, 6).accessibilityHidden(true)
            Text(L("وزارة البرمجة والتعريب")).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
            Text(L("خزنة، الإصدار %@", ltr(digits(MakerView.version)))).accessibilityIdentifier("version")
            Text(L("تطبيق خاص، لا يتبع أي جهة حكومية"))
        }
        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        .frame(maxWidth: .infinity).padding(.top, 34).padding(.bottom, 30)
    }

    private var rule: some View { Divider().padding(.leading, 67) }
    private func group(@ViewBuilder _ rows: () -> some View, note: () -> String?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 0) { rows() }.buttonStyle(PortalPress()).panel()
            if let t = note() { Text(t).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 14) }
        }
    }

    private func export() async {
        guard password.count >= 6 else { note = L("كلمة السر قصيرة. اكتب ستة أحرف على الأقل."); return }
        guard await FaceGate.ask(L("لحفظ نسخة من وثائقك")) == .ok else { return }
        busy = true
        defer { busy = false }
        do {
            let d = try await vault.makeBackup(password: password)
            Native.share(d, name: L("نسخة خزنة.khazna"))
        } catch { note = L("تعذّر حفظ النسخة: إحدى الوثائق لا تُقرأ.") }
        password = ""
    }

    private func bring(_ d: Data) async {
        busy = true
        defer { busy = false }
        do {
            let n = try await vault.restore(d, password: password)
            haptic(.success)
            note = n == 0 ? L("لا توجد وثائق في هذه النسخة.") : L("تم الاسترجاع. عدد الوثائق: %@", digits(n))
        } catch { note = error.localizedDescription }
        password = ""
    }
}
