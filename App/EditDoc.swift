import PDFKit
import PhotosUI
import SwiftUI

struct EditDoc: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss

    @State var doc: Doc
    let isNew: Bool
    var chooseKind = false
    var saved: ((Doc) -> Void)?

    @State private var pdf: Data?               // ملف جديد أو معدّل. فارغ: لم يتغيّر
    @State private var raw: Data?               // الصفحات نفسها كما صُوّرت، قبل الضبط
    @State private var looks: [Look] = []       // ضبط كل صفحة
    @State private var adjusting = false
    @State private var photo = false            // صفحات مصوّرة، فيفيدها الضبط
    @State private var thumbs: [UIImage] = []
    @State private var cover: UIImage?
    @State private var newCover: UIImage?
    @State private var busy = false
    @State private var photos: [PhotosPickerItem] = []
    @State private var coverPhoto: PhotosPickerItem?
    @State private var hasExpiry = false
    @State private var expiry = Date()
    @State private var note: String?
    @State private var readNote = false
    @State private var reading = false
    @State private var unread = false
    @State private var ready = false
    @State private var auto = ""                // الاسم كما جاء من اسم الملف، أو كما كان
    @State private var studio = false
    @State private var chosen = false           // اخترت النوع أو الدولة بيدك
    @State private var stamped = false          // بلد الجواز من سطوره المقروءة: غلافه منه، ولا يتغيّر
    @State private var flights: [Flight] = []
    @State private var rail: Rail?

    var body: some View {
        NavigationStack {
            Form {
                if chooseKind || !isNew {
                    Section {
                        Picker(L("النوع"), selection: Binding(get: { doc.kind }, set: { doc.kind = $0; chosen = true })) {
                            ForEach(DocKind.allCases) { k in Label(k.name, systemImage: k.icon).tag(k) }
                        }
                        // أنواع أدق، ولكل منها غلافه وخاناته
                        Menu {
                            ForEach(Breed.allCases) { b in Button(L(b.title), systemImage: b.icon) { tap(.light); withAnimation { doc.become(b); chosen = true } } }
                        } label: { HStack { Text(L("نوع أدق")).foregroundStyle(.primary); Spacer(); Text(Breed.of(doc).map { L($0.title) } ?? L("اختر")).foregroundStyle(.secondary); Image(systemName: "chevron.up.chevron.down").font(.footnote).foregroundStyle(.secondary) } }
                            .accessibilityIdentifier("breed")
                        .onChange(of: doc.kind) { _, k in
                            if isNew { doc.sensitive = k.sensitive }
                            if k == .ticket, flights.isEmpty { flights = [Flight()] }
                        }
                    }
                }
                if doc.kind == .transit { TransitEditor(pass: $doc.ride) }
                pagesSection
                if doc.kind == .ticket {
                    // طائرة أو قطار في الخانة نفسها. نعرفها وحدنا من الصورة، وهذه لمن يكتب بيده
                    Section {
                        Picker(L("وسيلة السفر"), selection: Binding(get: { rail != nil }, set: { on in withAnimation { rail = on ? rail ?? Rail() : nil } })) {
                            Text(L("الطائرة")).tag(false)
                            Text(L("القطار")).tag(true)
                        }
                        .pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets()).accessibilityIdentifier("ride")
                    }
                    if let r = Binding($rail) { RailEditor(rail: r); linked } else { FlightsEditor(flights: $flights) }
                }
                Section {
                    TextField(doc.formal, text: $doc.title)
                    HStack {
                        TextField(L("الاسم الكامل"), text: $doc.holder).textContentType(.name)
                        // من تحفظ وثائقهم: لمسة بدل الكتابة
                        let known = People.folk(vault.docs).map(\.name).filter { !$0.isEmpty && $0 != doc.holder }
                        if !known.isEmpty { Menu { ForEach(known, id: \.self) { n in Button(n) { doc.holder = n } } } label: { Image(systemName: "person.2.fill") }.accessibilityLabel(L("شخص محفوظ")).accessibilityIdentifier("known") }
                    }
                    TextField(doc.kind == .ticket || doc.kind == .hotel ? L("رقم الحجز") : L("الرقم"), text: $doc.number).autocorrectionDisabled().textInputAutocapitalization(.characters)
                    if doc.kind == .passport, stamped, let n = Nation.named(doc.country) { issuer(n) } else if Nation.kinds.contains(doc.kind) { nationPicker }
                    if doc.kind != .ticket { Toggle(doc.kind == .hotel ? L("له تاريخ مغادرة") : L("لها تاريخ انتهاء"), isOn: $hasExpiry.animation()) }
                    if hasExpiry, doc.kind != .ticket {
                        DatePicker(L("تنتهي في"), selection: $expiry, displayedComponents: .date)
                            .environment(\.calendar, Calendar(identifier: .gregorian))
                    }
                } header: { Text(L("البيانات")) } footer: {
                    if unread { Text(L("لم نتمكن من قراءة البيانات من هذه الصورة. اكتبها بنفسك، أو جرّب صورة أوضح.")) }
                    if readNote { Text(L("قرأنا هذه البيانات من صورة الوثيقة داخل هاتفك. تأكد منها قبل الحفظ.")) }
                }
                if doc.kind != .ticket, doc.kind != .hotel { FactsEditor(facts: $doc.facts, hints: Breed.wants(doc)) }
                Section {
                    Toggle(isOn: $doc.sensitive) { Label(L("تُفتح ببصمة الوجه"), systemImage: "faceid") }
                } footer: {
                    Text(doc.sensitive ? L("تبقى داخل خزنة فقط، ولا تظهر في تطبيق الملفات.") : L("تظهر أيضًا في تطبيق الملفات، داخل مجلد خزنة."))
                }
                coverSection
                contactSection
            }
            .navigationTitle(isNew ? (chooseKind ? L("وثيقة جديدة") : doc.kind.name) : L("تعديل"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("حفظ"), action: save).disabled(busy || (isNew && pdf == nil && !typed && doc.kind != .transit)).fontWeight(.semibold)
                }
            }
            .overlay { if busy { VStack(spacing: 12) { ProgressView().controlSize(.large); if reading { Text(L("نقرأ الوثيقة…")).font(.footnote) } }.padding(26).glassPlate() } }
            .alert(L("خزنة"), isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button(L("حسنًا")) {} } message: { Text(note ?? "") }
            .onChange(of: photos) { _, l in
                guard !l.isEmpty else { return }
                photos = []
                Task { await add(photos: l) }
            }
            .onChange(of: coverPhoto) { _, p in
                guard let p else { return }
                coverPhoto = nil
                Task { await setCover(p) }
            }
        }
        .interactiveDismissDisabled(pdf != nil)
        .sheet(isPresented: $adjusting) {
            if let r = raw { Adjust(kind: doc.kind, raw: r, looks: looks) { l, out in 
                looks = l
                pdf = out
                Task { thumbs = await Task.detached { Paper.images(out, limit: 30, side: 400) }.value }
                return true
            } }
        }
        .task { await begin() }
    }

    /// قرأناها من الجواز نفسه
    private func issuer(_ n: Nation) -> some View {
        HStack(spacing: 10) {
            Text(L("الدولة"))
            Spacer()
            FlagBadge(nation: n, size: 24)
            Text(n.label).foregroundStyle(.secondary)
            Image(systemName: "lock.fill").font(.footnote).foregroundStyle(.tertiary)
        }
        .accessibilityElement(children: .combine).accessibilityIdentifier("nation-fixed")
    }

    private var nationPicker: some View {
        Picker(L("الدولة"), selection: Binding(get: { Nation.named(doc.country)?.name ?? doc.country }, set: { doc.country = $0; chosen = true })) {
            Text(L("غير محددة")).tag("")
            if !doc.country.isEmpty, Nation.named(doc.country) == nil { Text(doc.country).tag(doc.country) }
            ForEach(Nation.all) { n in
                HStack(spacing: 12) { FlagBadge(nation: n, size: 26); Text(n.label) }.tag(n.name)
            }
        }
        .pickerStyle(.navigationLink)
        .accessibilityIdentifier("nation")
    }

    /// القطار جزء من سفرة عندك: نقولها قبل الحفظ
    @ViewBuilder private var linked: some View {
        let mine: Doc = { var d = doc; d.rail = rail; return d }()
        if rail?.depart != nil, let h = Trips.host(mine, vault.docs.filter { $0.id != doc.id } + [mine]) {
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("في سفرة %@ نفسها", h.flight.toCity)).fontWeight(.medium)
                        Text(L("ربطناه بالطائرة من التاريخ والمدينة.")).font(.footnote).foregroundStyle(.secondary)
                    }
                } icon: { Image(systemName: "link").foregroundStyle(Color.accentColor) }
            }
            .accessibilityIdentifier("linked")
        }
    }

    /// تذكرة كتبتها بيدك: يكفي المطاران والتاريخ
    private var typed: Bool { doc.kind == .ticket && rail != nil ? rail!.start != nil && rail!.end != nil && rail!.depart != nil : doc.kind == .ticket && flights.first.map { !$0.from.isEmpty && !$0.to.isEmpty && $0.depart != nil } == true }

    private func begin() async {
        guard !ready else { return }
        ready = true
        auto = doc.title
        if isNew { doc.sensitive = doc.kind.sensitive }
        if let e = doc.expiry { hasExpiry = true; expiry = e }
        flights = doc.flights ?? (doc.kind == .ticket ? [Flight()] : [])
        rail = doc.rail
        if !isNew {
            cover = vault.cover(doc)
            if doc.kind == .passport, doc.known != Origin.hand, let m = MRZ.parse(vault.text[doc.id] ?? []), let n = Nation.named(m.country) { stamped = n == Nation.named(doc.country) }
            let u = vault.url(doc)
            thumbs = await Task.detached { Paper.images(u, limit: 30, side: 400) }.value
            photo = await Task.detached { (try? Data(contentsOf: u)).map { Paper.text($0).isEmpty } ?? false }.value && !thumbs.isEmpty
        }
    }

    /// أول تغيير في صفحات وثيقة محفوظة: نبدأ من الأصل، لا من النسخة المضبوطة
    private func take() {
        guard raw == nil, !isNew, let o = vault.origin(doc) else { return }
        raw = o
        looks = doc.looks ?? []
        let n = Develop.pages(o)
        if looks.count != n { looks = (0..<n).map { looks.indices.contains($0) ? looks[$0] : .raw } }
    }
    /// من الأصل وضبطه إلى الملف والصور المصغّرة
    private func develop() async {
        guard let r = raw else { return }
        let l = looks
        let (out, small, plain) = await Task.detached(priority: .userInitiated) { () -> (Data?, [UIImage], Bool) in
            let out = Develop.pdf(r, l)
            return (out, Paper.images(out ?? r, limit: 30, side: 400), Paper.text(r).isEmpty)
        }.value
        if out == nil { looks = l.map { _ in .raw } }
        pdf = out ?? r
        withAnimation { thumbs = small; photo = plain && !small.isEmpty }
    }

    // MARK: الصفحات

    private var pagesSection: some View {
        Section {
            if !thumbs.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(Array(thumbs.enumerated()), id: \.offset) { i, im in
                            Image(uiImage: im).resizable().scaledToFit().frame(height: 118)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.primary.opacity(0.12), lineWidth: 0.5) }
                                .overlay(alignment: .topTrailing) {
                                    if thumbs.count > 1 {
                                        Button { remove(i) } label: { Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.6)).font(.title3).padding(6) }
                                            .buttonStyle(.plain).accessibilityLabel(L("احذف الصفحة %@", digits(i + 1)))
                                    }
                                }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.hidden)
            }
            if photo, !busy {
                Button { take(); adjusting = raw != nil } label: { Label(L("ضبط الصورة"), systemImage: "slider.horizontal.3") }.accessibilityIdentifier("adjust")
            }
            if Native.canScan {
                Button { Task { await append(images: Native.scan(), scanned: true) } } label: { Label(thumbs.isEmpty ? L("امسح بالكاميرا") : L("امسح صفحة أخرى"), systemImage: "doc.viewfinder") }
            }
            Button { Task { if let u = await Native.file([.pdf, .image]) { await add(files: [u]) } } } label: { Label(L("من الملفات"), systemImage: "folder") }
            PhotosPicker(selection: $photos, maxSelectionCount: 12, matching: .images) { Label(L("من الصور"), systemImage: "photo.on.rectangle") }
        } header: { Text(thumbs.isEmpty ? L("الوثيقة") : pagesText(thumbs.count)) } footer: {
            if thumbs.isEmpty, doc.kind == .transit { Text(L("صورتها اختيارية، يكفي أن تكتب رقمها.")) }
            else if thumbs.isEmpty, doc.kind == .passport { Text(L("صوّر الصفحة التي فيها صورتك كما جاءت. تُعدَّل وتُقص وحدها على مقاس الجواز، ١٢٫٥ × ٨٫٨ سم.").westernIfNeeded) }
            else if looks.contains(where: { $0 != .raw }) { Text(L("أزلنا الظل وصفرة الضوء وما حول الصفحة. الأصل محفوظ، وترجع إليه من «ضبط الصورة».")) }
        }
    }

    private func append(images: [UIImage], scanned: Bool = false) async {
        guard !images.isEmpty else { return }
        busy = true
        reading = true
        defer { busy = false; reading = false }
        let kind = doc.kind == .other ? nil : doc.kind
        let new = await Task.detached(priority: .userInitiated) { Paper.pdf(images.map { Straighten.run($0, kind: kind, scanned: scanned) }) }.value
        await append(new, shot: true)
    }

    /// shot: صفحات صوّرتها، فنضبطها وحدنا إذا كانت جوازًا أو بطاقة
    private func append(_ data: Data, shot: Bool = false) async {
        take()
        let base = raw, first = base == nil
        let all = await Task.detached(priority: .userInitiated) { Paper.merge(base, data) }.value
        guard let all else { note = L("تعذّرت قراءة هذا الملف. إذا كان محميًا بكلمة سر، فأزلها ثم أعد المحاولة."); return }
        raw = all
        let old = looks.count
        looks += [Look](repeating: .raw, count: max(0, Develop.pages(all) - old))
        if shot { looks = Develop.auto(all, looks, doc.kind, from: old) }
        await develop()
        if first { await readData(all, shot: shot) }
    }

    private func add(files: [URL]) async {
        busy = true
        defer { busy = false }
        for u in files {
            let open = u.startAccessingSecurityScopedResource()
            let d = await Task.detached { try? Data(contentsOf: u) }.value
            if open { u.stopAccessingSecurityScopedResource() }
            guard let d else { note = L("تعذّر فتح الملف."); continue }
            if let im = UIImage(data: d) { await append(images: [im], scanned: EditDoc.isScreenshot(d, im)) } else { let cut = await refit(d, doc.kind); await append(cut ?? d, shot: cut != nil) }
            if pdf != nil, isNew, doc.title.isEmpty, doc.kind == .other { doc.title = u.deletingPathExtension().lastPathComponent; auto = doc.title }
        }
    }

    private func add(photos l: [PhotosPickerItem]) async {
        busy = true
        defer { busy = false }
        var ims: [UIImage] = [], flat = true
        for p in l { if let d = try? await p.loadTransferable(type: Data.self), let im = UIImage(data: d) { ims.append(im); flat = flat && EditDoc.isScreenshot(d, im) } }
        if ims.isEmpty { note = L("تعذّرت قراءة الصور المختارة.") } else { await append(images: ims, scanned: flat) }
    }
    /// لقطة شاشة: مستقيمة أصلًا، والقص يضيع نصفها
    static func isScreenshot(_ d: Data, _ im: UIImage) -> Bool { d.starts(with: [0x89, 0x50, 0x4E, 0x47]) || im.size.height / max(im.size.width, 1) > 1.95 }

    private func refit(_ d: Data, _ k: DocKind) async -> Data? {
        guard k == .other || k.millimeters != nil else { return nil }
        reading = true
        defer { reading = false }
        return await Task.detached(priority: .userInitiated) { Straighten.refit(d, k) }.value
    }

    private func remove(_ i: Int) {
        take()
        guard let r = raw, let out = Paper.removing(i, from: r) else { return }
        raw = out
        if looks.indices.contains(i) { looks.remove(at: i) }
        withAnimation { _ = thumbs.remove(at: i) }
        busy = true
        Task { await develop(); busy = false }
    }

    /// يعبّي ما استطاع قراءته من الصورة. لا يغيّر ما كتبته أنت
    private func readData(_ d: Data, shot: Bool) async {
        reading = true
        defer { reading = false }
        let ims = await Task.detached(operation: { Paper.images(d, limit: 3, side: 2400) }).value
        let r = await DocReader.read(ims, hint: doc.kind == .other ? nil : doc.kind, text: Paper.text(d))
        withAnimation {
            if isNew, doc.kind == .other, let k = r.kind { doc.kind = k; doc.sensitive = k.sensitive }
            if doc.holder.isEmpty { doc.holder = r.holder }
            if doc.number.isEmpty { doc.number = r.number }
            if r.stamped, doc.kind == .passport, let n = Nation.named(r.country) { doc.country = n.name; stamped = true; chosen = false } else if doc.country.isEmpty { doc.country = r.country }
            if !hasExpiry, let e = r.expiry { hasExpiry = true; expiry = e }
            if !r.codes.isEmpty { doc.codes = r.codes }
            if !r.flights.isEmpty, flights.allSatisfy(\.isEmpty) { flights = r.flights; rail = nil }
            if let x = r.rail, flights.allSatisfy(\.isEmpty), rail?.depart == nil { rail = x }
            readNote = !r.isEmpty
            unread = r.isEmpty && doc.kind != .other
        }
        // عرفنا الآن أنها بطاقة: نقصها على مقاسها
        guard doc.kind.millimeters != nil, let mine = raw else { return }
        let fixed = await refit(mine, doc.kind)
        if let fixed { raw = fixed }
        let now = shot || fixed != nil ? Develop.auto(fixed ?? mine, looks, doc.kind) : looks
        if fixed != nil || now != looks { looks = now; await develop() }
    }

    // MARK: الغلاف وجهة الاتصال

    private var coverSection: some View {
        Section {
            CardFace(doc: doc, cover: newCover ?? (doc.hasCover ? cover : nil))
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
            if doc.kind != .passport { coverTools }
        } header: { Text(L("الغلاف")) } footer: { if doc.kind == .passport { Text(L("غلاف كل جواز من بلده، ولا يتغيّر.")) } }
        .sheet(isPresented: $studio) { Studio(given: doc, cover: newCover ?? (doc.hasCover ? cover : nil)) { doc.wear($0, since: $1) } }
    }
    @ViewBuilder private var coverTools: some View {
            if doc.wears { Button { studio = true } label: { Label(L("شكل البطاقة"), systemImage: "paintpalette") } }
            PhotosPicker(selection: $coverPhoto, matching: .images) { Label(L("غلاف من الصور"), systemImage: "photo") }
            if Native.canScan {
                Button {
                    Task { if let im = await Native.scan().first { apply(cover: im) } }
                } label: { Label(L("صوّر الغلاف الحقيقي"), systemImage: "camera") }
            }
            if newCover != nil || doc.hasCover {
                Button(L("ارجع إلى الغلاف الأصلي"), role: .destructive) { newCover = nil; doc.hasCover = false; doc.tint = nil }
            }
    }

    private func setCover(_ p: PhotosPickerItem) async {
        guard let d = try? await p.loadTransferable(type: Data.self), let im = UIImage(data: d) else { note = L("تعذّرت قراءة الصورة."); return }
        apply(cover: await Task.detached { Paper.cropped(im) ?? im }.value)
    }
    private func apply(cover im: UIImage) {
        let s = Paper.shrink(im, to: 1500)
        newCover = s
        doc.guise = nil                     // صورة جديدة: هي الغلاف
        doc.tint = Paper.mainColor(s)
    }

    private var contactSection: some View {
        Section {
            if let n = doc.contactName {
                HStack {
                    Label(n, systemImage: "person.crop.circle")
                    Spacer()
                    Button(L("إزالة"), role: .destructive) { doc.contactName = nil; doc.contactPhone = nil }.buttonStyle(.borderless)
                }
            } else {
                Button {
                    Task { if let c = await Native.contact() { doc.contactName = c.name; doc.contactPhone = c.phone } }
                } label: { Label(L("اربط بجهة اتصال"), systemImage: "person.crop.circle.badge.plus") }
            }
        } footer: { Text(L("رقم تحتاجه مع هذه الوثيقة: القنصلية، شركة التأمين، البنك.")) }
    }

    private func save() {
        doc.expiry = hasExpiry && doc.kind != .ticket ? expiry : nil
        doc.rail = doc.kind == .ticket ? rail : nil
        doc.flights = doc.kind == .ticket && rail == nil ? flights.filter { !$0.isEmpty } : nil
        if let r = rail, doc.kind == .ticket { doc.start = r.depart }
        if pdf == nil, isNew, doc.kind == .ticket, let r = rail {
            pdf = Paper.note([r.name, r.number, r.depart.map { L("%1$@، %2$@", dayText($0, r.start?.tz), clock($0, r.start?.tz).time) } ?? "", doc.holder, doc.number].filter { !$0.isEmpty })
        }
        if pdf == nil, isNew, doc.kind == .ticket, let f = flights.first {
            pdf = Paper.note([doc.name, f.airline, f.number, f.depart.map { L("%1$@، %2$@", dayText($0, f.start?.tz), clock($0, f.start?.tz).time) } ?? "", doc.holder, doc.number].filter { !$0.isEmpty })
        }
        doc.title = doc.title.trimmingCharacters(in: .whitespacesAndNewlines)
        doc.facts = doc.facts?.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty && !($0.value.trimmingCharacters(in: .whitespaces).isEmpty && $0.day == nil) }
        if doc.kind == .transit {
            // بلا صورة: نرسم صفحتها من بياناتها، ونعيد رسمها كلما بدّلتها
            if pdf == nil, isNew || doc.pass?.drawn == true { doc.ride.drawn = true; pdf = TransitBack.page(doc) } else if pdf != nil { doc.ride.drawn = nil }
        } else { doc.pass = nil }
        if doc.title != auto { doc.titled = doc.title.isEmpty ? nil : true }
        // ما عرفناه أو اخترته أنت لا يُراجَع بعد الآن
        if chosen { doc.known = Origin.hand } else if !doc.country.isEmpty, doc.known != Origin.hand { doc.known = Origin.version }
        if pdf != nil {
            doc.looks = looks.allSatisfy { $0 == .raw } ? nil : looks
            doc.made = Develop.version
        }
        if vault.put(doc, pdf: pdf, cover: newCover, origin: raw) { haptic(.success); saved?(doc); dismiss() }
    }
}

