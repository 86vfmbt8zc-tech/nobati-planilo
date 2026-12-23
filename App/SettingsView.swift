import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    @AppStorage("reminders") private var reminders = true
    @State private var exporting = false
    @State private var restoring: Data?
    @State private var password = ""
    @State private var busy = false
    @State private var note: String?
    @ObservedObject private var inbox = Inbox.shared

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
                Section { MarkPicker() } header: { Text("علامة الفتح") }
                Section {
                    SummaryView(data: Summary.make(vault.docs), now: Date(), wide: true)
                        .padding(18).frame(height: 158).background { SummaryView.ground }
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).accessibilityIdentifier("widget-preview")
                } header: { Text("أداة الشاشة الرئيسية") } footer: { Text("اضغط مطوّلًا على الشاشة الرئيسية، ثم «تعديل»، ثم «إضافة أداة»، واختر خزنة. تعرض الأسماء والتواريخ فقط.") }
                Section {
                    Toggle("نبّهني قبل انتهاء الصلاحية", isOn: $reminders)
                        .onChange(of: reminders) { _, _ in Task { await Reminders.schedule(vault.docs) } }
                }
                Section {
                    Button { password = ""; exporting = true } label: { Label("احفظ نسخة احتياطية", systemImage: "arrow.up.doc") }.disabled(vault.docs.isEmpty)
                    Button { Task { await pick() } } label: { Label("استرجع من نسخة", systemImage: "arrow.down.doc") }
                } header: { Text("النسخة الاحتياطية") } footer: {
                    Text("ملف واحد مشفّر بكلمة سر تختارها. احفظه حيث تريد، ولا تنسَ كلمة السر: بدونها لا يفتحه أحد. حذف التطبيق يحذف الوثائق المقفلة معه.")
                }
                Section {
                    HStack { Label("القارئ", systemImage: "text.viewfinder"); Spacer(); Text(smart.0).foregroundStyle(.secondary) }
                    if let u = inbox.user { HStack { Label(u, systemImage: "envelope").lineLimit(1); Spacer(); Button("افصل", role: .destructive) { inbox.unlink() }.buttonStyle(.borderless) } }
                } header: { Text("القراءة") } footer: { Text(smart.1) }
                Section {
                    Label("لا حساب ولا خادم وسيط. وثائقك لا تغادر هاتفك إلا إذا شاركتها أنت. الإنترنت فقط لما تطلبه: رابط تفتحه، بريدك إذا ربطته، ولوحة المطار يوم رحلتك.", systemImage: "lock.shield").foregroundStyle(.secondary)
                }
            }
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم") { dismiss() } } }
            .overlay { if busy { ProgressView().controlSize(.large).padding(26).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous)) } }
            .alert("كلمة سر للنسخة", isPresented: $exporting) {
                SecureField("ستة أحرف على الأقل", text: $password)
                Button("حفظ") { Task { await export() } }
                Button("إلغاء", role: .cancel) {}
            }
            .alert("كلمة سر النسخة", isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } })) {
                SecureField("كلمة السر", text: $password)
                Button("استرجاع") { if let d = restoring { Task { await restore(d) } } }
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

    private func restore(_ d: Data) async {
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
