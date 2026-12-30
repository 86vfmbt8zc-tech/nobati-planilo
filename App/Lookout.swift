import AVFoundation
import SwiftUI
import Vision

/// يحرس الوثيقة المقفلة وهي مفتوحة: الكاميرا الأمامية تنظر، وإذا رأت هاتفًا أو كاميرا أو شخصًا ينظر معك غطّى الضباب الوثيقة وحدها.
/// تعمل ما دامت الوثيقة أمامك فقط، ولا تحفظ صورة ولا ترسلها
@MainActor
final class Lookout: ObservableObject {
    static let shared = Lookout()
    static let slot = "lookout"
    static var wanted: Bool { UserDefaults.standard.object(forKey: slot) as? Bool ?? true }
    private static var allowed: Bool { AVCaptureDevice.authorizationStatus(for: .video) == .authorized }
    /// رفضت الكاميرا من قبل، فلا نستطيع أن ننظر
    static var blocked: Bool { [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video)) }

    /// شخص ينظر معك: خيار وحده، فقد لا يزعجك
    static let people = "lookout-people"

    @Published private(set) var seen: Eye.Lens?
    private var sight = Around()
    private var okLens = false, okPeople = false        // سمحت أنت، حتى تُغلق الوثيقة
    private var watch: Watch?
    private var turn = 0

    /// العين تُحمَّل قبل أن تحتاجها، فأول نظرة لا تنتظر
    func warm() { if !Demo.on, Self.wanted, Self.allowed { Watch.wake() } }

    /// ask: الوثيقة مفتوحة أمامك، فيمكن أن نطلب إذن الكاميرا أول مرة. وإلا نبدأ بصمت قبل أن تنفتح
    func start(ask: Bool) async {
        guard watch == nil, Self.wanted else { return }
        if Demo.on {
            guard ask, let l = Demo.watched else { return }
            turn += 1
            let t = turn
            try? await Task.sleep(for: .seconds(1.6))
            hear(l == .person ? Around(person: true) : Around(lens: l), t)
            return
        }
        let t = turn
        if ask, AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined { await FaceGate.quiet { _ = await AVCaptureDevice.requestAccess(for: .video) } }
        guard Self.allowed, t == turn, watch == nil else { return }
        let w = Watch(people: UserDefaults.standard.object(forKey: Self.people) as? Bool ?? true) { l in DispatchQueue.main.async { MainActor.assumeIsolated { Lookout.shared.hear(l, t) } } }
        watch = w
        w.run()
    }

    func stop() {
        turn += 1
        watch?.halt()
        watch = nil
        okLens = false
        okPeople = false
        sight = Around()
        if seen != nil { seen = nil }
    }

    /// أنت راضٍ. من سمحت له بالنظر لا يفتح الباب لهاتف يصوّر
    func trust() {
        if seen == .person { okPeople = true } else { okLens = true }
        show(easing: 0.35)
    }

    /// يظهر الضباب في لحظته بلا حركة، ويزول بهدوء
    private func hear(_ s: Around, _ t: Int) {
        guard t == turn else { return }
        sight = s
        show(easing: 0.4)
    }
    private func show(easing d: Double) {
        let l = !okLens && sight.lens != nil ? sight.lens : !okPeople && sight.person ? .person : nil
        guard l != seen else { return }
        if l == nil { withAnimation(.easeInOut(duration: d)) { seen = nil } } else {
            let first = seen == nil
            var now = Transaction()
            now.disablesAnimations = true
            withTransaction(now) { seen = l }
            if first { haptic(.warning) }
        }
    }
}

/// ما أمام الشاشة الآن
struct Around: Equatable { var lens: Eye.Lens?; var person = false }

