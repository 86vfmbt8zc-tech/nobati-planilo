import ActivityKit
import AVFoundation
import CoreLocation
import SafariServices
import SwiftUI
import UserNotifications
import WebKit

/// الحافلات والقطارات كما هي الآن، على مجسّم للوادي من ماليس وبراتو إلى ميرانو.
/// الجدول من شركة النقل (رخصة حرة)، ومواقع الحافلات من بثّها المباشر، والصور الجوية من مقاطعة بولزانو، والشوارع والبنايات من خريطة الشارع المفتوحة
struct NetMap: View {
    /// كم تبتعد لوحاتها عن أسفل الشاشة: تحتها شريط الخانتين
    var foot: CGFloat = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.leave) private var leave
    @StateObject private var here = NetPlace()
    @State private var ready = false
    @State private var shop = false
    @State private var adding = false
    /// فيها وحدها تُشترى التذكرة
    private static let store = URL(string: "https://www.suedtirolmobil.info/")!

    var body: some View {
        ZStack {
            Color(red: 16 / 255, green: 26 / 255, blue: 38 / 255).ignoresSafeArea()
            NetWeb(foot: foot, spot: here.spot, way: here.way, asked: here.asked, ready: $ready, said: hear).opacity(ready ? 1 : 0).ignoresSafeArea()
            if !ready { ProgressView().controlSize(.large).tint(.white) }
        }
        .preference(key: PageReady.self, value: ready)
        // الشاشة تبقى مضاءة وأنت تتابع رحلة فقط. غير ذلك تنطفئ كعادتها، فلا ترسم الخريطة لأحد
        .onAppear { here.start(); UIApplication.shared.isIdleTimerDisabled = RideDesk.riding }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification).receive(on: RunLoop.main)) { _ in NetWeb.heat() }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in NetWeb.heat() }
        .onDisappear { here.stop(); UIApplication.shared.isIdleTimerDisabled = false }
        .sheet(isPresented: $shop) { NetShop(url: Self.store).ignoresSafeArea() }
        .sheet(isPresented: $adding) { AddView() }
        .accessibilityIdentifier("net")
    }

    private func hear(_ o: [String: Any]) {
        if let t = o["tap"] { NetTouch.play(t as? String); if let g = o["gown"] as? String { NetVoice.play(g, t as? String) } }
        if o["close"] != nil {
            if let leave { leave() } else { dismiss() }
        }
        if o["buy"] != nil { shop = true }
        if o["ticket"] != nil { adding = true }
        if o["locate"] != nil { here.ask() }
        if let p = o["prefs"] as? String { NetMap.keep(p) }
        if let s = o["snow"] as? String { NetSnow.keep(s) }
        if let t = o["trail"] as? [String: Any] { RideDesk.shared.trail(t) }
        if let r = o["ride"] { RideDesk.shared.hear(r as? [String: Any]); UIApplication.shared.isIdleTimerDisabled = RideDesk.riding }
    }

    /// شكل الخريطة والمحطات المفضلة كما تركتها
    fileprivate static func keep(_ p: String) {
        guard p.utf8.count < 60_000, let d = p.data(using: .utf8), (try? JSONSerialization.jsonObject(with: d)) is [String: Any] else { return }
        UserDefaults.standard.set(p, forKey: "net.prefs")
    }
    /// لباس الأزرار والبطاقات الذي اخترته
    static var gown: String { (UserDefaults.standard.string(forKey: "net.prefs")?.data(using: .utf8)).flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] }?["gown"] as? String ?? "none" }
    static var kept: String {
        guard let d = UserDefaults.standard.string(forKey: "net.prefs")?.data(using: .utf8), let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let j = try? JSONSerialization.data(withJSONObject: o) else { return "{}" }
        return String(decoding: j, as: UTF8.self).replacingOccurrences(of: "\u{2028}", with: "").replacingOccurrences(of: "\u{2029}", with: "")
    }

    /// ما تكتبه الصفحة، بلغة التطبيق
    static var words: [String: String] {
        [
            "%@ كم": L("%@ كم"),
            "%@ أيام": L("%@ أيام"),
            "%@ يومًا": L("%@ يومًا"),
            "يوم": L("يوم"),
            "يومين": L("يومين"),
            "آخر رحلة اليوم": L("آخر رحلة اليوم"),
            "الأخيرة": L("الأخيرة"),
            "رصيف": L("رصيف"),
            "موقف": L("موقف"),
            "تغيّر الرصيف": L("تغيّر الرصيف"),
            "الثلج على الأرض من صور الأقمار الصناعية، آخرها قبل %@، ومن محطات القياس.": L("الثلج على الأرض من صور الأقمار الصناعية، آخرها قبل %@، ومن محطات القياس."),
            "الثلج والطقس على الخريطة": L("الثلج والطقس على الخريطة"),
            "الجدول ومواقع الحافلات: شركة النقل. الصور الجوية: مقاطعة بولزانو. الشوارع والبنايات: خريطة الشارع المفتوحة. الثلج: أقمار كوبرنيكوس وناسا. الطقس: المعهد النرويجي ومحطات المقاطعة.": L("الجدول ومواقع الحافلات: شركة النقل. الصور الجوية: مقاطعة بولزانو. الشوارع والبنايات: خريطة الشارع المفتوحة. الثلج: أقمار كوبرنيكوس وناسا. الطقس: المعهد النرويجي ومحطات المقاطعة."),
            "القادمة": L("القادمة"),
            "المروحيات التي تطير الآن": L("المروحيات التي تطير الآن"),
            "تنطلق %@": L("تنطلق %@"),
            "ينطلق %@": L("ينطلق %@"),
            "ثلج": L("ثلج"),
            "ثلج خفيف": L("ثلج خفيف"),
            "ثلج كثيف": L("ثلج كثيف"),
            "ثلج متوقع اليوم": L("ثلج متوقع اليوم"),
            "رعد": L("رعد"),
            "سم": L("سم"),
            "سماء صافية": L("سماء صافية"),
            "سيارات الشارع، للعرض": L("سيارات الشارع، للعرض"),
            "ضباب": L("ضباب"),
            "غائم": L("غائم"),
            "غيوم قليلة": L("غيوم قليلة"),
            "غيوم متفرقة": L("غيوم متفرقة"),
            "كم/س، الريح": L("كم/س، الريح"),
            "لا رحلة الآن.": L("لا رحلة الآن."),
            "متر، يبدأ الثلج": L("متر، يبدأ الثلج"),
            "مرسومة": L("مرسومة"),
            "مشمس": L("مشمس"),
            "مطر": L("مطر"),
            "مطر خفيف": L("مطر خفيف"),
            "مطر غزير": L("مطر غزير"),
            "مطر وثلج": L("مطر وثلج"),
            "من %@": L("من %@"),
            "نبّهني قبل الوصول": L("نبّهني قبل الوصول"),
            "نحو %@": L("نحو %@"),
            "هذا المكان": L("هذا المكان"),
            "وصل إلى آخر الخط": L("وصل إلى آخر الخط"),
            "وصلت إلى آخر الخط": L("وصلت إلى آخر الخط"),
            "لازا": L("لازا"),
            "سولدا، في الأعالي": L("سولدا، في الأعالي"),
            "بيلبيانو": L("بيلبيانو"),
            "وادي سيناليس": L("وادي سيناليس"),
            "%@ مشيًا منه": L("%@ مشيًا منه"),
            "أظهرها على الخريطة": L("أظهرها على الخريطة"),
            "أقرب موقف: %@": L("أقرب موقف: %@"),
            "أماكن": L("أماكن"),
            "أمامه": L("أمامه"),
            "إدارة": L("إدارة"),
            "إسعاف": L("إسعاف"),
            "إطفاء": L("إطفاء"),
            "إطلالة": L("إطلالة"),
            "الأماكن": L("الأماكن"),
            "القادمة %@": L("القادمة %@"),
            "المس لإخفائها": L("المس لإخفائها"),
            "المكان في البلدة نفسها.": L("المكان في البلدة نفسها."),
            "المواعيد من خريطة الشارع المفتوحة، وقد تتغيّر.": L("المواعيد من خريطة الشارع المفتوحة، وقد تتغيّر."),
            "اليوم عطلة، قد يكون مغلقًا": L("اليوم عطلة، قد يكون مغلقًا"),
            "بريد": L("بريد"),
            "تاكسي": L("تاكسي"),
            "تاكسي ودراجات": L("تاكسي ودراجات"),
            "تسوّق": L("تسوّق"),
            "تطير الآن، مباشر": L("تطير الآن، مباشر"),
            "ثم %1$@ مشيًا إلى %2$@": L("ثم %1$@ مشيًا إلى %2$@"),
            "جرّار": L("جرّار"),
            "تلفريك": L("تلفريك"),
            "كبائن معلّقة": L("كبائن معلّقة"),
            "مقاعد معلّقة": L("مقاعد معلّقة"),
            "سلّات معلّقة": L("سلّات معلّقة"),
            "جرّار تزلج": L("جرّار تزلج"),
            "سير متحرك": L("سير متحرك"),
            "تلفريك ورياضة": L("تلفريك ورياضة"),
            "يعمل": L("يعمل"),
            "يعمل هذه الأيام": L("يعمل هذه الأيام"),
            "متوقف هذه الأيام": L("متوقف هذه الأيام"),
            "متوقف": L("متوقف"),
            "لا نعرف حالته الآن": L("لا نعرف حالته الآن"),
            "متر طوله": L("متر طوله"),
            "متر يصعدها": L("متر يصعدها"),
            "على المقعد": L("على المقعد"),
            "في العربة": L("في العربة"),
            "حالته من الخدمة السياحية الرسمية، وآخر تغيير فيها %@.": L("حالته من الخدمة السياحية الرسمية، وآخر تغيير فيها %@."),
            "ساعات عمله غير منشورة، فاسأل قبل أن تذهب. حركة العربات للعرض.": L("ساعات عمله غير منشورة، فاسأل قبل أن تذهب. حركة العربات للعرض."),
            "حديقة": L("حديقة"),
            "حركة للعرض على شوارع الوادي. أماكن هذه السيارات لا ينشرها أحد.": L("حركة للعرض على شوارع الوادي. أماكن هذه السيارات لا ينشرها أحد."),
            "حلاق": L("حلاق"),
            "خدمات": L("خدمات"),
            "دراجات": L("دراجات"),
            "دورة مياه": L("دورة مياه"),
            "رياضة": L("رياضة"),
            "سوبرماركت": L("سوبرماركت"),
            "سيارات مشتركة": L("سيارات مشتركة"),
            "سيارة": L("سيارة"),
            "سيارة توصيل": L("سيارة توصيل"),
            "شاحنة": L("شاحنة"),
            "شحن سيارات": L("شحن سيارات"),
            "شرطة": L("شرطة"),
            "صحة": L("صحة"),
            "صيدلية": L("صيدلية"),
            "طبيب": L("طبيب"),
            "طبيب بيطري": L("طبيب بيطري"),
            "طوارئ": L("طوارئ"),
            "فنادق": L("فنادق"),
            "فندق": L("فندق"),
            "قريبة من": L("قريبة من"),
            "قلعة": L("قلعة"),
            "كم في الساعة": L("كم في الساعة"),
            "كنيسة": L("كنيسة"),
            "لا مكان بهذا الاسم.": L("لا مكان بهذا الاسم."),
            "للعرض، ليست مباشرة": L("للعرض، ليست مباشرة"),
            "ماء شرب": L("ماء شرب"),
            "متجر": L("متجر"),
            "متحف": L("متحف"),
            "متر فوق الأرض": L("متر فوق الأرض"),
            "محطة وقود": L("محطة وقود"),
            "مخبز": L("مخبز"),
            "مخيّم": L("مخيّم"),
            "مدرسة": L("مدرسة"),
            "مروحية إسعاف": L("مروحية إسعاف"),
            "مروحية إطفاء": L("مروحية إطفاء"),
            "مروحية شرطة": L("مروحية شرطة"),
            "مستشفى": L("مستشفى"),
            "مشيًا مباشرة %@": L("مشيًا مباشرة %@"),
            "مصرف": L("مصرف"),
            "مطاعم ومقاهٍ": L("مطاعم ومقاهٍ"),
            "مطعم": L("مطعم"),
            "معالم": L("معالم"),
            "معلم": L("معلم"),
            "معلومات سياحية": L("معلومات سياحية"),
            "مغلق": L("مغلق"),
            "مغلق الآن": L("مغلق الآن"),
            "مغلق، يفتح %@": L("مغلق، يفتح %@"),
            "مغلق، يفتح بعد %2$@ أيام %1$@": L("مغلق، يفتح بعد %2$@ أيام %1$@"),
            "مغلق، يفتح غدًا %@": L("مغلق، يفتح غدًا %@"),
            "مفتوح": L("مفتوح"),
            "مفتوح طوال اليوم": L("مفتوح طوال اليوم"),
            "مفتوح، يغلق %@": L("مفتوح، يغلق %@"),
            "مقهى": L("مقهى"),
            "مكانها من بث الطائرات المفتوح، ويتجدد كل بضع ثوانٍ.": L("مكانها من بث الطائرات المفتوح، ويتجدد كل بضع ثوانٍ."),
            "مكتبة": L("مكتبة"),
            "ملعب أطفال": L("ملعب أطفال"),
            "مهبط مروحيات": L("مهبط مروحيات"),
            "مواد غذائية": L("مواد غذائية"),
            "موقف سيارات": L("موقف سيارات"),
            "ورشة سيارات": L("ورشة سيارات"),
            "وقود وسيارات": L("وقود وسيارات"),
            "إلى أين؟": L("إلى أين؟"),
            "اشترِ التذكرة": L("اشترِ التذكرة"),
            "شكل الخريطة": L("شكل الخريطة"),
            "الضوء": L("الضوء"),
            "تلقائي": L("تلقائي"),
            "نهار": L("نهار"),
            "غروب": L("غروب"),
            "ليل": L("ليل"),
            "براتو": L("براتو"),
            "ماليس": L("ماليس"),
            "سيلاندرو": L("سيلاندرو"),
            "الدفع في صفحة شركة النقل الرسمية. خزنة تفتحها لك، ولا ترى بطاقتك البنكية.": L("الدفع في صفحة شركة النقل الرسمية. خزنة تفتحها لك، ولا ترى بطاقتك البنكية."),
            "افتح صفحة الشراء": L("افتح صفحة الشراء"),
            "اشتريتها؟ أضف تذكرتك": L("اشتريتها؟ أضف تذكرتك"),
            "ص": L("ص"),
            "م": L("م"),
            "الآن": L("الآن"),
            "من أين؟": L("من أين؟"),
            "بلا تبديل": L("بلا تبديل"),
            "غدًا": L("غدًا"),
            "لا رحلة بينهما اليوم ولا غدًا.": L("لا رحلة بينهما اليوم ولا غدًا."),
            "دقيقة": L("دقيقة"),
            "ثوانٍ": L("ثوانٍ"),
            "ثانية": L("ثانية"),
            "ينتظر مرور القطار المقابل": L("ينتظر مرور القطار المقابل"),
            "، زحمة أمامها": L("، زحمة أمامها"),
            "حسب الجدول": L("حسب الجدول"),
            "من": L("من"),
            "الآن في": L("الآن في"),
            "محطة القطار": L("محطة القطار"),
            "موقف الحافلات": L("موقف الحافلات"),
            "كل المواقف": L("كل المواقف"),
            "مكاني": L("مكاني"),
            "%1$@ مشيًا إلى %2$@": L("%1$@ مشيًا إلى %2$@"),
            "%@ مشيًا": L("%@ مشيًا"),
            "أقرب موقف، %@ مشيًا": L("أقرب موقف، %@ مشيًا"),
            "اختر مكانين مختلفين.": L("اختر مكانين مختلفين."),
            "المفضّلة": L("المفضّلة"),
            "قريبة منك": L("قريبة منك"),
            "محطات القطار": L("محطات القطار"),
            "البلدات": L("البلدات"),
            "لا محطة بهذا الاسم.": L("لا محطة بهذا الاسم."),
            "يصل إليك %@": L("يصل إليك %@"),
            "تصل إليك %@": L("تصل إليك %@"),
            "لن تلحق به": L("لن تلحق به"),
            "لن تلحق بها": L("لن تلحق بها"),
            "اخرج الآن": L("اخرج الآن"),
            "اخرج %@": L("اخرج %@"),
            "تتابعها الآن": L("تتابعها الآن"),
            "ننبّهك قبل %@ بدقيقتين": L("ننبّهك قبل %@ بدقيقتين"),
            "أنت خارج هذه الخريطة": L("أنت خارج هذه الخريطة"),
            "جانب": L("جانب"),
            "خلف": L("خلف"),
            "الشمال": L("الشمال"),
            "ش": L("ش"),
            "السائق": L("السائق"),
            "تدور": L("تدور"),
            "الكل": L("الكل"),
            "القطار": L("القطار"),
            "الحافلات": L("الحافلات"),
            "اذهب إلى هنا": L("اذهب إلى هنا"),
            "واقعية": L("واقعية"),
            "صورة جوية": L("صورة جوية"),
            "ثلاثية الأبعاد": L("ثلاثية الأبعاد"),
            "مسطّحة": L("مسطّحة"),
            "تفتح الخريطة على": L("تفتح الخريطة على"),
            "قطار يمشي": L("قطار يمشي"),
            "القطارات": L("القطارات"),
            "خطوط السير": L("خطوط السير"),
            "أسماء المحطات": L("أسماء المحطات"),
            "واقف في %@": L("واقف في %@"),
            "واقفة في %@": L("واقفة في %@"),
            "%@ كم/س": L("%@ كم/س"),
            "لا رحلة من هنا اليوم ولا غدًا.": L("لا رحلة من هنا اليوم ولا غدًا."),
            "مباشر": L("مباشر"),
            "بلا إنترنت": L("بلا إنترنت"),
            "في وقته": L("في وقته"),
            "متأخر دقيقة": L("متأخر دقيقة"),
            "متأخر دقيقتين": L("متأخر دقيقتين"),
            "وصل": L("وصل"),
            "واقف في المحطة": L("واقف في المحطة"),
            "مباشر، في وقته": L("مباشر، في وقته"),
            "في محطتك الآن": L("في محطتك الآن"),
            "يصل إلى محطتك": L("يصل إلى محطتك"),
            "في وقتها": L("في وقتها"),
            "متأخرة دقيقة": L("متأخرة دقيقة"),
            "متأخرة دقيقتين": L("متأخرة دقيقتين"),
            "واقفة في الموقف": L("واقفة في الموقف"),
            "مباشر، في وقتها": L("مباشر، في وقتها"),
            "عند موقفك الآن": L("عند موقفك الآن"),
            "تصل إلى موقفك": L("تصل إلى موقفك"),
            "بعد %1$@ س و%2$@ د": L("بعد %1$@ س و%2$@ د"),
            "بعد %@ س": L("بعد %@ س"),
            "تبديل في %@": L("تبديل في %@"),
            "إلى %@": L("إلى %@"),
            "من %1$@ إلى %2$@": L("من %1$@ إلى %2$@"),
            "بعد دقيقة": L("بعد دقيقة"),
            "بعد دقيقتين": L("بعد دقيقتين"),
            "بعد %@ دقائق": L("بعد %@ دقائق"),
            "بعد %@ دقيقة": L("بعد %@ دقيقة"),
            "دقيقتان": L("دقيقتان"),
            "%@ دقائق": L("%@ دقائق"),
            "%@ دقيقة": L("%@ دقيقة"),
            "متأخر %@ دقائق": L("متأخر %@ دقائق"),
            "متأخر %@ دقيقة": L("متأخر %@ دقيقة"),
            "متأخرة %@ دقائق": L("متأخرة %@ دقائق"),
        "أمس": L("أمس"),
        "بين %@": L("بين %@"),
        "المنزل": L("المنزل"),
        "العمل": L("العمل"),
        "أين منزلك؟": L("أين منزلك؟"),
        "أين عملك؟": L("أين عملك؟"),
        "اختره مرة واحدة": L("اختره مرة واحدة"),
        "أنت هنا الآن": L("أنت هنا الآن"),
        "اضغط مطوّلًا لتغييره": L("اضغط مطوّلًا لتغييره"),
        "لا رحلة قريبة": L("لا رحلة قريبة"),
        "شكل الأزرار والبطاقات": L("شكل الأزرار والبطاقات"),
        "الخريطة": L("الخريطة"),
        "صوت اللمس": L("صوت اللمس"),
        "العادي": L("العادي"),
        "الشمع": L("الشمع"),
        "الكنوز": L("الكنوز"),
        "النقطة الحية": L("النقطة الحية"),
        "الورق المقصوص": L("الورق المقصوص"),
        "لوحة المحطة": L("لوحة المحطة"),
        "الجليد": L("الجليد"),
        "ثلج قليل": L("ثلج قليل"),
        "ثلج كثير": L("ثلج كثير"),
        "ذاب": L("ذاب"),
        "ذاب منه %@": L("ذاب منه %@"),
        "لا ثلج": L("لا ثلج"),
        "لم يذب منه شيء": L("لم يذب منه شيء"),
        "لم ينزل شيء هنا منذ أمس": L("لم ينزل شيء هنا منذ أمس"),
        "ماذا ترى الآن حيث أنت؟": L("ماذا ترى الآن حيث أنت؟"),
        "مم": L("مم"),
        "ناتورنو": L("ناتورنو"),
        "ميرانو": L("ميرانو"),
        "نزل ثلجًا": L("نزل ثلجًا"),
        "نزل مطرًا": L("نزل مطرًا"),
        "نزل هنا %@ من الثلج": L("نزل هنا %@ من الثلج"),
        "نزل هنا %@ من المطر": L("نزل هنا %@ من المطر"),
        "و": L("و"),
        "وبقي %@": L("وبقي %@"),
            "متأخرة %@ دقيقة": L("متأخرة %@ دقيقة"),
            "، ": Lingo.arabic ? "، " : ", "
        ]
    }
}

