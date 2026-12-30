import CoreML
import Vision

/// عين تعرف شكل آلات التصوير فقط: هاتف، أو كاميرا، أو كاميرا مراقبة. لا تعرف الناس ولا تحفظ صورة
final class Eye {
    enum Lens: String { case phone, camera, guardCam }
    struct Hit { var lens: Lens; var sure: Float }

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

    /// كل ما في الصورة من آلات تصوير، الأوثق أولًا. النصفان وحدهما أيضًا، فالهاتف البعيد صغير في الصورة الكاملة
    func look(_ h: VNImageRequestHandler, tall: Bool) -> [Hit] {
        let whole = CGRect(x: 0, y: 0, width: 1, height: 1)
        let halves = tall ? [CGRect(x: 0, y: 0, width: 1, height: 0.5625), CGRect(x: 0, y: 0.4375, width: 1, height: 0.5625)] : [CGRect(x: 0, y: 0, width: 0.5625, height: 1), CGRect(x: 0.4375, y: 0, width: 0.5625, height: 1)]
        var phones: [VNCoreMLRequest] = []
        if let model {
            for r in [whole] + halves {
                let q = VNCoreMLRequest(model: model)
                q.imageCropAndScaleOption = .scaleFit
                q.regionOfInterest = r
                phones.append(q)
            }
        }
        let focus = VNGenerateObjectnessBasedSaliencyImageRequest()
        let first: [VNRequest] = phones
        try? h.perform(first + [focus])
        var hits: [Hit] = []
        for q in phones {
            for o in q.results as? [VNRecognizedObjectObservation] ?? [] {
                if let l = o.labels.first(where: { $0.identifier == "cell phone" }), l.confidence > 0.1 { hits.append(Hit(lens: .phone, sure: l.confidence)) }
            }
        }
        var parts = [whole] + halves
        for b in focus.results?.first?.salientObjects ?? [] {
            let r = b.boundingBox.insetBy(dx: -b.boundingBox.width * 0.12, dy: -b.boundingBox.height * 0.12).intersection(whole)
            if r.width > 0.08, r.height > 0.08, r.width * r.height < 0.8 { parts.append(r) }
        }
        let asks: [VNClassifyImageRequest] = parts.map { r in let q = VNClassifyImageRequest(); q.regionOfInterest = r; return q }
        try? h.perform(asks)
        for q in asks { for c in q.results ?? [] { if let l = Self.names[c.identifier], c.confidence > 0.1 { hits.append(Hit(lens: l, sure: c.confidence)) } } }
        return hits.sorted { $0.sure > $1.sure }
    }
}
