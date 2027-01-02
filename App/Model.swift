import Foundation

enum DocShape { case booklet, card, sheet }

enum DocKind: String, Codable, CaseIterable, Identifiable {
    case passport, ticket, hotel, residence, identity, license, car, bank, insurance, certificate, contract, other, transit
    var id: String { rawValue }

    var name: String {
        switch self {
        case .passport: return L("جواز سفر")
        case .ticket: return L("تذكرة سفر")
        case .hotel: return L("حجز إقامة")
        case .residence: return L("بطاقة إقامة")
        case .identity: return L("بطاقة هوية")
        case .license: return L("رخصة سياقة")
        case .car: return L("أوراق السيارة")
        case .bank: return L("بطاقة بنك")
        case .insurance: return L("تأمين")
        case .certificate: return L("شهادة")
        case .contract: return L("عقد")
        case .other: return L("وثيقة")
        case .transit: return L("بطاقة مواصلات")
        }
    }
    /// تذكرة أو حجز: له يوم ويمضي، فمكانه وحده أسفل المحفظة
    var travels: Bool { self == .ticket || self == .hotel }
    /// كما تُقال في جملة: «اسحب للأعلى لفتح الجواز»
    var short: String {
        switch self {
        case .passport: return L("الجواز")
        case .ticket: return L("التذكرة")
        case .hotel: return L("الحجز")
        case .license: return L("الرخصة")
        case .car: return L("الأوراق")
        case .residence, .identity, .bank, .transit: return L("البطاقة")
        case .insurance, .other: return L("الوثيقة")
        case .certificate: return L("الشهادة")
        case .contract: return L("العقد")
        }
    }
    var icon: String {
        switch self {
        case .passport: return "globe"
        case .ticket: return "airplane"
        case .hotel: return "bed.double.fill"
        case .residence: return "house.fill"
        case .identity: return "person.text.rectangle.fill"
        case .license: return "steeringwheel"
        case .car: return "car.fill"
        case .bank: return "creditcard.fill"
        case .insurance: return "cross.case.fill"
        case .certificate: return "graduationcap.fill"
        case .contract: return "signature"
        case .other: return "doc.fill"
        case .transit: return "tram.fill"
        }
    }
    var shape: DocShape {
        switch self {
        case .passport: return .booklet
        case .residence, .identity, .license, .bank, .insurance, .transit: return .card
        case .ticket, .hotel, .car, .certificate, .contract, .other: return .sheet
        }
    }
    /// مقفلة ببصمة الوجه ما لم تغيّر ذلك بنفسك
    var sensitive: Bool { [.passport, .residence, .identity, .license, .bank].contains(self) }
    /// لون الغلاف قبل أن تختار أو تصوّر غلافك
    var rgb: [Double] {
        switch self {
        case .passport: return [0.06, 0.29, 0.21]
        case .ticket: return [0.06, 0.10, 0.38]
        case .hotel: return [0.36, 0.16, 0.30]
        case .residence: return [0.04, 0.33, 0.40]
        case .identity: return [0.42, 0.10, 0.18]
        case .license: return [0.45, 0.24, 0.07]
        case .car: return [0.25, 0.28, 0.33]
        case .bank: return [0.09, 0.10, 0.13]
        case .insurance: return [0.13, 0.27, 0.52]
        case .certificate: return [0.30, 0.17, 0.42]
        case .contract: return [0.17, 0.22, 0.30]
        case .other: return [0.23, 0.25, 0.28]
        case .transit: return [0.03, 0.23, 0.29]
        }
    }
}