/// صفحة شركة النقل الرسمية، فوق الخريطة
private struct NetShop: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ v: SFSafariViewController, context: Context) {}
}

/// رحلة تتابعها: عدّ في الجزيرة وعلى شاشة القفل، وتنبيه قبل محطتك بدقيقتين
@MainActor
final class RideDesk {
    static let shared = RideDesk()
    private typealias A = Activity<RideActivity>
    private var last: Task<Void, Never>?
    private var follow: Task<Void, Never>?
    /// آخر ما قالته الخريطة عن الرحلة، وطريقها. على الهاتف وحده
    private static let ride = "ride.now", path = "ride.trail"
    static var riding: Bool { UserDefaults.standard.data(forKey: ride) != nil }

    func trail(_ o: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(o), let d = try? JSONSerialization.data(withJSONObject: o), d.count < 200_000 else { return }
        UserDefaults.standard.set(d, forKey: Self.path)
    }
    private static func kept(_ k: String) -> [String: Any]? { UserDefaults.standard.data(forKey: k).flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] } }

    /// الخريطة مقفلة وأنت تتابع رحلة: نسأل عنها وحدها كل نصف دقيقة، فتبقى الجزيرة صادقة وأنت في المحفظة
    func alone(_ on: Bool) {
        follow?.cancel()
        follow = nil
        guard on, !Demo.on else { return }
        follow = Task {
            while !Task.isCancelled, var o = Self.kept(Self.ride), let now = Ride(o) {
                if let t = Self.kept(Self.path).flatMap(Trail.init), let late = await t.late(o["efa"] as? String ?? ""), !Task.isCancelled {
                    let at = t.plan + late
                    if abs(at - now.goal.timeIntervalSince1970) > 20 {
                        o["at"] = at
                        o["late"] = Int((late / 60).rounded())
                        hear(o)
                    }
                }
                try? await Task.sleep(for: .seconds(30))
            }
            if !Task.isCancelled, Self.kept(Self.ride) != nil { hear(nil) }
        }
    }

    /// طريق الرحلة ومواعيدها: مكان الحافلة عليه يقول كم تأخرت. والقطار تقوله محطته
    struct Trail: Sendable {
        let trip: String, zero: Double, plan: Double, stop: String
        let way: [[Double]]                     // خط العرض والطول والموعد
        init?(_ o: [String: Any]) {
            guard let t = o["trip"] as? String, let z = o["zero"] as? Double, let p = o["plan"] as? Double, let w = o["way"] as? [[Double]], w.allSatisfy({ $0.count == 3 }) else { return nil }
            trip = t; zero = z; plan = p; way = w; stop = o["stop"] as? String ?? ""
        }
        private static let feed = URL(string: "https://gtfs.api.opendatahub.com/v1/realtime/sta-time-tables/vehicle-positions")!
        private static let net: URLSession = {
            let c = URLSessionConfiguration.ephemeral
            c.urlCache = nil
            c.httpCookieStorage = nil
            c.timeoutIntervalForRequest = 10
            return URLSession(configuration: c)
        }()
        /// كم ثانية تأخرت. فارغ: لا خبر عنها الآن
        func late(_ efa: String) async -> Double? {
            if efa.hasPrefix("XML_TRIPSTOPTIMES_REQUEST?"), let u = URL(string: "https://efa.sta.bz.it/apb/" + efa) {
                guard let (d, _) = try? await Self.net.data(from: u), let at = arrival(d) else { return nil }
                return at - plan
            }
            guard let (d, _) = try? await Self.net.data(from: Self.feed) else { return nil }
            return late(at: d)
        }
        func late(at d: Data) -> Double? {
            guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let l = o["entity"] as? [[String: Any]] else { return nil }
            for e in l {
                guard let v = e["vehicle"] as? [String: Any], (v["trip"] as? [String: Any])?["trip_id"] as? String == trip,
                      let p = v["position"] as? [String: Any], let la = p["latitude"] as? Double, let lo = p["longitude"] as? Double,
                      let t = (v["timestamp"] as? Double) ?? (v["timestamp"] as? String).flatMap(Double.init) else { continue }
                return late(la, lo, t - zero)
            }
            return nil
        }
        /// أقرب نقطة من طريقها إلى مكانها. وإن مرّ الطريق بالمكان مرتين فالأقرب إلى موعدها
        func late(_ la: Double, _ lo: Double, _ now: Double) -> Double? {
            let wide = cos(la * .pi / 180) * 111_320
            var best = Double.infinity, got: Double?
            for w in way {
                let d = hypot((w[0] - la) * 111_132, (w[1] - lo) * wide)
                guard d < 300 else { continue }
                let c = d + abs(now - w[2]) * 0.05
                if c < best { best = c; got = now - w[2] }
            }
            return got.map { min(7200, max(-300, $0)) }
        }
        func arrival(_ d: Data) -> Double? {
            guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let l = (o["leg"] as? [String: Any])?["stopSequence"] as? [[String: Any]] else { return nil }
            for s in l {
                var at: [String: Any]? = s, here = false
                while let p = at { if let i = p["id"] as? String, i == stop || i.hasPrefix(stop + ":") { here = true; break }; at = p["parent"] as? [String: Any] }
                if here, let t = s["arrivalTimeEstimated"] as? String { return ISO8601DateFormatter().date(from: t)?.timeIntervalSince1970 }
            }
            return nil
        }
    }

    func hear(_ o: [String: Any]?) {
        // من الرحلة ما يكفي لنكملها وحدنا
        if let o, JSONSerialization.isValidJSONObject(o) { UserDefaults.standard.set(try? JSONSerialization.data(withJSONObject: o), forKey: Self.ride) } else { [Self.ride, Self.path].forEach(UserDefaults.standard.removeObject(forKey:)) }
        let before = last
        last = Task { await before?.value; if let o, let r = Ride(o) { await show(r) } else { await stop() } }
    }
    struct Ride {
        var line: String, rail: Bool, color: String, to: String, stop: String, goal: Date, mine: Bool, late: Int
        init?(_ o: [String: Any]) {
            guard let to = o["to"] as? String, let stop = o["stop"] as? String, let at = o["at"] as? Double, at > Date().timeIntervalSince1970 - 60, at < Date().timeIntervalSince1970 + 2 * 86400 else { return nil }
            line = o["line"] as? String ?? ""; rail = o["rail"] as? Bool ?? false; color = o["color"] as? String ?? "#2b7bff"
            self.to = to; self.stop = stop; goal = Date(timeIntervalSince1970: at); mine = o["mine"] as? Bool ?? false; late = o["late"] as? Int ?? 0
        }
    }
    private func show(_ r: Ride) async {
        await remind(r)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let c = ActivityContent(state: RideActivity.ContentState(stop: r.stop, goal: r.goal, late: r.late), staleDate: r.goal, relevanceScore: 90)
        var same: A?
        for a in A.activities {
            if same == nil, a.attributes.line == r.line, a.attributes.to == r.to, a.activityState == .active, a.content.state.stop == r.stop { same = a } else { await a.end(nil, dismissalPolicy: .immediate) }
        }
        if let same { await same.update(c) } else { _ = try? A.request(attributes: RideActivity(line: r.line, rail: r.rail, color: r.color, to: r.to, began: Date()), content: c) }
    }
    private func remind(_ r: Ride) async {
        let c = UNUserNotificationCenter.current(), wait = r.goal.timeIntervalSinceNow - 120
        c.removePendingNotificationRequests(withIdentifiers: ["ride"])
        guard wait > 5, (try? await c.requestAuthorization(options: [.alert, .sound, .badge])) == true else { return }
        let n = UNMutableNotificationContent()
        n.title = L("%@ بعد دقيقتين", r.stop)
        n.body = r.mine ? L("اقترب من الموقف، وسيلتك إلى %@ على وشك الوصول.", r.to) : L("جهّز نفسك للنزول.")
        n.sound = .default
        n.interruptionLevel = .timeSensitive
        if let p = Self.picture(r.rail) { n.attachments = [p] }
        try? await c.add(UNNotificationRequest(identifier: "ride", content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)))
    }
    /// النظام يأخذ الملف من مكانه، فنعطيه نسخة
    private static func picture(_ rail: Bool) -> UNNotificationAttachment? {
        guard let d = UIImage(named: rail ? "RideTrain" : "RideBus")?.jpegData(compressionQuality: 0.9) else { return nil }
        let f = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
        guard (try? d.write(to: f)) != nil else { return nil }
        return try? UNNotificationAttachment(identifier: "ride", url: f)
    }
    private func stop() async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["ride"])
        for a in A.activities { await a.end(nil, dismissalPolicy: .immediate) }
    }
    /// رحلة انتهت والتطبيق مغلق: لا تبقى في الجزيرة
    static func clean() { Task { for a in Activity<RideActivity>.activities where a.content.state.goal < Date().addingTimeInterval(-60) { await a.end(nil, dismissalPolicy: .immediate) } } }
}

