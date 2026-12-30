import CoreML
import Vision

/// عين تعرف ثلاثة أشكال: هاتفًا، وكاميرا، ووجهًا ثانيًا ينظر إلى الشاشة. لا تعرف من هو، ولا تحفظ صورة
final class Eye {
    enum Lens: String { case phone, camera, guardCam, person }
    struct Hit { var lens: Lens; var sure: Float }

    /// أسماء آلات التصوير عند أبل
    static let names: [String: Lens] = ["camera": .camera, "camcorder": .camera, "webcam": .camera, "surveillance_camera": .guardCam, "security_camera": .guardCam]

    private static let whole = CGRect(x: 0, y: 0, width: 1, height: 1)
    /// ست قطع متداخلة، من الأعلى حيث يقف الناس: الهاتف البعيد صغير في الصورة الكاملة وواضح في قطعته
    private static let tiles = [0.66, 0.38, 0].flatMap { y in [CGRect(x: 0, y: y, width: 0.56, height: 0.34), CGRect(x: 0.44, y: y, width: 0.56, height: 0.34)] }

    /// الطلبات تُصنع مرة واحدة، فلا تضيع لحظة عند كل نظرة
    private var near: VNCoreMLRequest?, far: VNCoreMLRequest?
    private let thing = VNClassifyImageRequest(), faces = VNDetectFaceRectanglesRequest()
    private var close: CGRect?          // حول وجه الشخص الثاني: هناك يرفع هاتفه

    init(url: URL?) {
        let c = MLModelConfiguration()
        #if targetEnvironment(simulator)
        c.computeUnits = .cpuOnly
        #endif
        if let m = url.flatMap({ try? MLModel(contentsOf: $0, configuration: c) }).flatMap({ try? VNCoreMLModel(for: $0) }) {
            near = VNCoreMLRequest(model: m)
            far = VNCoreMLRequest(model: m)
            near?.imageCropAndScaleOption = .scaleFit
            far?.imageCropAndScaleOption = .scaleFit
        }
    }

    /// نظرة واحدة: الصورة كاملة والوجوه في كل مرة، وبالتناوب قطعة مكبّرة أو أسماء الأشياء
    func look(_ h: VNImageRequestHandler, turn: Int) -> [Hit] {
        var all: [VNRequest] = [faces]
        if let near { all.append(near) }
        let zoom = turn % 2 == 0
        if zoom, let far {
            far.regionOfInterest = turn % 4 == 0 ? close ?? Self.tiles[(turn / 2) % 6] : Self.tiles[(turn / 2) % 6]
            all.append(far)
        } else {
            thing.regionOfInterest = turn % 4 == 1 ? Self.whole : close ?? CGRect(x: 0, y: 0.4375, width: 1, height: 0.5625)
            all.append(thing)
        }
        try? h.perform(all)
        var hits: [Hit] = []
        for q in zoom ? [near, far] : [near] {
            for o in q?.results as? [VNRecognizedObjectObservation] ?? [] {
                if let l = o.labels.first, l.identifier == "cell phone" { hits.append(Hit(lens: .phone, sure: min(l.confidence, o.confidence))) }
            }
        }
        if !zoom { for c in thing.results ?? [] { if let l = Self.names[c.identifier] { hits.append(Hit(lens: l, sure: c.confidence)) } } }
        // الوجه الأكبر أنت. وغيره من ينظر معك إن كان متجهًا إلى الشاشة
        let others = (faces.results ?? []).sorted { $0.boundingBox.width > $1.boundingBox.width }.dropFirst().filter { $0.confidence > 0.5 && abs($0.yaw?.doubleValue ?? 0) < 0.7 }
        if let f = others.first {
            hits.append(Hit(lens: .person, sure: f.confidence))
            let b = f.boundingBox, w = min(1, max(0.3, b.width * 5)), t = min(1, w * 0.5625)
            close = CGRect(x: min(1 - w, max(0, b.midX - w / 2)), y: min(1 - t, max(0, b.midY - t * 0.6)), width: w, height: t)
        } else { close = nil }
        return hits.sorted { $0.sure > $1.sure }
    }
}
