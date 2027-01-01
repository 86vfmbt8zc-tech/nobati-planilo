import SwiftUI

/// غلاف خامته صورة: أين تُكتب بياناته عليها، وبأي لون. المقاسات من بداية السطر
struct Plate {
    enum Way { case rows(CGFloat, CGFloat, CGFloat, CGFloat), pairs(CGFloat, CGFloat), stack(CGFloat, CGFloat, CGFloat, CGFloat), own }
    let art: String
    let way: Way
    var from: CGFloat, to: CGFloat          // هامش الكتابة عند أول السطر وعند آخره
    var wide: CGFloat?                      // عرض الخانات إن كانت أضيق من السطر
    var head: CGFloat, size: CGFloat, foot: CGFloat
    var ink: Color, dim: Color, hot: Color
    var top: Color?                         // لون الاسم إن خالف بقية الكتابة
    var gilt = false                        // الاسم مذهّب
    var mid = false                         // كل شيء في الوسط
    var dates = true                        // السنة والتنبيه بجانب الاسم
    var lift: Color                         // ظل الحرف: محفور أو بارز
    var soak = 0.82                         // كم تتشرّب اللون الذي تختاره
    var spare: CGRect?                      // جزء لا يأخذ اللون
    var window: CGRect?, round: CGFloat = 2 // مكان الصفحة
    var code: CGRect?                       // مكان رمز الخطوط

