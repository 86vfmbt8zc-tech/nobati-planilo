import SwiftUI
import UIKit

// ألوان خزنة: أحمر الشعار وذهبه. كل ما عدا ذلك ألوان النظام، فتتبع الوضع الفاتح والداكن
enum Ink {
    static let wine = Color(red: 0.440, green: 0.010, blue: 0.016)
    static let gilt = Color(red: 0.89, green: 0.79, blue: 0.54)
    static let paper = Color(red: 0.96, green: 0.94, blue: 0.89)
}

extension Font {
    /// خط العناوين: كوفي ثقيل كلافتات الدوائر الرسمية. النصوص الأخرى بخط النظام.
    /// حروفه أعرض من خط النظام، فيُصغَّر هنا مرة واحدة
    static let sign = "KhaznaTitle-ExtraBold", signScale: CGFloat = 0.84
    static func kufi(_ size: CGFloat, relativeTo style: Font.TextStyle = .title3) -> Font {
        .custom(sign, size: size * signScale, relativeTo: style)
    }
}

func haptic(_ t: UINotificationFeedbackGenerator.FeedbackType) { UINotificationFeedbackGenerator().notificationOccurred(t) }
func tap(_ s: UIImpactFeedbackGenerator.FeedbackStyle = .medium) { UIImpactFeedbackGenerator(style: s).impactOccurred() }
