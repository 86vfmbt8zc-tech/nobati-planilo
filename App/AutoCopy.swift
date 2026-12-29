import SwiftUI

/// نسخة احتياطية تُحفظ وحدها: تختار المجلد مرة واحدة، ثم يصل إليه كل تغيير مشفّرًا.
/// كلمة السر لا تُحفظ. نحفظ المفتاح المشتق منها في سلسلة مفاتيح هذا الهاتف
@MainActor
final class AutoCopy: ObservableObject {
    static let shared = AutoCopy()

    struct Plan: Codable, Equatable {
        var folder: Data            // إذن الوصول إلى المجلد
        var name: String
        var cloud: Bool             // في سحابة أبل، فتبقى ولو ضاع الهاتف
        var made: [String] = []     // ما كتبناه نحن، الأحدث في الآخر. لا نحذف سواه أبدًا
        var last: Date?
        var count = 0
        var due = true              // تغيّر شيء بعد آخر نسخة
        var trouble: String?
    }

    enum Failure: LocalizedError {
        case own, lost, closed, unread, key
        var errorDescription: String? {
            switch self {
            case .own: return L("هذا مجلد خزنة نفسها، ويُحذف معها. اختر مجلدًا آخر.")
            case .lost: return L("لم نعد نصل إلى المجلد. ربما حُذف أو نُقل. اختر مجلدًا من جديد.")
            case .closed: return L("لم يسمح الهاتف بالكتابة في هذا المجلد. جرّب مجلدًا آخر، أو احفظ النسخة بيدك من الإعدادات.")
            case .unread: return L("إحدى الوثائق لا تُقرأ، فلم نكتب نسخة ناقصة. افتح وثائقك وتأكد منها.")
            case .key: return L("مفتاح النسخة ليس في هذا الهاتف. أوقف النسخ، ثم شغّله من جديد.")
            }
        }
    }

    @Published private(set) var plan: Plan?
    @Published private(set) var busy = false
    private var wait: Task<Void, Never>?
    private static let slot = "autocopy", service = "com.dh4hr1.khazna.copy"

    init() {
        guard !Demo.on, let d = UserDefaults.standard.data(forKey: Self.slot) else { return }
        plan = try? JSONDecoder().decode(Plan.self, from: d)
    }
    private func save() {
        guard !Demo.on else { return }
        UserDefaults.standard.set(plan.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.slot)
    }

    // MARK: التشغيل والإيقاف

    /// يكتب أول نسخة الآن، ولا يعمل إلا إذا وصلت فعلًا. يرجع سبب الفشل إن لم تصل
    func start(password: String, in u: URL, _ v: Vault) async -> String? {
        let lock = await Task.detached(priority: .userInitiated) { Backup.Lock(password: password) }.value
        guard Keys.write(Self.service, user: "copy", secret: lock.text) else { return L("تعذّر حفظ مفتاح النسخة في الهاتف.") }
        let t = await use(u, v)
        if plan == nil { Keys.remove(Self.service) }
        return t
    }
    /// مجلد آخر بكلمة السر نفسها. النسخ القديمة تبقى في مكانها
    func use(_ u: URL, _ v: Vault) async -> String? {
        while busy { try? await Task.sleep(for: .milliseconds(100)) }
        let old = plan
        do { plan = try Self.plan(for: u, home: v.filesDir) } catch { return error.localizedDescription }
        await run(v)
        if let t = plan?.trouble {
            plan = old
            save()
            return t
        }
        return nil
    }
    func stop() {
        wait?.cancel()
        plan = nil
        Keys.remove(Self.service)
        save()
    }

    private static func plan(for u: URL, home: URL) throws -> Plan {
        let open = u.startAccessingSecurityScopedResource()
        defer { if open { u.stopAccessingSecurityScopedResource() } }
        let path = u.resolvingSymlinksInPath().path
        guard !(path + "/").hasPrefix(home.resolvingSymlinksInPath().path + "/") else { throw Failure.own }
        guard let mark = try? u.bookmarkData(options: .minimalBookmark) else { throw Failure.closed }
        let last = u.lastPathComponent
        return Plan(folder: mark, name: last == "com~apple~CloudDocs" ? "سحابة أبل" : last, cloud: path.contains("/Mobile Documents/"))
    }

    // MARK: متى نكتب