/// محطتان وساعتان، والعربة والمقعد
struct RailEditor: View {
    @Binding var rail: Rail
    var body: some View {
        Section {
            pick(L("من"), $rail.from)
            pick(L("إلى"), $rail.to)
            TextField(L("رقم القطار"), text: $rail.number).autocorrectionDisabled().textInputAutocapitalization(.characters)
            time(L("الانطلاق"), $rail.depart, rail.start, Date())
            time(L("الوصول"), $rail.arrive, rail.end, rail.depart?.addingTimeInterval(7200) ?? Date())
            HStack { TextField(L("العربة"), text: $rail.coach); Divider(); TextField(L("المقعد"), text: $rail.seat).textInputAutocapitalization(.characters) }
        } header: { Text(rail.bus ? L("الحافلة") : L("القطار")) }
    }
    private func pick(_ t: String, _ code: Binding<String>) -> some View {
        NavigationLink { StationPicker(code: code) } label: {
            HStack { Text(t); Spacer(); if let a = Stations.get(code.wrappedValue) { Text(a.city).foregroundStyle(.secondary) } else { Text(L("اختر")).foregroundStyle(.tertiary) } }
        }
    }
    @ViewBuilder private func time(_ t: String, _ d: Binding<Date?>, _ a: Airport?, _ start: Date) -> some View {
        if d.wrappedValue != nil {
            DatePicker(t, selection: Binding(get: { d.wrappedValue ?? start }, set: { d.wrappedValue = $0 }))
                .environment(\.timeZone, a?.tz ?? .current).environment(\.calendar, Calendar(identifier: .gregorian))
        } else { Button { d.wrappedValue = start } label: { HStack { Text(t).foregroundStyle(.primary); Spacer(); Text(L("أضف")) } } }
    }
}

