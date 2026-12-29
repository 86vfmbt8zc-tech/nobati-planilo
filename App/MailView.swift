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
            .navigationTitle(L("جيميل")).navigationBarTitleDisplayMode(.inline)
            .alert(L("خزنة"), isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button(L("حسنًا")) {} } message: { Text(note ?? "") }
    }

    private var list: some View {
        List {
            if let heads {
                if heads.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L("لم نجد «%@» في بريدك", q)).font(.headline)
                            Text(L("بحثنا عنها بالعربية وبكلماتها الإيطالية والإنجليزية والألمانية والفرنسية. جرّب كلمة أقصر، أو اسم الشركة التي أرسلتها.")).font(.subheadline).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                    ideas
                } else { Section { ForEach(heads, id: \.uid) { message($0) } } header: { Text(L("الرسائل")) } footer: { Text(L("المس رسالة لتصير بطاقة.")) } }
            } else {
                ideas
                Section {
                    ForEach(inbox.found) { booking($0) }
                    if inbox.busy {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text(inbox.total == 0 ? L("أبحث في بريدك…") : L("أقرأ الرسائل: %1$@ من %2$@", digits(inbox.done), digits(inbox.total))).foregroundStyle(.secondary).monospacedDigit()
                        }
                    } else if let p = inbox.problem {
                        Text(p).foregroundStyle(.secondary)
                        Button(L("أعد المحاولة")) { Task { await inbox.scan(force: true) } }
                    } else if inbox.found.isEmpty { Text(L("لا حجوزات قادمة في بريدك.")).foregroundStyle(.secondary) }
                } header: { Text(L("حجوزاتك القادمة")) } footer: { if !inbox.found.isEmpty { Text(L("وجدناها في رسائل السنة الأخيرة. اضغط «أضف» لتصير بطاقة.")) } }
            }
        }
        .searchable(text: $q, placement: .navigationBarDrawer(displayMode: .always), prompt: L("ابحث بالعربية: قطار، فندق، تأمين"))
        .onSubmit(of: .search) { Task { await search() } }
        .onChange(of: q) { _, s in if s.isEmpty { heads = nil } }
        .overlay { if searching { ProgressView().controlSize(.large) } }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Text(inbox.user ?? "")
                    Button(L("ابحث من جديد"), systemImage: "arrow.clockwise") { Task { await inbox.scan(force: true) } }.disabled(inbox.busy)
                    Button(L("افصل البريد"), systemImage: "xmark.circle", role: .destructive) { inbox.unlink() }
                } label: { Image(systemName: "ellipsis") }.accessibilityLabel(L("خيارات البريد"))
            }
        }
        .task { await inbox.scan(force: inbox.found.isEmpty) }
        .refreshable { await inbox.scan(force: true) }
    }

    /// ما يبحث عنه الناس عادة، بلمسة بدل الكتابة
    private var ideas: some View {
        Section {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach([(L("قطار"), "tram.fill", "قطار"), (L("طائرة"), "airplane", "طائرة"), (L("فندق"), "bed.double.fill", "فندق"), (L("حافلة"), "bus.fill", "حافلة"), (L("تأمين"), "cross.case.fill", "تأمين"), (L("عقد"), "doc.text.fill", "عقد"), (L("راتب"), "banknote.fill", "راتب"), (L("فاتورة"), "eurosign.circle.fill", "فاتورة"), (L("طلبية"), "shippingbox.fill", "طلبية"), (L("موعد"), "calendar", "موعد")], id: \.2) { t in
                        Button { q = t.0; Task { await search(t.2) } } label: { Label(t.0, systemImage: t.1).font(.subheadline.weight(.medium)).padding(.horizontal, 13).frame(height: 38).background(Color.accentColor.opacity(0.12), in: Capsule()) }
                            .buttonStyle(.plain).foregroundStyle(Color.accentColor).accessibilityIdentifier("find-" + t.1)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            .disabled(searching)
        } header: { Text(L("ابحث بلمسة")) }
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
            if have { Label(L("عندك"), systemImage: "checkmark").labelStyle(.titleAndIcon).font(.subheadline).foregroundStyle(.secondary) }
            else if opening == d.id.uuidString { ProgressView() }
            else {
                Button(L("أضف")) { Task { await take(f.uids, d, d.id.uuidString) } }.glassyMain()
                    .disabled(opening != nil).accessibilityIdentifier("mail-add")
            }
        }
        .padding(.vertical, 4)
    }
    static func line(_ d: Doc) -> String {
        if let f = d.flights?.first(where: { !$0.over }) ?? d.flights?.first, let go = f.depart { let c = clock(go, f.start?.tz); return L("%1$@، %2$@%3$@", dayText(go, f.start?.tz), c.time, (c.mark.isEmpty ? "" : " " + c.mark)) }
        if let r = d.rail, let t = r.depart { return L("%1$@، %2$@", dayText(t, r.start?.tz), hourText(t, r.start?.tz)) }
        return d.start.map { dayText($0, nil) } ?? d.expiry.map(dateText) ?? ""
    }

    private func message(_ h: Imap.Head) -> some View {
        Button { Task { await take([h.uid], nil, String(h.uid)) } } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(h.subject.isEmpty ? L("بلا عنوان") : h.subject).foregroundStyle(.primary).lineLimit(2)
                    Text([h.sender, h.date.map { dayText($0, nil) } ?? ""].filter { !$0.isEmpty }.joined(separator: L("، "))).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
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
            if l.isEmpty { note = L("لم تعد هذه الرسالة في بريدك.") } else { got(.mail(l, known)) }
        } catch { note = error.localizedDescription }
    }
    private func search(_ word: String? = nil) async {
        let w = word ?? q
        guard !w.trimmingCharacters(in: .whitespaces).isEmpty, !searching else { return }
        searching = true
        defer { searching = false }
        do { let l = try await inbox.search(w); if !q.isEmpty { heads = l } } catch { note = error.localizedDescription }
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
                Text(L("مرة واحدة فقط، وبعدها تجد خزنة تذاكرك وحجوزاتك في بريدك وحدها.")).foregroundStyle(.secondary).padding(.horizontal, 4)
                card(1, L("افتح صفحة كلمات السر في قوقل"), drawing: page) {
                    Button { openURL(URL(string: "https://myaccount.google.com/apppasswords")!) } label: { Text(L("افتح الصفحة")).font(.headline).frame(maxWidth: .infinity, minHeight: 32) }
                        .glassy()
                    Text(L("إذا قالت لك «الإعداد غير متاح»، فعّل التحقق بخطوتين أولًا ثم ارجع إليها.")).font(.footnote).foregroundStyle(.secondary)
                    Button { openURL(URL(string: "https://myaccount.google.com/signinoptions/twosv")!) } label: { Text(L("فعّل التحقق بخطوتين")).font(.subheadline.weight(.medium)).frame(minHeight: 36) }
                }
                card(2, L("اكتب خزنة، اضغط إنشاء، ثم انسخ الحروف التي تظهر"), drawing: create) { EmptyView() }
                card(3, L("ارجع إلى هنا وألصقها"), drawing: EmptyView()) {
                    VStack(spacing: 10) {
                        field { TextField(L("بريدك في جيميل"), text: $name).keyboardType(.emailAddress).textContentType(.username).focused($at, equals: 0).submitLabel(.next).onSubmit { at = 1 }.accessibilityIdentifier("mail-user") }
                        field {
                            HStack {
                                SecureField(L("الستة عشر حرفًا"), text: $password).focused($at, equals: 1).submitLabel(.go).onSubmit { Task { await go() } }.accessibilityIdentifier("mail-pass")
                                if password.isEmpty { PasteButton(payloadType: String.self) { l in Task { @MainActor in password = l.first ?? "" } }.buttonBorderShape(.capsule).labelStyle(.titleOnly).controlSize(.small) }
                            }
                        }
                        if let p = inbox.problem { Text(p).font(.footnote).foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading) }
                        Button { Task { await go() } } label: {
                            ZStack { Text(L("اربط البريد")).font(.headline).opacity(inbox.busy ? 0 : 1); if inbox.busy { ProgressView().tint(Color(.systemBackground)) } }.frame(maxWidth: .infinity, minHeight: 36)
                        }
                        .glassyMain()
                        .disabled(inbox.busy || name.isEmpty || password.filter { !$0.isWhitespace }.count < 8).accessibilityIdentifier("mail-link")
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Label(L("قراءة فقط. خزنة لا ترسل رسالة ولا تحذفها ولا تعلّمها مقروءة."), systemImage: "eye")
                    Label(L("كلمة السر تبقى في هذا الهاتف، وتلغيها من الصفحة نفسها متى شئت."), systemImage: "lock")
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
        .panel(20)
    }

    // رسمان صغيران لما ستراه في صفحة قوقل
    private var page: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) { Image(systemName: "lock.fill").font(.caption2); Text(L("حسابك في قوقل")).font(.footnote) }
                .foregroundStyle(.secondary).padding(.horizontal, 12).frame(height: 30).frame(maxWidth: .infinity)
                .background(Color(.tertiarySystemGroupedBackground), in: Capsule()).environment(\.layoutDirection, .leftToRight)
            bar(0.62, 9); bar(0.86, 6); bar(0.74, 6)
        }
        .modifier(Mock())
    }
    private var create: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 9) {
                Text(L("خزنة")).font(.subheadline).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(.tertiary) }
                Text(L("إنشاء")).font(.footnote.bold()).foregroundStyle(.white).padding(.horizontal, 14).frame(height: 27).background(Color(red: 0.10, green: 0.45, blue: 0.91), in: Capsule())
            }
            Image(systemName: "arrow.forward").foregroundStyle(.tertiary)
            VStack(spacing: 7) {
                Text("••••  ••••\n••••  ••••").font(.system(.footnote, design: .monospaced).weight(.semibold)).multilineTextAlignment(.center).padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                Label(L("انسخ"), systemImage: "doc.on.doc").font(.caption).foregroundStyle(.secondary)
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
                Text(pass ? L("وصلت بطاقة الصعود في بريدك") : L("في بريدك: %@", found.doc.name)).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(more > 0 ? L("ومعه %@ لم تضفها", digits(more)) : [MailView.line(found.doc), found.doc.holder].filter { !$0.isEmpty }.joined(separator: L("، "))).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button(L("أضف"), action: open).buttonStyle(.bordered).buttonBorderShape(.capsule)
            Button(action: hide) { Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).frame(width: 30, height: 44) }.accessibilityLabel(L("لا تذكّرني بهذا"))
        }
        .padding(.leading, 14).padding(.trailing, 6).frame(minHeight: 60)
        .glassPlate(solid: true)
        .accessibilityIdentifier("mail-bar")
    }
}
