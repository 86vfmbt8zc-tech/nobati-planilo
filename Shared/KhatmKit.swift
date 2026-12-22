//
//  KhatmKit.swift
//  ختم
//
//  أساس الواجهة: لغة التطبيق، أرقام الهاتف، وألوان قليلة مشتركة.
//  لا يعتمد على أي ملف آخر في المشروع.
//

import SwiftUI
import UIKit

// MARK: - اللغة

/// لغات الواجهة. «system» تتبع لغة الهاتف بين العربية والإنجليزية والفرنسية
/// والألمانية والتركية. التونسية بالحروف اللاتينية تُختار باليد فقط.
enum KhatmLanguage: String, CaseIterable, Identifiable {
	case system, ar, en, fr, de, tr, tounsi

	static let storageKey = "Khatm.language"
	static let followable = ["ar", "en", "fr", "de", "tr"]

	var id: String { rawValue }

	/// اسم مجلد الترجمة داخل التطبيق.
	var code: String? {
		switch self {
		case .system: return nil
		case .tounsi: return "aeb-Latn"
		default: return rawValue
		}
	}

	/// الاسم بلغته هو، فلا يُترجم.
	var nativeName: String {
		switch self {
		case .system: return KhatmText.get("Phone Language")
		case .ar: return "العربية"
		case .en: return "English"
		case .fr: return "Français"
		case .de: return "Deutsch"
		case .tr: return "Türkçe"
		case .tounsi: return "Tounsi"
		}
	}

	static var stored: KhatmLanguage {
		KhatmLanguage(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
	}
}

/// حزمة التطبيق بعد تحويلها: كل طلب نص يذهب إلى مجلد اللغة المختارة.
private final class KhatmBundle: Bundle, @unchecked Sendable {
	override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
		if let lproj = KhatmText.override {
			return lproj.localizedString(forKey: key, value: value, table: tableName)
		}
		return super.localizedString(forKey: key, value: value, table: tableName)
	}
}

enum KhatmText {
	/// مجلد اللغة المختارة باليد. فارغ ما دام التطبيق يتبع لغة الهاتف.
	private(set) static var override: Bundle?
	/// رمز اللغة المعروضة الآن.
	private(set) static var code = "en"
	private(set) static var isHooked = false

	static var isRTL: Bool { code == "ar" }
	static var layoutDirection: LayoutDirection { isRTL ? .rightToLeft : .leftToRight }

	/// لغة الواجهة مع منطقة الهاتف وإعداد أرقامه.
	static var locale: Locale {
		guard isHooked else { return .autoupdatingCurrent }
		var parts = Locale.Components(locale: .autoupdatingCurrent)
		parts.languageComponents = Locale.Language.Components(identifier: code)
		return Locale(components: parts)
	}

	/// يُستدعى مرة عند الإقلاع، ومرة عند كل تغيير من الإعدادات.
	static func apply(_ language: KhatmLanguage = .stored) {
		let defaults = UserDefaults.standard
		if let forced = language.code {
			defaults.set([forced], forKey: "AppleLanguages")
		} else {
			defaults.removeObject(forKey: "AppleLanguages")
		}
		code = language.code ?? _phoneCode()

		// لغة الهاتف من أول الإقلاع: النظام يتكفل بكل شيء، لا نلمس شيئًا.
		if language != .system || isHooked {
			if let path = Bundle.main.path(forResource: code, ofType: "lproj"), let lproj = Bundle(path: path) {
				override = lproj
			} else {
				override = nil
			}
			if !isHooked {
				object_setClass(Bundle.main, KhatmBundle.self)
				isHooked = true
			}
			UIView.appearance().semanticContentAttribute = isRTL ? .forceRightToLeft : .forceLeftToRight
		}

		if defaults.string(forKey: KhatmLanguage.storageKey) != language.rawValue {
			defaults.set(language.rawValue, forKey: KhatmLanguage.storageKey)
		}
	}

	static func get(_ key: String) -> String {
		(override ?? .main).localizedString(forKey: key, value: key, table: nil)
	}

	static func get(_ key: String, _ arguments: CVarArg...) -> String {
		String(format: get(key), locale: locale, arguments: arguments)
	}

	/// أول لغة من لغات الهاتف نملك لها ترجمة.
	private static func _phoneCode() -> String {
		for tag in Locale.preferredLanguages {
			let language = Locale.Language(identifier: tag).languageCode?.identifier ?? ""
			if KhatmLanguage.followable.contains(language) { return language }
		}
		return "en"
	}
}