/// مكانك، لأقرب موقف. يعمل والخريطة مفتوحة فقط، ولا يُحفظ ولا يُرسل
@MainActor
final class NetPlace: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var spot: CLLocationCoordinate2D?
    /// إلى أين ينظر الهاتف، بالدرجات
    @Published private(set) var way: Double?
    private(set) var asked = false
    private var mgr: CLLocationManager?

    func start() {
        guard mgr == nil, !Demo.on else { return }
        let m = CLLocationManager()
        m.delegate = self
        m.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        m.headingFilter = 5
        m.distanceFilter = 6
        mgr = m
        if allowed(m) { go(m) }
    }
    /// لمست زر مكاني: نسأل النظام مرة
    func ask() {
        guard let m = mgr else { return }
        asked = true
        if allowed(m) { go(m) } else if m.authorizationStatus == .notDetermined { m.requestWhenInUseAuthorization() }
    }
    func stop() { mgr?.stopUpdatingLocation(); mgr?.stopUpdatingHeading(); mgr = nil }
    private func go(_ m: CLLocationManager) {
        m.startUpdatingLocation()
        if CLLocationManager.headingAvailable() { m.startUpdatingHeading() }
    }
    /// آخر مكان يعرفه النظام، لتفتح الخريطة عليك من أول لحظة
    static var last: CLLocationCoordinate2D? {
        guard !Demo.on else { return nil }
        let m = CLLocationManager()
        guard m.authorizationStatus == .authorizedAlways || m.authorizationStatus == .authorizedWhenInUse, let l = m.location, l.timestamp.timeIntervalSinceNow > -900 else { return nil }
        return l.coordinate
    }
    private func allowed(_ m: CLLocationManager) -> Bool { m.authorizationStatus == .authorizedAlways || m.authorizationStatus == .authorizedWhenInUse }

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { let c = l.last?.coordinate; Task { @MainActor in if let c { self.spot = c } } }
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { Task { @MainActor in if let m = self.mgr, self.allowed(m) { self.go(m) } } }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateHeading h: CLHeading) { let d = h.trueHeading >= 0 ? h.trueHeading : h.magneticHeading; Task { @MainActor in self.way = d } }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
}

