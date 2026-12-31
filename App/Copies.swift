import PDFKit
import SwiftUI
import Vision

/// الختم الذي يُكتب فوق النسخة، بلغة من سيستلمها
struct Stamp: Equatable {
    enum Tongue: String, CaseIterable, Identifiable {
        case it, de, fr, en, ar
        var id: String { rawValue }
        var name: String { ["it": L("إيطالي"), "de": L("ألماني"), "fr": L("فرنسي"), "en": L("إنجليزي"), "ar": L("عربي")][rawValue]! }
    }
    var to = ""
    var tongue = Tongue.it
    var day = Date()

    var line: String {
        let t = to.trimmingCharacters(in: .whitespacesAndNewlines)
        let c = Calendar(identifier: .gregorian).dateComponents([.day, .month, .year], from: day)
        let d = String(format: "%02d/%02d/%04d", locale: Locale(identifier: "en_US_POSIX"), c.day!, c.month!, c.year!)
        switch tongue {
        case .it: return (t.isEmpty ? "Solo copia" : "Copia solo per " + t) + " · " + d
        case .de: return (t.isEmpty ? "Nur Kopie" : "Kopie nur für " + t) + " · " + d
        case .fr: return (t.isEmpty ? "Copie uniquement" : "Copie réservée à " + t) + " · " + d
        case .en: return (t.isEmpty ? "Copy only" : "Copy for " + t + " only") + " · " + d
        case .ar: return (t.isEmpty ? "نسخة فقط" : "نسخة لـ «" + t + "» فقط") + " · " + d
        }
    }

    /// يملأ الصفحة بالمائل، فلا يمكن قصّه من طرف واحد
    func draw(in size: CGSize) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let side = min(size.width, size.height), font = UIFont.systemFont(ofSize: side * 0.047, weight: .semibold)
        let a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(red: 0.45, green: 0.03, blue: 0.06, alpha: 0.34)]
        let s = line as NSString, w = s.size(withAttributes: a)
        c.saveGState()
        c.translateBy(x: size.width / 2, y: size.height / 2)
        c.rotate(by: -.pi / 7)
        let reach = hypot(size.width, size.height) / 2, dy = w.height * 3.1, dx = w.width + side * 0.12
        var y = -reach, row = 0
        while y < reach {
            var x = -reach - (row % 2 == 0 ? 0 : dx / 2)
            while x < reach { s.draw(at: CGPoint(x: x, y: y), withAttributes: a); x += dx }
            y += dy
            row += 1
        }
        c.restoreGState()
    }
}

enum Redact {
    /// أماكن الرقم في الصفحة، ومعها السطران أسفل الجواز لأن الرقم فيهما أيضًا. النسب من أعلى اليسار
    static func find(_ number: String, in im: UIImage) -> [CGRect] {
        guard let cg = im.cgImage else { return [] }
        let q = VNRecognizeTextRequest()
        q.recognitionLevel = .accurate
        q.usesLanguageCorrection = false
        q.recognitionLanguages = ["en-US"]
        try? VNImageRequestHandler(cgImage: cg).perform([q])
        let n = squash(number)
        var out: [CGRect] = []
        for o in q.results ?? [] {
            guard let t = o.topCandidates(1).first else { continue }
            let s = t.string, z = squash(s)
            let mrz = s.contains("<<") || (s.contains("<") && z.count > 24)
            guard mrz || (n.count >= 4 && z.contains(n)) else { continue }
            var b = o.boundingBox
            // الرقم وحده إذا كان مكتوبًا متصلًا داخل السطر
            if !mrz, let r = s.range(of: number, options: .caseInsensitive), let p = try? t.boundingBox(for: r) { b = p.boundingBox }
            out.append(CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height).insetBy(dx: -0.008, dy: -0.008))
        }
        return out
    }
    private static func squash(_ s: String) -> String { String(s.uppercased().filter { $0.isLetter || $0.isNumber }) }

    /// صورة واحدة مسطّحة: ما غُطّي لا يمكن كشفه من الملف
    static func flatten(_ im: UIImage, boxes: [CGRect], stamp: Stamp?) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: im.size, format: f).image { _ in
            im.draw(in: CGRect(origin: .zero, size: im.size))
            UIColor.black.setFill()
            for b in boxes { UIRectFill(CGRect(x: b.minX * im.size.width, y: b.minY * im.size.height, width: b.width * im.size.width, height: b.height * im.size.height)) }
            stamp?.draw(in: im.size)
        }
    }
}

extension Paper {
    /// صفحات بمقاسها الأصلي بالمليمتر
    static func sheets(_ d: Data, limit: Int = 60) -> [Sheet] {
        guard let p = PDFDocument(data: d) else { return [] }
        let ims = images(d, limit: limit, side: p.pageCount > 12 ? 1500 : 2200)
        return ims.enumerated().map { i, im in
            var b = p.page(at: i)?.bounds(for: .cropBox).size ?? im.size
            if (p.page(at: i)?.rotation ?? 0) % 180 != 0 { b = CGSize(width: b.height, height: b.width) }
            return Sheet(image: im, mm: CGSize(width: b.width / 72 * 25.4, height: b.height / 72 * 25.4))
        }
    }

