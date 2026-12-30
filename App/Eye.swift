import CoreML
import Vision

/// عين تعرف شكل آلات التصوير فقط: هاتف، أو كاميرا، أو كاميرا مراقبة. لا تعرف الناس ولا تحفظ صورة
final class Eye {
    enum Lens: String { case phone, camera, guardCam }
    struct Hit { var lens: Lens; var sure: Float }

    /// أسماء آلات التصوير عند أبل
    static let names: [String: Lens] = ["camera": .camera, "camcorder": .camera, "webcam": .camera, "surveillance_camera": .guardCam, "security_camera": .guardCam]

    /// الصورة كاملة، ثم نصفها الأعلى أو الأسفل بالتناوب: الهاتف البعيد صغير في الصورة الكاملة
    private static let areas = [CGRect(x: 0, y: 0, width: 1, height: 1), CGRect(x: 0, y: 0.4375, width: 1, height: 0.5625), CGRect(x: 0, y: 0, width: 1, height: 0.5625)]
    /// الطلبات تُصنع مرة واحدة، فلا تضيع لحظة عند كل نظرة
    private let phones: [VNCoreMLRequest]
    private let things: [VNClassifyImageRequest]

    init(url: URL?) {
        let c = MLModelConfiguration()
        #if targetEnvironment(simulator)
        c.computeUnits = .cpuOnly
        #endif
        let model = url.flatMap { try? MLModel(contentsOf: $0, configuration: c) }.flatMap { try? VNCoreMLModel(for: $0) }
        phones = model.map { m in
            Self.areas.map { r in
                let q = VNCoreMLRequest(model: m)
                q.imageCropAndScaleOption = .scaleFit
                q.regionOfInterest = r
                return q
            }
        } ?? []
        things = Self.areas.map { r in let q = VNClassifyImageRequest(); q.regionOfInterest = r; return q }
    }

    /// نظرة واحدة سريعة. turn يبدّل بين النصفين
    func look(_ h: VNImageRequestHandler, turn: Int) -> [Hit] {
        let part = 1 + turn % 2
        let find = phones.isEmpty ? [] : [phones[0], phones[part]], name = [things[0], things[part]]
        let all: [VNRequest] = find
        try? h.perform(all + name)
        var hits: [Hit] = []
        for q in find {
            for o in q.results as? [VNRecognizedObjectObservation] ?? [] {
                if let l = o.labels.first, l.identifier == "cell phone" { hits.append(Hit(lens: .phone, sure: min(l.confidence, o.confidence))) }
            }
        }
        for q in name { for c in q.results ?? [] { if let l = Self.names[c.identifier] { hits.append(Hit(lens: l, sure: c.confidence)) } } }
        return hits.sorted { $0.sure > $1.sure }
    }
}