/// الطقس: توقعات أربع بلدات ثابتة، فلا يخرج مكانك من الهاتف. وآخر خريطة ثلج محفوظة لتظهر فورًا وبلا إنترنت
@MainActor enum NetSnow {
    static let towns: [(Double, Double)] = [(46.62, 10.59), (46.69, 10.55), (46.62, 10.70), (46.63, 10.77), (46.65, 11.00), (46.67, 11.16), (46.52, 10.59), (46.55, 10.51)]
    private static var fresh: [Int: (Date, Data)] = [:]
    private static var file: URL? { FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("net-snow.json") }

    static func forecast(_ i: Int, over s: URLSession) async -> Data? {
        if let (at, d) = fresh[i], Date().timeIntervalSince(at) < 1200 { return d }
        guard let u = URL(string: "https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=\(towns[i].0)&lon=\(towns[i].1)") else { return nil }
        var r = URLRequest(url: u)
        r.setValue("Khazna/1 github.com/86vfmbt8zc-tech/nobati-planilo", forHTTPHeaderField: "User-Agent")
        guard let (d, a) = try? await s.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200 else { return fresh[i]?.1 }
        fresh[i] = (Date(), d)
        return d
    }
    /// صورة الثلج اليومية من ناسا: day-NOAA20-2027-01-01
    static func day(_ n: String) -> URL? {
        guard n.range(of: #"^day-NOAA2[01]-20\d\d-[01]\d-[0-3]\d$"#, options: .regularExpression) != nil else { return nil }
        let p = n.split(separator: "-", maxSplits: 2).map(String.init)
        return URL(string: "https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/VIIRS_\(p[1])_NDSI_Snow_Cover/default/\(p[2])/GoogleMapsCompatible_Level8/8/90/135.png")
    }
    static func keep(_ s: String) {
        guard s.utf8.count < 1_500_000, let d = s.data(using: .utf8), let f = file else { return }
        Task.detached(priority: .utility) { try? d.write(to: f, options: .atomic) }
    }
    static var kept: Data? { file.flatMap { try? Data(contentsOf: $0) } }
}

/// الصفحة تطلب ملفاتها منا، والصور الجوية نجلبها لها ونحفظها، فلا تنزل مرتين
final class NetDesk: NSObject, WKURLSchemeHandler {
    static let name = "khazna-net"
    static let home = URL(string: name + "://app/net.html")!
    private static let own = Set(["net.html", "net.js", "snowwork.js", "tile.js", "lines.json", "town.bin", "relief.bin", "relief2.bin", "photo.bin", "plain.bin", "places.json", "gown.css"]
        + ["wax", "gold", "dot", "pit", "rim", "board", "ice", "frame", "frost", "parch"].map { "gown-\($0).webp" })
    /// مواقع المروحيات من بثّ مفتوح، بلا مكانك: مركز الوادي وحده
    private static let air = ["https://api.adsb.lol/v2/point/46.65/10.65/30", "https://opendata.adsb.fi/api/v2/lat/46.65/lon/10.65/dist/30"].compactMap { URL(string: $0) }
    private static let fresh: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.urlCache = nil
        c.httpCookieStorage = nil
        c.timeoutIntervalForRequest = 9
        return URLSession(configuration: c)
    }()
    private static let sky: URLSession = {
        let c = URLSessionConfiguration.default
        c.urlCache = URLCache(memoryCapacity: 24 << 20, diskCapacity: 400 << 20, directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("net-sky"))
        c.requestCachePolicy = .returnCacheDataElseLoad
        c.httpMaximumConnectionsPerHost = 10
        c.timeoutIntervalForRequest = 20
        return URLSession(configuration: c)
    }()
    private var jobs: [ObjectIdentifier: Task<Void, Never>] = [:]

