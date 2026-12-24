import SwiftUI
import UIKit

// ألوان التطبيق والأداة. الصباح رملي والمساء أزرق، كلاهما خافت حتى يرتاح النظر،
// والأخضر يبقى لك ولأرباحك، والأحمر للتأخير فقط
enum Palette {
    static let morning = pair(light: 0xAD8845, dark: 0xE3C68E)
    static let evening = pair(light: 0x4F7CA3, dark: 0x8DB2D3)
    /// خلف الأيقونات البيضاء في الإعدادات: درجة واحدة تكفي للوضعين
    static let sand = Color(uiColor: hex(0xAD8845))
    static let slate = Color(uiColor: hex(0x4F7CA3))
    static let caution = Color(red: 1.0, green: 0.80, blue: 0.0)

    private static func pair(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? hex(dark) : hex(light) })
    }
    private static func hex(_ v: UInt32) -> UIColor {
        UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
}
