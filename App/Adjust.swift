import PDFKit
import SwiftUI

/// يحسب الصورة أثناء تحريك المؤشر: طلب واحد في كل مرة، وآخر ما وصلت إليه يدك هو الذي يُرسم
@MainActor @Observable
final class Darkroom {
    private(set) var pages: [UIImage] = []           // كما صُوّرت
    private(set) var shown: [Int: UIImage] = [:]     // بعد الضبط
    private(set) var samples: [UIImage] = []         // نماذج الأشكال الجاهزة
    private(set) var failed = false
    @ObservationIgnored private var ready: [Int: (Pixels, [CGRect])] = [:]
    @ObservationIgnored private var wanted: (page: Int, look: Look)?
    @ObservationIgnored private var busy = false

    func open(_ raw: Data) async {
        pages = await Task.detached(priority: .userInitiated) { Paper.images(raw, limit: 30, side: 1150) }.value
        failed = pages.isEmpty
    }

    func sample(_ page: Int, _ looks: [Look]) async {
        guard pages.indices.contains(page) else { return }
        let im = pages[page]
        samples = await Task.detached(priority: .userInitiated) {
            guard let p = Pixels(Paper.shrink(im, to: 260)) else { return [] }
            let f = Develop.faces(im)
            return looks.map { Enhance.run(p, $0, faces: f).image ?? im }
        }.value
    }

    func draw(_ page: Int, _ look: Look) {
        wanted = (page, look)
        guard !busy else { return }
        busy = true
        Task {
            while let w = wanted {
                wanted = nil
                guard pages.indices.contains(w.page) else { continue }
                let im = pages[w.page], had = ready[w.page]
                let (now, out) = await Task.detached(priority: .userInitiated) { () -> ((Pixels, [CGRect])?, UIImage?) in
                    guard let r = had ?? Pixels(im).map({ ($0, Develop.faces(im)) }) else { return (nil, nil) }
                    return (r, w.look == .raw ? im : Enhance.run(r.0, w.look, faces: r.1).image)
                }.value
                ready[w.page] = now
                shown[w.page] = out
            }
            busy = false
        }
    }
}

/// ضبط صورة الوثيقة حتى تبدو نسخة إلكترونية: ضوء وألوان وحدّة. الأصل محفوظ وترجع إليه متى شئت
struct Adjust: View {
    @Environment(\.dismiss) private var dismiss
    let kind: DocKind
    let raw: Data
    @State var looks: [Look]
    /// الضبط الجديد والملف بعد الضبط. يرجع خطأ إذا تعذّر الحفظ
    let done: ([Look], Data) -> Bool

    @State private var room = Darkroom()
    @State private var before: [Look] = []   // المحفوظ
    @State private var first: [Look] = []    // ما فُتحت عليه الشاشة
    @State private var hold: Task<Void, Never>?
    @State private var page = 0
    @State private var bare = false          // الإصبع على الصفحة: ترى الأصل
    @State private var saving = false
    @State private var note: String?

