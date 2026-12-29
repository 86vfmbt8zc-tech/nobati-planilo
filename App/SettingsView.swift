import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    @AppStorage("reminders") private var reminders = true
    @AppStorage(Shine.store) private var shine = true
    @State private var exporting = false
    @State private var restoring: Data?
    @State private var password = ""
    @State private var busy = false
    @State private var note: String?
    @AppStorage(MarkStyle.alone) private var alone = false
    @ObservedObject private var inbox = Inbox.shared
    @ObservedObject private var copy = AutoCopy.shared
    @State private var began = false
    var restore = false         // من الشاشة الفارغة: يبدأ باختيار النسخة

    /// حال ذكاء أبل في هذا الهاتف
    private var smart: (String, String) {
        switch Smart.state {
        case .on: return ("مع ذكاء أبل", "خزنة تقرأ بنفسها، وتستعين بذكاء أبل داخل الهاتف للوثائق التي لا تعرفها.")
        case .off: return ("بلا ذكاء أبل", "شغّل ذكاء أبل من إعدادات الهاتف لتفهم خزنة أيضًا الوثائق التي لا تعرفها. القراءة تبقى داخل الهاتف.")
        case .loading: return ("ذكاء أبل يُنزَّل", "سيعمل وحده عندما يكتمل تنزيله.")
        case .no: return ("داخل الهاتف", "خزنة تقرأ الجوازات والبطاقات والتذاكر والحجوزات بنفسها.")
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    step(1, "افتح إعدادات الهاتف، ثم «تسهيلات الاستخدام»، ثم «اللمس».")
                    step(2, "في آخر الصفحة اختر «النقر على الخلف»، ثم «نقر مزدوج».")
                    step(3, "اختر اختصار «افتح الجواز». إن لم تجده، أضفه أولًا من تطبيق الاختصارات.")
                } header: { Text("الجواز بنقرتين على ظهر الهاتف") } footer: {
                    Text("«افتح الجواز» موجود أيضًا لزر الإجراءات، ومركز التحكم، وشاشة القفل، وبالضغط المطوّل على أيقونة خزنة.")
                }
                Section {
                    Picker("بعد بصمة الوجه", selection: $alone) { Text("اسحب للأعلى").tag(false); Text("تُفتح وحدها").tag(true) }.pickerStyle(.segmented).accessibilityIdentifier("open-way")
                    if !alone { MarkPicker() }
                } header: { Text("بعد بصمة الوجه") }
                Section {
                    step(1, "افتح إعدادات الهاتف، ثم «تسهيلات الاستخدام»، ثم «الوصول الموجه»، وشغّله.")
                    step(2, "افتح وضع التسليم، ثم اضغط الزر الجانبي ثلاث مرات وابدأ الجلسة. لا يخرج أحد من خزنة حتى تنهيها أنت.")
                } header: { Text("وضع التسليم") } footer: {
                    Text("تجده داخل كل وثيقة مفتوحة. وحده يقفل خزنة على وثيقة واحدة، لكن من يمسك الهاتف يستطيع الرجوع إلى الشاشة الرئيسية. هاتان الخطوتان تمنعان ذلك أيضًا.")
                }
                Section { Toggle("رسوم تلمع مع حركة الهاتف فوق الوثيقة المفتوحة", isOn: $shine) } header: { Text("شكل الوثائق") } footer: { Text("رسم من خزنة يظهر داخل التطبيق فقط، ولا يدخل في الملفات التي ترسلها.") }
                Section {
                    WidgetShelf(data: Summary.make(vault.docs)).listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                } header: { Text("أداة الشاشة الرئيسية وشاشة القفل") } footer: { Text("اضغط مطوّلًا على الشاشة الرئيسية أو شاشة القفل، ثم أضف أداة واختر خزنة. تعرض الأسماء والتواريخ فقط.") }
                Section {
                    Toggle("نبّهني قبل انتهاء الصلاحية", isOn: $reminders)
                        .onChange(of: reminders) { _, _ in Task { await Reminders.schedule(vault.docs) } }
                }
                Section {
                    NavigationLink { AutoCopyView() } label: {
                        HStack {
                            Label("النسخ التلقائي", systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            Text(copy.plan == nil ? "متوقف" : copy.plan?.trouble == nil ? "يعمل" : "توقّف").foregroundStyle(copy.plan?.trouble == nil ? Color.secondary : .orange)
                        }
                    }
                    .accessibilityIdentifier("auto-copy")
                    Button { password = ""; exporting = true } label: { Label("احفظ نسخة احتياطية", systemImage: "arrow.up.doc") }.disabled(vault.docs.isEmpty)
                    Button { Task { await pick() } } label: { Label("استرجع من نسخة", systemImage: "arrow.down.doc") }
                } header: { Text("النسخة الاحتياطية") } footer: {
                    Text("ملف واحد مشفّر بكلمة سر تختارها، ولا يفتحه أحد بدونها. حذف خزنة يحذف وثائقك معها، فشغّل النسخ التلقائي.")
                }
                Section {
                    HStack { Label("القارئ", systemImage: "text.viewfinder"); Spacer(); Text(smart.0).foregroundStyle(.secondary) }
                    if let u = inbox.user { HStack { Label(u, systemImage: "envelope").lineLimit(1); Spacer(); Button("افصل", role: .destructive) { inbox.unlink() }.buttonStyle(.borderless) } }
                } header: { Text("القراءة") } footer: { Text(smart.1) }
                Section {
                    Label("لا حساب ولا خادم وسيط. وثائقك لا تغادر هاتفك إلا إذا شاركتها أنت، أو شغّلت النسخ التلقائي فتخرج مشفّرة إلى مجلدك. الإنترنت فقط لما تطلبه: رابط تفتحه، بريدك إذا ربطته، ولوحة المطار يوم رحلتك.", systemImage: "lock.shield").foregroundStyle(.secondary)
                }
                Section {
                    NavigationLink { MakerView() } label: { MakerRow() }.accessibilityIdentifier("maker-row")
                } footer: {
                    Text("خزنة، الإصدار " + ltr(digits(MakerView.version))).frame(maxWidth: .infinity).padding(.top, 6).accessibilityIdentifier("version")
                }
            }
            .task {
                guard restore, !began else { return }
                began = true
                try? await Task.sleep(for: .seconds(0.7))       // حتى تستقر الشاشة، ثم تظهر الملفات فوقها
                await pick()
            }
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم") { dismiss() } } }
            .overlay { if busy { ProgressView().controlSize(.large).padding(26).glassPlate() } }
            .alert("كلمة سر للنسخة", isPresented: $exporting) {
                SecureField("ستة أحرف على الأقل", text: $password)
                Button("حفظ") { Task { await export() } }
                Button("إلغاء", role: .cancel) {}
            }
            .alert("كلمة سر النسخة", isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } })) {
                SecureField("كلمة السر", text: $password)
                Button("استرجاع") { if let d = restoring { Task { await bring(d) } } }
                Button("إلغاء", role: .cancel) {}
            }
            .alert("خزنة", isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button("حسنًا") {} } message: { Text(note ?? "") }
        }
    }

    private func pick() async {
        guard let u = await Native.file([.data]) else { return }
        let open = u.startAccessingSecurityScopedResource()
        defer { if open { u.stopAccessingSecurityScopedResource() } }
        password = ""
        if let d = try? Data(contentsOf: u) { restoring = d } else { note = "تعذّر فتح الملف." }
    }

    private func step(_ n: Int, _ t: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(digits(n)).font(.body.bold()).foregroundStyle(Color.accentColor).frame(width: 16)
            Text(t)
        }
    }

    private func export() async {
        guard password.count >= 6 else { note = "كلمة السر قصيرة. اكتب ستة أحرف على الأقل."; return }
        guard await FaceGate.ask("لحفظ نسخة من وثائقك") == .ok else { return }
        busy = true
        defer { busy = false }
        do {
            let d = try await vault.makeBackup(password: password)
            Native.share(d, name: "نسخة خزنة.khazna")
        } catch { note = "تعذّر حفظ النسخة: إحدى الوثائق لا تُقرأ." }
        password = ""
    }

    private func bring(_ d: Data) async {
        busy = true
        defer { busy = false }
        do {
            let n = try await vault.restore(d, password: password)
            haptic(.success)
            note = n == 0 ? "لا توجد وثائق في هذه النسخة." : "تم الاسترجاع. عدد الوثائق: " + digits(n)
        } catch { note = error.localizedDescription }
        password = ""
    }
}

