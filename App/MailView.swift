import SwiftUI

/// بريدك: الحجوزات التي وجدناها فيه، وأي رسالة تبحث عنها
struct MailView: View {
    @EnvironmentObject private var vault: Vault
    @ObservedObject private var inbox = Inbox.shared
    let got: (Given) -> Void

    @State private var q = ""
    @State private var heads: [Imap.Head]?
    @State private var searching = false
    @State private var opening: String?         // ما نجلبه الآن
    @State private var note: String?

    var body: some View {
        Group { if inbox.user == nil { MailLink() } else { list } }
            .navigationTitle("جيميل").navigationBarTitleDisplayMode(.inline)
            .alert("خزنة", isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button("حسنًا") {} } message: { Text(note ?? "") }
    }

    private var list: some View {
        List {
            if let heads {
                Section { ForEach(heads, id: \.uid) { message($0) } } header: { Text(heads.isEmpty ? "لا رسائل بهذا البحث" : "الرسائل") }
            } else {
                Section {
                    ForEach(inbox.found) { booking($0) }
                    if inbox.busy {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text(inbox.total == 0 ? "أبحث في بريدك…" : "أقرأ الرسائل: " + digits(inbox.done) + " من " + digits(inbox.total)).foregroundStyle(.secondary).monospacedDigit()
                        }
                    } else if let p = inbox.problem {
                        Text(p).foregroundStyle(.secondary)
                        Button("أعد المحاولة") { Task { await inbox.scan(force: true) } }
                    } else if inbox.found.isEmpty { Text("لا حجوزات قادمة في بريدك.").foregroundStyle(.secondary) }
                } header: { Text("حجوزاتك القادمة") } footer: { if !inbox.found.isEmpty { Text("وجدناها في رسائل السنة الأخيرة. اضغط «أضف» لتصير بطاقة.") } }
            }
        }
        .searchable(text: $q, placement: .navigationBarDrawer(displayMode: .always), prompt: "ابحث عن رسالة: تأمين، فندق، عقد")
        .onSubmit(of: .search) { Task { await search() } }
        .onChange(of: q) { _, s in if s.isEmpty { heads = nil } }
        .overlay { if searching { ProgressView().controlSize(.large) } }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Text(inbox.user ?? "")
                    Button("ابحث من جديد", systemImage: "arrow.clockwise") { Task { await inbox.scan(force: true) } }.disabled(inbox.busy)
                    Button("افصل البريد", systemImage: "xmark.circle", role: .destructive) { inbox.unlink() }
                } label: { Image(systemName: "ellipsis") }.accessibilityLabel("خيارات البريد")
            }
        }
        .task { await inbox.scan(force: inbox.found.isEmpty) }
        .refreshable { await inbox.scan(force: true) }
    }

    private func booking(_ f: Inbox.Found) -> some View {
        let have = vault.docs.first { $0.same(as: f.doc) }.map { !f.doc.adds(to: $0) } ?? false, d = f.doc
        return HStack(spacing: 13) {
            Image(systemName: d.kind.icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.gilt)
                .frame(width: 42, height: 42).background(d.color, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(d.name).font(.headline)
                Text(MailView.line(d)).font(.subheadline).foregroundStyle(.secondary)
                if !d.holder.isEmpty { Text(d.holder).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 4)
            if have { Label("عندك", systemImage: "checkmark").labelStyle(.titleAndIcon).font(.subheadline).foregroundStyle(.secondary) }
            else if opening == d.id.uuidString { ProgressView() }
            else {
                Button("أضف") { Task { await take(f.uids, d, d.id.uuidString) } }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).foregroundStyle(Color(.systemBackground))
                    .disabled(opening != nil).accessibilityIdentifier("mail-add")
            }
        }
        .padding(.vertical, 4)
    }
    static func line(_ d: Doc) -> String {
        if let f = d.flights?.first(where: { !$0.over }) ?? d.flights?.first, let go = f.depart { let c = clock(go, f.start?.tz); return dayText(go, f.start?.tz) + "، " + c.time + (c.mark.isEmpty ? "" : " " + c.mark) }
        return d.start.map { dayText($0, nil) } ?? d.expiry.map(dateText) ?? ""
    }

    private func message(_ h: Imap.Head) -> some View {
        Button { Task { await take([h.uid], nil, String(h.uid)) } } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(h.subject.isEmpty ? "بلا عنوان" : h.subject).foregroundStyle(.primary).lineLimit(2)
                    Text([h.sender, h.date.map { dayText($0, nil) } ?? ""].filter { !$0.isEmpty }.joined(separator: "، ")).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                if opening == String(h.uid) { ProgressView() } else { Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
            }
        }
        .disabled(opening != nil)
    }

    private func take(_ uids: [Int], _ known: Doc?, _ tag: String) async {
        opening = tag
        defer { opening = nil }
        do {
            let l = try await inbox.messages(uids)
            if l.isEmpty { note = "لم تعد هذه الرسالة في بريدك." } else { got(.mail(l, known)) }
        } catch { note = error.localizedDescription }
    }
    private func search() async {
        guard !q.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        searching = true
        defer { searching = false }
        do { heads = try await inbox.search(q) } catch { note = error.localizedDescription }
    }
}

