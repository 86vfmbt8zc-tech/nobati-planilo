import CoreML
import Vision

/// عين تعرف شكل آلات التصوير فقط: هاتف، أو كاميرا، أو كاميرا مراقبة. لا تعرف الناس ولا تحفظ صورة
final class Eye {
    enum Lens: String { case phone, camera, guardCam }
    struct Hit { var lens: Lens; var sure: Float; var box: CGRect }

    /// أسماء آلات التصوير عند أبل
    static let names: [String: Lens] = ["camera": .camera, "camcorder": .camera, "webcam": .camera, "tripod": .camera, "surveillance_camera": .guardCam, "security_camera": .guardCam]

    private let model: VNCoreMLModel?
    init(url: URL?) {
        let c = MLModelConfiguration()
        #if targetEnvironment(simulator)
        c.computeUnits = .cpuOnly
        #endif
        model = url.flatMap { try? MLModel(contentsOf: $0, configuration: c) }.flatMap { try? VNCoreMLModel(for: $0) }
    }

    /// كل ما في الصورة من آلات تصوير، الأوثق أولًا
    func look(_ make: (VNImageRequestHandler.Type) -> VNImageRequestHandler) -> [Hit] {
        let h = make(VNImageRequestHandler.self)
        var hits: [Hit] = []
        var work: [VNRequest] = []
        let phones = model.map { VNCoreMLRequest(model: $0) }
        phones?.imageCropAndScaleOption = .scaleFit
        let focus = VNGenerateObjectnessBasedSaliencyImageRequest()
        if let phones { work.append(phones) }
        work.append(focus)
        try? h.perform(work)
        for o in phones?.results as? [VNRecognizedObjectObservation] ?? [] {
            if let l = o.labels.first(where: { $0.identifier == "cell phone" }), l.confidence > 0.1 { hits.append(Hit(lens: .phone, sure: l.confidence, box: o.boundingBox)) }
        }
        var parts = [CGRect(x: 0, y: 0, width: 1, height: 1)]
        for b in focus.results?.first?.salientObjects ?? [] {
            let r = b.boundingBox.insetBy(dx: -b.boundingBox.width * 0.12, dy: -b.boundingBox.height * 0.12).intersection(parts[0])
            if r.width > 0.08, r.height > 0.08, r.width * r.height < 0.8 { parts.append(r) }
        }
        let asks = parts.map { r in let q = VNClassifyImageRequest(); q.regionOfInterest = r; return (r, q) }
        try? h.perform(asks.map(\.1))
        for (r, q) in asks { for c in q.results ?? [] { if let l = Self.names[c.identifier], c.confidence > 0.1 { hits.append(Hit(lens: l, sure: c.confidence, box: r)) } } }
        return hits.sorted { $0.sure > $1.sure }
    }
}
