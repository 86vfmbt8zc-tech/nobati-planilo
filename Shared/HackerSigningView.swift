//
//  HackerSigningView.swift
//  ختم
//
//  شاشة الختم: لوحة اختراق سينمائية.
//  حلقة قيادة تدور وتمتلئ، مجرى حروف عربية خافت خلف الشاشة، سجل مراحل حيّ،
//  شريط مجزّأ، وموجة صدمة وختم عند الانتهاء. النصوص بلغة التطبيق والأرقام بإعداد الهاتف.
//

import SwiftUI
import UIKit

struct HackerSigningView: View {
	let done: Bool

	@State private var _start = Date()
	@State private var _doneAt: Date? = nil
	@State private var _lastStage = -1

	private let _ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

	private let _mint = Color(red: 0.16, green: 1.0, blue: 0.58)
	private let _cyan = Color(red: 0.25, green: 0.86, blue: 1.0)
	private let _bg = Color(red: 0.012, green: 0.024, blue: 0.035)
	/// حروف الخلفية والبصمة: أرقام الهاتف مع حروف لغة الواجهة.
	private let _glyphs: [String] = {
		let letters = KhatmText.isRTL ? "ابتثجحخدذرزسشصضطظعغفقكلمنهوي" : "ABCDEFGHJKLMNPQRSTUVWXYZ"
		return (0...9).map { KhatmDigits.int($0) } + letters.map { String($0) }
	}()
	private let _gap: Double = 0.56

	private let _steps: [String] = [
		KhatmText.get("Opening the package"),
		KhatmText.get("Unpacking the files"),
		KhatmText.get("Reading the certificate and profile"),
		KhatmText.get("Removing the old signature"),
		KhatmText.get("Injecting libraries and settings"),
		KhatmText.get("Signing the executables"),
		KhatmText.get("Computing the fingerprint"),
		KhatmText.get("Sealing and repacking")
	]
	private let _hashStep = 6

	// MARK: Body

	var body: some View {
		TimelineView(.animation) { timeline in
			let t = timeline.date.timeIntervalSince(_start)
			let doneT = _doneAt.map { timeline.date.timeIntervalSince($0) } ?? -1
			let p = _progress(t: t, doneT: doneT)
			let active = _activeStep(t: t, finished: doneT >= 0)

			GeometryReader { geo in
				let d = min(geo.size.width - 96, 270)
				ZStack {
					_bg
					_field(t: t, doneT: doneT)
					_scan(t: t, size: geo.size)
					_vignette(size: geo.size)
					_corners(size: geo.size)

					VStack(spacing: 0) {
						_header(t: t, doneT: doneT)
							.padding(.top, 64)
						Spacer(minLength: 6)
						_ring(t: t, doneT: doneT, p: p, active: active, d: d)
						Spacer(minLength: 6)
						_log(t: t, doneT: doneT, active: active)
						_bar(t: t, p: p, active: active, doneT: doneT)
							.padding(.top, 14)
							.padding(.bottom, 38)
					}
					.padding(.horizontal, 22)

					if doneT >= 0 {
						_mint.opacity(0.30 * max(0, 1 - doneT / 0.4))
							.allowsHitTesting(false)
					}
				}
			}
		}
		.ignoresSafeArea()
		.onChange(of: done) { newValue in
			if newValue && _doneAt == nil {
				_doneAt = Date()
				UINotificationFeedbackGenerator().notificationOccurred(.success)
			}
		}
		.onReceive(_ticker) { _ in
			// نبضة خفيفة مع كل مرحلة جديدة
			let t = Date().timeIntervalSince(_start)
			let stage = _doneAt == nil ? _activeStep(t: t, finished: false) : _steps.count
			if stage != _lastStage {
				_lastStage = stage
				if stage < _steps.count {
					UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
				}
			}
		}
	}

	// MARK: Logic

	private func _activeStep(t: Double, finished: Bool) -> Int {
		if finished { return _steps.count }
		return min(_steps.count - 1, Int(max(0, t) / _gap))
	}

	private func _progress(t: Double, doneT: Double) -> Double {
		let base = min(0.92, 1 - exp(-t / 2.4))
		guard doneT >= 0 else { return base }
		return base + (1 - base) * min(1, doneT / 0.35)
	}

	// MARK: Header

