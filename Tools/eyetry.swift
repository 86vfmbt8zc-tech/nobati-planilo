import CoreML
import Foundation
import Vision

// تجربة العين على صور من ملف: swiftc Tools/eyetry.swift
@main struct Try {
    static func main() throws {
        let a = CommandLine.arguments
        let models = try a.dropFirst(2).map { try VNCoreMLModel(for: MLModel(contentsOf: MLModel.compileModel(at: URL(fileURLWithPath: $0)))) }
        for f in try FileManager.default.contentsOfDirectory(atPath: a[1]).sorted() where f.hasSuffix(".jpg") {
            let u = URL(fileURLWithPath: a[1] + "/" + f)
            guard let src = CGImageSourceCreateWithURL(u as CFURL, nil), let im = CGImageSourceCreateImageAtIndex(src, 0, nil) else { continue }
            let tall = im.height > im.width, s = CGFloat(min(im.width, im.height)) / CGFloat(max(im.width, im.height)), whole = CGRect(x: 0, y: 0, width: 1, height: 1)
            let rois = [whole] + (tall ? [CGRect(x: 0, y: 0, width: 1, height: s), CGRect(x: 0, y: 1 - s, width: 1, height: s)] : [CGRect(x: 0, y: 0, width: s, height: 1), CGRect(x: 1 - s, y: 0, width: s, height: 1)])
            var out: [String] = []
            for m in models {
                let t = Date()
                let qs = rois.map { r in let q = VNCoreMLRequest(model: m); q.imageCropAndScaleOption = .scaleFit; q.regionOfInterest = r; return q }
                try? VNImageRequestHandler(cgImage: im).perform(qs)
                let l = qs.map { q in (q.results as? [VNRecognizedObjectObservation] ?? []).compactMap { o in o.labels.first { $0.identifier == "cell phone" }.map { ($0.confidence, o.boundingBox) } }.max { $0.0 < $1.0 } }
                out.append(l.map { h in h.map { String(format: "%.2f(%.3f)", $0.0, $0.1.width * $0.1.height) } ?? "-" }.joined(separator: " ") + " \(Int(Date().timeIntervalSince(t) * 1000))ms")
            }
            let focus = VNGenerateObjectnessBasedSaliencyImageRequest(); try? VNImageRequestHandler(cgImage: im).perform([focus])
            let crops = rois + (focus.results?.first?.salientObjects ?? []).map { $0.boundingBox.insetBy(dx: -$0.boundingBox.width * 0.12, dy: -$0.boundingBox.height * 0.12).intersection(whole) }
            let asks = crops.map { r in let q = VNClassifyImageRequest(); q.regionOfInterest = r; return q }
            try? VNImageRequestHandler(cgImage: im).perform(asks)
            func best(_ n: String) -> Float { asks.compactMap { q in q.results?.first { $0.identifier == n }?.confidence }.max() ?? 0 }
            print("ROW \(f.prefix(52)) | \(out.joined(separator: " | ")) | cam \(String(format: "%.2f", best("camera"))) phone \(String(format: "%.2f", best("phone"))) ce \(String(format: "%.2f", best("consumer_electronics")))")
        }
    }
}
