import SwiftUI
import Vision

/// ما قد لا يلزم من يستلم النسخة
enum Secret: String, CaseIterable, Identifiable {
    case number, strip, code, birth, other, place, sign, face
    var id: String { rawValue }
    var title: String {
        switch self {
        case .number: return L("الرقم")
        case .strip: return L("سطور القارئ الآلي")
        case .code: return L("الرمز")
        case .birth: return L("تاريخ الميلاد")
        case .other: return L("أرقام أخرى")
        case .place: return L("العنوان")
        case .sign: return L("الإمضاء")
        case .face: return L("الصورة الشخصية")
        }
    }
    struct Spot: Identifiable, Equatable { let id = UUID(); let kind: Secret?; var box: CGRect }

    /// أماكنها في الصفحة. النسب من أعلى اليسار. ما لا نجده تغطيه أنت بإصبعك
    static func find(_ im: UIImage, number: String) -> [Spot] {
        guard let cg = Paper.shrink(im, to: 2000).cgImage else { return [] }
        let text = VNRecognizeTextRequest(), bars = VNDetectBarcodesRequest(), faces = VNDetectFaceRectanglesRequest()
        text.recognitionLevel = .accurate
        text.usesLanguageCorrection = false
        text.recognitionLanguages = ["en-US", "it-IT", "fr-FR", "de-DE"]
        #if targetEnvironment(simulator)
        bars.revision = VNDetectBarcodesRequestRevision1
        #endif
        try? VNImageRequestHandler(cgImage: cg).perform([text, bars, faces])
        func top(_ b: CGRect) -> CGRect { CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height) }
        let words = (text.results ?? []).compactMap { o in o.topCandidates(1).first.map { (o, $0) } }
        let arab = DocReader.ask(cg, ["ar-SA"]).filter { Find.arabic($0.text) >= 3 }.map { ($0.text, top($0.box)) }
        let lines = words.map { ($0.1.string, top($0.0.boundingBox)) } + arab
        var out: [Spot] = []
        func add(_ k: Secret, _ b: CGRect, _ grow: CGFloat = 0.006) { out.append(Spot(kind: k, box: b.insetBy(dx: -grow, dy: -grow).intersection(CGRect(x: 0, y: 0, width: 1, height: 1)))) }
        func squash(_ s: String) -> String { String(s.uppercased().filter { $0.isLetter || $0.isNumber }) }
        let n = squash(number)

