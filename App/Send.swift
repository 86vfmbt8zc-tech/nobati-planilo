import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// ما تخرج به الوثيقة من خزنة: الملف نفسه، أو كأنها ممسوحة، أو صور
enum Send {
    enum Form: CaseIterable { case file, scan, photo, sharp }

    static func title(_ f: Form) -> String {
        switch f {
        case .file: return L("الملف كما هو")
        case .scan: return L("ملف كأنه ممسوح، أبيض وأسود")
        case .photo: return L("صورة عادية")
        case .sharp: return L("صورة بأعلى دقة")
        }
    }
    static func icon(_ f: Form) -> String {
        switch f {
        case .file: return "doc"
        case .scan: return "doc.viewfinder"
        case .photo: return "photo"
        case .sharp: return "photo.badge.plus"
        }
    }

    /// كل صفحة صورة باسمها. الملف واحد مهما كثرت صفحاته
    nonisolated static func make(_ d: Data, _ name: String, _ f: Form) -> [(Data, String)] {
        switch f {
        case .file: return [(d, name + ".pdf")]
        case .scan:
            let l = Paper.sheets(d).map { Sheet(image: gray($0.image), mm: $0.mm) }
            return l.isEmpty ? [] : [(Paper.pdf(l), name + ".pdf")]
        case .photo, .sharp:
            let l = Paper.sheets(d), jpg = f == .photo
            return l.enumerated().compactMap { i, s in
                (jpg ? s.image.jpegData(compressionQuality: 0.9) : s.image.pngData()).map { ($0, name + (l.count > 1 ? " " + digits(i + 1) : "") + (jpg ? ".jpg" : ".png")) }
            }
        }
    }
    /// ورق أبيض وحبر أسود، كما تخرج من آلة المسح
    nonisolated static func gray(_ im: UIImage) -> UIImage {
        guard let cg = im.cgImage else { return im }
        let c = CIContext(), e = CIFilter.documentEnhancer(), k = CIFilter.colorControls(), i = CIImage(cgImage: cg)
        e.inputImage = i
        e.amount = 1
        k.inputImage = e.outputImage ?? i
        k.saturation = 0
        k.contrast = 1.22
        k.brightness = 0.03
        guard let o = k.outputImage, let out = c.createCGImage(o, from: i.extent) else { return im }
        return UIImage(cgImage: out)
    }

    @MainActor static func go(_ d: Data, _ name: String, _ f: Form) async {
        let l = await Task.detached(priority: .userInitiated) { make(d, name, f) }.value
        Native.share(l)
    }
}
