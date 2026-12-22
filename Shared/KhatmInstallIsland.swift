//
//  KhatmInstallIsland.swift
//  ختم
//
//  يبدأ نشاط التثبيت في الجزيرة، يحدّثه، ثم ينهيه بعد أن يبقى «تم» ظاهرًا بضع ثوانٍ.
//  التحديث يعمل والتطبيق في الخلفية ما دام حيًّا.
//

import ActivityKit
import SwiftUI
import UIKit

@MainActor
final class KhatmInstallIsland {
	static let shared = KhatmInstallIsland()

	/// Activity<KhatmInstallAttributes> — محفوظ بنوع عام حتى لا يحتاج الصنف كله iOS 16.2
	private var _activity: Any?
	private var _lastSent = Date.distantPast
	private var _lastStage = -1
	private var _lastPercent = ""
	private var _lastStatus = ""
	private var _finishing = false

	var isRunning: Bool { _activity != nil }

	/// يُستدعى والتطبيق في الواجهة. يرجع false إن كانت الأنشطة الحية مطفأة أو غير مدعومة.
	@discardableResult
	func start(appName: String, icon: UIImage?, flow: InstallFlowModel) -> Bool {
		guard #available(iOS 16.2, *) else { return false }
		guard ActivityAuthorizationInfo().areActivitiesEnabled else { return false }
		Self.clearStale()

		var attributes = KhatmInstallAttributes(
			appName: appName,
			labels: InstallStage.labels,
			icon: Self._thumbnail(icon),
			rtl: KhatmText.isRTL
		)
		let content = ActivityContent(state: Self._state(flow), staleDate: Date().addingTimeInterval(900))
		_finishing = false
		_lastStage = -1
		do {
			_activity = try Activity.request(attributes: attributes, content: content, pushType: nil)
		} catch {
			// أكثر سبب معروف: حجم البيانات. نعيد المحاولة بلا أيقونة.
			attributes.icon = nil
			_activity = try? Activity.request(attributes: attributes, content: content, pushType: nil)
		}
		return _activity != nil
	}

	/// يُستدعى مع كل تغيير في النموذج. يرسل عند تغيّر المحطة فورًا، وغير ذلك مرة كل ثلث ثانية.
	func update(_ flow: InstallFlowModel) {
		guard #available(iOS 16.2, *), !_finishing else { return }
		guard let activity = _activity as? Activity<KhatmInstallAttributes> else { return }
		let state = Self._state(flow)
		let stageChanged = state.stage != _lastStage || state.status != _lastStatus
		let textChanged = state.percent != _lastPercent
		guard stageChanged || (textChanged && Date().timeIntervalSince(_lastSent) > 0.33) else { return }
		_lastSent = Date()
		_lastStage = state.stage
		_lastPercent = state.percent
		_lastStatus = state.status
		Task {
			await activity.update(ActivityContent(state: state, staleDate: Date().addingTimeInterval(900)))
		}
	}

	/// يعرض الحالة الأخيرة، يتركها ظاهرة مدة `hold`، ثم ينهي النشاط ويستدعي `then`.
	func finish(_ flow: InstallFlowModel, hold: TimeInterval, then: @escaping () -> Void) {
		guard #available(iOS 16.2, *), let activity = _activity as? Activity<KhatmInstallAttributes>, !_finishing else {
			then()
			return
		}
		_finishing = true
		let state = Self._state(flow)
		let background = UIApplication.shared.beginBackgroundTask(withName: "khatm.island", expirationHandler: nil)
		Task {
			await activity.update(ActivityContent(state: state, staleDate: nil))
			try? await Task.sleep(nanoseconds: UInt64(max(0, hold) * 1_000_000_000))
			await activity.end(nil, dismissalPolicy: .immediate)
			self._activity = nil
			self._finishing = false
			then()
			UIApplication.shared.endBackgroundTask(background)
		}
	}

	/// إلغاء فوري (أُغلقت الشاشة قبل النهاية).
	func cancel() {
		guard #available(iOS 16.2, *), let activity = _activity as? Activity<KhatmInstallAttributes>, !_finishing else { return }
		_activity = nil
		Task { await activity.end(nil, dismissalPolicy: .immediate) }
	}

	/// ينظف أي نشاط بقي من تشغيل سابق.
	static func clearStale() {
		guard #available(iOS 16.2, *) else { return }
		for activity in Activity<KhatmInstallAttributes>.activities {
			Task { await activity.end(nil, dismissalPolicy: .immediate) }
		}
	}

	@available(iOS 16.2, *)
	private static func _state(_ flow: InstallFlowModel) -> KhatmInstallAttributes.ContentState {
		KhatmInstallAttributes.ContentState(
			stage: flow.stage.rawValue,
			line: InstallStage.line(flow.shown),
			percent: KhatmDigits.percent(flow.shown),
			status: flow.status,
			failed: flow.failure != nil
		)
	}

	/// أيقونة صغيرة تدخل ضمن حد حجم بيانات النشاط (4 ك.ب للكل).
	private static func _thumbnail(_ image: UIImage?) -> Data? {
		guard let image else { return nil }
		for side in [60, 48, 36] as [CGFloat] {
			let format = UIGraphicsImageRendererFormat()
			format.scale = 1
			format.opaque = true
			let size = CGSize(width: side, height: side)
			let small = UIGraphicsImageRenderer(size: size, format: format).image { context in
				UIColor.black.setFill()
				context.fill(CGRect(origin: .zero, size: size))
				image.draw(in: CGRect(origin: .zero, size: size))
			}
			for quality in [0.6, 0.4, 0.25] as [CGFloat] {
				if let data = small.jpegData(compressionQuality: quality), data.count <= 1800 {
					return data
				}
			}
		}
		return nil
	}
}
