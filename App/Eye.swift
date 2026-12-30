import CoreML
import Vision

/// عين تعرف ثلاثة أشكال: هاتفًا، وكاميرا، ووجهًا ينظر إلى الشاشة. لا تعرف من هو، ولا تحفظ صورة.
/// لها نظرتان: سريعة على الصورة كاملة، ومكبّرة على جزء منها بكل دقته، تبدأ بالأشخاص ثم تمسح البقية
final class Eye {
    enum Lens: String { case phone, camera, guardCam, person }
    struct Hit { var lens: Lens; var sure: Float; var far = false }

    /// أسماء آلات التصوير عند أبل
    static let names: [String: Lens] = ["camera": .camera, "camcorder": .camera, "webcam": .camera, "surveillance_camera": .guardCam, "security_camera": .guardCam]

    /// مسح الصورة قطعة قطعة، من الأعلى حيث يقف الناس: ست كبيرة بينها اثنتا عشرة صغيرة للبعيد جدًا
    private static let sweep: [CGRect] = {
        let big = [0.58, 0.29, 0].flatMap { y in [0, 0.44].map { CGRect(x: $0, y: y, width: 0.56, height: 0.42) } }
        let small = [0.745, 0.53, 0.32, 0.10].flatMap { y in [0.33, 0, 0.66].map { CGRect(x: $0, y: y, width: 0.34, height: 0.255) } }
        return (0..<6).flatMap { [small[$0 * 2], big[$0], small[$0 * 2 + 1]] }
    }()

    /// الطلبات تُصنع مرة واحدة، فلا تضيع لحظة عند كل نظرة
    private var near: VNCoreMLRequest?, far: VNCoreMLRequest?
    private let faces = VNDetectFaceRectanglesRequest(), farFaces = VNDetectFaceRectanglesRequest(), bodies = VNDetectHumanRectanglesRequest()
    private let thing = VNClassifyImageRequest(), farThing = VNClassifyImageRequest()
    private var turn = 0, step = 0, tile = 0, aim = 0
    private var owner: CGRect?          // وجهك: الأكبر
    private var spots: [CGRect] = []    // حول كل شخص غيرك
    private var hot: CGRect?            // هنا رأينا شيئًا، فنرجع إليه أولًا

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
        bodies.upperBodyOnly = true
    }

    /// السريعة: الصورة كاملة مصغّرة
    func glance(_ h: VNImageRequestHandler) -> [Hit] {
        turn += 1
        var all: [VNRequest] = [faces]
        if let near { all.append(near) }
        let name = turn % 3 == 0, people = turn % 5 == 1
        if name { all.append(thing) }
        if people { all.append(bodies) }
        try? h.perform(all)
        var hits = Self.phones(near) + (name ? Self.things(thing) : [])
        let l = (faces.results ?? []).filter { $0.confidence > 0.4 }.sorted { $0.boundingBox.width > $1.boundingBox.width }
        // وجهك قريب فهو كبير. ووجه صغير وحده ليس وجهك
        owner = l.first.flatMap { $0.boundingBox.width >= 0.09 ? $0.boundingBox : nil }
        let others = owner == nil ? l : Array(l.dropFirst())
        for f in others { if let p = Self.person(f, f.boundingBox) { hits.append(p) } }
        if people {
            let b = (bodies.results ?? []).filter { $0.confidence > 0.35 }.map(\.boundingBox).filter { b in owner.map { !b.insetBy(dx: -0.02, dy: -0.02).contains(CGPoint(x: $0.midX, y: $0.midY)) } ?? true }
            spots = b.map { Self.square(CGPoint(x: $0.midX, y: $0.maxY - $0.height * 0.42), max(0.15, $0.width * 1.5)) } + others.map { Self.square(CGPoint(x: $0.boundingBox.midX, y: $0.boundingBox.midY - $0.boundingBox.height * 0.4), max(0.15, $0.boundingBox.width * 4.5)) }
            spots = Array(spots.prefix(4))
        }
        return hits
    }

    /// المكبّرة: جزء واحد من الصورة بكل دقتها
    func zoom(_ h: VNImageRequestHandler) -> [Hit] {
        guard let far else { return [] }
        step += 1
        let r: CGRect
        if step % 2 == 0, let hot { r = hot } else if step % 2 == 0 || step % 4 == 1, !spots.isEmpty { aim += 1; r = spots[aim % spots.count] } else { tile += 1; r = Self.sweep[tile % Self.sweep.count] }
        far.regionOfInterest = r
        farFaces.regionOfInterest = r
        var all: [VNRequest] = [far, farFaces]
        let name = step % 3 == 0
        if name { farThing.regionOfInterest = r; all.append(farThing) }
        try? h.perform(all)
        var hits = Self.phones(far) + (name ? Self.things(farThing) : [])
        for f in farFaces.results ?? [] where f.confidence > 0.5 {
            // مكان الوجه في القطعة، ثم في الصورة كلها
            let b = CGRect(x: r.minX + f.boundingBox.minX * r.width, y: r.minY + f.boundingBox.minY * r.height, width: f.boundingBox.width * r.width, height: f.boundingBox.height * r.height)
            if let o = owner, o.insetBy(dx: -0.03, dy: -0.03).contains(CGPoint(x: b.midX, y: b.midY)) { continue }
            if let p = Self.person(f, b) { hits.append(p) }
        }
        if hits.contains(where: { $0.sure >= 0.28 }) { hot = r } else if r == hot { hot = nil }
        return hits
    }

    /// مربع حول نقطة، لا يخرج من الصورة. الصورة ثلاثة على أربعة
    private static func square(_ c: CGPoint, _ side: CGFloat) -> CGRect {
        let w = min(1, side), t = min(1, w * 0.75)
        return CGRect(x: min(1 - w, max(0, c.x - w / 2)), y: min(1 - t, max(0, c.y - t / 2)), width: w, height: t)
    }
    /// ينظر إلى الشاشة، وليس بعيدًا إلى حد لا يقرأ منها شيئًا
    private static func person(_ f: VNFaceObservation, _ b: CGRect) -> Hit? {
        let far = b.width < 0.06, turned = abs(f.yaw?.doubleValue ?? 0)
        return b.width >= 0.022 && turned < (far ? 0.45 : 0.7) ? Hit(lens: .person, sure: f.confidence, far: far) : nil
    }
    private static func phones(_ q: VNCoreMLRequest?) -> [Hit] {
        (q?.results as? [VNRecognizedObjectObservation] ?? []).compactMap { o in o.labels.first.flatMap { $0.identifier == "cell phone" ? Hit(lens: .phone, sure: min($0.confidence, o.confidence)) : nil } }
    }
    private static func things(_ q: VNClassifyImageRequest) -> [Hit] {
        (q.results ?? []).compactMap { c in names[c.identifier].map { Hit(lens: $0, sure: c.confidence) } }
    }
}
