//
//  LibraryRows.swift
//  ختم
//
//  قطع صفحة التطبيقات: سطر تطبيق بفعل واحد واضح (تثبيت، تحديث، توقيع)،
//  وحالة الصفحة الفارغة. لا تعرف شيئًا عن قاعدة البيانات.
//

import SwiftUI

/// الفعل الوحيد الظاهر في سطر التطبيق.
enum KhatmAppAction {
	case install, update, sign

	var title: String {
		switch self {
		case .install: return KhatmText.get("Install")
		case .update: return KhatmText.get("Update")
		case .sign: return KhatmText.get("Sign")
		}
	}
}

struct KhatmAppRow<Icon: View>: View {
	let name: String
	/// السطر الصغير: الإصدار وحالة الشهادة مثلًا
	let detail: String
	/// يظهر فوق السطر الصغير إن وُجد ملف أحدث لهذا التطبيق
	var update: String? = nil
	/// نقطة ملوّنة قبل السطر الصغير (حالة الشهادة)
	var dot: Color? = nil
	let action: KhatmAppAction
	/// يُخفى الزر أثناء تحديد عدة تطبيقات
	var showsAction = true
	@ViewBuilder var icon: Icon
	var perform: () -> Void

	var body: some View {
		HStack(spacing: 14) {
			icon
				.frame(width: 54, height: 54)

			VStack(alignment: .leading, spacing: 3) {
				Text(verbatim: name)
					.font(.body.weight(.semibold))
					.lineLimit(1)

				if let update {
					HStack(spacing: 5) {
						Image(systemName: "arrow.down.circle.fill")
							.foregroundStyle(KhatmInk.good)
						Text(verbatim: update)
							.lineLimit(2)
							.fixedSize(horizontal: false, vertical: true)
					}
					.font(.footnote.weight(.semibold))
				}

				HStack(spacing: 6) {
					if let dot {
						Circle().fill(dot).frame(width: 7, height: 7)
					}
					Text(verbatim: detail)
						.font(.footnote)
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.85)
				}
			}

			Spacer(minLength: 8)

			if showsAction {
				Button(action: perform) {
					KhatmPill(title: action.title, prominent: action == .update)
				}
				.buttonStyle(.borderless)
			}
		}
		.padding(.vertical, 4)
	}
}

/// الصفحة الفارغة: تشرح الطريق الأقصر (مجلد التوقيع في «الملفات»).
struct KhatmEmptyLibrary: View {
	let folderName: String
	var onImport: () -> Void

	var body: some View {
		VStack(spacing: 14) {
			Image(systemName: "tray.and.arrow.down")
				.font(.system(size: 44, weight: .regular))
				.foregroundStyle(.secondary)
			Text(verbatim: KhatmText.get("No apps yet"))
				.font(.title3.weight(.bold))
			Text(verbatim: KhatmText.get("Put an IPA file in the “%@” folder in Files and it appears here by itself.", folderName))
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
				.fixedSize(horizontal: false, vertical: true)
			Button(action: onImport) {
				KhatmPill(title: KhatmText.get("Import"), prominent: true)
			}
			.buttonStyle(.plain)
			.padding(.top, 4)
		}
		.padding(.horizontal, 36)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
}
