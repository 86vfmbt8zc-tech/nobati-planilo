import CoreML
import Foundation
import Vision

// تجربة العين على صور من ملف: swiftc App/Eye.swift Tools/eyetry.swift
@main struct Try {
    static func main() throws {
        let a = CommandLine.arguments
        let ids = (try? VNClassifyImageRequest().supportedIdentifiers()) ?? []
        print("names", ids.count, ids.filter { i in ["cam", "phone", "tripod", "lens", "photo", "binoc", "record", "screen", "device", "electronic", "gadget", "tablet", "selfie", "handheld"].contains { i.contains($0) } })
        let eye = Eye(url: try MLModel.compileModel(at: URL(fileURLWithPath: a[1])))
        for f in try FileManager.default.contentsOfDirectory(atPath: a[2]).sorted() where f.hasSuffix(".jpg") {
            let u = URL(fileURLWithPath: a[2] + "/" + f), t = Date()
            let l = eye.look { $0.init(url: u) }
            let ms = Int(Date().timeIntervalSince(t) * 1000)
            let q = VNClassifyImageRequest(); try? VNImageRequestHandler(url: u).perform([q])
            let top = (q.results ?? []).prefix(7).map { "\($0.identifier) \(String(format: "%.2f", $0.confidence))" }.joined(separator: ", ")
            print("\(f) | \(l.prefix(4).map { "\($0.lens) \(String(format: "%.2f", $0.sure)) [\(String(format: "%.2f", $0.box.width * $0.box.height))]" }.joined(separator: ", ")) | \(ms)ms | \(top)")
        }
    }
}