/// الكاميرا نفسها: ننظر في كل صورة تصل، ولا ننتظر تأكيدًا إن كان الشكل واضحًا. والمشكوك فيه يحتاج نظرتين متتاليتين
final class Watch: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private static let line = DispatchQueue(label: "khazna.lookout", qos: .userInteractive)
    nonisolated(unsafe) private static var eye: Eye?        // لا يُلمس إلا من line
    private let session = AVCaptureSession()
    private let tell: @Sendable (Around) -> Void
    private let people: Bool
    private var turn = 0, last = 0.0
    private var judge = Judge()

    init(people: Bool, _ tell: @escaping @Sendable (Around) -> Void) { self.people = people; self.tell = tell }

    /// تُحمَّل وتنظر مرة إلى صورة فارغة: أول نظرة هي الأبطأ
    static func wake() {
        line.async {
            guard eye == nil else { return }
            let e = Eye(url: Bundle.main.url(forResource: "Phones", withExtension: "mlmodelc"))
            var b: CVPixelBuffer?
            CVPixelBufferCreate(nil, 1080, 1920, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &b)
            if let b { for t in 0..<2 { _ = e.look(VNImageRequestHandler(cvPixelBuffer: b), turn: t) } }
            eye = e
        }
    }

    func run() {
        Self.line.async { [self] in
            guard let d = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front), let i = try? AVCaptureDeviceInput(device: d), session.canAddInput(i) else { return }
            session.beginConfiguration()
            session.automaticallyConfiguresApplicationAudioSession = false
            session.sessionPreset = session.canSetSessionPreset(.hd1920x1080) ? .hd1920x1080 : .high
            session.addInput(i)
            let o = AVCaptureVideoDataOutput()
            o.alwaysDiscardsLateVideoFrames = true          // دائمًا أحدث صورة، لا صف ينتظر
            o.setSampleBufferDelegate(self, queue: Self.line)
            if session.canAddOutput(o) { session.addOutput(o) }
            if let c = o.connection(with: .video), c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            session.commitConfiguration()
            // ثلاثون صورة في الثانية حتى في الظلام، فلا تطول اللحظة بين صورتين
            if d.activeFormat.videoSupportedFrameRateRanges.contains(where: { $0.minFrameRate <= 30 && $0.maxFrameRate >= 30 }), (try? d.lockForConfiguration()) != nil {
                d.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30)
                d.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 30)
                d.unlockForConfiguration()
            }
            session.startRunning()
        }
        Self.wake()
    }
    func halt() { Self.line.async { [self] in session.stopRunning() } }

    func captureOutput(_ o: AVCaptureOutput, didOutput b: CMSampleBuffer, from c: AVCaptureConnection) {
        let now = CACurrentMediaTime(), heat = ProcessInfo.processInfo.thermalState
        // هاتف ساخن: نظرات أقل، ولا نتوقف
        guard now - last >= (heat == .critical ? 0.5 : heat == .serious ? 0.15 : 0), let eye = Self.eye, let p = CMSampleBufferGetImageBuffer(b) else { return }
        last = now
        turn += 1
        let tall = CVPixelBufferGetHeight(p) > CVPixelBufferGetWidth(p)
        let l = eye.look(VNImageRequestHandler(cvPixelBuffer: p, orientation: tall ? .up : .right), turn: turn)
        if let s = judge.take(people ? l : l.filter { $0.lens != .person }, at: now) { tell(s) }
    }

    /// متى نغطي ومتى نكشف
    struct Judge {
        private var now = Around()
        private var maybe = 0           // كم نظرة متتالية فيها شك
        private var last = 0.0          // آخر مرة رأينا فيها آلة تصوير
        private var came: Double?, left = 0.0       // متى جاء الشخص، ومتى رأيناه آخر مرة

        /// يرجع الحال فقط حين يتغير
        mutating func take(_ all: [Eye.Hit], at t: Double) -> Around? {
            let was = now, l = all.filter { $0.lens != .person }
            let clear = l.first { $0.sure >= ($0.lens == .phone ? 0.5 : 0.6) }, faint = l.first { $0.sure >= ($0.lens == .phone ? 0.28 : 0.4) }
            maybe = faint == nil ? 0 : maybe + 1
            // وهو مغطى يكفي الشك ليبقى مغطى
            if let h = clear ?? (maybe >= 2 || now.lens != nil ? faint : nil) {
                last = t
                if now.lens == nil { now.lens = h.lens }
            } else if t - last > 1.2 { now.lens = nil }
            // من يمر أمامك لا ينظر: نعدّه ناظرًا بعد ربع ثانية
            if all.contains(where: { $0.lens == .person }) {
                left = t
                if came == nil { came = t }
                if t - (came ?? t) >= 0.25 { now.person = true }
            } else if t - left > (now.person ? 1.2 : 0.2) { came = nil; now.person = false }
            return now == was ? nil : now
        }
    }
}

// MARK: الضباب والتحذير

/// ضباب فوق هذا الجزء وحده، والتطبيق كله يبقى يعمل
struct Fogged: ViewModifier {
    let on: Bool
    var round: CGFloat = CardFace.corner
    func body(content: Content) -> some View {
        // لا يبقى تحت الضباب ما يُقرأ
        content
            .opacity(on ? 0 : 1)
            .overlay { if on { Mist().clipShape(RoundedRectangle(cornerRadius: round, style: .continuous)).transition(.opacity) } }
            .allowsHitTesting(!on)
            .accessibilityHidden(on)
    }
}

/// غيم أبيض يتحرك ببطء، ولا يُقرأ ما تحته
private struct Mist: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: calm || Demo.still)) { t in
            Canvas { c, s in
                let k = t.date.timeIntervalSinceReferenceDate
                c.addFilter(.blur(radius: s.width * 0.09))
                for i in 0..<7 {
                    let d = Double(i), w = s.width * (0.52 + 0.1 * sin(d * 2.1)), h = max(90, s.height * 0.5)
                    let x = s.width * (0.5 + 0.55 * sin(k * 0.16 + d * 1.7)), y = s.height * (0.5 + 0.42 * cos(k * 0.13 + d * 2.3))
                    c.fill(Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)), with: .color(.white.opacity(i % 2 == 0 ? 0.34 : 0.2)))
                }
            }
        }
        .background(.thickMaterial)
        .background(Color(.systemBackground).opacity(0.6))
    }
}