        // السطران أسفل الجواز، ومنهما يوم الميلاد
        var born: Date?
        let cal = Calendar(identifier: .gregorian)
        for (s, b) in lines where s.contains("<<") || (s.contains("<") && s.count > 24) {
            add(.strip, b, 0.010)
            if let m = s.uppercased().firstMatch(of: #/[A-Z<]{3}(\d{2})(\d{2})(\d{2})\d[MFX<]\d{6}/#), let y = Int(m.1), let mo = Int(m.2), let d = Int(m.3) {
                let now = cal.component(.year, from: Date()) % 100
                born = cal.date(from: DateComponents(year: (y > now ? 1900 : 2000) + y, month: mo, day: d, hour: 12))
            }
        }
        // كل تاريخ قديم في الصفحة: أقدمها ميلاد صاحبها
        let old = cal.date(byAdding: .year, value: -14, to: Date()) ?? Date()
        let days = lines.flatMap { DocReader.dates($0.0) }.filter { $0 < old }
        let birth = born ?? (days.count > 0 && lines.flatMap { DocReader.dates($0.0) }.count > 1 ? days.min() : nil)
        for (o, t) in words {
            let s = t.string
            if s.contains("<") && s.count > 20 { continue }
            func part(_ r: Range<String.Index>) -> CGRect { (try? t.boundingBox(for: r)).flatMap { $0 }.map { top($0.boundingBox) } ?? top(o.boundingBox) }
            if n.count >= 4, squash(s).contains(n) { add(.number, s.range(of: number, options: .caseInsensitive).map(part) ?? top(o.boundingBox)) }
            for m in s.matches(of: #/\b\d{1,2}[ .\/\-]{1,3}\d{1,2}[ .\/\-]{1,3}\d{4}\b/#) { if let d = DocReader.dates(String(m.0)).first, let birth, cal.isDate(d, inSameDayAs: birth) { add(.birth, part(m.range)) } }
            for m in s.matches(of: #/\b[A-Z]{0,3}\d{7,}[A-Z0-9]*\b/#) where squash(String(m.0)) != n { add(.other, part(m.range)) }
            // رقم الضمان الإيطالي
            for m in s.uppercased().matches(of: #/\b[A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z]\b/#) { _ = m; add(.other, top(o.boundingBox)) }
        }
        func says(_ s: String, _ l: [String]) -> Bool { let f = Find.fold(s); return l.contains { f.contains($0) } }
        for (s, b) in lines {
            if says(s, ["indirizzo", "address", "adresse", "anschrift", "residenza", "domicil", "عنوان"]) {
                let near = lines.filter { $0.1.minY >= b.midY && $0.1.minY - b.maxY < b.height * 2.4 && $0.1.maxX > b.minX && $0.1.minX < b.maxX + 0.05 && $0.0 != s }
                if let x = near.min(by: { $0.1.minY < $1.1.minY }) { add(.place, x.1) } else if s.count > 22 { add(.place, b) }
            }
            if s.firstMatch(of: #/(?i)^(via|viale|piazza|corso|strada|rue|straße|strasse)\s\p{L}/#) != nil { add(.place, b) }
            if says(s, ["signature", "firma", "unterschrift", "امضاء", "توقيع"]), s.count < 44 {
                add(.sign, CGRect(x: b.minX - 0.01, y: b.maxY, width: max(b.width, 0.20), height: min(0.14, b.height * 4.2)), 0)
            }
        }
        for o in bars.results ?? [] { add(.code, top(o.boundingBox), 0.012) }
        for f in faces.results ?? [] where f.confidence > 0.4 { let b = top(f.boundingBox); add(.face, CGRect(x: b.minX - b.width * 0.28, y: b.minY - b.height * 0.48, width: b.width * 1.56, height: b.height * 1.9), 0) }
        // اللوحة نفسها قُرئت مرتين
        return out.enumerated().filter { i, a in !out[..<i].contains { $0.kind == a.kind && $0.box.intersection(a.box).width * $0.box.intersection(a.box).height > 0.6 * a.box.width * a.box.height } }.map(\.element)
    }
}

/// لمن ترسلها. لكل واحد ما يلزمه، وغيره يُغطى
enum Party: String, CaseIterable, Identifiable {
    case state, hotel, boss, firm, friend, free
    var id: String { rawValue }
    var title: String {
        switch self {
        case .state: return L("جهة حكومية")
        case .hotel: return L("نُزل")
        case .boss: return L("صاحب عمل")
        case .firm: return L("شركة")
        case .friend: return L("شخص")
        case .free: return L("أختار بنفسي")
        }
    }
    var icon: String { ["state": "building.columns.fill", "hotel": "bed.double.fill", "boss": "briefcase.fill", "firm": "building.2.fill", "friend": "person.fill", "free": "slider.horizontal.3"][rawValue]! }
    var line: String {
        switch self {
        case .state: return L("تحتاجها كاملة، فلا نغطي شيئًا.")
        case .hotel: return L("يلزمه الاسم والرقم والتاريخ، ونغطي ما بقي.")
        case .boss: return L("يلزمه رقم الوثيقة وتاريخها، ونغطي الإمضاء والرموز.")
        case .firm: return L("يلزمها الاسم ورقم الوثيقة، ونغطي ما بقي.")
        case .friend: return L("يرى الاسم والنوع فقط، ونغطي كل رقم وتاريخ ميلاد.")
        case .free: return L("المس ما تريد تغطيته.")
        }
    }
    var hides: Set<Secret> {
        switch self {
        case .state, .free: return []
        case .hotel, .firm: return [.strip, .code, .other, .place, .sign]
        case .boss: return [.strip, .code, .sign]
        case .friend: return [.number, .strip, .code, .birth, .other, .place, .sign]
        }
    }
    var stamps: Bool { self != .state && self != .free }
}

/// قبل كل مشاركة: لمن؟ ثم ترى ما سيخرج بالضبط، ثم عادية أو مشفّرة
struct SharePage: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    let doc: Doc
    @AppStorage("stamp-tongue") private var tongue = Stamp.Tongue.it
    @State private var party: Party?
    @State private var hides: Set<Secret> = []
    @State private var stamped = false
    @State private var to = ""
    @State private var sheets: [Sheet] = []
    @State private var raw = Data()
    @State private var found: [Int: [Secret.Spot]] = [:]
    @State private var mine: [Int: [Secret.Spot]] = [:]
    @State private var bare: Set<UUID> = []             // غطاء رفعته بلمسة
    @State private var page = 0
    @State private var drag: CGRect?
    @State private var looking = true
    @State private var late = false             // طال البحث: تغطي بنفسك
    @State private var busy = false
    @State private var sealed = false
    @State private var life = Sealed.Life.day
    @State private var made: Sealed.Made?

    private var stamp: Stamp? { stamped ? Stamp(to: to, tongue: tongue) : nil }
    private func spots(_ i: Int) -> [Secret.Spot] { (found[i] ?? []).filter { s in s.kind.map(hides.contains) == true && !bare.contains(s.id) } + (mine[i] ?? []) }
    private var kinds: [Secret] { let l = Set(found.values.joined().compactMap(\.kind)); return Secret.allCases.filter(l.contains) }
    /// لا مشاركة قبل أن نعرف ما يجب تغطيته
    private var waiting: Bool { looking && !late && !hides.isEmpty }
    /// لا غطاء ولا كتابة: الملف الأصلي نفسه
    private var clean: Bool { stamp == nil && sheets.indices.allSatisfy { spots($0).isEmpty } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    head(L("لمن هذه المشاركة؟"))
                    who
                    if party != nil {
                        preview.transition(.opacity)
                        if !kinds.isEmpty { what.transition(.opacity) }
                        writing
                        way
                    }
                }
                .padding(.vertical, 16)
            }
            .background(Color(.systemGroupedBackground))
            .bottomButton {
                if party != nil {
                    Button { Task { await go() } } label: { Label(sealed ? L("شفّرها وشارك") : L("شارك"), systemImage: sealed ? "lock.fill" : "square.and.arrow.up").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                        .glassyMain().disabled(busy || sheets.isEmpty || waiting).padding(.horizontal, 16).padding(.bottom, 8).accessibilityIdentifier("share-go")
                }
            }
            .overlay { if busy { ProgressView().controlSize(.large).padding(26).glassPlate() } }
            .navigationTitle(L("مشاركة")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("إغلاق")) { dismiss() } } }
            .sheet(item: $made) { CodeCard(made: $0).presentationDetents([.medium]) }
        }
        .task { await load() }
    }

    private func head(_ t: String) -> some View { Text(t).font(.headline).padding(.horizontal, 20).accessibilityAddTraits(.isHeader) }

    private var who: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(Party.allCases) { p in
                    let on = party == p
                    Button { choose(p) } label: {
                        VStack(spacing: 8) {
                            Image(systemName: p.icon).font(.system(size: 21, weight: .medium)).frame(height: 26)
                            Text(p.title).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(on ? Color(.systemBackground) : .primary).frame(maxWidth: .infinity, minHeight: 82)
                        .background(on ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color(.secondarySystemGroupedBackground)), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(Squeeze(by: 0.95)).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("party-" + p.rawValue)
                }
            }
            if let party { Text(party.line).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4).id(party).transition(.opacity) }
        }
        .padding(.horizontal, 16)
    }
    private func choose(_ p: Party) {
        tap(.light)
        withAnimation(.smooth(duration: 0.35)) { party = p; hides = p.hides; stamped = p.stamps; bare = [] }
    }

    @ViewBuilder private var preview: some View {
        if sheets.indices.contains(page) {
            let im = sheets[page].image
            VStack(alignment: .leading, spacing: 10) {
                Color.clear.aspectRatio(im.size.width / max(im.size.height, 1), contentMode: .fit)
                    .overlay {
                        GeometryReader { g in
                            ZStack(alignment: .topLeading) {
                                Image(uiImage: im).resizable()
                                ForEach(spots(page)) { s in
                                    Rectangle().fill(.black).frame(width: s.box.width * g.size.width, height: s.box.height * g.size.height)
                                        .offset(x: s.box.minX * g.size.width, y: s.box.minY * g.size.height)
                                        .transition(.asymmetric(insertion: .scale(scale: 0.02, anchor: UnitPoint(x: s.box.minX, y: s.box.midY)), removal: .opacity))
                                        .onTapGesture { tap(.light); withAnimation(.easeOut(duration: 0.2)) { if s.kind == nil { mine[page]?.removeAll { $0.id == s.id } } else { bare.insert(s.id) } } }
                                }
                                if let d = drag { Rectangle().fill(.black.opacity(0.75)).frame(width: d.width * g.size.width, height: d.height * g.size.height).offset(x: d.minX * g.size.width, y: d.minY * g.size.height) }
                                if let stamp { Canvas { c, s in c.withCGContext { cg in UIGraphicsPushContext(cg); stamp.draw(in: s); UIGraphicsPopContext() } }.allowsHitTesting(false) }
                            }
                            .contentShape(Rectangle())
                            .gesture(DragGesture(minimumDistance: 8).onChanged { drag = box($0, g.size) }.onEnded { v in
                                if let b = box(v, g.size), b.width > 0.01, b.height > 0.006 { mine[page, default: []].append(Secret.Spot(kind: nil, box: b)); tap(.light) }
                                drag = nil
                            })
                        }
                        .environment(\.layoutDirection, .leftToRight)
                    }
                    .frame(maxHeight: 400)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .frame(maxWidth: .infinity)
                    .accessibilityElement().accessibilityLabel(L("معاينة النسخة")).accessibilityIdentifier("share-preview")
                if sheets.count > 1 {
                    HStack {
                        Button { withAnimation { page = max(0, page - 1) } } label: { Image(systemName: "chevron.backward").frame(width: 34, height: 34) }.disabled(page == 0).accessibilityLabel(L("الصفحة السابقة"))
                        Text(L("%1$@ من %2$@", digits(page + 1), digits(sheets.count))).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                        Button { withAnimation { page = min(sheets.count - 1, page + 1) } } label: { Image(systemName: "chevron.forward").frame(width: 34, height: 34) }.disabled(page == sheets.count - 1).accessibilityLabel(L("الصفحة التالية"))
                    }
                    .frame(maxWidth: .infinity)
                }
                HStack(spacing: 8) {
                    if waiting { ProgressView().controlSize(.small) }
                    Text(waiting ? L("نبحث عمّا يجب تغطيته...") : late && looking ? L("طال البحث. اسحب بإصبعك على ما تريد تغطيته.") : L("راجعها قبل الإرسال. اسحب بإصبعك لتغطي شيئًا آخر، والمس الأسود لتكشفه.")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
        } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
    }

    private var what: some View {
        VStack(alignment: .leading, spacing: 11) {
            head(L("ما يُغطى"))
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(kinds) { k in
                        let on = hides.contains(k)
                        Button { tap(.light); withAnimation(.smooth(duration: 0.3)) { if on { hides.remove(k) } else { hides.insert(k); bare.subtract(found.values.joined().filter { $0.kind == k }.map(\.id)) } } } label: {
                            Label(k.title, systemImage: on ? "eye.slash.fill" : "eye").font(.subheadline.weight(.medium)).padding(.horizontal, 13).frame(height: 38)
                                .foregroundStyle(on ? Color(.systemBackground) : .primary).background(on ? AnyShapeStyle(.primary) : AnyShapeStyle(Color(.secondarySystemGroupedBackground)), in: Capsule())
                        }
                        .buttonStyle(Squeeze(by: 0.95)).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("hide-" + k.rawValue)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var writing: some View {
        VStack(spacing: 0) {
            Toggle(L("اكتب فوقها لمن هي، وتاريخ اليوم"), isOn: $stamped.animation()).tint(.green).padding(.horizontal, 16).frame(minHeight: 52)
            if stamped {
                Divider().padding(.leading, 16)
                TextField(L("الاسم، مثل اسم النزل"), text: $to).padding(.horizontal, 16).frame(height: 50)
                Divider().padding(.leading, 16)
                HStack {
                    Text(L("لغة الكتابة"))
                    Spacer()
                    Picker(L("لغة الكتابة"), selection: $tongue) { ForEach(Stamp.Tongue.allCases) { Text($0.name).tag($0) } }.labelsHidden()
                }
                .padding(.leading, 16).padding(.trailing, 6).frame(height: 50)
            }
        }
        .panel().padding(.horizontal, 16)
    }

    private var way: some View {
        VStack(alignment: .leading, spacing: 11) {
            head(L("كيف؟"))
            VStack(spacing: 0) {
                Picker(L("كيف؟"), selection: $sealed.animation(.smooth(duration: 0.3))) { Text(L("عادية")).tag(false); Text(L("مشفّرة")).tag(true) }.pickerStyle(.segmented).padding(14).accessibilityIdentifier("share-way")
                Divider().padding(.leading, 16)
                if sealed {
                    HStack {
                        Text(L("تنتهي بعد"))
                        Spacer()
                        Picker(L("تنتهي بعد"), selection: $life) { ForEach(Sealed.Life.allCases) { Text($0.title).tag($0) } }.labelsHidden()
                    }
                    .padding(.leading, 16).padding(.trailing, 6).frame(height: 50)
                } else {
                    HStack {
                        Text(L("الصيغة"))
                        Spacer()
                        Picker(L("الصيغة"), selection: $form) { ForEach(Send.Form.allCases, id: \.self) { Text(Send.title($0)).tag($0) } }.labelsHidden()
                    }
                    .padding(.leading, 16).padding(.trailing, 6).frame(height: 50)
                }
            }
            .panel()
            Text(sealed ? L("لا يفتحها إلا تطبيق خزنة على هاتف آخر، ومعه الرمز. يراها فقط: لا يحفظها، ولا يشاركها، ولا تظهر في لقطة الشاشة.") : L("يفتحها أي هاتف أو حاسوب.")).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 6)
        }
        .padding(.horizontal, 16)
    }
    @State private var form = Send.Form.file

    private func box(_ v: DragGesture.Value, _ s: CGSize) -> CGRect? {
        guard s.width > 0, s.height > 0 else { return nil }
        let r = CGRect(x: min(v.startLocation.x, v.location.x) / s.width, y: min(v.startLocation.y, v.location.y) / s.height, width: abs(v.translation.width) / s.width, height: abs(v.translation.height) / s.height)
        return r.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    private func load() async {
        if Demo.on { to = "Hotel Aurora" }
        guard let d = try? Data(contentsOf: vault.url(doc)) else { looking = false; return }
        raw = d
        sheets = await Task.detached(priority: .userInitiated) { Paper.sheets(d) }.value
        let n = doc.number
        vault.hush = true
        defer { vault.hush = false }
        let slow = Task { try? await Task.sleep(for: .seconds(20)); if !Task.isCancelled { withAnimation { late = true } } }
        defer { slow.cancel() }
        for (i, s) in sheets.enumerated() {
            let l = await Task.detached(priority: .userInitiated) { Secret.find(s.image, number: n) }.value
            guard !Task.isCancelled else { return }
            withAnimation(.smooth(duration: 0.4)) { found[i] = l }
        }
        withAnimation { looking = false }
    }

    private func go() async {
        busy = true
        let l = sheets, b = l.indices.map { spots($0).map(\.box) }, s = stamp, name = doc.name, whole = raw, plain = clean, how = form, left = life
        // ما غُطّي يُمحى من الصورة نفسها، فلا يُكشف من الملف
        let d = plain ? whole : await Task.detached(priority: .userInitiated) { Paper.pdf(l.enumerated().map { Sheet(image: Redact.flatten($1.image, boxes: b[$0], stamp: s), mm: $1.mm) }) }.value
        if sealed {
            let m = await Task.detached(priority: .userInitiated) { try? Sealed.make(d, name: name, life: left) }.value
            busy = false
            made = m
        } else {
            await Send.go(d, name, how)
            busy = false
        }
    }
}