	private func _header(t: Double, doneT: Double) -> some View {
		let finished = doneT >= 0
		let pop = finished ? min(1, doneT / 0.35) : 1
		let glitch = !finished && t.truncatingRemainder(dividingBy: 2.2) < 0.12
		let title = finished ? KhatmText.get("Sealed") : KhatmText.get("Sealing")
		return VStack(spacing: 14) {
			HStack(spacing: 8) {
				Circle()
					.fill(_mint)
					.frame(width: 7, height: 7)
					.opacity(0.45 + 0.55 * abs(sin(t * 3.2)))
					.shadow(color: _mint, radius: 5)
				Text(verbatim: finished ? KhatmText.get("Signing complete") : KhatmText.get("Local signing channel"))
					.font(.system(size: 12, weight: .semibold))
					.foregroundStyle(_mint.opacity(0.95))
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 7)
			.background(Capsule().fill(_mint.opacity(0.10)))
			.overlay(Capsule().stroke(_mint.opacity(0.35), lineWidth: 1))

			ZStack {
				if glitch {
					Text(title).foregroundStyle(Color.red.opacity(0.7)).offset(x: -3, y: 1)
					Text(title).foregroundStyle(_cyan.opacity(0.7)).offset(x: 3, y: -1)
				}
				Text(title).foregroundStyle(.white)
			}
			.font(.system(size: 38, weight: .heavy))
			.shadow(color: _mint.opacity(finished ? 0.7 : 0.25), radius: finished ? 18 : 8)
			.scaleEffect(finished ? 1.35 - 0.35 * pop : 1)
		}
	}

	// MARK: Ring

	private func _ring(t: Double, doneT: Double, p: Double, active: Int, d: CGFloat) -> some View {
		let finished = doneT >= 0
		let trackD = d - 76
		let angle = p * 2 * Double.pi - Double.pi / 2
		let rr = trackD / 2
		let label = finished ? KhatmText.get("Complete") : _steps[min(active, _steps.count - 1)]
		return ZStack {
			Circle()
				.fill(RadialGradient(colors: [_mint.opacity(finished ? 0.32 : 0.14), .clear], center: .center, startRadius: 0, endRadius: d * 0.75))
				.frame(width: d * 1.6, height: d * 1.6)

			Canvas { ctx, size in
				let c = CGPoint(x: size.width / 2, y: size.height / 2)
				let r = min(size.width, size.height) / 2
				let spin = t * (finished ? 0.9 : 0.22)
				for i in 0..<90 {
					let a = Double(i) / 90 * 2 * Double.pi + spin
					let major = i % 5 == 0
					let r1 = r - (major ? 12 : 7)
					var path = Path()
					path.move(to: CGPoint(x: c.x + CGFloat(cos(a)) * r1, y: c.y + CGFloat(sin(a)) * r1))
					path.addLine(to: CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r))
					ctx.stroke(path, with: .color(.white.opacity(major ? 0.5 : 0.18)), lineWidth: major ? 1.6 : 1)
				}
				for k in 0..<3 {
					let s = -t * (0.5 + Double(k) * 0.25) + Double(k) * 2.1
					var arc = Path()
					arc.addArc(
						center: c,
						radius: r - 26 - CGFloat(k) * 9,
						startAngle: .radians(s),
						endAngle: .radians(s + 1.25 - Double(k) * 0.25),
						clockwise: false
					)
					let style = StrokeStyle(lineWidth: 2, lineCap: .round, dash: k == 1 ? [2, 5] : [])
					ctx.stroke(arc, with: .color(_cyan.opacity(0.6 - Double(k) * 0.14)), style: style)
				}
			}
			.frame(width: d, height: d)

			Circle()
				.stroke(Color.white.opacity(0.08), lineWidth: 9)
				.frame(width: trackD, height: trackD)

			Circle()
				.trim(from: 0, to: max(0.004, p))
				.stroke(
					AngularGradient(
						gradient: Gradient(stops: [
							.init(color: _cyan.opacity(0.35), location: 0),
							.init(color: _mint, location: 1)
						]),
						center: .center
					),
					style: StrokeStyle(lineWidth: 9, lineCap: .round)
				)
				.rotationEffect(.degrees(-90))
				.frame(width: trackD, height: trackD)
				.shadow(color: _mint.opacity(0.9), radius: 10)

			Circle()
				.fill(Color.white)
				.frame(width: 13, height: 13)
				.shadow(color: _mint, radius: 9)
				.offset(x: CGFloat(cos(angle)) * rr, y: CGFloat(sin(angle)) * rr)
				.opacity(finished ? 0 : 1)

			VStack(spacing: 4) {
				if finished {
					Image(systemName: "checkmark")
						.font(.system(size: 66, weight: .black))
						.foregroundStyle(_mint)
						.shadow(color: _mint.opacity(0.9), radius: 16)
						.scaleEffect(0.5 + 0.5 * min(1, doneT / 0.3))
				} else {
					Text(verbatim: KhatmDigits.percent(p))
						.font(.system(size: 54, weight: .heavy, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.6)
						.frame(maxWidth: trackD - 36)
				}
				Text(label)
					.font(.system(size: 13, weight: .medium))
					.foregroundStyle(_mint.opacity(0.9))
					.lineLimit(1)
					.minimumScaleFactor(0.7)
					.frame(maxWidth: trackD - 20)
			}

			if finished {
				ForEach(0..<2, id: \.self) { i in
					let s = max(0, doneT - Double(i) * 0.2)
					let k = min(1, s / 1.0)
					Circle()
						.stroke(_mint.opacity((1 - k) * 0.85), lineWidth: 2 + CGFloat(1 - k) * 7)
						.frame(width: d * CGFloat(0.8 + k * 1.7), height: d * CGFloat(0.8 + k * 1.7))
				}
			}
		}
		.frame(width: d, height: d)
	}

