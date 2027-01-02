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
        var big: [CGRect] = [], small: [CGRect] = [], all: [CGRect] = []
        let rows: [CGFloat] = [0.58, 0.29, 0], fine: [CGFloat] = [0.745, 0.53, 0.32, 0.10]
        for y in rows { for x: CGFloat in [0, 0.44] { big.append(CGRect(x: x, y: y, width: 0.56, height: 0.42)) } }
        for y in fine { for x: CGFloat in [0.33, 0, 0.66] { small.append(CGRect(x: x, y: y, width: 0.34, height: 0.255)) } }
        for i in 0..<6 { all += [small[i * 2], big[i], small[i * 2 + 1]] }
        return all
    }()

    /// الطلبات تُصنع مرة واحدة، فلا تضيع لحظة عند كل نظرة
    private var near: VNCoreMLRequest?, far: VNCoreMLRequest?
    private let faces = VNDetectFaceRectanglesRequest(), farFaces = VNDetectFaceRectanglesRequest(), bodies = VNDetectHumanRectanglesRequest()
    private let thing = VNClassifyImageRequest(), farThing = VNClassifyImageRequest()
    private var turn = 0, step = 0, tile = 0, aim = 0
    private(set) var owner: CGRect?          // وجهك: الأكبر
    private(set) var lifted: CGRect?         // يدان مرفوعتان أمام وجه غيرك: هكذا يُمسك الهاتف للتصوير
    private let pose = VNDetectHumanBodyPoseRequest()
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
        let arms = turn % 8 == 3
        try? h.perform(all)
        // وحدها: إن لم يعرفها هذا الهاتف فلا تضيع معها بقية النظرة
        if arms { try? h.perform([pose]) }
        var hits = Self.phones(near) + (name ? Self.things(thing) : [])
        let l = (faces.results ?? []).filter { $0.confidence > 0.4 }.sorted { $0.boundingBox.width > $1.boundingBox.width }
        // وجهك قريب فهو كبير. ووجه صغير وحده ليس وجهك
        owner = l.first.flatMap { $0.boundingBox.width >= 0.09 ? $0.boundingBox : nil }
        let others = owner == nil ? l : Array(l.dropFirst())
        for f in others { if let p = Self.person(f, f.boundingBox) { hits.append(p) } }
        if arms { lifted = (pose.results ?? []).lazy.compactMap { [owner] in Self.raised($0, not: owner) }.first }
        if people {
            var l: [CGRect] = []
            for o in bodies.results ?? [] where o.confidence > 0.35 {
                let b = o.boundingBox
                if let me = owner, b.insetBy(dx: -0.02, dy: -0.02).contains(CGPoint(x: me.midX, y: me.midY)) { continue }
                l.append(Self.square(CGPoint(x: b.midX, y: b.maxY - b.height * 0.42), max(0.15, b.width * 1.5)))
            }
            for f in others { let b = f.boundingBox; l.append(Self.square(CGPoint(x: b.midX, y: b.midY - b.height * 0.4), max(0.15, b.width * 4.5))) }
            spots = Array(l.prefix(4))
        }
        return hits
    }

    /// المكبّرة: جزء واحد من الصورة بكل دقتها
    /// to: تحرك شيء هنا، فنبدأ به
    func zoom(_ h: VNImageRequestHandler, to z: CGRect? = nil) -> [Hit] {
        guard let far else { return [] }
        step += 1
        // مرة حيث رأينا هاتفًا أو حول شخص، ومرة نمسح بقية الصورة
        let r: CGRect
        if let z, step % 3 != 0 { r = z } else if step % 2 == 0, let hot { r = hot } else if step % 2 == 0, !spots.isEmpty { aim += 1; r = spots[aim % spots.count] } else { tile += 1; r = Self.sweep[tile % Self.sweep.count] }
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
        if hits.contains(where: { $0.lens != .person && $0.sure >= 0.28 }) { hot = r } else if r == hot { hot = nil }
        return hits
    }

    /// معصم قريب من الوجه وأعلى من الكتف بقليل أو عنده: شخص يرفع شيئًا أمام عينه
    private static func raised(_ b: VNHumanBodyPoseObservation, not me: CGRect?) -> CGRect? {
        guard let q = try? b.recognizedPoints(.all), let n = q[.neck] ?? q[.nose], n.confidence > 0.3, let a = q[.leftShoulder], let c = q[.rightShoulder], a.confidence > 0.25, c.confidence > 0.25 else { return nil }
        if let me, me.insetBy(dx: -me.width * 0.4, dy: -me.height * 0.6).contains(n.location) { return nil }
        let wide = max(0.03, hypot(a.location.x - c.location.x, a.location.y - c.location.y))
        for k in [VNHumanBodyPoseObservation.JointName.leftWrist, .rightWrist] {
            guard let w = q[k], w.confidence > 0.3, w.location.y > n.location.y - wide * 0.55, hypot(w.location.x - n.location.x, w.location.y - n.location.y) < wide * 1.7 else { continue }
            return square(CGPoint(x: (w.location.x + n.location.x) / 2, y: w.location.y), max(0.2, wide * 2))
        }
        return nil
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
        var hits: [Hit] = []
        for o in q?.results as? [VNRecognizedObjectObservation] ?? [] {
            if let l = o.labels.first, l.identifier == "cell phone" { hits.append(Hit(lens: .phone, sure: min(l.confidence, o.confidence))) }
        }
        return hits
    }
    private static func things(_ q: VNClassifyImageRequest) -> [Hit] {
        var hits: [Hit] = []
        for c in q.results ?? [] { if let l = names[c.identifier] { hits.append(Hit(lens: l, sure: c.confidence)) } }
        return hits
    }
}