    func webView(_ v: WKWebView, start t: WKURLSchemeTask) {
        guard let u = t.request.url else { return }
        let p = u.path.split(separator: "/").map(String.init)
        if p.count == 4, p[0] == "s", let z = Int(p[1]), let x = Int(p[2]), let y = Int(p[3]), let far = URL(string: "https://geoservices.buergernetz.bz.it/mapproxy/root/wmts/p_bz-Orthoimagery:Aerial-2023-RGB/EPSG_3857/\(z)/\(x)/\(y).png") {
            let id = ObjectIdentifier(t as AnyObject)
            jobs[id] = Task { @MainActor [weak self] in
                let r = try? await Self.sky.data(from: far)
                // توقفت الصفحة عن انتظارها: لا نردّ عليها
                guard let self, self.jobs.removeValue(forKey: id) != nil else { return }
                let good = (r?.1 as? HTTPURLResponse)?.statusCode == 200
                self.give(t, u, good ? r?.0 : nil, "image/jpeg")
            }
            return
        }
        if p.count == 1, p[0].hasPrefix("met-"), let i = Int(p[0].dropFirst(4).prefix(1)), NetSnow.towns.indices.contains(i) {
            let id = ObjectIdentifier(t as AnyObject)
            jobs[id] = Task { @MainActor [weak self] in
                let d = await NetSnow.forecast(i, over: Self.fresh)
                guard let self, self.jobs.removeValue(forKey: id) != nil else { return }
                self.give(t, u, d, "application/json")
            }
            return
        }
        if p.count == 1, let far = NetSnow.day(p[0]) {
            let id = ObjectIdentifier(t as AnyObject)
            jobs[id] = Task { @MainActor [weak self] in
                let r = try? await Self.fresh.data(from: far)
                guard let self, self.jobs.removeValue(forKey: id) != nil else { return }
                self.give(t, u, (r?.1 as? HTTPURLResponse)?.statusCode == 200 ? r?.0 : nil, "image/png")
            }
            return
        }
        if p == ["snow.json"] { give(t, u, NetSnow.kept, "application/json"); return }
        if p == ["heli.json"] {
            let id = ObjectIdentifier(t as AnyObject)
            jobs[id] = Task { @MainActor [weak self] in
                var d: Data?
                for u in Self.air where d == nil { if let r = try? await Self.fresh.data(from: u), (r.1 as? HTTPURLResponse)?.statusCode == 200 { d = r.0 } }
                guard let self, self.jobs.removeValue(forKey: id) != nil else { return }
                self.give(t, u, d, "application/json")
            }
            return
        }
        guard let f = p.first, p.count == 1, Self.own.contains(f) else { give(t, u, nil, "text/plain"); return }
        let d = Bundle.main.url(forResource: (f as NSString).deletingPathExtension, withExtension: (f as NSString).pathExtension).flatMap { try? Data(contentsOf: $0, options: .mappedIfSafe) }
        let kinds = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "json": "application/json", "css": "text/css; charset=utf-8", "webp": "image/webp"]
        give(t, u, d, kinds[(f as NSString).pathExtension] ?? "application/octet-stream")
    }
    func webView(_ v: WKWebView, stop t: WKURLSchemeTask) { jobs.removeValue(forKey: ObjectIdentifier(t as AnyObject))?.cancel() }

    private func give(_ t: WKURLSchemeTask, _ u: URL, _ d: Data?, _ type: String) {
        let head = ["Content-Type": type, "Content-Length": String(d?.count ?? 0), "Access-Control-Allow-Origin": "*"]
        guard let r = HTTPURLResponse(url: u, statusCode: d == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: head) else { return }
        t.didReceive(r)
        t.didReceive(d ?? Data())
        t.didFinish()
    }
}