    /// أوراق A4: الجواز والبطاقات بحجمها الحقيقي، والوجه والظهر في ورقة واحدة
    static func a4(_ docs: [[Sheet]]) -> Data {
        let page = CGSize(width: 595.3, height: 841.9), gap: CGFloat = 34
        return UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: page)).pdfData { c in
            func put(_ im: UIImage, _ r: CGRect) { (im.jpegData(compressionQuality: 0.88).flatMap(UIImage.init(data:)) ?? im).draw(in: r) }
            for d in docs {
                var line: [(UIImage, CGSize)] = []
                func flush() {
                    guard !line.isEmpty else { return }
                    c.beginPage()
                    var y = (page.height - line.reduce(0) { $0 + $1.1.height } - gap * CGFloat(line.count - 1)) / 2
                    for (im, s) in line { put(im, CGRect(x: (page.width - s.width) / 2, y: y, width: s.width, height: s.height)); y += s.height + gap }
                    line = []
                }
                for s in d {
                    let z = s.mm.map { CGSize(width: $0.width * 72 / 25.4, height: $0.height * 72 / 25.4) } ?? s.image.size
                    if z.width < page.width * 0.72, z.height < page.height * 0.45 {
                        if line.reduce(z.height, { $0 + $1.1.height + gap }) > page.height - 80 { flush() }
                        line.append((s.image, z))
                    } else {
                        flush()
                        let k = min(page.width / z.width, page.height / z.height)
                        c.beginPage()
                        put(s.image, CGRect(x: (page.width - z.width * k) / 2, y: (page.height - z.height * k) / 2, width: z.width * k, height: z.height * k))
                    }
                }
                flush()
            }
        }
    }
}

// MARK: ملف واحد

struct OneFile: View {
    @EnvironmentObject private var vault: Vault
    @Environment(\.dismiss) private var dismiss
    @State var chosen: [UUID] = []
    var title = L("وثائقي")
    @AppStorage("stamp-tongue") private var tongue = Stamp.Tongue.it
    @State private var name = ""
    @State private var stamped = false
    @State private var to = ""
    @State private var busy = false
    @State private var note: String?

    private var picked: [Doc] { chosen.compactMap { id in vault.docs.first { $0.id == id } } }

    var body: some View {
        NavigationStack {
            Form {
                if !picked.isEmpty {
                    Section {
                        ForEach(picked) { d in
                            HStack(spacing: 13) {
                                Image(systemName: d.kind.icon).foregroundStyle(.secondary).frame(width: 26)
                                Text(d.name)
                                Spacer()
                                Text(pagesText(d.pages)).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .onMove { chosen.move(fromOffsets: $0, toOffset: $1) }
                        .onDelete { chosen.remove(atOffsets: $0) }
                    } header: { Text(L("بهذا الترتيب")) } footer: { Text(L("اسحب لتغيير الترتيب.")) }
                }
                let rest = vault.docs.filter { !chosen.contains($0.id) }
                if !rest.isEmpty {
                    Section(picked.isEmpty ? L("اختر الوثائق") : L("أضف")) {
                        ForEach(rest) { d in
                            Button { withAnimation { chosen.append(d.id) } } label: {
                                HStack(spacing: 13) {
                                    Image(systemName: d.kind.icon).foregroundStyle(.secondary).frame(width: 26)
                                    Text(d.name).foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "plus.circle.fill").symbolRenderingMode(.hierarchical).font(.title3)
                                }
                            }
                            .accessibilityIdentifier("pick-" + d.kind.rawValue)
                        }
                    }
                }
                Section {
                    TextField(L("اسم الملف"), text: $name, prompt: Text(title))
                    Toggle(L("اكتب عليها لمن هذه النسخة"), isOn: $stamped.animation())
                    if stamped {
                        TextField(L("لمن؟"), text: $to)
                        Picker(L("لغة الكتابة"), selection: $tongue) { ForEach(Stamp.Tongue.allCases) { Text($0.name).tag($0) } }
                    }
                } footer: { Text(L("ملف على ورق عادي. الجواز والبطاقات بحجمها الحقيقي، والوجه والظهر في ورقة واحدة.")) }
            }
            .environment(\.editMode, .constant(.active))
            .bottomButton {
                Button { Task { await make() } } label: { Label(L("اصنع الملف"), systemImage: "doc.badge.plus").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                    .glassyMain()
                    .disabled(picked.isEmpty || busy).padding(.horizontal, 16).padding(.bottom, 8)
            }
            .overlay { if busy { ProgressView().controlSize(.large).padding(26).glassPlate() } }
            .alert(L("خزنة"), isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button(L("حسنًا")) {} } message: { Text(note ?? "") }
            .navigationTitle(L("ملف واحد")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("إغلاق")) { dismiss() } } }
        }
    }

    private func make() async {
        if picked.contains(where: \.sensitive), await FaceGate.ask(L("لجمع وثائق مقفلة في ملف واحد")) != .ok { return }
        busy = true
        defer { busy = false }
        let files = picked.compactMap { try? Data(contentsOf: vault.url($0)) }
        guard files.count == picked.count else { note = L("إحدى الوثائق لا تُقرأ. افتحها وتأكد من ملفها."); return }
        let s = stamped ? Stamp(to: to, tongue: tongue) : nil
        let d = await Task.detached(priority: .userInitiated) {
            Paper.a4(files.map { f in Paper.sheets(f).map { s == nil ? $0 : Sheet(image: Redact.flatten($0.image, boxes: [], stamp: s), mm: $0.mm) } })
        }.value
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        Native.share(d, name: (n.isEmpty ? title : n) + ".pdf")
    }
}