struct StationPicker: View {
    @Binding var code: String
    @Environment(\.dismiss) private var dismiss
    @State private var q = ""
    @State private var asking = false
    @State private var missed = false
    private var found: [Airport] { let f = Stations.plain(q); return Stations.all.filter { x in f.isEmpty || x.names.contains { $0.hasPrefix(f) || $0.contains(" " + f) } }.map(\.at) }
    var body: some View {
        List {
            ForEach(found, id: \.code) { a in
                Button { code = a.code; dismiss() } label: { HStack { Text(a.city).foregroundStyle(.primary); Spacer(); if a.code == code { Image(systemName: "checkmark") } } }
            }
            if q.count > 2, found.isEmpty {
                Button {
                    asking = true
                    Task { let c = await Stations.locate(q); asking = false; if let c { code = c; dismiss() } else { missed = true } }
                } label: { HStack { Label(L("ابحث عنها في الخرائط"), systemImage: "magnifyingglass"); Spacer(); if asking { ProgressView() } } }
                if missed { Text(L("لم نجد هذه المحطة.")).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .searchable(text: $q, placement: .navigationBarDrawer(displayMode: .always), prompt: L("اسم المحطة"))
        .navigationTitle(L("المحطة")).navigationBarTitleDisplayMode(.inline)
    }
}

/// رحلة أو أكثر، بتوقيت كل مطار
struct FlightsEditor: View {
    @Binding var flights: [Flight]
    var body: some View {
        ForEach(flights.indices, id: \.self) { i in
            if flights.indices.contains(i) { one($flights[i], i) }
        }
        Section { Button { withAnimation { flights.append(back) } } label: { Label(flights.count == 1 ? L("أضف رحلة العودة") : L("أضف رحلة"), systemImage: "plus") } }
    }
    private var back: Flight { flights.last.map { Flight(from: $0.to, to: $0.from) } ?? Flight() }

    private func one(_ f: Binding<Flight>, _ i: Int) -> some View {
        Section {
            pick(L("من"), f.from)
            pick(L("إلى"), f.to)
            TextField(L("رقم الرحلة"), text: f.number).autocorrectionDisabled().textInputAutocapitalization(.characters)
            time(L("الإقلاع"), f.depart, f.wrappedValue.start, Date())
            time(L("الوصول"), f.arrive, f.wrappedValue.end, f.wrappedValue.depart?.addingTimeInterval(7200) ?? Date())
            time(L("الصعود إلى الطائرة"), f.boarding, f.wrappedValue.start, f.wrappedValue.depart?.addingTimeInterval(-2400) ?? Date())
            HStack { TextField(L("المقعد"), text: f.seat).textInputAutocapitalization(.characters); Divider(); TextField(L("البوابة"), text: f.gate).textInputAutocapitalization(.characters) }
            if flights.count > 1 { Button(L("احذف هذه الرحلة"), role: .destructive) { withAnimation { _ = flights.remove(at: i) } } }
        } header: { Text(flights.count == 1 ? L("الرحلة") : L("الرحلة %@", digits(i + 1))) } footer: { if i == 0 { Text(L("كل وقت بتوقيت مطاره، كما هو مكتوب في التذكرة.")) } }
    }
    private func pick(_ t: String, _ code: Binding<String>) -> some View {
        NavigationLink { AirportPicker(code: code) } label: {
            HStack {
                Text(t)
                Spacer()
                if let a = Airports.get(code.wrappedValue) { Text(a.city + " " + ltr(a.code)).foregroundStyle(.secondary) } else { Text(L("اختر")).foregroundStyle(.tertiary) }
            }
        }
    }
    @ViewBuilder private func time(_ t: String, _ d: Binding<Date?>, _ a: Airport?, _ start: Date) -> some View {
        if d.wrappedValue != nil {
            HStack {
                DatePicker(t, selection: Binding(get: { d.wrappedValue ?? start }, set: { d.wrappedValue = $0 }))
                    .environment(\.timeZone, a?.tz ?? .current).environment(\.calendar, Calendar(identifier: .gregorian))
                Button { d.wrappedValue = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }.buttonStyle(.borderless).accessibilityLabel(L("امسح %@", t))
            }
        } else { Button { d.wrappedValue = start } label: { HStack { Text(t).foregroundStyle(.primary); Spacer(); Text(L("أضف")) } } }
    }
}

struct AirportPicker: View {
    @Binding var code: String
    @Environment(\.dismiss) private var dismiss
    @State private var q = ""
    var body: some View {
        List(Airports.search(q), id: \.code) { a in
            Button { code = a.code; dismiss() } label: {
                HStack { Text(a.city).foregroundStyle(.primary); Spacer(); Text(a.code).foregroundStyle(.secondary).monospaced(); if a.code == code { Image(systemName: "checkmark") } }
            }
        }
        .searchable(text: $q, placement: .navigationBarDrawer(displayMode: .always), prompt: L("المدينة أو رمز المطار"))
        .navigationTitle(L("المطار")).navigationBarTitleDisplayMode(.inline)
    }
}

/// معلومات الوثيقة: ما قرأناه منها، وما تزيده أنت
private struct FactsEditor: View {
    @Binding var facts: [Fact]?
    var hints: [String] = []
    private func text(_ i: Int) -> Binding<String> {
        Binding(get: { facts?.indices.contains(i) == true ? facts![i].day != nil || facts![i].code != nil ? facts![i].shown : facts![i].value : "" },
                set: { v in guard facts?.indices.contains(i) == true, v != text(i).wrappedValue else { return }; facts![i].value = v; facts![i].day = nil; facts![i].code = nil })
    }
    private func name(_ i: Int) -> Binding<String> {
        Binding(get: { facts?.indices.contains(i) == true ? L(facts![i].name) : "" }, set: { v in guard facts?.indices.contains(i) == true, v != L(facts![i].name) else { return }; facts![i].name = v })
    }
    var body: some View {
        Section {
            ForEach(Array((facts ?? []).indices), id: \.self) { i in
                HStack(spacing: 10) {
                    TextField(L("الاسم"), text: name(i)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7).frame(width: 138, alignment: .leading)
                    Divider()
                    if facts?.indices.contains(i) == true, facts![i].day != nil {
                        DatePicker("", selection: Binding(get: { facts?.indices.contains(i) == true ? facts![i].day ?? Date() : Date() }, set: { if facts?.indices.contains(i) == true { facts![i].day = $0 } }), displayedComponents: .date)
                            .labelsHidden().environment(\.calendar, Calendar(identifier: .gregorian)).frame(maxWidth: .infinity, alignment: .leading)
                    } else { TextField(L("القيمة"), text: text(i)) }
                }
                .accessibilityIdentifier("fact-\(i)")
            }
            .onDelete { facts?.remove(atOffsets: $0) }
            Button { withAnimation { facts = (facts ?? []) + [Fact(name: "", value: "")] } } label: { Label(L("أضف معلومة"), systemImage: "plus") }.accessibilityIdentifier("fact-add")
            let left = hints.filter { h in facts?.contains { $0.name == h } != true }
            if !left.isEmpty {
                // ما يستحق أن يُكتب في هذا النوع
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(left, id: \.self) { h in
                            Button { tap(.light); withAnimation { facts = (facts ?? []) + [Fact(name: h, value: "", day: Breed.days.contains(h) ? Date() : nil)] } } label: { Label(L(h), systemImage: "plus").font(.footnote.weight(.medium)).padding(.horizontal, 11).frame(height: 34).background(Color.accentColor.opacity(0.13), in: Capsule()) }
                                .buttonStyle(.plain).foregroundStyle(Color.accentColor)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollIndicators(.hidden).listRowInsets(EdgeInsets(top: 9, leading: 0, bottom: 9, trailing: 0))
            }
        } header: { Text(L("معلومات أخرى")) }
    }
}