/// صفحات الويب تقف عند ٦٠ إطارًا حتى على شاشة ١٢٠. نرفع هذا الحد حيث يسمح النظام، وإلا بقي كما هو
@MainActor enum NetPace {
    /// زجاج النظام نفسه داخل الصفحة، من iOS 26. وإن لم يعرفه النظام بقي الزجاج المرسوم في الصفحة
    @discardableResult static func glass(_ p: WKPreferences) -> Bool {
        let set = NSSelectorFromString("_setUseSystemAppearance:")
        guard #available(iOS 26.0, *), p.responds(to: set), let m = p.method(for: set) else { return false }
        typealias Switch = @convention(c) (NSObject, Selector, ObjCBool) -> Void
        unsafeBitCast(m, to: Switch.self)(p, set, true)
        return true
    }

    /// كم سخن الهاتف: من صفر بارد إلى ثلاثة حار جدًا. وتوفير الطاقة درجة أولى
    static var heat: Int {
        let p = ProcessInfo.processInfo
        return max([.nominal: 0, .fair: 1, .serious: 2, .critical: 3][p.thermalState] ?? 0, p.isLowPowerModeEnabled ? 1 : 0)
    }
}

/// المقدمة تقول للصفحة إنها انفرجت، والشريط يقول لها أن تقف
@MainActor enum NetCue {
    static func enter() { NetWeb.enter() }
    /// تقف في مكانها: لا رسم ولا حساب
    static func rest() { NetWeb.rest() }
}

