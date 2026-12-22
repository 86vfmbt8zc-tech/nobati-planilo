//
//  KhatmIslandWidget.swift
//  إضافة الجزيرة في ختم
//
//  نشاط التثبيت بشكل متتبّع الطرود: الأيقونة والاسم والحالة،
//  وتحتها خط بأربع محطات. الإضافة ترسم ما يرسله التطبيق فقط.
//

import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

@main
struct KhatmIslandBundle: WidgetBundle {
	var body: some Widget {
		KhatmInstallLiveActivity()
	}
}

private enum Ink {
	static let gilt = Color(red: 0.89, green: 0.79, blue: 0.54)
	static let good = Color(red: 0.19, green: 0.82, blue: 0.35)
	static let symbols = ["shippingbox.fill", "paperplane.fill", "arrow.down.to.line", "checkmark"]
}

struct KhatmInstallLiveActivity: Widget {
	var body: some WidgetConfiguration {
		ActivityConfiguration(for: KhatmInstallAttributes.self) { context in
			IslandBanner(attributes: context.attributes, state: context.state)
				.environment(\.layoutDirection, context.attributes.rtl ? .rightToLeft : .leftToRight)
				.activityBackgroundTint(Color.black.opacity(0.82))
				.activitySystemActionForegroundColor(Color.white)
		} dynamicIsland: { context in
			let direction: LayoutDirection = context.attributes.rtl ? .rightToLeft : .leftToRight
			return DynamicIsland {
				DynamicIslandExpandedRegion(.leading) {
					IslandIcon(attributes: context.attributes, size: 44)
						.padding(.leading, 4)
						.padding(.top, 2)
				}
				DynamicIslandExpandedRegion(.trailing) {
					IslandGauge(state: context.state, big: true)
						.padding(.trailing, 4)
						.padding(.top, 6)
				}
				DynamicIslandExpandedRegion(.center) {
					VStack(spacing: 2) {
						Text(verbatim: context.attributes.appName)
							.font(.headline)
							.foregroundStyle(.white)
							.lineLimit(1)
						Text(verbatim: context.state.status)
							.font(.caption)
							.foregroundStyle(context.state.failed ? Color.red : Color.white.opacity(0.65))
							.lineLimit(1)
							.minimumScaleFactor(0.75)
					}
					.environment(\.layoutDirection, direction)
				}
				DynamicIslandExpandedRegion(.bottom) {
					IslandTrack(attributes: context.attributes, state: context.state, dot: 26)
						.padding(.horizontal, 10)
						.padding(.top, 6)
						.environment(\.layoutDirection, direction)
				}
			} compactLeading: {
				IslandIcon(attributes: context.attributes, size: 22)
			} compactTrailing: {
				IslandGauge(state: context.state, big: false)
			} minimal: {
				IslandRing(state: context.state)
			}
			.keylineTint(Ink.gilt)
		}
	}
}

// MARK: - على شاشة القفل

private struct IslandBanner: View {
	let attributes: KhatmInstallAttributes
	let state: KhatmInstallAttributes.ContentState

	var body: some View {
		VStack(spacing: 14) {
			HStack(spacing: 12) {
				IslandIcon(attributes: attributes, size: 42)
				VStack(alignment: .leading, spacing: 2) {
					Text(verbatim: attributes.appName)
						.font(.headline)
						.foregroundStyle(.white)
						.lineLimit(1)
					Text(verbatim: state.status)
						.font(.subheadline)
						.foregroundStyle(state.failed ? Color.red : Color.white.opacity(0.65))
						.lineLimit(1)
						.minimumScaleFactor(0.75)
				}
				Spacer(minLength: 8)
				IslandGauge(state: state, big: true)
			}
			IslandTrack(attributes: attributes, state: state, dot: 28)
				.padding(.horizontal, 6)
		}
		.padding(.horizontal, 18)
		.padding(.vertical, 16)
	}
}

// MARK: - القطع

