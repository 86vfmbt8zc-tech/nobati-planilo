import Foundation

/// نوع الورقة الأدق من «وثيقة» و«عقد» و«شهادة»: نعرفه من اسمها، فتلبس غلافه، ويُكتب عليه ما يهمك فيها، وتُربط بما يخصها
enum Breed: String, CaseIterable, Identifiable {
    case salary, statement, tax, receipt, warranty, health, prescription, medical, rent, work, experience, diploma, birth, marriage, company, bundle
    var id: String { rawValue }

    static let net = "الصافي", employer = "صاحب العمل", rentPay = "الإيجار", owner = "المالك", address = "العنوان", payday = "يوم الدفع", notice = "أيام الإشعار"
    static let bought = "تاريخ الشراء", covered = "نهاية الضمان", amount = "المبلغ", doctor = "الطبيب", check = "الفحص القادم", plate = "رقم السيارة", school = "المعهد", field = "الاختصاص", office = "الجهة"

    /// الاسم الذي تأخذه الوثيقة، ونوعها العام
    var title: String {
        switch self {
        case .salary: return "كشف الراتب"
        case .statement: return "كشف الحساب"
        case .tax: return "وثيقة ضريبية"
        case .receipt: return "فاتورة"
        case .warranty: return "ضمان"
        case .health: return "البطاقة الصحية"
        case .prescription: return "وصفة طبية"
        case .medical: return "تقرير طبي"
        case .rent: return "عقد إيجار"
        case .work: return "عقد العمل"
        case .experience: return "شهادة خبرة"
        case .diploma: return "شهادة دراسية"
        case .birth: return "شهادة ميلاد"
        case .marriage: return "عقد زواج"
        case .company: return "السجل التجاري"
        case .bundle: return "ملف"
        }
    }
    var kind: DocKind {
        switch self {
        case .health: return .insurance
        case .rent, .work, .marriage: return .contract
        case .experience, .diploma, .birth, .company: return .certificate
        default: return .other
        }
    }
    var icon: String {
        switch self {
        case .salary: return "banknote.fill"
        case .statement: return "building.columns.fill"
        case .tax: return "percent"
        case .receipt: return "cart.fill"
        case .warranty: return "checkmark.shield.fill"
        case .health: return "cross.fill"
        case .prescription: return "pills.fill"
        case .medical: return "stethoscope"
        case .rent: return "key.fill"
        case .work: return "briefcase.fill"
        case .experience: return "medal.fill"
        case .diploma: return "graduationcap.fill"
        case .birth: return "figure.and.child.holdinghands"
        case .marriage: return "heart.fill"
        case .company: return "building.2.fill"
        case .bundle: return "folder.fill"
        }
    }
    var guise: Guise {
        switch self {
        case .salary, .statement, .tax: return .payroll
        case .receipt, .warranty: return .receipt
        case .health, .prescription, .medical: return .clinic
        case .rent: return .keytag
        case .work: return .envelope
        case .experience, .diploma: return .diploma
        case .birth: return .ledger
        case .marriage: return .velvet
        case .company: return .brass
        case .bundle: return .binder
        }
    }
    /// ما يُكتب على الغلاف إن عرفناه
    var shows: [String] {
        switch self {
        case .salary: return [Self.employer, Self.net]
        case .receipt, .warranty: return [Facts.company, Self.amount]
        case .prescription, .medical: return [Self.doctor]
        case .rent: return [Self.owner, Self.rentPay]
        case .work: return [Self.employer, Facts.role]
        case .experience: return [Self.school]
        case .diploma: return [Self.school, Self.field]
        default: return []
        }
    }
    /// ما يستحق أن يُحفظ في كل نوع. تراه اقتراحًا وأنت تعدّل
    static func wants(_ d: Doc) -> [String] {
        if d.kind == .car { return [check, plate] }
        if d.kind == .residence || d.kind == .identity { return [address] }
        switch of(d) {
        case .salary: return [employer, net]
        case .receipt, .warranty: return [bought, covered, amount]
        case .prescription, .medical: return [doctor]
        case .rent: return [address, rentPay, payday, owner, "النهاية"]
        case .work: return [employer, Facts.role, address, notice, "البداية", "النهاية"]
        case .experience: return [school, Career.branch, "البداية", "النهاية", Career.issued, Career.duties, Career.phone, Career.mail]
        case .diploma: return [school, field]
        case .company: return [Facts.company, "رقم تسجيل الشركة", "الرقم الضريبي"]
        default: return []
        }
    }
    /// قيمتها تاريخ
    static let days: Set<String> = [bought, covered, check, "البداية", "النهاية", "آخر أجل للدفع", "تأسست في", Career.issued]

    private static let words: [(Breed, [String])] = [
        (.salary, ["راتب", "رواتب", "أجر"]), (.statement, ["كشف حساب", "كشف الحساب"]), (.tax, ["ضريب", "ضرائب"]), (.warranty, ["ضمان"]),
        (.receipt, ["فاتورة", "وصل"]), (.health, ["بطاقة صحية", "البطاقة الصحية"]), (.prescription, ["وصفة"]), (.medical, ["طبي", "تحليل", "تحاليل"]),
        (.rent, ["إيجار", "ايجار", "كراء"]), (.work, ["عقد العمل", "عقد عمل"]), (.experience, ["خبرة", "شهادة عمل"]), (.marriage, ["زواج", "قران"]), (.birth, ["ميلاد", "ولادة"]),
        (.diploma, ["دراس", "تخرج", "دبلوم", "ديبلوم", "دورة"]), (.company, ["تجاري", "تأسيس"]), (.bundle, ["ملف"])
    ]
    static func of(_ d: Doc) -> Breed? {
        guard [.other, .certificate, .contract, .insurance].contains(d.kind), !d.title.isEmpty else { return nil }
        var t = d.title
        if !t.contains(where: { ("\u{0600}"..."\u{06FF}").contains($0) }) { guard let n = Groom.title([], t) else { return nil }; t = n }
        return words.first { $0.1.contains { t.contains($0) } }?.0
    }
}

extension Doc {
    /// تصير من هذا النوع: اسمه ونوعه العام ورمزه
    mutating func become(_ b: Breed) {
        kind = b.kind
        if title.isEmpty || Breed.allCases.contains(where: { $0.title == title }) { title = b.title; titled = true }
        mark = b.icon
    }
}
