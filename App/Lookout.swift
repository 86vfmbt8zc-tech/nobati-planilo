import AVFoundation
import SwiftUI
import VideoToolbox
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
    /// الهاتف في يد موظف: من حوله ينظرون معه، فلا نحرس إلا من التصوير
    var guest = false { didSet { if guest != oldValue { show(easing: 0.4) } } }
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

    /// بصمة الوجه تحتاج الكاميرا نفسها: نتركها لها لحظة، ثم نرجع. وما كان مغطى يبقى مغطى
    func rest() async { await watch?.pause() }
    func back() { watch?.resume() }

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
        let l = !okLens && sight.lens != nil ? sight.lens : !okPeople && !guest && sight.person ? .person : nil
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

/// الكاميرا نفسها: أوسع زاوية وأعلى دقة. ننظر في كل صورة تصل، والنظرة السريعة لا تنتظر المكبّرة
final class Watch: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private static let line = DispatchQueue(label: "khazna.lookout", qos: .userInteractive)
    /// تشغيل الكاميرا وإيقافها وحدهما: إيقافها ينتظر آخر صورة، والصور تصل على line، فلو كانا معًا انتظر كل منهما الآخر
    static let gate = DispatchQueue(label: "khazna.lookout.gate", qos: .userInitiated)
    nonisolated(unsafe) private static var eye: Eye?        // لا يُلمس إلا من line
    private let session = AVCaptureSession()
    private let tell: @Sendable (Around) -> Void
    private let people: Bool
    private var last = 0.0, cost = 0.02
    private var judge = Judge()
    private let shrink = Shrink()

    init(people: Bool, _ tell: @escaping @Sendable (Around) -> Void) { self.people = people; self.tell = tell }

    /// تُحمَّل وتنظر مرة إلى صورة فارغة: أول نظرة هي الأبطأ
    static func wake() {
        line.async {
            guard eye == nil else { return }
            let e = Eye(url: Bundle.main.url(forResource: "Phones", withExtension: "mlmodelc"))
            var b: CVPixelBuffer?
            CVPixelBufferCreate(nil, 756, 1008, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &b)
            if let b { let h = VNImageRequestHandler(cvPixelBuffer: b); for _ in 0..<3 { _ = e.glance(h); _ = e.zoom(h) } }
            eye = e
        }
    }

    /// أوسع كاميرا أمامية في هذا الهاتف، وأوسع صورها، ثم أدقها
    private static func widest() -> (AVCaptureDevice, AVCaptureDevice.Format)? {
        let l = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInUltraWideCamera, .builtInWideAngleCamera], mediaType: .video, position: .front).devices
        func size(_ f: AVCaptureDevice.Format) -> CMVideoDimensions { CMVideoFormatDescriptionGetDimensions(f.formatDescription) }
        /// ما يراه بالطول وبالعرض معًا
        func view(_ f: AVCaptureDevice.Format) -> Double {
            let s = size(f), t = tan(Double(f.videoFieldOfView) * .pi / 360)
            return (t * t * Double(s.height) / Double(s.width) * 50).rounded()
        }
        var best: (AVCaptureDevice, AVCaptureDevice.Format)?, top = (0.0, 0)
        for d in l {
            for f in d.formats {
                let s = size(f), kind = CMFormatDescriptionGetMediaSubType(f.formatDescription)
                guard kind == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, (1900...4100).contains(s.width), f.videoFieldOfView > 0 else { continue }
                guard f.videoSupportedFrameRateRanges.contains(where: { $0.minFrameRate <= 30 && $0.maxFrameRate >= 30 }) else { continue }
                let mark = (view(f), Int(s.width) * Int(s.height))
                if mark > top { top = mark; best = (d, f) }
            }
        }
        return best
    }

    func run() {
        Self.gate.async { [self] in
            let best = Self.widest()
            guard let d = best?.0 ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front), let i = try? AVCaptureDeviceInput(device: d), session.canAddInput(i) else { return }
            session.beginConfiguration()
            session.automaticallyConfiguresApplicationAudioSession = false
            session.addInput(i)
            let own: AVCaptureSession.Preset = best == nil ? .high : .inputPriority
            if session.canSetSessionPreset(own) { session.sessionPreset = own }
            let o = AVCaptureVideoDataOutput()
            o.alwaysDiscardsLateVideoFrames = true          // دائمًا أحدث صورة، لا صف ينتظر
            o.setSampleBufferDelegate(self, queue: Self.line)
            guard session.canAddOutput(o) else { session.commitConfiguration(); return }
            session.addOutput(o)
            let kind = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
            if o.availableVideoPixelFormatTypes.contains(kind) { o.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kind] }
            if (try? d.lockForConfiguration()) != nil {
                if let f = best?.1 { d.activeFormat = f }
                d.videoZoomFactor = d.minAvailableVideoZoomFactor
                // ثلاثون صورة في الثانية حتى في الظلام، فلا تطول اللحظة بين صورتين
                if d.activeFormat.videoSupportedFrameRateRanges.contains(where: { $0.minFrameRate <= 30 && $0.maxFrameRate >= 30 }) {
                    d.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30)
                    d.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 30)
                }
                d.unlockForConfiguration()
            }
            if let c = o.connection(with: .video), c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            session.commitConfiguration()
            session.startRunning()
        }
        Self.wake()
    }
    func halt() { Self.gate.async { [self] in session.stopRunning() } }
    /// لا ينتظر أكثر من لحظة: بصمتك تُطلب ولو تأخرت الكاميرا، وإلا بقيت محبوسًا في الشاشة الكاملة
    func pause(limit: Double = 0.8) async {
        await withCheckedContinuation { c in
            let once = Once { c.resume() }
            Self.gate.async { [self] in session.stopRunning(); once.go() }
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + limit) { once.go() }
        }
    }
    func resume() { Self.gate.async { [self] in session.startRunning() } }

    /// أول من يصل يكمل، والثاني لا يفعل شيئًا
    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var work: (@Sendable () -> Void)?
        init(_ w: @escaping @Sendable () -> Void) { work = w }
        func go() {
            lock.lock()
            let w = work
            work = nil
            lock.unlock()
            w?()
        }
    }

    func captureOutput(_ o: AVCaptureOutput, didOutput b: CMSampleBuffer, from c: AVCaptureConnection) {
        let now = CACurrentMediaTime(), heat = ProcessInfo.processInfo.thermalState
        // هاتف ساخن: نظرات أقل، ولا نتوقف
        guard now - last >= (heat == .critical ? 0.5 : heat == .serious ? 0.15 : 0), let eye = Self.eye, let p = CMSampleBufferGetImageBuffer(b) else { return }
        last = now
        let way: CGImagePropertyOrientation = CVPixelBufferGetHeight(p) > CVPixelBufferGetWidth(p) ? .up : .right
        // القريب أولًا، ونغطي قبل أن نبحث عن البعيد
        say(eye.glance(VNImageRequestHandler(cvPixelBuffer: shrink.half(p) ?? p, orientation: way)))
        // وما بقي من وقت الصورة للتكبير: مرة على الأقل، ومرتان أو ثلاث على الهواتف السريعة
        let full = VNImageRequestHandler(cvPixelBuffer: p, orientation: way)
        for n in 0..<3 {
            let t = CACurrentMediaTime()
            if n > 0, heat != .nominal || t - now + cost > 0.031 { break }
            say(eye.zoom(full))
            cost += (CACurrentMediaTime() - t - cost) * 0.2
        }
    }
    private func say(_ l: [Eye.Hit]) {
        if let s = judge.take(people ? l : l.filter { $0.lens != .person }, at: CACurrentMediaTime()) { tell(s) }
    }

    /// صورة مصغّرة للنظرة السريعة، تصنعها شريحة الفيديو نفسها
    private final class Shrink {
        private var tool: VTPixelTransferSession?, pool: CVPixelBufferPool?, size = (0, 0)
        func half(_ p: CVPixelBuffer) -> CVPixelBuffer? {
            let w = CVPixelBufferGetWidth(p), h = CVPixelBufferGetHeight(p), k = 1080 / Double(max(w, h))
            guard k < 0.8 else { return nil }
            if size != (w, h) {
                size = (w, h)
                let a: [CFString: Any] = [kCVPixelBufferWidthKey: Int(Double(w) * k) / 2 * 2, kCVPixelBufferHeightKey: Int(Double(h) * k) / 2 * 2, kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary]
                CVPixelBufferPoolCreate(nil, nil, a as CFDictionary, &pool)
                if tool == nil { VTPixelTransferSessionCreate(allocator: nil, pixelTransferSessionOut: &tool) }
            }
            var o: CVPixelBuffer?
            guard let tool, let pool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &o) == kCVReturnSuccess, let o, VTPixelTransferSessionTransferImage(tool, from: p, to: o) == noErr else { return nil }
            return o
        }
    }

    /// متى نغطي ومتى نكشف
    struct Judge {
        /// الغطاء لا يرفع فور أن يختفي من رأيناه: قد يكون مال بوجهه لحظة. ولمستك ترفعه متى شئت
        static let stay = 6.0
        private var now = Around()
        private var doubt = -9.0        // آخر مرة رأينا فيها شيئًا غير واضح
        private var last = -9.0         // آخر مرة رأينا فيها آلة تصوير
        private var came: Double?, left = -9.0, distant = false     // متى جاء الشخص، ومتى رأيناه آخر مرة، وهل هو بعيد

        /// يرجع الحال فقط حين يتغير
        mutating func take(_ all: [Eye.Hit], at t: Double) -> Around? {
            let was = now, l = all.filter { $0.lens != .person }.sorted { $0.sure > $1.sure }
            let clear = l.first { $0.sure >= ($0.lens == .phone ? 0.5 : 0.6) }, faint = l.first { $0.sure >= ($0.lens == .phone ? 0.28 : 0.4) }
            // المشكوك فيه يحتاج نظرتين في نصف ثانية. وهو مغطى يكفي الشك ليبقى مغطى
            let again = faint != nil && t - doubt < 0.5
            if faint != nil { doubt = t }
            if let h = clear ?? (again || now.lens != nil ? faint : nil) {
                last = t
                if now.lens == nil { now.lens = h.lens }
            } else if t - last > Self.stay { now.lens = nil }
            // من يمر أمامك لا ينظر: نعدّه ناظرًا بعد ربع ثانية، والبعيد بعد أكثر من نصفها
            let p = all.filter { $0.lens == .person }
            if !p.isEmpty {
                left = t
                if came == nil { came = t; distant = true }
                if p.contains(where: { !$0.far }) { distant = false }
                if t - (came ?? t) >= (distant ? 0.6 : 0.25) { now.person = true }
            } else if t - left > (now.person ? Self.stay : distant ? 0.8 : 0.2) { came = nil; now.person = false }
            return now == was ? nil : now
        }
    }
}