    /// تغيّرت الوثائق: ننتظر حتى تهدأ، ثم نكتب مرة واحدة
    func changed() {
        guard plan != nil else { return }
        plan?.due = true
        save()
        soon()
    }
    private func soon() {
        wait?.cancel()
        wait = Task {
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            await run(.shared)
        }
    }
    /// رجعت إلى التطبيق: نكمل ما لم يصل
    func appear() { if plan?.due == true { soon() } }
    /// خرجت قبل أن تُكتب: نطلب من النظام لحظات لننهيها
    func vanish() {
        guard plan?.due == true, !busy else { return }
        wait?.cancel()
        var id = UIBackgroundTaskIdentifier.invalid
        id = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(id) }
        Task {
            await run(.shared)
            UIApplication.shared.endBackgroundTask(id)
        }
    }

    /// بطلب منك، ولو لم يتغيّر شيء
    func again(_ v: Vault) async { plan?.due = true; await run(v) }

    func run(_ v: Vault) async {
        // خزنة فارغة لا تكتب شيئًا، فلا تحل نسخة فارغة محل نسخة فيها وثائقك
        guard let p = plan, !busy, v.loaded, !v.docs.isEmpty, UIApplication.shared.isProtectedDataAvailable else { return }
        busy = true
        defer { busy = false }
        plan?.due = false           // ما يتغيّر أثناء الكتابة يُحسب للنسخة التالية
        let n = v.docs.count
        do {
            guard let lock = Keys.read(Self.service).flatMap({ Backup.Lock(text: $0.secret) }) else { throw Failure.key }
            guard let d = try? await v.makeBackup(lock: lock) else { throw Failure.unread }
            let r = try await Task.detached(priority: .utility) { try AutoCopy.deliver(d, p) }.value
            plan?.made = r.made
            plan?.folder = r.folder
            plan?.last = Date()
            plan?.count = n
            plan?.trouble = nil
        } catch {
            plan?.due = true
            // أُقفل الهاتف أثناء العمل: ليست مشكلة، نكمل حين ترجع
            if UIApplication.shared.isProtectedDataAvailable { plan?.trouble = (error as? Failure ?? .closed).errorDescription }
        }
        save()
        if plan?.due == true, plan?.trouble == nil { soon() }
    }

    // MARK: الكتابة

    private nonisolated static func deliver(_ d: Data, _ p: Plan) throws -> (made: [String], folder: Data) {
        var stale = false
        // مجلد محذوف يبقى إذنه يشير إلى سلة المحذوفات
        guard let u = try? URL(resolvingBookmarkData: p.folder, bookmarkDataIsStale: &stale), !u.path.contains("/.Trash") else { throw Failure.lost }
        let open = u.startAccessingSecurityScopedResource()
        defer { if open { u.stopAccessingSecurityScopedResource() } }
        guard FileManager.default.fileExists(atPath: u.path) else { throw Failure.lost }
        let made = try place(d, in: u, day: Date(), made: p.made)
        return (made, stale ? (try? u.bookmarkData(options: .minimalBookmark)) ?? p.folder : p.folder)
    }

    /// نسخة لكل يوم، ونُبقي آخر ثلاث مما كتبناه نحن. نسخة وجدناها هناك لا نستبدلها ولا نحذفها
    nonisolated static func place(_ d: Data, in folder: URL, day: Date, made: [String]) throws -> [String] {
        let fm = FileManager.default
        func there(_ n: String) -> Bool { [n, "." + n + ".icloud"].contains { fm.fileExists(atPath: folder.appendingPathComponent($0).path) } }
        let base = L("نسخة خزنة %@", dateText(day))
        var name = base + ".khazna", i = 2
        while !made.contains(name), there(name) { name = base + " (" + digits(i) + ").khazna"; i += 1 }
        let file = folder.appendingPathComponent(name)
        var refused: NSError?, broken: Error?
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forReplacing, error: &refused) { u in
            do { try d.write(to: u, options: .atomic) } catch { broken = error }
        }
        // لا نقول إنها وصلت حتى نراها كاملة في مكانها
        guard refused == nil, broken == nil, (try? fm.attributesOfItem(atPath: file.path)[.size] as? Int) == d.count else { throw Failure.closed }
        var all = made.filter { $0 != name } + [name]
        while all.count > 3 { try? fm.removeItem(at: folder.appendingPathComponent(all.removeFirst())) }
        return all
    }
}

/// متى وصلت آخر نسخة: «اليوم 4:39 ص»
func momentText(_ d: Date) -> String {
    let c = Calendar(identifier: .gregorian), t = clock(d, nil)
    let day = c.isDateInToday(d) ? L("اليوم") : c.isDateInYesterday(d) ? L("أمس") : dateText(d)
    return day + " " + t.time + (t.mark.isEmpty ? "" : " " + t.mark)
}

struct AutoCopyView: View {
    @EnvironmentObject private var vault: Vault
    @ObservedObject private var copy = AutoCopy.shared
    @State private var password = ""
    @State private var again = ""
    @State private var starting = false
    @State private var stopping = false
    @State private var note: String?
    @FocusState private var field: Int?

    var body: some View {
        Form { if let p = copy.plan, !starting { running(p) } else { setup } }
            .navigationTitle(L("النسخ التلقائي")).navigationBarTitleDisplayMode(.inline)
            .overlay { if starting { ProgressView().controlSize(.large).padding(26).glassPlate() } }
            .alert(L("خزنة"), isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button(L("حسنًا")) {} } message: { Text(note ?? "") }
    }

