import SwiftUI
import UIKit

// ألوان خزنة: أزرق ملكي وذهبي. كل ما عدا ذلك ألوان النظام، فتتبع الوضع الفاتح والداكن
enum Ink {
    static let royal = Color(red: 0.075, green: 0.125, blue: 0.45)
    static let gilt = Color(red: 0.89, green: 0.79, blue: 0.54)
    static let paper = Color(red: 0.96, green: 0.94, blue: 0.89)
    static let pen = Color(red: 0.09, green: 0.12, blue: 0.30)
}

extension Font {
    /// خط العناوين على الأغلفة فقط. النصوص الأخرى بخط النظام
    static func kufi(_ size: CGFloat, relativeTo style: Font.TextStyle = .title3) -> Font {
        .custom("KhaznaKufi-SemiBold", size: size, relativeTo: style)
    }
}

func haptic(_ t: UINotificationFeedbackGenerator.FeedbackType) { UINotificationFeedbackGenerator().notificationOccurred(t) }
func tap(_ s: UIImpactFeedbackGenerator.FeedbackStyle = .medium) { UIImpactFeedbackGenerator(style: s).impactOccurred() }