/// كل مقاسات الأداة كما ستظهر، مقاس في كل صفحة
private struct WidgetShelf: View {
    let data: Summary
    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 0) {
                page("متوسطة") { tile(SummaryView(data: data, now: Date(), wide: true), 330, 158) }
                page("كبيرة") { tile(SummaryLarge(data: data, now: Date()), 330, 330) }
                page("صغيرة، وشاشة القفل") {
                    tile(SummaryView(data: data, now: Date(), wide: false), 158, 158)
                    HStack(spacing: 14) {
                        SummaryLockRound(data: data, now: Date()).frame(width: 62, height: 62)
                        SummaryLockWide(data: data, now: Date()).frame(width: 160)
                    }
                    .padding(14).foregroundStyle(.white).tint(.white).environment(\.colorScheme, .dark)
                    .background(Color(white: 0.16), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
            }
        }
        .scrollTargetBehavior(.paging).scrollIndicators(.visible)
        .accessibilityElement(children: .contain).accessibilityIdentifier("widget-preview")
    }
    private func page(_ name: String, @ViewBuilder _ v: () -> some View) -> some View {
        VStack(spacing: 13) { v(); Text(name).font(.footnote).foregroundStyle(.secondary) }.containerRelativeFrame(.horizontal).padding(.bottom, 14)
    }
    private func tile(_ v: some View, _ w: CGFloat, _ h: CGFloat) -> some View {
        v.padding(17).frame(width: w, height: h).background { SummaryView.ground }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