    private static func rgb(_ h: UInt32) -> Color { Color(red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
    private static let sun = rgb(0xFFCC73), red = rgb(0xA31A26), paper = Color.white.opacity(0.5), deep = Color.black.opacity(0.6)

    private static let ride = Way.stack(167, 188, 209, 17)       // الاسم فوق، والرقم وما بعده في أسفلها

    static func of(_ g: Guise) -> Plate? {
        switch g {
        case .wallet: return Plate(art: "wallet", way: .pairs(80, 40), from: 22, to: 24, wide: 128, head: 45, size: 26, foot: 207, ink: rgb(0xFBEED8), dim: rgb(0xE2BD92), hot: sun, gilt: true, lift: deep, window: CGRect(x: 26, y: 68, width: 172, height: 112), round: 5.5)
        case .airmail: return Plate(art: "airmail", way: .rows(88, 29, 46, 13.5), from: 24, to: 178, wide: 159, head: 48, size: 25, foot: 204, ink: rgb(0x1B2740), dim: rgb(0x6B7480), hot: red, dates: false, lift: paper, soak: 0.30, window: CGRect(x: 33, y: 31, width: 102, height: 61), round: 0)
        case .ledger: return Plate(art: "ledger", way: .rows(93, 30, 50, 14.5), from: 69, to: 80, head: 54, size: 25, foot: 193, ink: rgb(0x2A1418), dim: rgb(0x7B6A63), hot: red, lift: paper, spare: CGRect(x: 58, y: 15, width: 256, height: 198))
        case .brass: return Plate(art: "brass", way: .stack(101, 128, 170, 21), from: 32, to: 32, head: 53, size: 28, foot: 195, ink: rgb(0x2B1C08), dim: rgb(0x3D290D), hot: rgb(0x7D1216), lift: rgb(0xFFF3C8).opacity(0.75))
        case .kilim: return Plate(art: "kilim", way: .rows(94, 30, 50, 15), from: 39, to: 42, head: 54, size: 27, foot: 183, ink: rgb(0xF5E7C8), dim: rgb(0xF2C9A0), hot: rgb(0xFFD27D), lift: deep)
        case .velvet: return Plate(art: "velvet", way: .stack(118, 140, 164, 18), from: 46, to: 46, head: 72, size: 31, foot: 185, ink: rgb(0xFBECCB), dim: rgb(0xE0B98F), hot: sun, gilt: true, mid: true, lift: deep)
        case .mosaic: return Plate(art: "mosaic", way: .rows(104, 28, 52, 15.5), from: 35, to: 38, head: 63, size: 28, foot: 187, ink: rgb(0x1F2B3A), dim: rgb(0x6B5C45), hot: rgb(0x9C2A16), lift: paper)
        case .denim: return Plate(art: "denim", way: .stack(103, 128, 155, 20), from: 39, to: 40, head: 60, size: 28, foot: 183, ink: rgb(0x4A200C), dim: rgb(0x7A4322), hot: rgb(0x8D1710), lift: rgb(0xFFE2C0).opacity(0.6), code: CGRect(x: 40, y: 90, width: 104, height: 42))
        case .museum: return Plate(art: "museum", way: .rows(101, 25, 43, 13), from: 41, to: 184, head: 68, size: 25, foot: 177, ink: rgb(0xF3ECD9), dim: rgb(0xA9C2B2), hot: sun, gilt: true, dates: false, lift: deep, soak: 0.45, window: CGRect(x: 47, y: 61, width: 116, height: 74), round: 0)
        case .news: return Plate(art: "news", way: .own, from: 16, to: 132, head: 45, size: 32, foot: 0, ink: rgb(0x1C1B19), dim: rgb(0x4B4840), hot: red, dates: false, lift: .clear, soak: 0.35, window: CGRect(x: 16, y: 68, width: 132, height: 88), round: 0)
        case .tape: return Plate(art: "tape", way: .own, from: 40, to: 40, head: 43, size: 26, foot: 0, ink: rgb(0x23262D), dim: rgb(0xA8ADB8), hot: rgb(0xC22F1C), lift: paper, soak: 0.6)
        case .marble: return Plate(art: "marble", way: .stack(113, 144, 178, 24), from: 24, to: 24, head: 54, size: 32, foot: 206, ink: rgb(0xEBCB87), dim: rgb(0xA39A84), hot: sun, gilt: true, lift: deep, soak: 0.55)
        case .wood: return Plate(art: "wood", way: .rows(101, 27, 50, 15), from: 42, to: 42, head: 64, size: 28, foot: 183, ink: rgb(0xFBF1DC), dim: rgb(0xD8B98C), hot: sun, top: rgb(0xEDF4F2), lift: .black.opacity(0.7))
        case .receipt: return Plate(art: "receipt", way: .rows(86, 28, 50, 14.5), from: 41, to: 41, head: 48, size: 27, foot: 204, ink: rgb(0x24262B), dim: rgb(0x7D8086), hot: red, lift: .clear, spare: CGRect(x: 22, y: 10, width: 317, height: 208), code: CGRect(x: 41, y: 167, width: 92, height: 22))
        case .payroll: return Plate(art: "payroll", way: .rows(90, 34, 68, 15.5), from: 45, to: 45, head: 46, size: 26, foot: 206, ink: rgb(0x1D3327), dim: rgb(0x53705C), hot: red, lift: paper)
        case .clinic: return Plate(art: "clinic", way: .rows(97, 27, 44, 14), from: 39, to: 40, wide: 182, head: 71, size: 25, foot: 201, ink: rgb(0x17302E), dim: rgb(0x5F7A76), hot: red, lift: .clear)
        case .keytag: return Plate(art: "keytag", way: .rows(101, 26, 44, 14), from: 35, to: 164, head: 64, size: 24, foot: 184, ink: rgb(0xF6ECD6), dim: rgb(0xE4B9A2), hot: sun, gilt: true, dates: false, lift: deep)
        case .diploma: return Plate(art: "diploma", way: .rows(104, 27, 54, 15), from: 43, to: 44, wide: 188, head: 66, size: 27, foot: 187, ink: rgb(0x3A2410), dim: rgb(0x8A6A3A), hot: red, lift: paper)
        case .binder: return Plate(art: "binder", way: .rows(82, 33, 44, 15), from: 39, to: 98, head: 40, size: 20, foot: 193, ink: rgb(0x1C1E22), dim: rgb(0x757A83), hot: red, top: .white, lift: .clear)
        case .code: return Plate(art: "code", way: .rows(107, 27, 44, 14), from: 28, to: 186, head: 66, size: 25, foot: 196, ink: rgb(0xEEF1FF), dim: rgb(0x9DA9E6), hot: sun, gilt: true, dates: false, lift: deep, soak: 0.7)
        case .ramadan: return Plate(art: "ramadan", way: .rows(107, 28, 46, 14.5), from: 26, to: 192, head: 64, size: 26, foot: 199, ink: rgb(0xF7EFDC), dim: rgb(0xC3B2E6), hot: sun, gilt: true, dates: false, lift: deep, soak: 0.6)
        case .fitr: return Plate(art: "fitr", way: .rows(107, 28, 46, 14.5), from: 26, to: 190, head: 64, size: 26, foot: 199, ink: rgb(0xF6F1DF), dim: rgb(0xA6D3BF), hot: sun, gilt: true, dates: false, lift: deep, soak: 0.6)
        case .adha: return Plate(art: "adha", way: .stack(81, 103, 212, 17), from: 24, to: 24, head: 50, size: 30, foot: 125, ink: rgb(0xF3E4BE), dim: rgb(0xA8997A), hot: sun, gilt: true, lift: deep, soak: 0.4)
        case .streak: return Plate(art: "streak", way: ride, from: 24, to: 150, head: 47, size: 27, foot: 0, ink: rgb(0xFFFFFF), dim: rgb(0xC4D2D8), hot: sun, dates: false, lift: deep, soak: 0.5)
        case .titan: return Plate(art: "titan", way: ride, from: 24, to: 110, head: 47, size: 27, foot: 0, ink: rgb(0x2B2A28), dim: rgb(0x5A5752), hot: rgb(0x8D1710), dates: false, lift: paper)
        case .summit: return Plate(art: "summit", way: ride, from: 24, to: 110, head: 47, size: 27, foot: 0, ink: rgb(0xFFFFFF), dim: rgb(0xF1E4E8), hot: sun, dates: false, lift: deep, soak: 0.5)
        case .aurora: return Plate(art: "aurora", way: ride, from: 24, to: 110, head: 47, size: 27, foot: 0, ink: rgb(0xFFFFFF), dim: rgb(0xC9F0EA), hot: sun, dates: false, lift: deep)
        default: return nil
        }
    }
}

/// كل كلمة في مكانها: المسافة من أول السطر، وخط الكتابة من أعلى البطاقة. يُعكس وحده مع اتجاه الكتابة
struct Spots: Layout {
    struct At: LayoutValueKey { static let defaultValue: (x: CGFloat, y: CGFloat, w: CGFloat, side: HorizontalAlignment) = (0, 0, 0, .leading) }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { CGSize(width: GuiseFace.W, height: GuiseFace.H) }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for v in subviews {
            let a = v[At.self], room = ProposedViewSize(width: a.w, height: nil), d = v.dimensions(in: room), free = a.w - d.width
            v.place(at: CGPoint(x: b.minX + a.x + (a.side == .trailing ? free : a.side == .center ? free / 2 : 0), y: b.minY + a.y - d[.firstTextBaseline]), anchor: .topLeading, proposal: room)
        }
    }
}
extension View {
    func spot(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ side: HorizontalAlignment = .leading) -> some View { layoutValue(key: Spots.At.self, value: (x, y, w, side)) }
}

