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
	var distortion: Float = 2
	var dispersion: Float = 1.95
	var shine: Float = 2
	var pad: Float = 0
}

/// يسجل وقت آخر لمسة فقط (ما يعطّل أي شي): نستعمله باش نعرفو إلا التبديل جاي من ضغطة حقيقية
private final class TouchStamp: UIGestureRecognizer {
	var onTouch: (() -> Void)?
	override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { onTouch?() }
	override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { onTouch?(); state = .failed }
	override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
	override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
	override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

func liquidLog(_ text: String) {
	NSLog("LIQUID %@", text)
	guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
	let url = dir.appendingPathComponent("liquid.log")
	let line = String(format: "%.2f ", CACurrentMediaTime()) + text + "\n"
	if let h = try? FileHandle(forWritingTo: url) {
		h.seekToEndOfFile()
		h.write(line.data(using: .utf8) ?? Data())
		try? h.close()
	} else {
		try? line.write(to: url, atomically: true, encoding: .utf8)
	}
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
	private let duration: Double = 1.35

	// MARK: - التركيب

	func install() {
		liquidLog("install")
		if observation != nil, tabController != nil { return }
		guard setupMetal() else {
			liquidLog("setupMetal FAILED device=\(String(describing: device))")
			return
		}
		liquidLog("setupMetal ok")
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
			liquidLog("tab controller NOT FOUND")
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
		liquidLog("attach tbc=\(type(of: tbc)) vcs=\(tbc.viewControllers?.count ?? -1)")
		tabController = tbc
		// نراقب تبديل التبويب نفسه فقط (بدون أي مراقبة للمس)
		observation = tbc.observe(\.selectedViewController, options: [.prior]) { [weak self] _, change in
			if change.isPrior { self?.willSwitch() } else { self?.didSwitch() }
		}
	}

	private var inCallback = false
	private var stamp: TouchStamp?
	private var lastTouch: CFTimeInterval = 0
	private var token = 0

	func gestureRecognizer(_ g: UIGestureRecognizer,
						   shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

	private func willSwitch() {
		liquidLog("willSwitch armed=\(armed) running=\(running) cb=\(inCallback)")
		// نصور الصفحة الحالية قبل التبديل. نتجاهل النداءات المتكررة والمتداخلة
		liquidLog("reduceMotion=\(UIAccessibility.isReduceMotionEnabled)")
		guard !inCallback, !armed, !running else { return }
		if let c = cached, CACurrentMediaTime() - c.time < 0.15, c.vc === tabController?.selectedViewController { return }
		inCallback = true
		defer { inCallback = false }
		capture()
	}

	private func didSwitch() {
		liquidLog("didSwitch cached=\(cached != nil) same=\(cached?.vc === tabController?.selectedViewController)")
		guard !inCallback, !armed, !running, let tbc = tabController,
			  let c = cached, c.vc !== tbc.selectedViewController,
			  CACurrentMediaTime() - c.time < 2 else { return }
		arm(c)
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
		liquidLog("arm")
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
		m.isOpaque = true
		m.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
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
		token += 1
		let mine = token
		// صمام أمان: مهما صار، الطبقة تتشال بعد ثانيتين
		DispatchQueue.main.asyncAfter(deadline: .now() + duration + 1.5) { [weak self] in
			guard let self = self, self.token == mine, self.container != nil else { return }
			self.cancel()
		}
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
		liquidLog("start")
		guard let tbc = tabController, let vc = tbc.selectedViewController,
			  let box = container, let m = mtk,
			  let imgB = snapshot(vc.view, afterUpdates: true),
			  let a = texture(c.image), let b = texture(imgB) else {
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

		let scale = min(m.contentScaleFactor, 2)
		m.drawableSize = CGSize(width: box.bounds.width * scale, height: box.bounds.height * scale)

		armed = false
		running = true
		startTime = 0
		lastTime = 0
		lastPos = 0

		let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
		l.preferredFramesPerSecond = 60
		l.add(to: .main, forMode: .common)
		link = l
		render()
		if let iv = box.subviews.first(where: { $0 is UIImageView }) { iv.removeFromSuperview() }
	}

	@objc private func tick(_ link: CADisplayLink) {
		let now = CACurrentMediaTime()
		if startTime == 0 { startTime = now; lastTime = now }
		if now - startTime > duration + 0.5 { finish(); return }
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
		liquidLog("finish")
		link?.invalidate()
		link = nil
		UIView.animate(withDuration: 0.12, delay: 0, options: [.curveEaseOut]) { [weak self] in
			self?.container?.alpha = 0
		} completion: { [weak self] _ in
			self?.cancel()
		}
	}

	private func cancel() {
		liquidLog("cancel")
		token += 1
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

	private let inflight = DispatchSemaphore(value: 2)

	private func render() {
		// ما نرسم إلا لو الـGPU فاضي: نتفادى توقف الواجهة لو الرسم تأخر
		guard inflight.wait(timeout: .now()) == .success else { return }
		var submitted = false
		defer { if !submitted { inflight.signal() } }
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
		cb.addCompletedHandler { [inflight] _ in inflight.signal() }
		cb.present(drawable)
		cb.commit()
		submitted = true
	}

	private func snapshot(_ v: UIView, afterUpdates: Bool) -> UIImage? {
		guard v.bounds.width > 0, v.bounds.height > 0 else { return nil }
		let f = UIGraphicsImageRendererFormat.default()
		f.opaque = true
		f.scale = min(UIScreen.main.scale, 2)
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
