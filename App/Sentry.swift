import AVFoundation
import SoundAnalysis
import SwiftUI

/// الحركة أمام الكاميرا بعد أن نطرح حركة يدك أنت: من يرفع هاتفًا يتحرك، فننظر إليه أولًا بدل أن نمسح الصورة كلها
struct Stir {
    static let w = 36, h = 48
    private var past: [(at: Double, g: [Float])] = []

    /// مكان الحركة كما تعدّه مكتبة الرؤية، وأصله أسفل اليسار. فارغ: لا حركة تستحق
    /// نقارن بما قبل جزء من اثني عشر من الثانية: بين صورتين متتاليتين لا تكاد اليد تتحرك
    mutating func feel(_ g: [Float], me: CGRect?, at t: Double) -> CGRect? {
        defer { past.append((t, g)); while past.count > 1, t - past[1].at >= 0.08 { past.removeFirst() } }
        let w = Self.w, h = Self.h
        guard g.count == w * h, let old = past.last(where: { t - $0.at >= 0.07 }), t - old.at < 0.5 else { return nil }
        let was = old.g
        var least = Float.infinity, sx = 0, sy = 0
        for dy in -3...3 { for dx in -3...3 {
            var s: Float = 0, y = 4
            while y < h - 4 {
                var x = 4 + (y & 1)
                while x < w - 4 { s += min(0.5, abs(g[y * w + x] - was[(y + dy) * w + x + dx])); x += 2 }
                y += 2
            }
            if s < least { least = s; sx = dx; sy = dy }
        } }
        // ما بقي مختلفًا بعد أن وافقنا بين الصورتين. وجهك لا يُحسب، فأنت تتحرك دائمًا
        var sum = [Float](repeating: 0, count: (w + 1) * (h + 1)), all: Float = 0
        for y in 0..<h {
            var row: Float = 0
            for x in 0..<w {
                var r: Float = 0
                if y > 3, y < h - 4, x > 3, x < w - 4, !Self.inside(x, y, me) {
                    r = .infinity
                    for j in -1...1 { for i in -1...1 { r = min(r, abs(g[y * w + x] - was[(y + sy + j) * w + x + sx + i])) } }
                    r = max(0, r - 0.12)
                }
                row += r
                all += r
                sum[(y + 1) * (w + 1) + x + 1] = sum[y * (w + 1) + x + 1] + row
            }
        }
        let n = 12
        var top: Float = 0, at = (0, 0), y = 0
        while y + n <= h {
            var x = 0
            while x + n <= w {
                let s = sum[(y + n) * (w + 1) + x + n] - sum[y * (w + 1) + x + n] - sum[(y + n) * (w + 1) + x] + sum[y * (w + 1) + x]
                if s > top { top = s; at = (x, y) }
                x += 2
            }
            y += 2
        }
        // حركة واضحة في مكان واحد. وحركة الصورة كلها هي يدك أو الضوء
        guard top > 10, top > all * 0.24 else { return nil }
        return CGRect(x: CGFloat(at.0) / CGFloat(w), y: 1 - CGFloat(at.1 + n) / CGFloat(h), width: CGFloat(n) / CGFloat(w), height: CGFloat(n) / CGFloat(h))
    }
    private static func inside(_ x: Int, _ y: Int, _ me: CGRect?) -> Bool {
        guard let me else { return false }
        return me.insetBy(dx: -me.width * 0.35, dy: -me.height * 0.5).contains(CGPoint(x: (CGFloat(x) + 0.5) / CGFloat(w), y: 1 - (CGFloat(y) + 0.5) / CGFloat(h)))
    }

    /// صورة صغيرة جدًا من الضوء وحده، لا يُعرف منها أحد
    static func grid(_ p: CVPixelBuffer) -> [Float]? {
        guard CVPixelBufferIsPlanar(p), CVPixelBufferGetHeight(p) > CVPixelBufferGetWidth(p) else { return nil }
        CVPixelBufferLockBaseAddress(p, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(p, .readOnly) }
        guard let b = CVPixelBufferGetBaseAddressOfPlane(p, 0)?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let row = CVPixelBufferGetBytesPerRowOfPlane(p, 0), W = CVPixelBufferGetWidthOfPlane(p, 0), H = CVPixelBufferGetHeightOfPlane(p, 0)
        var g = [Float](repeating: 0, count: w * h), mean: Float = 0, far: Float = 0
        for y in 0..<h { for x in 0..<w {
            var s = 0
            for j in 0..<4 { for i in 0..<4 { s += Int(b[((y * 4 + j) * H / (h * 4)) * row + (x * 4 + i) * W / (w * 4)]) } }
            g[y * w + x] = Float(s) / 4080
            mean += g[y * w + x]
        } }
        mean /= Float(g.count)
        for v in g { far += (v - mean) * (v - mean) }
        let k = 1 / (sqrt(far / Float(g.count)) + 0.06)
        for i in g.indices { g[i] = (g[i] - mean) * k }
        return g
    }
}