    private var look: Look { looks.indices.contains(page) ? looks[page] : .raw }
    private var styles: [(name: String, look: Look)] {
        [("إلكترونية", .ready(kind)), ("أوضح", .strong(kind)), ("أبيض وأسود", .gray(kind)), ("الأصل", .raw)]
    }
    private static let knobs: [(name: String, key: WritableKeyPath<Look, Double>, low: Double)] = [
        ("إزالة الظل", \.clean, 0), ("بياض الورق", \.white, 0), ("الإضاءة", \.light, -1), ("التباين", \.contrast, -1), ("الألوان", \.color, -1), ("الحدّة", \.sharp, 0)
    ]

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 15) {
                        stage(geo.size)
                        presets
                        sliders
                        Text("الضبط للضوء والألوان والهامش الفارغ، ولا يغيّر حرفًا ولا رقمًا. الأصل يبقى محفوظًا.")
                            .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 24)
                    }
                    .padding(.top, 8).padding(.bottom, 28)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("ضبط الصورة").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if saving { ProgressView() } else { Button("حفظ") { Task { await save() } }.fontWeight(.semibold).disabled(looks == before) }
                }
            }
            .alert("خزنة", isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button("حسنًا") {} } message: { Text(note ?? "") }
        }
        .interactiveDismissDisabled(looks != first && !first.isEmpty)
        .task {
            let n = Develop.pages(raw)
            if looks.count != n { looks = (0..<n).map { looks.indices.contains($0) ? looks[$0] : .raw } }
            before = looks
            // لم تُضبط من قبل: نبدأ من النسخة الإلكترونية مباشرة
            if looks.allSatisfy({ $0 == .raw }) { looks = looks.map { _ in .ready(kind) } }
            first = looks
            await room.open(raw)
            for i in looks.indices { room.draw(i, looks[i]); if i == 0 { await room.sample(0, styles.map(\.look)) } else { try? await Task.sleep(for: .milliseconds(400)) } }
        }
        .onChange(of: page) { _, i in Task { await room.sample(i, styles.map(\.look)) }; room.draw(i, look) }
        .onChange(of: looks) { _, _ in room.draw(page, look) }
    }

    // MARK: الصفحة

    private func stage(_ s: CGSize) -> some View {
        let r = room.pages.first.map { $0.size.width / max($0.size.height, 1) } ?? kind.millimeters.map { $0.width / $0.height } ?? 1.4
        let w = min(s.width - 32, s.height * 0.46 * r), h = w / r
        return VStack(spacing: 10) {
            if room.failed {
                ContentUnavailableView("تعذّر فتح الملف", systemImage: "doc.questionmark").frame(height: h)
            } else if room.pages.isEmpty {
                ProgressView().frame(width: w, height: h)
            } else {
                TabView(selection: $page) {
                    ForEach(room.pages.indices, id: \.self) { i in
                        Image(uiImage: bare ? room.pages[i] : room.shown[i] ?? room.pages[i]).resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.primary.opacity(0.10), lineWidth: 0.5) }
                            .overlay(alignment: .top) { if bare { Text("الأصل").font(.footnote.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6).background(.thinMaterial, in: Capsule()).padding(10) } }
                            .frame(maxWidth: w, maxHeight: h)
                            .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: h)
                .onLongPressGesture(minimumDuration: .infinity, maximumDistance: 24) {} onPressingChanged: { down in
                    hold?.cancel()
                    if down { hold = Task { try? await Task.sleep(for: .milliseconds(140)); if !Task.isCancelled { bare = true } } } else { bare = false }
                }
                .accessibilityElement().accessibilityLabel("الصفحة بعد الضبط").accessibilityIdentifier("adjust-page")
            }
            HStack(spacing: 14) {
                Text(room.pages.count > 1 ? "صفحة " + digits(page + 1) + " من " + digits(room.pages.count) : "اضغط على الصفحة مطولًا لترى الأصل")
                    .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                if room.pages.count > 1, Set(looks).count > 1 {
                    Button("طبّقه على كل الصفحات") { let l = look; looks = looks.map { _ in l }; for i in looks.indices { room.draw(i, l) }; tap(.light) }.font(.footnote.weight(.medium))
                }
            }
            .frame(minHeight: 24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: الأشكال الجاهزة

    private var presets: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(styles.indices, id: \.self) { i in
                let on = look == styles[i].look
                Button { looks[page] = styles[i].look; tap(.light) } label: {
                    VStack(spacing: 7) {
                        Group {
                            if room.samples.indices.contains(i) { Image(uiImage: room.samples[i]).resizable().scaledToFill() } else { Color(.tertiarySystemFill) }
                        }
                        .frame(maxWidth: .infinity).frame(height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(on ? Color.accentColor : .primary.opacity(0.12), lineWidth: on ? 2.5 : 0.5) }
                        Text(styles[i].name).font(.footnote.weight(on ? .semibold : .regular)).foregroundStyle(on ? Color.accentColor : .primary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("look-\(i)")
            }
        }
        .padding(.horizontal, 16)
        .disabled(room.pages.isEmpty)
    }

    // MARK: المؤشرات

    private var sliders: some View {
        VStack(spacing: 0) {
            ForEach(Adjust.knobs.indices, id: \.self) { i in
                let k = Adjust.knobs[i]
                if i > 0 { Divider().padding(.leading, 16) }
                HStack(spacing: 12) {
                    Text(k.name).lineLimit(1).minimumScaleFactor(0.85).frame(width: 88, alignment: .leading)
                    Slider(value: Binding(get: { look[keyPath: k.key] }, set: { if looks.indices.contains(page) { looks[page][keyPath: k.key] = ($0 * 50).rounded() / 50 } }), in: k.low...1)
                        .accessibilityLabel(k.name).accessibilityIdentifier("knob-\(i)")
                    Text(ltr((look[keyPath: k.key] < -0.001 ? "−" : "") + digits(Int(abs(look[keyPath: k.key]) * 100 + 0.5)))).font(.footnote).foregroundStyle(.secondary).monospacedDigit().frame(width: 34, alignment: .trailing)
                }
                .padding(.horizontal, 16).frame(minHeight: 45)
            }
            Divider().padding(.leading, 16)
            Toggle("إزالة الإصبع والحواف", isOn: Binding(get: { look.edges }, set: { if looks.indices.contains(page) { looks[page].edges = $0 } }))
                .padding(.horizontal, 16).frame(minHeight: 48).accessibilityIdentifier("edges")
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 16)
        .disabled(room.pages.isEmpty)
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let (r, l) = (raw, looks)
        guard let out = await Task.detached(priority: .userInitiated, operation: { Develop.pdf(r, l) }).value else { note = "تعذّر ضبط هذه الصورة. الأصل لم يتغيّر."; return }
        if done(l, out) { haptic(.success); dismiss() } else { note = "تعذّر الحفظ. تأكد من وجود مساحة فارغة في الهاتف." }
    }
}
