import UIKit
import MetalKit
import UIKit.UIGestureRecognizerSubclass

// انتقال سائل بين التبويبات (منقول من LiquidDrag).
// الفكرة: لما تقرص على التبويب نصور الصفحة القديمة والجديدة،
// ونرسم بينهم الشيدر (LiquidTransition.metal) فوق المحتوى وتحت شريط التبويبات.
// ما يحتاج أي تغيير في صفحات SwiftUI: يشتغل من مستوى UITabBarController.

private struct LiquidUniforms {
	var progress: Float = 0
	var velocity: Float = 0
	var pointerY: Float = 0.5
	var flip: Float = 0
	var distortion: Float = 1
	var dispersion: Float = 1
	var shine: Float = 1
	var pad: Float = 0
}

/// يراقب اللمس بدون ما يعطّل أي شي (ما يعترف بحركة أبدا)
private final class TouchWatcher: UIGestureRecognizer {
	var onBegan: ((CGPoint) -> Void)?
	var onEnded: ((CGPoint) -> Void)?
	var onCancelled: (() -> Void)?

	override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
		if let t = touches.first, let v = view { onBegan?(t.location(in: v)) }
	}

	override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
		if let t = touches.first, let v = view { onEnded?(t.location(in: v)) }
		state = .failed
	}

	override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
		onCancelled?()
		state = .failed
	}

	override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
	override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

final class LiquidTransition: NSObject, UIGestureRecognizerDelegate {
	static let shared = LiquidTransition()

	private struct Cached {
		let image: UIImage
		let vc: UIViewController
		let index: Int
		let time: CFTimeInterval
	}

	// Metal
	private let device = MTLCreateSystemDefaultDevice()
	private var queue: MTLCommandQueue?
	private var pipeline: MTLRenderPipelineState?
	private var sampler: MTLSamplerState?
	private var loader: MTKTextureLoader?

	// الربط مع شريط التبويبات
	private weak var tabController: UITabBarController?
	private var watcher: TouchWatcher?
	private var observation: NSKeyValueObservation?
	private var tries = 0
	private var cached: Cached?

	// حالة الانتقال
	private var container: UIView?
	private var mtk: MTKView?
	private var texA: MTLTexture?
	private var texB: MTLTexture?
	private var link: CADisplayLink?
	private var uniforms = LiquidUniforms()
	private var startTime: CFTimeInterval = 0
	private var lastTime: CFTimeInterval = 0
	private var lastPos: Float = 0
	private var armed = false
	private var running = false
	private let duration: Double = 0.85

	// MARK: - التركيب

	func install() {
		if let w = watcher, w.view != nil, tabController != nil { return }
		guard setupMetal() else {
			status("السائل: الشيدر ما اشتغلش")
			return
		}
		tries = 0
		findAndAttach()
	}

	private func setupMetal() -> Bool {
		if pipeline != nil { return true }
		guard let device = device,
			  let q = device.makeCommandQueue(),
			  let lib = device.makeDefaultLibrary(),
			  let vf = lib.makeFunction(name: "liquidVertex"),
			  let ff = lib.makeFunction(name: "liquidFragment") else { return false }
		let d = MTLRenderPipelineDescriptor()
		d.vertexFunction = vf
		d.fragmentFunction = ff
		d.colorAttachments[0].pixelFormat = .bgra8Unorm
		guard let p = try? device.makeRenderPipelineState(descriptor: d) else { return false }
		let sd = MTLSamplerDescriptor()
		sd.minFilter = .linear
		sd.magFilter = .linear
		sd.sAddressMode = .clampToEdge
		sd.tAddressMode = .clampToEdge
		guard let s = device.makeSamplerState(descriptor: sd) else { return false }
		queue = q
		pipeline = p
		sampler = s
		loader = MTKTextureLoader(device: device)
		return true
	}

