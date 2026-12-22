//
//  InstallFlow.swift
//  ختم
//
//  شاشة التثبيت الجديدة: خط تسليم بأربع محطات (تجهيز، إرسال، تثبيت، تم).
//  النموذج يقرأ التقدم الحقيقي من مصدر خارجي ويعرضه بسرعة محدودة،
//  حتى تبقى كل محطة ظاهرة مدة تكفي لرؤيتها هنا وفي الجزيرة.
//

import SwiftUI
import UIKit

// MARK: - المحطات

enum InstallStage: Int, CaseIterable {
	case prepare, send, install, done

	/// حدود كل محطة على مقياس التقدم الكلي.
	static let sendStart = 0.30
	static let installStart = 0.55

	static func at(_ progress: Double) -> InstallStage {
		if progress >= 1 { return .done }
		if progress >= installStart { return .install }
		if progress >= sendStart { return .send }
		return .prepare
	}

	/// موضع الرأس على الخط: كل محطة تأخذ ثلثًا متساويًا مهما طال وقتها.
	static func line(_ progress: Double) -> Double {
		let p = min(1, max(0, progress))
		if p < sendStart { return (p / sendStart) / 3 }
		if p < installStart { return (1 + (p - sendStart) / (installStart - sendStart)) / 3 }
		return (2 + (p - installStart) / (1 - installStart)) / 3
	}

	var symbol: String {
		switch self {
		case .prepare: return "shippingbox.fill"
		case .send: return "paperplane.fill"
		case .install: return "arrow.down.to.line"
		case .done: return "checkmark"
		}
	}

	var label: String {
		switch self {
		case .prepare: return KhatmText.get("Station Prepare")
		case .send: return KhatmText.get("Station Send")
		case .install: return KhatmText.get("Station Install")
		case .done: return KhatmText.get("Station Done")
		}
	}

	static var labels: [String] { allCases.map(\.label) }
}

// MARK: - النموذج

/// ما يقوله المصدر الحقيقي في هذه اللحظة.
struct InstallReading {
	var progress: Double
	/// الحزمة جاهزة وننتظر موافقة المستخدم في رسالة النظام.
	var waitingForApproval = false
	var failure: String? = nil
}

@MainActor
final class InstallFlowModel: ObservableObject {
	/// التقدم المعروض، يلحق بالحقيقي بسرعة محدودة.
	@Published private(set) var shown: Double = 0
	@Published private(set) var waitingForApproval = false
	@Published private(set) var failure: String?

	/// يُستدعى مع كل تغيير ظاهر، لتحديث الجزيرة.
	var onChange: ((InstallFlowModel) -> Void)?
	/// يُستدعى مرة واحدة عند الوصول إلى «تم».
	var onDone: (() -> Void)?

	/// أقصى سرعة للعرض: الرحلة كلها لا تقل عن خمس ثوانٍ تقريبًا.
	private let _maxSpeed = 0.20
	private var _source: (() -> InstallReading)?
	private var _timer: Timer?
	private var _last = Date()
	private var _announcedDone = false

	var stage: InstallStage { InstallStage.at(shown) }
	var isDone: Bool { shown >= 1 }

	var status: String {
		if failure != nil { return KhatmText.get("Installation failed") }
		switch stage {
		case .prepare: return KhatmText.get("Preparing the package")
		case .send:
			return waitingForApproval
				? KhatmText.get("Tap “Install” in the system prompt")
				: KhatmText.get("Sending to the system")
		case .install: return KhatmText.get("Installing on the Home Screen")
		case .done: return KhatmText.get("Installed")
		}
	}

	func start(source: @escaping () -> InstallReading) {
		_source = source
		_last = Date()
		_timer?.invalidate()
		let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
			Task { @MainActor in self?._tick() }
		}
		RunLoop.main.add(timer, forMode: .common)
		_timer = timer
	}

	func stop() {
		_timer?.invalidate()
		_timer = nil
		_source = nil
	}

	private func _tick() {
		guard let reading = _source?() else { return }
		let now = Date()
		let dt = min(0.25, now.timeIntervalSince(_last))
		_last = now

		var changed = false
		if failure != reading.failure {
			failure = reading.failure
			changed = true
		}
		if waitingForApproval != reading.waitingForApproval {
			waitingForApproval = reading.waitingForApproval
			changed = true
		}
		let target = min(1, max(shown, reading.progress))
		if failure == nil, target > shown {
			shown = min(target, shown + _maxSpeed * dt)
			changed = true
		}
		if changed { onChange?(self) }
		if isDone, !_announcedDone {
			_announcedDone = true
			onDone?()
		}
	}
}

// MARK: - الخط

/// خط التسليم: أربع محطات بأيقونات، والجزء المقطوع ملوّن من جهة البداية.
struct InstallTrack: View {
	let progress: Double
	var failed = false

	private let _dot: CGFloat = 36