private struct NetWeb: UIViewRepresentable {
    let foot: CGFloat
    let spot: CLLocationCoordinate2D?
    let way: Double?
    let asked: Bool
    @Binding var ready: Bool
    let said: ([String: Any]) -> Void

    /// حين ترجع إلى المحفظة تقف الخريطة في لحظتها، ثم تُغلق وتترك ذاكرتها. والمهلة القصيرة لمن رجع إليها فورًا
    @MainActor private final class Kept {
        static var view: WKWebView?
        static var ear: Weak?
        static var nap: Task<Void, Never>?
        static var tongue = ""
        /// ضاقت ذاكرة الهاتف والخريطة ليست أمامك: نتركها
        static let ear_: NSObjectProtocol = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { if view?.window == nil { drop() } } }
        static func drop() { view = nil; ear = nil; nap?.cancel(); nap = nil }
        static func sleep() { nap?.cancel(); nap = Task { try? await Task.sleep(for: .seconds(12)); if !Task.isCancelled { drop() } } }
    }
    static func dismantleUIView(_ v: WKWebView, coordinator h: Hand) {
        guard h.live, v === Kept.view else { return }
        v.evaluateJavaScript("Net.rest()")
        Kept.sleep()
    }

    func makeCoordinator() -> Hand { Hand(self) }
    func makeUIView(context: Context) -> WKWebView {
        let h = context.coordinator, tongue = Lingo.code + "\(phoneUsesArabicDigits)"
        if let v = Kept.view, let ear = Kept.ear, v.superview == nil, Kept.tongue == tongue, Self.trial.isEmpty {
            Kept.nap?.cancel()
            ear.to = h
            v.navigationDelegate = h
            v.uiDelegate = h
            h.view = v
            v.isUserInteractionEnabled = true
            v.accessibilityElementsHidden = false
            v.evaluateJavaScript("Net.wake(\(NetPlace.last.map { "\($0.latitude),\($0.longitude)" } ?? ""))")
            return v
        }
        return Self.build(h)
    }
    /// انفرجت المقدمة: الكاميرا تبدأ نزولها
    static func enter() { Kept.view?.evaluateJavaScript("window.Net&&Net.enter()") }
    static func rest() { Kept.view?.evaluateJavaScript("window.Net&&Net.rest()") }
    /// سخن الهاتف أو برد: الخريطة ترسم أقل أو ترجع كما كانت
    static func heat() { Kept.view?.evaluateJavaScript("window.Net&&Net.heat(\(NetPace.heat))") }
    private static func build(_ h: Hand) -> WKWebView {
        Kept.drop()
        _ = Kept.ear_
        let c = WKWebViewConfiguration(), tongue = Lingo.code + "\(phoneUsesArabicDigits)", ear = Weak(h)
        c.websiteDataStore = .nonPersistent()
        NetPace.glass(c.preferences)
        c.setURLSchemeHandler(NetDesk(), forURLScheme: NetDesk.name)
        c.userContentController.add(ear, name: "khazna")
        let top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.safeAreaInsets.top }.first ?? 59, near = NetPlace.last.map { ",spot:[\($0.latitude),\($0.longitude)]" } ?? ""
        let clock = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "", words = (try? JSONEncoder().encode(NetMap.words)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        c.userContentController.addUserScript(WKUserScript(source: "window.NET={heat:\(NetPace.heat),words:\(words),lang:'\(Lingo.locale.identifier.replacingOccurrences(of: "_", with: "-"))',arabic:\(phoneUsesArabicDigits),h24:\(!Lingo.arabic && !clock.contains("a")),latin:\(!Lingo.arabic),top:\(Int(top)),asked:false,gate:true,foot:\(Int(h.parent.foot)),prefs:\(NetMap.kept)\(near)\(trial)};document.documentElement.dir='\(Lingo.arabic ? "rtl" : "ltr")'", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let v = WKWebView(frame: .zero, configuration: c), night = UIColor(red: 16 / 255, green: 26 / 255, blue: 38 / 255, alpha: 1)
        v.isOpaque = false; v.backgroundColor = night; v.scrollView.backgroundColor = night
        v.scrollView.isScrollEnabled = false; v.scrollView.contentInsetAdjustmentBehavior = .never
        v.navigationDelegate = h
            v.uiDelegate = h
        h.view = v
        v.load(URLRequest(url: NetDesk.home))
        Kept.view = v
        Kept.ear = ear
        Kept.tongue = tongue
        return v
    }
    func updateUIView(_ v: WKWebView, context: Context) {
        let h = context.coordinator
        h.parent = self
        h.tell()
    }
    /// في التجارب: ساعة ومشهد نختارهما
    private static var trial: String {
        #if DEBUG && targetEnvironment(simulator)
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-net"), i + 1 < a.count { return ",trial:'\(a[i + 1])'" }
        #endif
        return ""
    }

    @MainActor
    final class Hand: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var parent: NetWeb
        weak var view: WKWebView?
        private var up = false
        var live: Bool { up }
        private var told: CLLocationCoordinate2D?
        private var faced: Double?
        init(_ p: NetWeb) { parent = p }

        func tell() {
            if up, let w = parent.way, faced == nil || abs(faced! - w) > 3 { faced = w; view?.evaluateJavaScript("Net.head(\(w))") }
            guard up, let s = parent.spot, told == nil || abs(told!.latitude - s.latitude) + abs(told!.longitude - s.longitude) > 0.00008 else { return }
            told = s
            view?.evaluateJavaScript("NET.asked=\(parent.asked);Net.you(\(s.latitude),\(s.longitude))")
        }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            guard let o = m.body as? [String: Any] else { return }
            if let n = o["stage"] as? Int { NetLoad.shared.stage(n) }
            if o["ready"] != nil { up = true; parent.ready = true; tell(); NetWeb.heat() }
            parent.said(o)
        }
        /// إمالة الهاتف تلمّع الذهب والجليد وتحرّك طبقات الورق. لا تخرج من الصفحة
        func webView(_ v: WKWebView, requestDeviceOrientationAndMotionPermissionFor o: WKSecurityOrigin, initiatedByFrame f: WKFrameInfo, decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) { decisionHandler(.grant) }
        /// أغلق النظام الصفحة ليوفّر الذاكرة ونحن في الخلفية
        func webViewWebContentProcessDidTerminate(_ v: WKWebView) { if v.superview == nil { Kept.drop(); return }; up = false; told = nil; faced = nil; v.load(URLRequest(url: NetDesk.home)) }
    }
    private final class Weak: NSObject, WKScriptMessageHandler {
        weak var to: Hand?
        init(_ h: Hand) { to = h }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { to?.userContentController(c, didReceive: m) }
    }
}