    // MARK: قبل التشغيل

    @ViewBuilder private var setup: some View {
        Section {
            Label(L("كل تغيير في وثائقك يُحفظ وحده"), systemImage: "arrow.triangle.2.circlepath")
            Label(L("مشفّر بكلمة سر لا يعرفها غيرك"), systemImage: "lock.fill")
            Label(L("تبقى آخر ثلاث نسخ"), systemImage: "square.stack")
        }
        Section {
            SecureField(L("كلمة السر، ستة أحرف على الأقل"), text: $password).focused($field, equals: 1).submitLabel(.next).onSubmit { field = 2 }.accessibilityIdentifier("copy-password")
            SecureField(L("أعد كتابتها"), text: $again).focused($field, equals: 2).submitLabel(.done).accessibilityIdentifier("copy-again")
        } header: { Text(L("كلمة السر")) } footer: { Text(L("بدونها لا يفتح النسخة أحد، ولا يمكن استرجاعها إن نسيتها. اكتبها في مكان تثق به.")) }
        Section {
            Button { Task { await begin() } } label: { Label(L("اختر المجلد وابدأ"), systemImage: "folder.badge.plus").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                .glassyMain().disabled(starting || vault.docs.isEmpty)
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                .accessibilityIdentifier("copy-start")
        } footer: { Text(L("اختر مجلدًا في سحابة أبل، فتبقى النسخة ولو ضاع الهاتف أو حُذفت خزنة.")) }
    }

    private func begin() async {
        guard password.count >= 6 else { note = L("كلمة السر قصيرة. اكتب ستة أحرف على الأقل."); return }
        guard password == again else { note = L("الكلمتان غير متطابقتين. أعد كتابة الثانية."); again = ""; field = 2; return }
        field = nil
        guard await FaceGate.ask(L("لتشغيل النسخ التلقائي")) == .ok, let u = await Native.folder() else { return }
        starting = true
        note = await copy.start(password: password, in: u, vault)
        withAnimation { starting = false }
        haptic(note == nil ? .success : .error)
        if note == nil { password = ""; again = "" }
    }

    // MARK: وهو يعمل

    @ViewBuilder private func running(_ p: AutoCopy.Plan) -> some View {
        let bad = p.trouble != nil
        Section {
            HStack(spacing: 14) {
                Image(systemName: bad ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 32)).foregroundStyle(bad ? .orange : .green)
                VStack(alignment: .leading, spacing: 3) {
                    Text(bad ? L("توقّف النسخ") : copy.busy ? L("يُحفظ الآن") : p.due ? L("تغيير لم يُحفظ بعد") : L("وثائقك محفوظة")).font(.headline)
                    Text(p.trouble ?? p.last.map { L("آخر نسخة: %@", momentText($0)) } ?? "").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 6)
            .accessibilityElement(children: .combine).accessibilityIdentifier("copy-state")
            row(L("المجلد"), L(p.name))
            row(L("الوثائق في النسخة"), digits(p.count))
        } footer: {
            Text(p.cloud ? L("النسخة في سحابة أبل، فتبقى ولو ضاع الهاتف.") : L("إن كان هذا المجلد داخل الهاتف فقط، ضاعت النسخة إذا ضاع الهاتف. الأفضل مجلد في سحابة أبل."))
        }
        Section {
            Button { Task { await copy.again(vault); haptic(copy.plan?.trouble == nil ? .success : .error) } } label: { Label(L("احفظ نسخة الآن"), systemImage: "arrow.clockwise") }
            Button { Task { await move() } } label: { Label(L("غيّر المجلد"), systemImage: "folder") }
        }
        .disabled(copy.busy)
        Section {
            Button(L("أوقف النسخ التلقائي"), role: .destructive) { stopping = true }
                .confirmationDialog(L("تتوقف النسخ الجديدة. النسخ المحفوظة تبقى في مجلدها."), isPresented: $stopping, titleVisibility: .visible) {
                    Button(L("أوقف"), role: .destructive) { withAnimation { copy.stop() } }
                    Button(L("إلغاء"), role: .cancel) {}
                }
        } footer: { Text(L("للاسترجاع: الإعدادات، ثم «استرجع من نسخة»، ثم كلمة السر نفسها.")) }
    }
    private func row(_ a: String, _ b: String) -> some View { HStack { Text(a); Spacer(minLength: 12); Text(b).foregroundStyle(.secondary).lineLimit(1) } }

    private func move() async {
        guard await FaceGate.ask(L("لتغيير مجلد النسخ")) == .ok, let u = await Native.folder() else { return }
        note = await copy.use(u, vault)
        haptic(note == nil ? .success : .error)
    }
}
