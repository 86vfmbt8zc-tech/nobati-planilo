import AVFoundation
import SwiftUI
import Vision

/// يحرس الوثيقة المقفلة وهي مفتوحة: الكاميرا الأمامية تنظر، وإذا رأت هاتفًا أو كاميرا غطّى الضباب الوثيقة وحدها.
/// تعمل ما دامت الوثيقة أمامك فقط، ولا تحفظ صورة ولا ترسلها
@MainActor
final class Lookout: ObservableObject {
    static let shared = Lookout()
    static let slot = "lookout"
    static var wanted: Bool { UserDefaults.standard.object(forKey: slot) as? Bool ?? true }
    /// رفضت الكاميرا من قبل، فلا نستطيع أن ننظر
    static var blocked: Bool { [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video)) }

    @Published private(set) var seen: Eye.Lens?
    private var trusted = false                 // سمحت أنت هذه المرة
    private var watch: Watch?
    private var turn = 0

    func start() async {
        guard watch == nil, Self.wanted else { return }
        turn += 1
        let t = turn
        trusted = false
        if Demo.on {
            guard Demo.watched else { return }
            try? await Task.sleep(for: .seconds(1.6))
            if t == turn { hear(.phone, t) }
            return
        }
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined { await FaceGate.quiet { _ = await AVCaptureDevice.requestAccess(for: .video) } }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized, t == turn else { return }
        let w = Watch { l in Task { @MainActor in Lookout.shared.hear(l, t) } }
        watch = w
        w.run()
    }

    func stop() {
        turn += 1
        watch?.halt()
        watch = nil
        trusted = false
        if seen != nil { seen = nil }
    }

    /// أنت راضٍ: موظف يصوّر جوازك مثلًا. حتى تُغلق الوثيقة
    func trust() {
        trusted = true
        withAnimation(.easeOut(duration: 0.35)) { seen = nil }
    }

    private func hear(_ l: Eye.Lens?, _ t: Int) {
        guard t == turn, !trusted, l != seen else { return }
        if l != nil, seen == nil { haptic(.warning) }
        withAnimation(l == nil ? .easeInOut(duration: 0.6) : .easeOut(duration: 0.16)) { seen = l }
    }
}

/// الكاميرا نفسها: نظرة كل نصف ثانية تقريبًا. يكفي أن تتفق نظرتان ليظهر الضباب، ويزول بعد أربع لا ترى شيئًا
final class Watch: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let session = AVCaptureSession()
    private let line = DispatchQueue(label: "khazna.lookout", qos: .userInitiated)
    private let tell: @Sendable (Eye.Lens?) -> Void
    private var eye: Eye?
    private var last = 0.0
    private var looks: [Eye.Lens?] = []
    private var on = false

    init(_ tell: @escaping @Sendable (Eye.Lens?) -> Void) { self.tell = tell }

    func run() {
        line.async { [self] in
            guard let d = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front), let i = try? AVCaptureDeviceInput(device: d), session.canAddInput(i) else { return }
            eye = Eye(url: Bundle.main.url(forResource: "Phones", withExtension: "mlmodelc"))
            session.beginConfiguration()
            session.automaticallyConfiguresApplicationAudioSession = false
            session.sessionPreset = session.canSetSessionPreset(.hd1280x720) ? .hd1280x720 : .high
            session.addInput(i)
            let o = AVCaptureVideoDataOutput()
            o.alwaysDiscardsLateVideoFrames = true
            o.setSampleBufferDelegate(self, queue: line)
            if session.canAddOutput(o) { session.addOutput(o) }
            if let c = o.connection(with: .video), c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            session.commitConfiguration()
            // نظرات قليلة تكفي، فلا يسخن الهاتف
            if let r = d.activeFormat.videoSupportedFrameRateRanges.first, (try? d.lockForConfiguration()) != nil {
                d.activeVideoMinFrameDuration = CMTime(value: 1, timescale: CMTimeScale(max(10, r.minFrameRate.rounded(.up))))
                d.unlockForConfiguration()
            }
            session.startRunning()
        }
    }
    func halt() { line.async { [self] in session.stopRunning(); eye = nil } }

    func captureOutput(_ o: AVCaptureOutput, didOutput b: CMSampleBuffer, from c: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard now - last > 0.4, let eye, let p = CMSampleBufferGetImageBuffer(b) else { return }
        last = now
        let tall = CVPixelBufferGetHeight(p) > CVPixelBufferGetWidth(p)
        looks = Array((looks + [Self.judge(eye.look(VNImageRequestHandler(cvPixelBuffer: p, orientation: tall ? .up : .right), tall: true))]).suffix(4))
        let hits = looks.compactMap { $0 }
        if !on, looks.suffix(3).compactMap({ $0 }).count >= 2 { on = true } else if on, looks.count == 4, hits.isEmpty { on = false }
        tell(on ? hits.last : nil)
    }

    static func judge(_ l: [Eye.Hit]) -> Eye.Lens? { l.first { $0.sure >= ($0.lens == .phone ? 0.6 : 0.5) }?.lens }
}

// MARK: الضباب والتحذير

/// ضباب فوق هذا الجزء وحده، والتطبيق كله يبقى يعمل
struct Fogged: ViewModifier {
    let on: Bool
    var round: CGFloat = CardFace.corner
    func body(content: Content) -> some View {
        // لا يبقى تحت الضباب ما يُقرأ: زجاج النظام يرفع كلامه فوق أي غطاء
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
        }
    }
    var body: some View {
        VStack(spacing: 9) {
            Glasseye().frame(width: 70, height: 70)
            VStack(spacing: 2) {
                Text(L("يتم تصويرك الآن، احذر")).font(.headline)
                Text(what).font(.subheadline).foregroundStyle(.secondary)
            }
            Button { tap(.light); trust() } label: { Text(L("اسمح هذه المرة")).font(.footnote.weight(.semibold)).padding(.horizontal, 16).frame(height: 34).background(.primary.opacity(0.10), in: Capsule()) }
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