	// MARK: Log

	private func _log(t: Double, doneT: Double, active: Int) -> some View {
		let finished = doneT >= 0
		let lastIdx = min(active, _steps.count - 1)
		let first = max(0, lastIdx - 4)
		return VStack(spacing: 10) {
			ForEach(first...lastIdx, id: \.self) { i in
				_row(i, t: t, finished: finished, active: active)
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 16)
		.frame(maxWidth: .infinity, minHeight: 206, alignment: .top)
		.background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white.opacity(0.045)))
		.overlay(
			RoundedRectangle(cornerRadius: 22, style: .continuous)
				.stroke(LinearGradient(colors: [_mint.opacity(0.45), .white.opacity(0.06), _cyan.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
		)
	}

	private func _row(_ i: Int, t: Double, finished: Bool, active: Int) -> some View {
		let isDone = finished || i < active
		let local = t - Double(i) * _gap
		let appear = min(1, max(0, local * 6))
		let blink = Int(max(0, t) * 5) % 2 == 0
		return HStack(spacing: 10) {
			Group {
				if isDone {
					Image(systemName: "checkmark.circle.fill").foregroundStyle(_mint)
				} else {
					Image(systemName: KhatmText.isRTL ? "chevron.left.2" : "chevron.right.2").foregroundStyle(_cyan).opacity(blink ? 1 : 0.35)
				}
			}
			.font(.system(size: 16, weight: .bold))
			.frame(width: 22)

			Text(_steps[i])
				.font(.system(size: 15, weight: isDone ? .regular : .semibold))
				.foregroundStyle(isDone ? Color.white.opacity(0.6) : Color.white)
				.lineLimit(1)
				.minimumScaleFactor(0.75)

			Spacer(minLength: 6)

			if i == _hashStep && (isDone || local > 0.15) {
				Text(_hash(i, t: t, settled: isDone))
					.font(.system(size: 14, weight: .semibold, design: .monospaced))
					.foregroundStyle(_cyan)
					.environment(\.layoutDirection, .leftToRight)
			} else if isDone {
				Text(verbatim: KhatmDigits.seconds(Double(1 + Int(_h(i, 7) * 8)) / 10))
					.font(.system(size: 12, weight: .medium, design: .monospaced))
					.foregroundStyle(_cyan.opacity(0.75))
			}
		}
		.opacity(appear)
		.offset(y: CGFloat((1 - appear) * 8))
	}

	private func _hash(_ i: Int, t: Double, settled: Bool) -> String {
		let step = settled ? 999 : Int(t * 14)
		var out = ""
		for k in 0..<8 {
			let g = Int(_h(i, k, step) * Double(_glyphs.count)) % _glyphs.count
			out += _glyphs[g]
		}
		return out
	}

	// MARK: Bar

	private func _bar(t: Double, p: Double, active: Int, doneT: Double) -> some View {
		let segs = 28
		let finished = doneT >= 0
		let stageNo = finished ? _steps.count : min(_steps.count, active + 1)
		let secs = Int(max(0, t))
		return VStack(spacing: 10) {
			HStack(spacing: 4) {
				ForEach(0..<segs, id: \.self) { i in
					let f = Double(i) / Double(segs)
					let lit = p > f
					let head = lit && p <= f + 1.0 / Double(segs)
					RoundedRectangle(cornerRadius: 2.5, style: .continuous)
						.fill(lit ? (head ? Color.white : _mint) : Color.white.opacity(0.10))
						.frame(height: 9)
						.shadow(color: lit ? _mint.opacity(0.8) : .clear, radius: head ? 8 : 3)
				}
			}
			HStack(spacing: 5) {
				Text(verbatim: KhatmText.get("Step %@ of %@", KhatmDigits.int(stageNo), KhatmDigits.int(_steps.count)))
				Spacer()
				Image(systemName: "timer")
				Text(verbatim: KhatmDigits.clock(secs))
			}
			.font(.system(size: 12, weight: .medium, design: .monospaced))
			.foregroundStyle(Color.white.opacity(0.55))
		}
	}

	// MARK: Background

	private func _field(t: Double, doneT: Double) -> some View {
		let calm = doneT >= 0 ? max(0.0, 1 - doneT / 0.9) : 1.0
		return Canvas { ctx, size in
			let cell: CGFloat = 26
			let cols = Int(size.width / cell) + 1
			let rows = Int(size.height / cell) + 1
			for c in 0..<cols {
				for r in 0..<rows {
					let rect = CGRect(x: CGFloat(c) * cell - 1, y: CGFloat(r) * cell - 1, width: 2, height: 2)
					ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.05 * calm)))
				}
			}
			for c in 0..<cols {
				if _h(c, 11) < 0.55 { continue }
				let speed = 20 + 55 * _h(c, 12)
				let len = 8 + Int(_h(c, 13) * 10)
				let span = Double(size.height) + Double(len) * Double(cell)
				let head = CGFloat((t * speed + _h(c, 14) * 900).truncatingRemainder(dividingBy: span))
				for k in 0..<len {
					let y = head - CGFloat(k) * cell
					if y < 0 || y > size.height { continue }
					let gi = Int(_h(c, k, Int(t * 2.5)) * Double(_glyphs.count)) % _glyphs.count
					ctx.opacity = calm * (k == 0 ? 0.55 : 0.30 * (1 - Double(k) / Double(len)))
					if let s = ctx.resolveSymbol(id: gi) {
						ctx.draw(s, at: CGPoint(x: CGFloat(c) * cell + cell / 2, y: y))
					}
				}
			}
		} symbols: {
			ForEach(0..<_glyphs.count, id: \.self) { i in
				Text(_glyphs[i])
					.font(.system(size: 14, weight: .medium, design: .monospaced))
					.foregroundStyle(_mint)
					.tag(i)
			}
		}
	}

	private func _scan(t: Double, size: CGSize) -> some View {
		let y = CGFloat((t * 0.28).truncatingRemainder(dividingBy: 1.0)) * size.height
		return LinearGradient(colors: [.clear, _mint.opacity(0.16), .clear], startPoint: .top, endPoint: .bottom)
			.frame(width: size.width, height: 130)
			.position(x: size.width / 2, y: y)
			.allowsHitTesting(false)
	}

	private func _vignette(size: CGSize) -> some View {
		RadialGradient(
			colors: [.clear, Color.black.opacity(0.78)],
			center: .center,
			startRadius: min(size.width, size.height) * 0.32,
			endRadius: max(size.width, size.height) * 0.72
		)
		.allowsHitTesting(false)
	}

	// أقواس زوايا الإطار مثل شاشات الأهداف
	private func _corners(size: CGSize) -> some View {
		Canvas { ctx, s in
			let inset: CGFloat = 18
			let arm: CGFloat = 26
			let top: CGFloat = 54
			let bottom: CGFloat = 26
			let rect = CGRect(x: inset, y: top, width: s.width - inset * 2, height: s.height - top - bottom)
			var path = Path()
			path.move(to: CGPoint(x: rect.minX, y: rect.minY + arm))
			path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
			path.addLine(to: CGPoint(x: rect.minX + arm, y: rect.minY))
			path.move(to: CGPoint(x: rect.maxX - arm, y: rect.minY))
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + arm))
			path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - arm))
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
			path.addLine(to: CGPoint(x: rect.maxX - arm, y: rect.maxY))
			path.move(to: CGPoint(x: rect.minX + arm, y: rect.maxY))
			path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
			path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - arm))
			ctx.stroke(path, with: .color(_mint.opacity(0.5)), style: StrokeStyle(lineWidth: 2, lineCap: .square, lineJoin: .miter))
		}
		.frame(width: size.width, height: size.height)
		.allowsHitTesting(false)
	}

	// MARK: Helpers

	private func _h(_ a: Int, _ b: Int = 0, _ c: Int = 0) -> Double {
		var x = UInt32(truncatingIfNeeded: a &* 374761393 &+ b &* 668265263 &+ c &* 2147483647)
		x = (x ^ (x >> 13)) &* 1274126177
		x ^= x >> 16
		return Double(x % 10000) / 10000
	}
}
