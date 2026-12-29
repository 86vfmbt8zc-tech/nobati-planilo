import SwiftUI
import UIKit

// ألوان خزنة: أحمر الشعار وذهبه. كل ما عدا ذلك ألوان النظام، فتتبع الوضع الفاتح والداكن
enum Ink {
    static let wine = Color(red: 0.440, green: 0.010, blue: 0.016)
    static let gilt = Color(red: 0.89, green: 0.79, blue: 0.54)
    static let paper = Color(red: 0.96, green: 0.94, blue: 0.89)
}

extension Font {
    /// خطّا الخزنة بقلم ثخين، والمعلومات الصغيرة بخط النظام دائمًا.
    /// الرقعة لأسماء الوثائق والمدن، والنستعليق للعناوين الكبيرة وحدها
    static let ruqaaName = "KhaznaRuqaa-Bold", grandName = "KhaznaGrand-Bold"
    static func ruqaa(_ size: CGFloat, relativeTo style: Font.TextStyle = .title3) -> Font { .custom(ruqaaName, size: size, relativeTo: style) }
    static func grand(_ size: CGFloat) -> Font { .custom(grandName, fixedSize: size) }
}

/// عنوان كبير بالنستعليق. الخط يحجز سطرًا عاليًا لمدّاته، فنعطيه صندوقًا بقدر الكلمة نفسها
struct GrandTitle: View {
    let text: String
    let size: CGFloat
    var tall: CGFloat = 1.5         // ارتفاع الصندوق نسبةً إلى حجم الخط
    var lift: CGFloat = 0.23        // وسط الكلمة فوق وسط سطرها
    var body: some View {
        Text(text).font(.grand(size)).fixedSize().offset(y: -size * lift).frame(height: size * tall)
    }
}

extension View {
    /// سطر الرقعة أعلى من حروفه، فيُؤخذ من فراغه
    func ruqaaLine(_ size: CGFloat) -> some View { padding(.top, -size * 0.24).padding(.bottom, -size * 0.10) }
}

func haptic(_ t: UINotificationFeedbackGenerator.FeedbackType) { UINotificationFeedbackGenerator().notificationOccurred(t) }
func tap(_ s: UIImpactFeedbackGenerator.FeedbackStyle = .medium) { UIImpactFeedbackGenerator(style: s).impactOccurred() }