/// التحذير فوق الضباب: كاميرا، وماذا رأينا، وزر إن كنت راضيًا
struct Caught: View {
    let lens: Eye.Lens
    let trust: () -> Void
    private var what: String {
        switch lens {
        case .phone: return L("هاتف موجّه إلى شاشتك")
        case .camera: return L("كاميرا موجّهة إلى شاشتك")
        case .guardCam: return L("كاميرا مراقبة أمامك")
        case .person: return L("الوثيقة مخفية حتى تسمح له")
        }
    }
    var body: some View {
        VStack(spacing: 9) {
            if lens == .person {
                Image(systemName: "eye.fill").font(.system(size: 30, weight: .semibold)).foregroundStyle(.white).frame(width: 70, height: 70).background(Color(white: 0.12), in: Circle()).accessibilityHidden(true)
            } else { Glasseye().frame(width: 70, height: 70) }
            VStack(spacing: 2) {
                Text(lens == .person ? L("شخص ينظر إلى شاشتك") : L("يتم تصويرك الآن، احذر")).font(.headline)
                Text(what).font(.subheadline).foregroundStyle(.secondary)
            }
            Button { tap(.light); trust() } label: { Text(lens == .person ? L("أسمح له") : L("اسمح هذه المرة")).font(.footnote.weight(.semibold)).padding(.horizontal, 16).frame(height: 34).background(.primary.opacity(0.10), in: Capsule()) }
                .buttonStyle(Squeeze(by: 0.95)).accessibilityIdentifier("trust")
        }
        .multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 14)
        .accessibilityElement(children: .contain).accessibilityIdentifier("caught")
    }
}

/// عدسة تنفتح شفراتها وتنغلق، وفوقها ضوء التسجيل الأحمر
private struct Glasseye: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        TimelineView(.animation(paused: calm || Demo.still)) { t in
            Canvas { c, s in
                let k = t.date.timeIntervalSinceReferenceDate, r = s.width / 2, m = CGPoint(x: r, y: r)
                func disc(_ q: CGFloat) -> Path { Path(ellipseIn: CGRect(x: m.x - q, y: m.y - q, width: q * 2, height: q * 2)) }
                c.fill(disc(r), with: .linearGradient(Gradient(colors: [Color(white: 0.34), Color(white: 0.08)]), startPoint: .zero, endPoint: CGPoint(x: s.width, y: s.height)))
                c.stroke(disc(r * 0.965), with: .color(.white.opacity(0.22)), lineWidth: r * 0.03)
                c.fill(disc(r * 0.80), with: .color(Color(white: 0.03)))
                for i in 0..<48 {
                    let a = Double(i) / 48 * 2 * .pi
                    var p = Path()
                    p.move(to: CGPoint(x: m.x + cos(a) * r * 0.85, y: m.y + sin(a) * r * 0.85))
                    p.addLine(to: CGPoint(x: m.x + cos(a) * r * 0.92, y: m.y + sin(a) * r * 0.92))
                    c.stroke(p, with: .color(.white.opacity(0.16)), lineWidth: 1)
                }
                c.fill(disc(r * 0.70), with: .radialGradient(Gradient(colors: [Color(red: 0.42, green: 0.50, blue: 0.86), Color(red: 0.16, green: 0.12, blue: 0.40), Color(red: 0.03, green: 0.03, blue: 0.10)]), center: CGPoint(x: r * 0.86, y: r * 0.80), startRadius: 0, endRadius: r * 0.74))
                // ست شفرات حول فتحة تضيق وتتسع
                let open = r * (0.30 + 0.12 * sin(k * 1.9)), turn = open / r * 1.4
                var blades = disc(r * 0.70)
                blades.addLines((0..<6).map { i in let a = Double(i) / 6 * 2 * .pi + turn; return CGPoint(x: m.x + cos(a) * open, y: m.y + sin(a) * open) })
                blades.closeSubpath()
                c.fill(blades, with: .color(Color(white: 0.10).opacity(0.90)), style: FillStyle(eoFill: true))
                for i in 0..<6 {
                    let a = Double(i) / 6 * 2 * .pi + turn, b = a + 1.25
                    var p = Path()
                    p.move(to: CGPoint(x: m.x + cos(a) * open, y: m.y + sin(a) * open))
                    p.addLine(to: CGPoint(x: m.x + cos(b) * r * 0.70, y: m.y + sin(b) * r * 0.70))
                    c.stroke(p, with: .color(.white.opacity(0.26)), lineWidth: 1)
                }
                c.fill(Path(ellipseIn: CGRect(x: r * 0.60, y: r * 0.52, width: r * 0.34, height: r * 0.22)), with: .color(.white.opacity(0.42)))
                let on = calm || Demo.still || Int(k * 1.6) % 2 == 0
                c.fill(Path(ellipseIn: CGRect(x: s.width * 0.80, y: 0, width: r * 0.38, height: r * 0.38)), with: .color(.red.opacity(on ? 1 : 0.35)))
                c.stroke(Path(ellipseIn: CGRect(x: s.width * 0.80, y: 0, width: r * 0.38, height: r * 0.38)), with: .color(.white.opacity(0.9)), lineWidth: 1.5)
            }
        }
        .accessibilityHidden(true)
    }
}