struct Doc: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: DocKind = .other
    var title = ""
    var holder = ""
    var number = ""
    var country = ""
    var expiry: Date?
    var sensitive = true
    /// ورقة شخصية مقفلة: هذه وحدها يحرسها الحارس. التذاكر والحجوزات والمواصلات وأوراق السيارة لا
    var guarded: Bool { sensitive && !kind.travels && ![.transit, .car].contains(kind) }
    var tint: [Double]?             // لون الغلاف إذا اخترته أو قرأناه من صورة الغلاف
    var hasCover = false            // صورة الغلاف الحقيقي
    var contactName: String?
    var contactPhone: String?
    var fileName: String?           // الاسم في تطبيق الملفات، للوثائق غير المقفلة
    var pages = 1
    var added = Date()
    var codes: [DocCode]?           // أي حقل جديد يكون اختياريًا، وإلا تعطّلت قراءة ما حُفظ قبله
    var flights: [Flight]?          // للتذكرة: رحلة أو أكثر
    var with: [UUID]?               // للتذكرة: وثائق أضفتها إلى هذه الرحلة
    var rail: Rail?                 // لتذكرة القطار
    var apart: [UUID]?              // للتذكرة: قطارات قلت إنها ليست من هذه السفرة
    var needs: [Need]?              // للإقامة: ملف التجديد
    var needed: Int?                // بأي نسخة من القائمة حُفظ ملف التجديد
    var parked: Parked?             // للسيارة: أين أوقفتها
    var packing: [PackItem]?        // للتذكرة: قائمة السفر
    var start: Date?                // للحجز: وقت الدخول. ولتذكرة القطار: وقت الانطلاق
    var place: String?              // عنوان الفندق
    var looks: [Look]?              // ضبط كل صفحة. موجود: الأصل محفوظ بجانب الملف
    var known: Int?                 // بأي نسخة من المعرفة راجعنا بلدها ونوعها. فارغ: لم نراجعها
    var dye: Int?                   // للتذكرة: لونها هي. فارغ: لم تختر لها
    var form: Int?                  // لتذكرة القطار: شكلها هي
    var guise: Int?                 // شكل غلافها. فارغ: ما يليق بنوعها
    var hue: [Double]?              // أقوى لون في صفحتها
    var mark: String?               // رمزها على الغلاف
    var line: String?               // سطر تحت الاسم: الجهة التي أصدرتها
    var unit: Bool?                 // السطر قسم في الجهة، لا الجهة نفسها
    var facts: [Fact]?              // معلومات من نصها: الشركة، عدد الأسهم… وما كتبته أنت
    var dated: Date?                // التاريخ المكتوب فيها
    var ideas: [String]?            // أسماء اقترحناها، ومنها اسم الملف الأول
    var titled: Bool?               // كتبت اسمها بيدك
    var groomed: Int?               // بأي نسخة رتّبنا غلافها
    var pass: Tram?                 // لبطاقة المواصلات: شبكتها ونوعها وشريحتها
    var made: Int?                  // بأي نسخة من الضبط صُنع الملف. فارغ: لم تُضبط الوثيقة بعد

    /// أقرب رحلة لم تنته في هذه التذكرة، أو آخرها
    var nextFlight: Flight? { flights?.first { !$0.over } ?? flights?.last }
    /// تذكرة رحلتها قادمة
    var upcoming: Date? { flights?.first { !$0.over }?.depart }
    /// ما يُعرض على شكل تذكرة: رحلات الطائرة، أو القطار
    var rides: [Flight] { rail.map { [$0.flight] } ?? flights ?? [] }
    /// التذكرة تُفتح على تصميمها، لا على صورة الملف
    var drawn: Bool { kind == .ticket && rides.first.map { !$0.from.isEmpty && !$0.to.isEmpty } == true }

    var name: String {
        if !title.isEmpty { return L(title) }
        if kind == .ticket, let r = rail, !r.fromCity.isEmpty, !r.toCity.isEmpty { return r.name }
        if kind == .ticket, let f = flights?.first, !f.from.isEmpty, !f.to.isEmpty { return L("من %1$@ إلى %2$@", f.fromCity, f.toCity) }
        return formal
    }
    var rgb: [Double] { kind == .passport ? tone : tint ?? tone }

    var daysLeft: Int? {
        guard let e = expiry else { return nil }
        let c = Calendar.current
        return c.dateComponents([.day], from: c.startOfDay(for: Date()), to: c.startOfDay(for: e)).day
    }
    /// سطر الصلاحية، وهل يستحق الانتباه
    var validity: (text: String, warn: Bool)? {
        guard let n = daysLeft, let e = expiry else { return nil }
        if n < 0 { return (L("انتهت الصلاحية"), true) }
        if n == 0 { return (L("تنتهي الصلاحية اليوم"), true) }
        // دول كثيرة تطلب جوازًا صالحًا ستة أشهر على الأقل
        if n <= (kind == .passport ? 180 : 90) { return (L("تنتهي الصلاحية بعد %@", spanText(days: n)), true) }
        return (L("الصلاحية حتى %@", dateText(e)), false)
    }
}

/// مكان أوقفت فيه السيارة، ومتى
struct Parked: Codable, Hashable {
    var lat: Double, lon: Double
    var at = Date()
}

/// ورقة يحتاجها ملف التجديد
struct Need: Codable, Hashable, Identifiable {
    var id = UUID()
    var title: String
    var kind: DocKind?      // تُربط وحدها بوثيقة من هذا النوع إذا كانت عندك
    var doc: UUID?
    var done = false
}

/// غرض في قائمة السفر
struct PackItem: Codable, Hashable, Identifiable {
    var id = UUID()
    var title: String
    var done = false
}