	private func findAndAttach() {
		if let tbc = Self.findTabController() {
			attach(to: tbc)
		} else if tries < 40 {
			tries += 1
			DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
				self?.findAndAttach()
			}
		} else {
			status("السائل: ما لقيت شريط التبويبات")
		}
	}

	private static func findTabController() -> UITabBarController? {
		for scene in UIApplication.shared.connectedScenes {
			guard let ws = scene as? UIWindowScene else { continue }
			for w in ws.windows {
				if let t = search(w) { return t }
			}
		}
		return nil
	}

	private static func search(_ v: UIView) -> UITabBarController? {
		if let t = v.next as? UITabBarController, t.view === v { return t }
		for s in v.subviews {
			if let t = search(s) { return t }
		}
		return nil
	}

	private func attach(to tbc: UITabBarController) {
		watcher?.view?.removeGestureRecognizer(watcher!)
		tabController = tbc
		let w = TouchWatcher(target: nil, action: nil)
		w.cancelsTouchesInView = false
		w.delaysTouchesBegan = false
		w.delaysTouchesEnded = false
		w.delegate = self
		w.onBegan = { [weak self] p in self?.touchBegan(p) }
		w.onEnded = { [weak self] p in self?.touchEnded(p) }
		w.onCancelled = { [weak self] in self?.touchCancelled() }
		tbc.view.addGestureRecognizer(w)
		watcher = w

		// المحرك الأساسي: نراقب تبديل التبويب نفسه (ما نعتمدوش على اللمس)
		observation = tbc.observe(\.selectedViewController, options: [.prior]) { [weak self] _, change in
			guard let self = self else { return }
			if change.isPrior {
				self.willSwitch()
			} else {
				self.didSwitch()
			}
		}
		status("السائل: جاهز")
	}

	private func willSwitch() {
		guard !UIAccessibility.isReduceMotionEnabled else { return }
		if armed || running { cancel() }
		capture()
	}

	private func didSwitch() {
		guard !armed, !running, let tbc = tabController,
			  let c = cached, c.vc !== tbc.selectedViewController,
			  CACurrentMediaTime() - c.time < 4 else { return }
		arm(c)
	}

	// شريط صغير بالعربي يبين الحالة ثانيتين
	private func status(_ text: String) {
		DispatchQueue.main.async {
			guard let win = UIApplication.shared.connectedScenes
				.compactMap({ ($0 as? UIWindowScene)?.windows.first(where: { $0.isKeyWindow }) }).first else { return }
			let l = UILabel()
			l.text = "  " + text + "  "
			l.font = .systemFont(ofSize: 13, weight: .semibold)
			l.textColor = .white
			l.backgroundColor = UIColor.black.withAlphaComponent(0.75)
			l.layer.cornerRadius = 12
			l.clipsToBounds = true
			l.sizeToFit()
			l.frame.size.height = 26
			l.center = CGPoint(x: win.bounds.midX, y: win.safeAreaInsets.top + 40)
			win.addSubview(l)
			UIView.animate(withDuration: 0.4, delay: 2.4, options: []) { l.alpha = 0 } completion: { _ in l.removeFromSuperview() }
		}
	}

	func gestureRecognizer(_ g: UIGestureRecognizer,
						   shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

	// MARK: - اللمس

	private func inZone(_ p: CGPoint) -> Bool {
		guard let v = tabController?.view else { return false }
		return p.y > v.bounds.height - 150
	}

	private func touchBegan(_ p: CGPoint) {
		guard inZone(p), !UIAccessibility.isReduceMotionEnabled else { return }
		if armed || running { cancel() }
		capture()
	}

	private func touchEnded(_ p: CGPoint) {
		guard inZone(p), !armed, !running,
			  let c = cached, CACurrentMediaTime() - c.time < 4 else { return }
		arm(c)
	}

	private func touchCancelled() {
		if armed && !running { cancel() }
		cached = nil
	}

	// نصور الصفحة الحالية لما يبدأ اللمس (قبل ما يبدل التبويب)
	private func capture() {
		guard let tbc = tabController, let vc = tbc.selectedViewController,
			  vc.isViewLoaded, vc.view.window != nil,
			  let img = snapshot(vc.view, afterUpdates: false) else {
			cached = nil
			return
		}
		cached = Cached(image: img, vc: vc, index: tbc.selectedIndex, time: CACurrentMediaTime())
	}

	// MARK: - تجهيز الطبقة

	// نحط صورة الصفحة القديمة فوق المحتوى فورا، حتى ما تظهر الجديدة قبل الانتقال
	private func arm(_ c: Cached) {
		guard let tbc = tabController, let device = device else { return }
		let host: UIView = tbc.view
		let frame: CGRect
		if let sv = c.vc.view.superview {
			frame = host.convert(c.vc.view.frame, from: sv)
		} else {
			frame = host.bounds
		}
		let box = UIView(frame: frame)
		box.isUserInteractionEnabled = false
		let iv = UIImageView(image: c.image)
		iv.frame = box.bounds
		box.addSubview(iv)

		let m = MTKView(frame: box.bounds, device: device)
		m.isOpaque = false
		m.backgroundColor = .clear
		m.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
		m.colorPixelFormat = .bgra8Unorm
		m.framebufferOnly = true
		m.isPaused = true
		m.enableSetNeedsDisplay = false
		m.isUserInteractionEnabled = false
		box.addSubview(m)

		host.addSubview(box)
		if tbc.tabBar.superview === host { host.bringSubviewToFront(tbc.tabBar) }

		container = box
		mtk = m
		armed = true
		poll(from: c, attempt: 0)
	}

	// ننتظر لين التبويب يتبدل فعلا، وبعدها نبدأ
	private func poll(from c: Cached, attempt: Int) {
		DispatchQueue.main.asyncAfter(deadline: .now() + (attempt == 0 ? 0.05 : 0.04)) { [weak self] in
			guard let self = self, self.armed, let tbc = self.tabController else { return }
			if tbc.selectedViewController !== c.vc {
				self.start(from: c)
			} else if attempt < 4 {
				self.poll(from: c, attempt: attempt + 1)
			} else {
				self.cancel()
			}
		}
	}

	private func start(from c: Cached) {
		guard let tbc = tabController, let vc = tbc.selectedViewController,
			  let box = container, let m = mtk,
			  let imgB = snapshot(vc.view, afterUpdates: true),
			  let a = texture(c.image), let b = texture(imgB) else {
			status("السائل: فشل التصوير")
			cancel()
			return
		}
		texA = a
		texB = b

		// الاتجاه: الصفحة تجي من نفس جهة التبويب الجديد
		let rtl = UIView.userInterfaceLayoutDirection(for: tbc.view.semanticContentAttribute) == .rightToLeft
		let newIdx = tbc.selectedIndex
		var fromLeft = false
		if newIdx != NSNotFound, c.index != NSNotFound, newIdx != c.index {
			fromLeft = rtl ? (newIdx > c.index) : (newIdx < c.index)
		}
		uniforms = LiquidUniforms()
		uniforms.flip = fromLeft ? 1 : 0

		let scale = m.contentScaleFactor
		m.drawableSize = CGSize(width: box.bounds.width * scale, height: box.bounds.height * scale)

		armed = false
		running = true
		startTime = CACurrentMediaTime()
		lastTime = startTime
		lastPos = 0

		let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
		l.add(to: .main, forMode: .common)
		link = l
		render()
	}

	@objc private func tick(_ link: CADisplayLink) {
		let now = CACurrentMediaTime()
		let dt = Float(min(max(now - lastTime, 0.001), 0.05))
		lastTime = now
		let t = Float(min(max((now - startTime) / duration, 0), 1))
		let pos = t * t * (3 - 2 * t)
		let inst = (pos - lastPos) / dt
		uniforms.velocity += (inst - uniforms.velocity) * (1 - expf(-dt / 0.035))
		lastPos = pos
		uniforms.progress = pos
		render()
		if t >= 1 { finish() }
	}

	private func finish() {
		link?.invalidate()
		link = nil
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in
			self?.cancel()
		}
	}

	private func cancel() {
		link?.invalidate()
		link = nil
		container?.removeFromSuperview()
		container = nil
		mtk = nil
		texA = nil
		texB = nil
		armed = false
		running = false
		cached = nil
	}

	// MARK: - الرسم

	private func render() {
		guard let m = mtk, let drawable = m.currentDrawable,
			  let rpd = m.currentRenderPassDescriptor,
			  let cb = queue?.makeCommandBuffer(),
			  let enc = cb.makeRenderCommandEncoder(descriptor: rpd),
			  let pso = pipeline, let a = texA, let b = texB else { return }
		enc.setRenderPipelineState(pso)
		enc.setFragmentTexture(a, index: 0)
		enc.setFragmentTexture(b, index: 1)
		enc.setFragmentSamplerState(sampler, index: 0)
		var u = uniforms
		enc.setFragmentBytes(&u, length: MemoryLayout<LiquidUniforms>.stride, index: 0)
		enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
		enc.endEncoding()
		cb.present(drawable)
		cb.commit()
	}

	private func snapshot(_ v: UIView, afterUpdates: Bool) -> UIImage? {
		guard v.bounds.width > 0, v.bounds.height > 0 else { return nil }
		let f = UIGraphicsImageRendererFormat.default()
		f.opaque = true
		f.preferredRange = .standard
		return UIGraphicsImageRenderer(size: v.bounds.size, format: f).image { _ in
			v.drawHierarchy(in: v.bounds, afterScreenUpdates: afterUpdates)
		}
	}

	private func texture(_ image: UIImage) -> MTLTexture? {
		guard let cg = image.cgImage, let loader = loader else { return nil }
		let options: [MTKTextureLoader.Option: Any] = [
			.SRGB: false,
			.origin: MTKTextureLoader.Origin.topLeft
		]
		return try? loader.newTexture(cgImage: cg, options: options)
	}
}