/// أيقونة التطبيق الذي يُثبَّت، أو أول حرف من اسمه إن لم تصل الأيقونة.
private struct IslandIcon: View {
	let attributes: KhatmInstallAttributes
	let size: CGFloat

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
		Group {
			if let data = attributes.icon, let image = UIImage(data: data) {
				Image(uiImage: image)
					.resizable()
					.interpolation(.high)
					.scaledToFill()
			} else {
				ZStack {
					Ink.gilt.opacity(0.22)
					Text(verbatim: String(attributes.appName.prefix(1)))
						.font(.system(size: size * 0.5, weight: .bold, design: .rounded))
						.foregroundStyle(Ink.gilt)
				}
			}
		}
		.frame(width: size, height: size)
		.clipShape(shape)
		.overlay(shape.stroke(Color.white.opacity(0.14), lineWidth: 0.5))
	}
}

/// النسبة، أو علامة الانتهاء.
private struct IslandGauge: View {
	let state: KhatmInstallAttributes.ContentState
	let big: Bool

	var body: some View {
		if state.failed {
			Image(systemName: "exclamationmark.triangle.fill")
				.font(.system(size: big ? 24 : 15, weight: .semibold))
				.foregroundStyle(.red)
		} else if state.stage >= 3 {
			Image(systemName: "checkmark.circle.fill")
				.font(.system(size: big ? 28 : 17, weight: .semibold))
				.foregroundStyle(Ink.good)
		} else {
			Text(verbatim: state.percent)
				.font(.system(size: big ? 22 : 14, weight: .bold, design: .rounded))
				.monospacedDigit()
				.foregroundStyle(big ? Color.white : Ink.gilt)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
				.frame(maxWidth: big ? 84 : 46)
		}
	}
}

/// أصغر شكل: حلقة تمتلئ وفي وسطها رمز المحطة.
private struct IslandRing: View {
	let state: KhatmInstallAttributes.ContentState

	var body: some View {
		let done = state.stage >= 3
		ZStack {
			Circle().stroke(Color.white.opacity(0.2), lineWidth: 2.5)
			Circle()
				.trim(from: 0, to: max(0.02, state.line))
				.stroke(
					state.failed ? Color.red : (done ? Ink.good : Ink.gilt),
					style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
				)
				.rotationEffect(.degrees(-90))
			Image(systemName: Ink.symbols[min(3, max(0, state.stage))])
				.font(.system(size: 9, weight: .heavy))
				.foregroundStyle(done ? Ink.good : Color.white)
		}
		.frame(width: 22, height: 22)
	}
}

/// خط المحطات الأربع.
private struct IslandTrack: View {
	let attributes: KhatmInstallAttributes
	let state: KhatmInstallAttributes.ContentState
	let dot: CGFloat

	var body: some View {
		ZStack(alignment: .top) {
			GeometryReader { geo in
				let width = max(0, geo.size.width - dot)
				ZStack(alignment: .leading) {
					Capsule().fill(Color.white.opacity(0.18))
					Capsule()
						.fill(state.failed ? Color.red : Ink.gilt)
						.frame(width: width * min(1, max(0, state.line)))
				}
				.frame(width: width, height: 3)
				.padding(.horizontal, dot / 2)
				.padding(.top, dot / 2 - 1.5)
			}
			.frame(height: dot)

			HStack(alignment: .top, spacing: 0) {
				ForEach(0..<4, id: \.self) { index in
					_station(index)
					if index < 3 { Spacer(minLength: 0) }
				}
			}
		}
	}

	private func _station(_ index: Int) -> some View {
		let reached = state.line >= Double(index) / 3 - 0.0001
		let isCurrent = index == state.stage
		let failedHere = state.failed && isCurrent
		let label = index < attributes.labels.count ? attributes.labels[index] : ""
		return VStack(spacing: 5) {
			ZStack {
				Circle().fill(Color.black)
				Circle().fill(failedHere ? Color.red : (reached ? Ink.gilt : Color.white.opacity(0.16)))
				Image(systemName: failedHere ? "xmark" : Ink.symbols[index])
					.font(.system(size: dot * 0.42, weight: .bold))
					.foregroundStyle(failedHere ? Color.white : (reached ? Color.black : Color.white.opacity(0.55)))
			}
			.frame(width: dot, height: dot)

			Text(verbatim: label)
				.font(.system(size: 11, weight: isCurrent ? .bold : .regular))
				.foregroundStyle(reached ? Color.white : Color.white.opacity(0.5))
				.lineLimit(1)
				.fixedSize()
		}
		.frame(width: dot)
	}
}
