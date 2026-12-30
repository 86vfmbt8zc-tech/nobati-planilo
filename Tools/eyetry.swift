import CoreGraphics
import CoreML
import Foundation
import Vision

// العين على الصورة نفسها وهي تبتعد: swiftc App/Eye.swift Tools/eyetry.swift
@main struct Try {
    static func load(_ p: String) -> CGImage? { CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } }
    static func canvas(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> CGImage {
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        c.interpolationQuality = .high
        draw(c)
        return c.makeImage()!
    }
    static func main() throws {
        let a = CommandLine.arguments, u = try MLModel.compileModel(at: URL(fileURLWithPath: a[2])), w = 3024, h = 4032
        let files = try FileManager.default.contentsOfDirectory(atPath: a[1]).sorted().filter { f in f.hasSuffix(".jpg") && ["Antonio", "Comic", "Man_photo", "Souvenir", "Vatican_City", "Touriste", "Visitor"].contains { f.contains($0) } }
        let room = canvas(w, h) { c in c.setFillColor(CGColor(red: 0.62, green: 0.60, blue: 0.57, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h)); c.setFillColor(CGColor(red: 0.45, green: 0.36, blue: 0.30, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h / 4)) }
        var tiles = [CGRect(x: 0, y: 0, width: 1, height: 1)]
        for y: CGFloat in [0.66, 0.38, 0] { for x: CGFloat in [0, 0.44] { tiles.append(CGRect(x: x, y: y, width: 0.56, height: 0.34)) } }
        let old = try VNCoreMLModel(for: MLModel(contentsOf: u))
        for f in files {
            guard let im = load(a[1] + "/" + f) else { continue }
            var line: [String] = []
            for s in [0.5, 0.3, 0.2, 0.14, 0.1] {
                let pw = Double(w) * s, ph = pw * Double(im.height) / Double(im.width)
                // مكان عشوائي ثابت في أعلى الصورة
                let full = canvas(w, h) { c in c.draw(room, in: CGRect(x: 0, y: 0, width: w, height: h)); c.draw(im, in: CGRect(x: (Double(w) - pw) * 0.31, y: max(0, (Double(h) - ph) * 0.62), width: pw, height: ph)) }
                let tiny = canvas(810, 1080) { $0.draw(full, in: CGRect(x: 0, y: 0, width: 810, height: 1080)) }
                let eye = Eye(url: u)
                var first = -1, best: Float = 0, who = -1, cam: Float = 0
                for t in 0..<18 {
                    for x in eye.glance(VNImageRequestHandler(cgImage: tiny)) + eye.zoom(VNImageRequestHandler(cgImage: full)) {
                        if x.lens == .person { if who < 0 { who = t } } else if x.lens == .phone { best = max(best, x.sure); if first < 0, x.sure >= 0.5 { first = t } } else { cam = max(cam, x.sure) }
                    }
                }
                // ما كان في النسخة السابقة: صورة 1080 وست قطع
                let was = canvas(1080, 1440) { $0.draw(full, in: CGRect(x: 0, y: 0, width: 1080, height: 1440)) }
                var b: Float = 0
                for r in tiles {
                    let q = VNCoreMLRequest(model: old); q.imageCropAndScaleOption = .scaleFit; q.regionOfInterest = r
                    try? VNImageRequestHandler(cgImage: was).perform([q])
                    for o in q.results as? [VNRecognizedObjectObservation] ?? [] { if let l = o.labels.first, l.identifier == "cell phone" { b = max(b, l.confidence) } }
                }
                line.append(String(format: "x%.2f was %.2f now %.2f@%d cam %.2f who %d", s, b, best, first, cam, who))
            }
            setbuf(stdout, nil)
            print("ROW \(f.prefix(44)) | " + line.joined(separator: " | "))
        }
    }
}