/// يوضع على جذر الواجهة: يطبّق اتجاه ولغة الاختيار اليدوي ويعيد بناء الشاشات عند تغييره.
struct KhatmLanguageRoot: ViewModifier {
	@AppStorage(KhatmLanguage.storageKey) private var _raw = KhatmLanguage.system.rawValue

	func body(content: Content) -> some View {
		if KhatmText.isHooked {
			content
				.environment(\.layoutDirection, KhatmText.layoutDirection)
				.environment(\.locale, KhatmText.locale)
				.id(_raw)
		} else {
			content
		}
	}
}

/// سطر اختيار اللغة في الإعدادات.
struct KhatmLanguagePicker: View {
	@AppStorage(KhatmLanguage.storageKey) private var _raw = KhatmLanguage.system.rawValue

	var body: some View {
		Picker(selection: Binding(
			get: { _raw },
			set: { KhatmText.apply(KhatmLanguage(rawValue: $0) ?? .system) }
		)) {
			ForEach(KhatmLanguage.allCases) { language in
				Text(verbatim: language.nativeName).tag(language.rawValue)
			}
		} label: {
			Label {
				Text(verbatim: KhatmText.get("Language"))
			} icon: {
				Image(systemName: "globe")
			}
		}
	}
}

// MARK: - الأرقام

/// كل رقم على الشاشة يمر من هنا: شكل الأرقام يتبع إعداد الهاتف (١٢٣ أو 123).
enum KhatmDigits {
	static func int(_ value: Int) -> String {
		value.formatted(.number.grouping(.never).locale(KhatmText.locale))
	}

	static func percent(_ fraction: Double) -> String {
		min(1, max(0, fraction)).formatted(
			.percent.precision(.fractionLength(0)).rounded(rule: .down).locale(KhatmText.locale)
		)
	}

	/// 00:07
	static func clock(_ seconds: Int) -> String {
		Duration.seconds(max(0, seconds)).formatted(
			.time(pattern: .minuteSecond(padMinuteToLength: 2)).locale(KhatmText.locale)
		)
	}

	/// 0.3 ث
	static func seconds(_ value: Double) -> String {
		Measurement(value: value, unit: UnitDuration.seconds).formatted(
			.measurement(
				width: .narrow,
				usage: .asProvided,
				numberFormatStyle: .number.precision(.fractionLength(1))
			)
			.locale(KhatmText.locale)
		)
	}
}

// MARK: - الألوان

enum KhatmInk {
	/// لون التطبيق الذي اختاره المستخدم في المظهر.
	static var tint: Color {
		Color(uiColor: _tintUIColor)
	}

	/// لون النص فوق لون التطبيق: أسود على الفاتح، أبيض على الغامق.
	static var onTint: Color {
		var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
		_tintUIColor.getRed(&r, green: &g, blue: &b, alpha: &a)
		let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
		return luminance > 0.6 ? .black : .white
	}

	static let good = Color(red: 0.19, green: 0.82, blue: 0.35)

	private static var _tintUIColor: UIColor {
		let hex = UserDefaults.standard.string(forKey: "Feather.userTintColor") ?? "#E3C98A"
		var value: UInt64 = 0
		let digits = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
		guard digits.count == 6, Scanner(string: digits).scanHexInt64(&value) else {
			return UIColor(red: 0.89, green: 0.79, blue: 0.54, alpha: 1)
		}
		return UIColor(
			red: CGFloat((value >> 16) & 0xFF) / 255,
			green: CGFloat((value >> 8) & 0xFF) / 255,
			blue: CGFloat(value & 0xFF) / 255,
			alpha: 1
		)
	}
}

/// زر كبسولة: ممتلئ للفعل الأهم، وهادئ لبقية الأفعال.
struct KhatmPill: View {
	let title: String
	var prominent = false

	var body: some View {
		Text(verbatim: title)
			.font(.subheadline.weight(.bold))
			.lineLimit(1)
			.foregroundStyle(prominent ? KhatmInk.onTint : Color.primary)
			.padding(.horizontal, 16)
			.padding(.vertical, 8)
			.frame(minWidth: 72)
			.background(
				Capsule().fill(prominent ? KhatmInk.tint : Color(uiColor: .tertiarySystemFill))
			)
			.contentShape(Capsule())
	}
}