/// الربط مرة واحدة: ثلاث خطوات مرسومة
private struct MailLink: View {
    @ObservedObject private var inbox = Inbox.shared
    @Environment(\.openURL) private var openURL
    @State private var name = ""
    @State private var password = ""
    @FocusState private var at: Int?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("مرة واحدة فقط، وبعدها تجد خزنة تذاكرك وحجوزاتك في بريدك وحدها.").foregroundStyle(.secondary).padding(.horizontal, 4)
                card(1, "افتح صفحة كلمات السر في قوقل", drawing: page) {
                    Button { openURL(URL(string: "https://myaccount.google.com/apppasswords")!) } label: { Text("افتح الصفحة").font(.headline).frame(maxWidth: .infinity, minHeight: 32) }
                        .buttonStyle(.bordered).buttonBorderShape(.roundedRectangle(radius: 13))
                    Text("إذا قالت لك «الإعداد غير متاح»، فعّل التحقق بخطوتين أولًا ثم ارجع إليها.").font(.footnote).foregroundStyle(.secondary)
                    Button { openURL(URL(string: "https://myaccount.google.com/signinoptions/twosv")!) } label: { Text("فعّل التحقق بخطوتين").font(.subheadline.weight(.medium)).frame(minHeight: 36) }
                }
                card(2, "اكتب خزنة، اضغط إنشاء، ثم انسخ الحروف التي تظهر", drawing: create) { EmptyView() }
                card(3, "ارجع إلى هنا وألصقها", drawing: EmptyView()) {
                    VStack(spacing: 10) {
                        field { TextField("بريدك في جيميل", text: $name).keyboardType(.emailAddress).textContentType(.username).focused($at, equals: 0).submitLabel(.next).onSubmit { at = 1 }.accessibilityIdentifier("mail-user") }
                        field {
                            HStack {
                                SecureField("الستة عشر حرفًا", text: $password).focused($at, equals: 1).submitLabel(.go).onSubmit { Task { await go() } }.accessibilityIdentifier("mail-pass")
                                if password.isEmpty { PasteButton(payloadType: String.self) { l in Task { @MainActor in password = l.first ?? "" } }.buttonBorderShape(.capsule).labelStyle(.titleOnly).controlSize(.small) }
                            }
                        }
                        if let p = inbox.problem { Text(p).font(.footnote).foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading) }
                        Button { Task { await go() } } label: {
                            ZStack { Text("اربط البريد").font(.headline).opacity(inbox.busy ? 0 : 1); if inbox.busy { ProgressView().tint(Color(.systemBackground)) } }.frame(maxWidth: .infinity, minHeight: 36)
                        }
                        .buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 14)).foregroundStyle(Color(.systemBackground))
                        .disabled(inbox.busy || name.isEmpty || password.filter { !$0.isWhitespace }.count < 8).accessibilityIdentifier("mail-link")
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Label("قراءة فقط. خزنة لا ترسل رسالة ولا تحذفها ولا تعلّمها مقروءة.", systemImage: "eye")
                    Label("كلمة السر تبقى في هذا الهاتف، وتلغيها من الصفحة نفسها متى شئت.", systemImage: "lock")
                }
                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(.systemGroupedBackground))
    }

    private func go() async {
        at = nil
        if await inbox.link(name, password) { password = ""; haptic(.success); await inbox.scan(force: true) } else { haptic(.error) }
    }

    private func field(@ViewBuilder _ v: () -> some View) -> some View {
        v().autocorrectionDisabled().textInputAutocapitalization(.never).padding(.horizontal, 14).frame(minHeight: 50)
            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func card(_ n: Int, _ t: String, drawing: some View, @ViewBuilder _ more: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline, spacing: 11) {
                Text(digits(n)).font(.headline).foregroundStyle(Color(.systemBackground)).frame(width: 26, height: 26).background(Color.accentColor, in: Circle())
                Text(t).font(.headline).fixedSize(horizontal: false, vertical: true)
            }
            drawing.accessibilityHidden(true)
            more()
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // رسمان صغيران لما ستراه في صفحة قوقل
    private var page: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) { Image(systemName: "lock.fill").font(.caption2); Text("حسابك في قوقل").font(.footnote) }
                .foregroundStyle(.secondary).padding(.horizontal, 12).frame(height: 30).frame(maxWidth: .infinity)
                .background(Color(.tertiarySystemGroupedBackground), in: Capsule()).environment(\.layoutDirection, .leftToRight)
            bar(0.62, 9); bar(0.86, 6); bar(0.74, 6)
        }
        .modifier(Mock())
    }
    private var create: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 9) {
                Text("خزنة").font(.subheadline).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(.tertiary) }
                Text("إنشاء").font(.footnote.bold()).foregroundStyle(.white).padding(.horizontal, 14).frame(height: 27).background(Color(red: 0.10, green: 0.45, blue: 0.91), in: Capsule())
            }
            Image(systemName: "arrow.forward").foregroundStyle(.tertiary)
            VStack(spacing: 7) {
                Text("••••  ••••\n••••  ••••").font(.system(.footnote, design: .monospaced).weight(.semibold)).multilineTextAlignment(.center).padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                Label("انسخ", systemImage: "doc.on.doc").font(.caption).foregroundStyle(.secondary)
            }
        }
        .modifier(Mock())
    }
    private func bar(_ w: CGFloat, _ h: CGFloat) -> some View { GeometryReader { g in Capsule().fill(.quaternary).frame(width: g.size.width * w, height: h) }.frame(height: h) }
    private struct Mock: ViewModifier {
        func body(content: Content) -> some View {
            content.padding(13).frame(maxWidth: .infinity).overlay { RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(.quaternary) }.dynamicTypeSize(.large)
        }
    }
}

/// فوق البطاقات: حجز في بريدك لم تضفه بعد
struct MailBar: View {
    let found: Inbox.Found
    let pass: Bool              // التذكرة عندك، ووصلت بطاقة صعودها
    let more: Int
    let open: () -> Void
    let hide: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "envelope.badge").font(.system(size: 18, weight: .medium)).foregroundStyle(Color.accentColor).frame(width: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(pass ? "وصلت بطاقة الصعود في بريدك" : "في بريدك: " + found.doc.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(more > 0 ? "ومعه " + digits(more) + " لم تضفها" : [MailView.line(found.doc), found.doc.holder].filter { !$0.isEmpty }.joined(separator: "، ")).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button("أضف", action: open).buttonStyle(.bordered).buttonBorderShape(.capsule)
            Button(action: hide) { Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).frame(width: 30, height: 44) }.accessibilityLabel("لا تذكّرني بهذا")
        }
        .padding(.leading, 14).padding(.trailing, 6).frame(minHeight: 60)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityIdentifier("mail-bar")
    }
}