/// الأذن: كلام أو خطوات أو باب قريب، فينتبه الحارس أكثر. لا تسجّل ولا تكتب ما يُقال، ولا تغطي وحدها
final class Ear: NSObject, SNResultsObserving, @unchecked Sendable {
    static let slot = "lookout-ear"
    static var wanted: Bool { UserDefaults.standard.object(forKey: slot) as? Bool ?? true }
    static var allowed: Bool { AVAudioApplication.shared.recordPermission == .granted }
    /// الميكروفون يعمل: لا يبدّل أحد نوع الصوت تحته
    nonisolated(unsafe) static var on = false

    private static let near: Set<String> = ["speech", "whispering", "shout", "yell", "children_shouting", "laughter", "giggling", "chuckle_chortle", "belly_laugh", "cough", "sneeze", "person_walking", "person_running", "person_shuffling", "chatter", "crowd", "babble", "door", "door_slam", "door_sliding", "knock", "keys_jangling", "camera"]
    private let engine = AVAudioEngine(), line = DispatchQueue(label: "khazna.ear", qos: .userInitiated)
    private var reader: SNAudioStreamAnalyzer?
    private let tell: @Sendable () -> Void
    init(_ tell: @escaping @Sendable () -> Void) { self.tell = tell }

    func run() {
        line.async { [self] in
            guard reader == nil, Self.allowed, let q = try? SNClassifySoundRequest(classifierIdentifier: .version1) else { return }
            Self.on = true
            let s = AVAudioSession.sharedInstance()
            guard (try? s.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])) != nil, (try? s.setActive(true)) != nil else { Self.on = false; return }
            let f = engine.inputNode.outputFormat(forBus: 0)
            guard f.sampleRate > 0, f.channelCount > 0 else { close(); return }
            let a = SNAudioStreamAnalyzer(format: f)
            q.overlapFactor = 0.75
            guard (try? a.add(q, withObserver: self)) != nil else { close(); return }
            reader = a
            engine.inputNode.installTap(onBus: 0, bufferSize: 4096, format: f) { [weak self] b, t in
                guard let self else { return }
                self.line.async { self.reader?.analyze(b, atAudioFramePosition: t.sampleTime) }
            }
            engine.prepare()
            if (try? engine.start()) == nil { close() }
        }
    }
    func halt() { line.async { [self] in close() } }
    private func close() {
        if engine.isRunning { engine.stop() }
        if reader != nil { engine.inputNode.removeTap(onBus: 0) }
        reader?.removeAllRequests()
        reader = nil
        Self.on = false
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
    }
    func request(_ r: SNRequest, didProduce x: SNResult) {
        guard let c = (x as? SNClassificationResult)?.classifications.prefix(6), c.contains(where: { Self.near.contains($0.identifier) && $0.confidence > 0.45 }) else { return }
        tell()
    }
}

/// ما تعلّمه الحارس منك: كل «ليس هاتفًا» تقولها ترفع الشك الذي يحتاجه قليلًا، ولا تُسكته أبدًا
enum Habit {
    static let most = 0.16
    static func ease(_ l: Eye.Lens) -> Float { Float(min(most, max(0, UserDefaults.standard.double(forKey: "guard-" + l.rawValue)))) }
    static func wrong(_ l: Eye.Lens) { UserDefaults.standard.set(min(most, Double(ease(l)) + 0.035), forKey: "guard-" + l.rawValue) }
    static func right(_ l: Eye.Lens) { UserDefaults.standard.set(max(0, Double(ease(l)) - 0.01), forKey: "guard-" + l.rawValue) }
}

/// سجلّ الحارس: متى غطّى ولماذا. على هاتفك وحده، بلا صورة ولا صوت
@MainActor
final class Diary: ObservableObject {
    struct Note: Codable, Identifiable, Equatable { var id = UUID(); var at: Date; var what: String; var stay = 0.0; var ok = false; var wrong = false }
    static let shared = Diary()
    @Published private(set) var notes: [Note] = []
    /// كم نظرة في الثانية الأخيرة، وكم تأخذ النظرة، وهل هو منتبه
    @Published var pace = 0
    @Published var cost = 0.0
    @Published var alert = false
    private static let file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("guard.json")
    private init() { notes = Self.file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([Note].self, from: $0) } ?? [] }

    func saw(_ l: Eye.Lens) { notes.insert(Note(at: Date(), what: l.rawValue), at: 0); notes = Array(notes.prefix(60)); save() }
    func gone(ok: Bool) {
        guard let n = notes.first, n.stay == 0 else { return }
        notes[0].stay = max(0.1, Date().timeIntervalSince(n.at))
        notes[0].ok = ok
        if !ok, let l = Eye.Lens(rawValue: n.what) { Habit.right(l) }
        save()
    }
    func wrong(_ id: UUID) {
        guard let i = notes.firstIndex(where: { $0.id == id }), !notes[i].wrong, let l = Eye.Lens(rawValue: notes[i].what) else { return }
        notes[i].wrong = true
        Habit.wrong(l)
        save()
    }
    func clear() { notes = []; save() }
    private func save() {
        guard let f = Self.file, let d = try? JSONEncoder().encode(notes) else { return }
        try? FileManager.default.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? d.write(to: f, options: [.atomic, .completeFileProtection])
    }
}

