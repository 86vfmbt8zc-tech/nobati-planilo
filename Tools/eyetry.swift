import CoreML
import Foundation
import Vision

// تجربة العين على صور من ملف: swiftc App/Eye.swift Tools/eyetry.swift
@main struct Try {
    static func main() throws {
        let a = CommandLine.arguments
        let eye = Eye(url: try MLModel.compileModel(at: URL(fileURLWithPath: a[2])))
        for f in try FileManager.default.contentsOfDirectory(atPath: a[1]).sorted() where f.hasSuffix(".jpg") {
            guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1] + "/" + f) as CFURL, nil), let im = CGImageSourceCreateImageAtIndex(src, 0, nil) else { continue }
            var ms: [Int] = [], best: [Eye.Lens: Float] = [:]
            for t in 0..<4 {
                let s = Date()
                for h in eye.look(VNImageRequestHandler(cgImage: im), turn: t) { best[h.lens] = max(best[h.lens] ?? 0, h.sure) }
                ms.append(Int(Date().timeIntervalSince(s) * 1000))
            }
            print("ROW \(f.prefix(56)) | phone \(String(format: "%.2f", best[.phone] ?? 0)) camera \(String(format: "%.2f", best[.camera] ?? 0)) | \(ms)")
        }
    }
}
