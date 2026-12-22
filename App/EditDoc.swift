import PDFKit
import PhotosUI
import SwiftUI

struct EditDoc: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss

    @State var doc: Doc
    let isNew: Bool
    var chooseKind = false
    var incoming: URL?

    @State private var pdf: Data?               // ملف جديد أو معدّل. فارغ: لم يتغيّر
    @State private var thumbs: [UIImage] = []
    @State private var cover: UIImage?
    @State private var newCover: UIImage?
    @State private var busy = false
    @State private var fromFiles = false
    @State private var photos: [PhotosPickerItem] = []
    @State private var coverPhoto: PhotosPickerItem?
    @State private var hasExpiry = false
    @State private var expiry = Date()
    @State private var note: String?
    @State private var readNote = false
    @State private var reading = false
    @State private var ready = false

    var body: some View {
        NavigationStack {
            Form {
                if chooseKind || !isNew {
                    Section {
                        Picker("النوع", selection: $doc.kind) {
                            ForEach(DocKind.allCases) { k in Label(k.name, systemImage: k.icon).tag(k) }
                        }
                        .onChange(of: doc.kind) { _, k in if isNew { doc.sensitive = k.sensitive } }
                    }
                }
                pagesSection
                Section {
                    TextField(doc.kind.name, text: $doc.title)
                    TextField("الاسم الكامل", text: $doc.holder).textContentType(.name)
                    TextField("الرقم", text: $doc.number).autocorrectionDisabled().textInputAutocapitalization(.characters)
                    if [.passport, .residence, .identity, .license].contains(doc.kind) { TextField("الدولة", text: $doc.country) }
                    Toggle("لها تاريخ انتهاء", isOn: $hasExpiry.animation())
                    if hasExpiry {
                        DatePicker("تنتهي في", selection: $expiry, displayedComponents: .date)
                            .environment(\.calendar, Calendar(identifier: .gregorian))
                    }
                } header: { Text("البيانات") } footer: {
                    if readNote { Text("قرأنا هذه البيانات من صورة الوثيقة داخل هاتفك. تأكد منها قبل الحفظ.") }
                }
                Section {
                    Toggle(isOn: $doc.sensitive) { Label("تُفتح ببصمة الوجه", systemImage: "faceid") }
                } footer: {
                    Text(doc.sensitive ? "تبقى داخل خزنة فقط، ولا تظهر في تطبيق الملفات." : "تظهر أيضًا في تطبيق الملفات، داخل مجلد خزنة.")
                }
                coverSection
                contactSection
            }
            .navigationTitle(isNew ? (chooseKind ? "وثيقة جديدة" : doc.kind.name) : "تعديل")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ", action: save).disabled(busy || (isNew && pdf == nil)).fontWeight(.semibold)
                }
            }
            .overlay { if busy { VStack(spacing: 12) { ProgressView().controlSize(.large); if reading { Text("نقرأ الوثيقة…").font(.footnote) } }.padding(26).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous)) } }
            .alert("خزنة", isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button("حسنًا") {} } message: { Text(note ?? "") }
            .fileImporter(isPresented: $fromFiles, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { r in
                if case .success(let l) = r { Task { await add(files: l) } }
            }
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
        .task { await begin() }
        .onChange(of: thumbs.isEmpty || !doc.sensitive) { _, free in
            if free { Curtain.guards.remove("edit") } else { Curtain.guards.insert("edit") }
        }
        .onDisappear { Curtain.guards.remove("edit") }
    }

    private func begin() async {
        guard !ready else { return }
        ready = true
        if isNew { doc.sensitive = doc.kind.sensitive }
        if let e = doc.expiry { hasExpiry = true; expiry = e }
        if !isNew {
            cover = vault.cover(doc)
            let u = vault.url(doc)
            thumbs = await Task.detached { Paper.images(u, limit: 30, side: 400) }.value
        }
        if let incoming { await add(files: [incoming]) }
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
                                            .buttonStyle(.plain).accessibilityLabel("احذف الصفحة \(digits(i + 1))")
                                    }
                                }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.hidden)
            }
            if Native.canScan {
                Button { Task { await append(images: Native.scan(), scanned: true) } } label: { Label(thumbs.isEmpty ? "امسح بالكاميرا" : "امسح صفحة أخرى", systemImage: "doc.viewfinder") }
            }
            Button { fromFiles = true } label: { Label("من الملفات", systemImage: "folder") }
            PhotosPicker(selection: $photos, maxSelectionCount: 12, matching: .images) { Label("من الصور", systemImage: "photo.on.rectangle") }
        } header: { Text(thumbs.isEmpty ? "الوثيقة" : pagesText(thumbs.count)) } footer: {
            if thumbs.isEmpty, doc.kind == .passport { Text("صوّر الصفحة التي فيها صورتك كما جاءت. تُعدَّل وتُقص وحدها على مقاس الجواز، ١٢٫٥ × ٨٫٨ سم.".westernIfNeeded) }
        }
    }

    private func append(images: [UIImage], scanned: Bool = false) async {
        guard !images.isEmpty else { return }
        busy = true
        reading = true
        defer { busy = false; reading = false }
        let kind = doc.kind == .other ? nil : doc.kind
        let new = await Task.detached(priority: .userInitiated) { Paper.pdf(images.map { Straighten.run($0, kind: kind, scanned: scanned) }) }.value
        await append(new)
    }

    private func append(_ data: Data) async {
        let base = pdf ?? (isNew ? nil : try? Data(contentsOf: vault.url(doc)))
        let first = base == nil
        let all = await Task.detached(priority: .userInitiated) { Paper.merge(base, data) }.value
        guard let all else { note = "تعذّرت قراءة هذا الملف. إذا كان محميًا بكلمة سر، فأزلها ثم أعد المحاولة."; return }
        pdf = all
        thumbs = await Task.detached { Paper.images(all, limit: 30, side: 400) }.value
        if first { await readData(all) }
    }

    private func add(files: [URL]) async {
        busy = true
        defer { busy = false }
        for u in files {
            let open = u.startAccessingSecurityScopedResource()
            let d = await Task.detached { try? Data(contentsOf: u) }.value
            if open { u.stopAccessingSecurityScopedResource() }
            guard let d else { note = "تعذّر فتح الملف."; continue }
            if let im = UIImage(data: d) { await append(images: [im]) } else { await append(d) }
            if pdf != nil, doc.title.isEmpty, doc.kind == .other { doc.title = u.deletingPathExtension().lastPathComponent }
        }
    }

    private func add(photos l: [PhotosPickerItem]) async {
        busy = true
        defer { busy = false }
        var ims: [UIImage] = []
        for p in l { if let d = try? await p.loadTransferable(type: Data.self), let im = UIImage(data: d) { ims.append(im) } }
        if ims.isEmpty { note = "تعذّرت قراءة الصور المختارة." } else { await append(images: ims) }
    }

    private func remove(_ i: Int) {
        guard let base = pdf ?? (try? Data(contentsOf: vault.url(doc))), let out = Paper.removing(i, from: base) else { return }
        pdf = out
        withAnimation { _ = thumbs.remove(at: i) }
    }

    /// يعبّي ما استطاع قراءته من الصورة. لا يغيّر ما كتبته أنت
    private func readData(_ d: Data) async {
        reading = true
        defer { reading = false }
        let ims = await Task.detached(operation: { Paper.images(d, limit: 3, side: 2400) }).value
        let r = await DocReader.read(ims, hint: doc.kind == .other ? nil : doc.kind)
        withAnimation {
            if isNew, doc.kind == .other, let k = r.kind { doc.kind = k; doc.sensitive = k.sensitive }
            if doc.holder.isEmpty { doc.holder = r.holder }
            if doc.number.isEmpty { doc.number = r.number }
            if doc.country.isEmpty { doc.country = r.country }
            if !hasExpiry, let e = r.expiry { hasExpiry = true; expiry = e }
            if !r.codes.isEmpty { doc.codes = r.codes }
            readNote = !r.isEmpty
        }
    }

    // MARK: الغلاف وجهة الاتصال

    private var coverSection: some View {
        Section {
            CardFace(doc: doc, cover: newCover ?? (doc.hasCover ? cover : nil))
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
            PhotosPicker(selection: $coverPhoto, matching: .images) { Label("غلاف من الصور", systemImage: "photo") }
            if Native.canScan {
                Button {
                    Task { if let im = await Native.scan().first { apply(cover: im) } }
                } label: { Label("صوّر الغلاف الحقيقي", systemImage: "camera") }
            }
            if newCover != nil || doc.hasCover {
                Button("ارجع إلى الغلاف الأصلي", role: .destructive) { newCover = nil; doc.hasCover = false; doc.tint = nil }
            }
        } header: { Text("الغلاف") }
    }

    private func setCover(_ p: PhotosPickerItem) async {
        guard let d = try? await p.loadTransferable(type: Data.self), let im = UIImage(data: d) else { note = "تعذّرت قراءة الصورة."; return }
        apply(cover: await Task.detached { Paper.cropped(im) ?? im }.value)
    }
    private func apply(cover im: UIImage) {
        let s = Paper.shrink(im, to: 1500)
        newCover = s
        doc.tint = Paper.mainColor(s)
    }

    private var contactSection: some View {
        Section {
            if let n = doc.contactName {
                HStack {
                    Label(n, systemImage: "person.crop.circle")
                    Spacer()
                    Button("إزالة", role: .destructive) { doc.contactName = nil; doc.contactPhone = nil }.buttonStyle(.borderless)
                }
            } else {
                Button {
                    Task { if let c = await Native.contact() { doc.contactName = c.name; doc.contactPhone = c.phone } }
                } label: { Label("اربط بجهة اتصال", systemImage: "person.crop.circle.badge.plus") }
            }
        } footer: { Text("رقم تحتاجه مع هذه الوثيقة: القنصلية، شركة التأمين، البنك.") }
    }

    private func save() {
        doc.expiry = hasExpiry ? expiry : nil
        doc.title = doc.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if vault.put(doc, pdf: pdf, cover: newCover) { haptic(.success); dismiss() }
    }
}