/// عين صغيرة فوق الوثيقة المفتوحة: تدور وهي تراقب، وتحمرّ حين تنتبه. لمسها يفتح السجل
struct GuardMark: View {
    @ObservedObject private var diary = Diary.shared
    @ObservedObject private var lookout = Lookout.shared
    private var hot: Bool { diary.alert || lookout.seen != nil }
    @Environment(\.accessibilityReduceMotion) private var calm
    let open: () -> Void
    var body: some View {
        Button { tap(.light); open() } label: {
            HStack(spacing: 7) {
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: calm || Demo.still)) { t in
                    let s = t.date.timeIntervalSinceReferenceDate, x = calm || Demo.still ? 0 : sin(s * (hot ? 5 : 1.5)) * 3.6
                    ZStack {
                        Lid().stroke(hot ? Color.orange : Ink.gilt, lineWidth: 1.6)
                        Circle().fill(hot ? Color.orange : Ink.gilt).frame(width: 6.5, height: 6.5).offset(x: x)
                    }
                    .frame(width: 23, height: 14)
                }
                Text(hot ? L("الحارس منتبه") : L("الحارس يراقب")).font(.caption.weight(.semibold)).foregroundStyle(.primary)
            }
            .padding(.horizontal, 12).frame(height: 34).background(.ultraThinMaterial, in: Capsule()).overlay { Capsule().strokeBorder((hot ? Color.orange : Ink.gilt).opacity(0.45), lineWidth: 0.8) }
            .animation(.smooth(duration: 0.3), value: hot)
        }
        .buttonStyle(Squeeze(by: 0.95)).dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityIdentifier("guard-mark")
    }
    private struct Lid: Shape {
        func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: r.minX, y: r.midY)); p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.midY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.5)); p.addQuadCurve(to: CGPoint(x: r.minX, y: r.midY), control: CGPoint(x: r.midX, y: r.maxY + r.height * 0.5)) } }
    }
}

/// صفحة السجل: سرعته الآن، وكل مرة غطّى فيها، وزر يعلّمه حين يخطئ
struct GuardPage: View {
    @ObservedObject private var diary = Diary.shared
    private static let when: DateFormatter = { let f = DateFormatter(); f.locale = Lingo.locale; f.setLocalizedDateFormatFromTemplate("d MMM jm"); return f }()
    var body: some View {
        List {
            if diary.pace > 0 {
                Section { HStack(spacing: 0) { fact("\(diary.pace)", L("نظرة في الثانية")); Divider(); fact("\(Int(diary.cost * 1000))", L("ميلي ثانية للنظرة")) }.frame(height: 74).listRowInsets(EdgeInsets()) }
            }
            Section {
                if diary.notes.isEmpty { Text(L("لم يغطِّ شيئًا بعد")).foregroundStyle(.secondary) }
                ForEach(diary.notes) { n in
                    HStack(spacing: 13) {
                        PortalBadge(icon: n.what == "person" ? "eye" : n.what == "phone" ? "iphone.gen3" : "camera")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name(n.what)).font(.body.weight(.medium)).strikethrough(n.wrong)
                            Text(Self.when.string(from: n.at) + (n.ok ? L("، ") + L("سمحت له") : "")).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        if n.what != "person", !n.wrong { Button(L("ليس صحيحًا")) { tap(.light); withAnimation(.snappy) { diary.wrong(n.id) } }.font(.footnote.weight(.semibold)).buttonStyle(.bordered).buttonBorderShape(.capsule) }
                    }
                    .padding(.vertical, 2)
                }
            } footer: { Text(L("قل له «ليس صحيحًا» حين يخطئ، فيتعلم على هاتفك. لا يحفظ صورة ولا صوتًا، ولا يرسل شيئًا.")) }
            if !diary.notes.isEmpty { Section { Button(L("امسح السجل"), role: .destructive) { withAnimation { diary.clear() } } } }
        }
        .navigationTitle(L("سجل الحارس")).navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("guard-page")
    }
    private func fact(_ n: String, _ t: String) -> some View { VStack(spacing: 1) { Text(n).font(.title2.weight(.bold)).monospacedDigit(); Text(t).font(.footnote).foregroundStyle(.secondary) }.frame(maxWidth: .infinity) }
    private func name(_ w: String) -> String {
        switch Eye.Lens(rawValue: w) {
        case .phone: return L("هاتف موجّه إلى شاشتك")
        case .camera: return L("كاميرا موجّهة إلى شاشتك")
        case .guardCam: return L("كاميرا مراقبة أمامك")
        default: return L("شخص ينظر إلى شاشتك")
        }
    }
}