/// لمسة لكل فعل: اختيار، ولوح يستقر، وحدّ نصل إليه، ووصول
@MainActor
enum NetTouch {
    private static let pick = UISelectionFeedbackGenerator(), soft = UIImpactFeedbackGenerator(style: .soft), rigid = UIImpactFeedbackGenerator(style: .rigid), light = UIImpactFeedbackGenerator(style: .light), end = UINotificationFeedbackGenerator()
    static func play(_ k: String?) {
        switch k {
        case "sel": pick.selectionChanged()
        case "soft": soft.impactOccurred(intensity: 0.85)
        case "rigid": rigid.impactOccurred(intensity: 0.7)
        case "done": end.notificationOccurred(.success)
        default: light.impactOccurred()
        }
    }
}

/// صوت كل شكل من أشكال الخريطة: شمع، وذهب، وقطرة، وورق، ولوحة محطة، وجليد. يسكت مع كتم الهاتف ولا يوقف ما تسمعه
@MainActor
enum NetVoice {
    private static let gowns: Set<String> = ["wax", "gold", "dot", "paper", "board", "ice"]
    private static var ready: [String: AVAudioPlayer] = [:]
    static func play(_ g: String, _ k: String?) {
        guard gowns.contains(g) else { return }
        let n = switch k { case "sel": "sel"; case "soft", "open": "open"; case "done": "done"; case "rigid": "sel"; default: "tap" }
        let f = "gown-\(g)-\(n)"
        if ready[f] == nil {
            if ready.keys.first(where: { !$0.hasPrefix("gown-\(g)-") }) != nil { ready = [:] }
            ready[f] = Bundle.main.url(forResource: f, withExtension: "m4a").flatMap { try? AVAudioPlayer(contentsOf: $0) }
            ready[f]?.volume = n == "sel" ? 0.3 : 0.5
        }
        let s = AVAudioSession.sharedInstance()
        if !Ear.on, s.category != .ambient { try? s.setCategory(.ambient) }
        ready[f]?.currentTime = 0
        ready[f]?.play()
    }
}