	var body: some View {
		let line = InstallStage.line(progress)
		let current = InstallStage.at(progress)
		ZStack(alignment: .top) {
			GeometryReader { geo in
				let width = max(0, geo.size.width - _dot)
				ZStack(alignment: .leading) {
					Capsule().fill(Color(uiColor: .tertiarySystemFill))
					Capsule()
						.fill(failed ? Color.red : KhatmInk.tint)
						.frame(width: width * line)
				}
				.frame(width: width, height: 4)
				.padding(.horizontal, _dot / 2)
				.padding(.top, _dot / 2 - 2)
			}
			.frame(height: _dot)

			HStack(alignment: .top, spacing: 0) {
				ForEach(InstallStage.allCases, id: \.rawValue) { stage in
					_station(stage, current: current, line: line)
					if stage != .done { Spacer(minLength: 0) }
				}
			}
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(Text(verbatim: current.label))
		.accessibilityValue(Text(verbatim: KhatmDigits.percent(progress)))
	}

	private func _station(_ stage: InstallStage, current: InstallStage, line: Double) -> some View {
		let reached = line >= Double(stage.rawValue) / 3 - 0.0001
		let isCurrent = stage == current
		let fill: Color = failed && isCurrent ? .red : KhatmInk.tint
		return VStack(spacing: 8) {
			ZStack {
				Circle().fill(Color(uiColor: .secondarySystemBackground))
				Circle().fill(reached ? fill : Color(uiColor: .tertiarySystemFill))
				Image(systemName: failed && isCurrent ? "xmark" : stage.symbol)
					.font(.system(size: 15, weight: .bold))
					.foregroundStyle(reached ? (failed && isCurrent ? Color.white : KhatmInk.onTint) : Color.secondary)
			}
			.frame(width: _dot, height: _dot)
			.scaleEffect(isCurrent && !failed ? 1.12 : 1)
			.animation(.spring(response: 0.35, dampingFraction: 0.7), value: isCurrent)
			.animation(.easeOut(duration: 0.2), value: reached)

			Text(verbatim: stage.label)
				.font(.caption.weight(isCurrent ? .bold : .regular))
				.foregroundStyle(reached ? Color.primary : Color.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.8)
				.fixedSize()
		}
		.frame(width: _dot)
	}
}

// MARK: - الشاشة

struct InstallFlowView<Icon: View>: View {
	@ObservedObject var flow: InstallFlowModel
	let name: String
	let detail: String
	/// هل سيظهر التقدم في الجزيرة بعد مغادرة التطبيق.
	var islandHint = true
	@ViewBuilder var icon: Icon
	var onOpen: () -> Void
	var onClose: () -> Void

	var body: some View {
		VStack(alignment: .leading, spacing: 22) {
			HStack(spacing: 14) {
				icon
					.frame(width: 56, height: 56)
				VStack(alignment: .leading, spacing: 3) {
					Text(verbatim: name)
						.font(.title3.weight(.bold))
						.lineLimit(1)
					Text(verbatim: detail)
						.font(.footnote)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				Spacer(minLength: 8)
				_gauge
			}

			InstallTrack(progress: flow.shown, failed: flow.failure != nil)
				.padding(.horizontal, 6)

			VStack(alignment: .leading, spacing: 4) {
				Text(verbatim: flow.status)
					.font(.headline)
					.foregroundStyle(flow.failure == nil ? Color.primary : Color.red)
				Text(verbatim: _hint)
					.font(.footnote)
					.foregroundStyle(.secondary)
					.lineLimit(3)
					.fixedSize(horizontal: false, vertical: true)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.animation(.easeInOut(duration: 0.2), value: flow.status)

			Spacer(minLength: 0)

			if flow.isDone {
				Button(action: onOpen) {
					_wide(KhatmText.get("Open"), prominent: true)
				}
				.buttonStyle(.plain)
				.transition(.opacity.combined(with: .move(edge: .bottom)))
			} else if flow.failure != nil {
				Button(action: onClose) {
					_wide(KhatmText.get("Close"), prominent: false)
				}
				.buttonStyle(.plain)
			}
		}
		.padding(.horizontal, 22)
		.padding(.top, 30)
		.padding(.bottom, 18)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
		.animation(.easeInOut(duration: 0.3), value: flow.isDone)
	}

	@ViewBuilder
	private var _gauge: some View {
		if flow.isDone {
			Image(systemName: "checkmark.circle.fill")
				.font(.system(size: 34, weight: .semibold))
				.foregroundStyle(KhatmInk.good)
				.transition(.scale.combined(with: .opacity))
		} else {
			Text(verbatim: KhatmDigits.percent(flow.shown))
				.font(.system(.title2, design: .rounded).weight(.bold))
				.monospacedDigit()
				.foregroundStyle(flow.failure == nil ? Color.primary : Color.secondary)
		}
	}

	private var _hint: String {
		if let failure = flow.failure { return failure }
		switch flow.stage {
		case .prepare:
			return KhatmText.get("The system will ask you to confirm the installation.")
		case .send:
			return flow.waitingForApproval
				? KhatmText.get("Khatm is waiting for your confirmation.")
				: KhatmText.get("Do not close Khatm until the installation ends.")
		case .install:
			return islandHint
				? KhatmText.get("Progress continues in the Dynamic Island.")
				: KhatmText.get("Do not close Khatm until the installation ends.")
		case .done:
			return KhatmText.get("The app is on your Home Screen.")
		}
	}

	private func _wide(_ title: String, prominent: Bool) -> some View {
		Text(verbatim: title)
			.font(.headline)
			.foregroundStyle(prominent ? KhatmInk.onTint : Color.primary)
			.frame(maxWidth: .infinity)
			.padding(.vertical, 14)
			.background(
				RoundedRectangle(cornerRadius: 14, style: .continuous)
					.fill(prominent ? KhatmInk.tint : Color(uiColor: .tertiarySystemFill))
			)
			.contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
	}
}
