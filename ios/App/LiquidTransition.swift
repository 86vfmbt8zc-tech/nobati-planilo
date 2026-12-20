import UIKit
import Metal
import MetalKit
import QuartzCore
import UIKit.UIGestureRecognizerSubclass

// انتقال سائل بين التبويبات (منقول من LiquidDrag).
// نصور الصفحة القديمة والجديدة، ونرسم بينهم الشيدر (LiquidTransition.metal)
// فوق المحتوى وتحت شريط التبويبات. يشتغل من مستوى UITabBarController،
// وما يحتاج أي تغيير في صفحات SwiftUI.
//
// الرسم: طبقة CAMetalLayer خاصة بينا، وكل إطار ياخذ drawable جديد (nextDrawable).
// قبل كنا نستعمل MTKView.currentDrawable خارج دورة الرسم متاعو، فكان يرجع نفس
// الـdrawable كل مرة والشاشة الحقيقية ما تتحدثش (تبان مليحة في تسجيل الشاشة فقط).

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

/// طبقة الرسم: UIView وراها CAMetalLayer
private final class LiquidLayerView: UIView {
	override class var layerClass: AnyClass { CAMetalLayer.self }
	var metal: CAMetalLayer { layer as! CAMetalLayer }
}

/// يراقب اللمس فقط، بدون ما يعطّل أي حركة أخرى (ما يعترف بأي حركة أبدا)
private final class TouchWatcher: UIGestureRecognizer {
	var onBegan: ((UITouch) -> Void)?
	var onEnded: ((UITouch) -> Void)?

	override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
		if let t = touches.first { onBegan?(t) }
	}

	override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
		if let t = touches.first { onEnded?(t) }
		state = .failed
	}

	override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
		if let t = touches.first { onEnded?(t) }
		state = .failed
	}

	override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
	override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

func liquidLog(_ text: String) {
	NSLog("LIQUID %@", text)
	guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
	let url = dir.appendingPathComponent("liquid.log")
	if let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int, size > 300_000 {
		try? FileManager.default.removeItem(at: url)
	}
	let line = String(format: "%.3f ", CACurrentMediaTime()) + text + "\n"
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
		let frame: CGRect // مكان الصفحة داخل tbc.view
		let time: CFTimeInterval
	}

	private enum Phase { case idle, armed, running }

	// Metal
	private let device = MTLCreateSystemDefaultDevice()
	private var queue: MTLCommandQueue?
	private var pipeline: MTLRenderPipelineState?
	private var sampler: MTLSamplerState?
	private var loader: MTKTextureLoader?
	private let inflight = DispatchSemaphore(value: 2)

	// الربط مع شريط التبويبات
	private weak var tabController: UITabBarController?
	private var observations: [NSKeyValueObservation] = []
	private var watcher: TouchWatcher?
	private var tries = 0
	private var listening = false
	private var cached: Cached?
	private var inCallback = false
	private var touchInBar = false
	private var watchToken = 0

	// حالة الانتقال
	private var phase = Phase.idle
	private var container: UIView?
	private var metalView: LiquidLayerView?
	private var texA: MTLTexture?
	private var texB: MTLTexture?
	private var imageB: UIImage?
	private var link: CADisplayLink?
	private var uniforms = LiquidUniforms()
	private var startTime: CFTimeInterval = 0
	private var lastTime: CFTimeInterval = 0
	private var lastPos: Float = 0
	private var token = 0
	private var dogToken = 0
	private let duration: Double = 1.05

	// إحصاء لكل انتقال (للسجل)
	private var frames = 0
	private var skipped = 0
	private var noDrawable = 0
	private var changes = 0
	private var lastDrawable: ObjectIdentifier?

	// MARK: - التركيب

	func install() {
		let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
		liquidLog("install build=\(build) ios=\(UIDevice.current.systemVersion) reduceMotion=\(UIAccessibility.isReduceMotionEnabled) lab=\(ProcessInfo.processInfo.arguments.contains("-liquidLab"))")
		if !listening {
			listening = true
			// لو تبدّل شريط التبويبات (رجوع من الخلفية مثلا) نعاود نربط
			NotificationCenter.default.addObserver(self, selector: #selector(reinstall),
												   name: UIApplication.didBecomeActiveNotification, object: nil)
		}
		if tabController?.view.window != nil, !observations.isEmpty { return }
		guard setupMetal() else {
			liquidLog("setupMetal FAILED device=\(String(describing: device))")
			return
		}
		tries = 0
		findAndAttach()
	}

	@objc private func reinstall() {
		if tabController?.view.window != nil, !observations.isEmpty { return }
		install()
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
		do {
			pipeline = try device.makeRenderPipelineState(descriptor: d)
		} catch {
			liquidLog("pipeline error \(error)")
			return false
		}
		let sd = MTLSamplerDescriptor()
		sd.minFilter = .linear
		sd.magFilter = .linear
		sd.sAddressMode = .clampToEdge
		sd.tAddressMode = .clampToEdge
		guard let s = device.makeSamplerState(descriptor: sd) else { return false }
		queue = q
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
		observations.forEach { $0.invalidate() }
		observations = []
		tabController = tbc

		// 1) نراقب تبديل التبويب نفسه
		observations.append(tbc.observe(\.selectedViewController, options: [.prior]) { [weak self] _, change in
			self?.kvo("vc", prior: change.isPrior)
		})
		if #available(iOS 18.0, *) {
			observations.append(tbc.observe(\.selectedTab, options: [.prior]) { [weak self] _, change in
				self?.kvo("tab", prior: change.isPrior)
			})
		}

		// 2) نراقب اللمس على شريط التبويبات (من مستوى النافذة)، كاحتياط لو المراقبة الأولى ما تنطقش
		if let old = watcher { old.view?.removeGestureRecognizer(old) }
		if let win = tbc.view.window {
			let w = TouchWatcher(target: nil, action: nil)
			w.cancelsTouchesInView = false
			w.delaysTouchesBegan = false
			w.delaysTouchesEnded = false
			w.delegate = self
			w.onBegan = { [weak self] t in self?.touchBegan(t) }
			w.onEnded = { [weak self] t in self?.touchEnded(t) }
			win.addGestureRecognizer(w)
			watcher = w
		}

		let host: UIView = tbc.view
		let subs = host.subviews.map { String(describing: type(of: $0)) }.joined(separator: ",")
		let wins = (tbc.view.window?.windowScene?.windows ?? []).map { String(describing: type(of: $0)) }.joined(separator: ",")
		liquidLog("attach tbc=\(type(of: tbc)) vcs=\(tbc.viewControllers?.count ?? -1) host=[\(subs)] bar=\(Self.chain(tbc.tabBar, upTo: host)) barInHost=\(tbc.tabBar.isDescendant(of: host)) windows=[\(wins)]")
		#if DEBUG
		DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.probeMTKView(step: 0, view: nil) }
		#endif
	}

	private static func chain(_ v: UIView?, upTo stop: UIView? = nil, limit: Int = 7) -> String {
		var out: [String] = []
		var cur = v
		while let x = cur, out.count < limit {
			out.append(String(describing: type(of: x)))
			if x === stop { break }
			cur = x.superview
		}
		return out.joined(separator: "<")
	}

	func gestureRecognizer(_ g: UIGestureRecognizer,
						   shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

	// MARK: - المحركات

	private func kvo(_ source: String, prior: Bool) {
		if prior {
			willSwitch(source)
		} else {
			didSwitch(source)
		}
	}

	private func isInTabBar(_ t: UITouch) -> Bool {
		guard let tbc = tabController else { return false }
		var v = t.view
		while let x = v {
			if x is UITabBar { return true }
			v = x.superview
		}
		guard let win = tbc.view.window, !tbc.tabBar.isHidden, tbc.tabBar.window != nil else { return false }
		let f = tbc.tabBar.convert(tbc.tabBar.bounds, to: win).insetBy(dx: 0, dy: -8)
		return f.height > 8 && f.contains(t.location(in: win))
	}

	private func touchBegan(_ t: UITouch) {
		let inBar = isInTabBar(t)
		touchInBar = inBar
		if let win = t.window, t.location(in: win).y > win.bounds.height - 170 {
			liquidLog("touchBegan inBar=\(inBar) hit=\(Self.chain(t.view))")
		}
		if inBar { willSwitch("touch") }
	}

	private func touchEnded(_ t: UITouch) {
		guard touchInBar else { return }
		touchInBar = false
		guard let tbc = tabController else { return }
		liquidLog("touchEnded phase=\(phase) cached=\(cached != nil)")
		if phase == .idle {
			if let c = cached, c.vc !== tbc.selectedViewController {
				// التبويب تبدل قبل ما نرفعو الصبع: نبدأ فقط لو الصورة طازجة، وإلا نخليوه بدون انتقال
				if CACurrentMediaTime() - c.time < 0.35, didSwitch("touchUp") { return }
				cached = nil
				return
			} else if cached == nil || CACurrentMediaTime() - (cached?.time ?? 0) > 0.25 {
				// نحدّث الصورة لحظة رفع الصبع (قبل ما يتبدل التبويب)
				inCallback = true
				capture()
				inCallback = false
			}
		}
		watchToken += 1
		watchStep(watchToken, 0)
	}

	// بعد رفع الصبع نتبعو التبويب لمدة قصيرة: لو تبدل نبدأ الانتقال
	private func watchStep(_ mine: Int, _ n: Int) {
		let work = { [weak self] in
			guard let self = self, mine == self.watchToken, self.phase == .idle else { return }
			if self.didSwitch("watch\(n)") { return }
			if n < 24 {
				self.watchStep(mine, n + 1)
			} else {
				self.cached = nil // ما صار تبديل: ما نخليوش الصورة في الذاكرة
			}
		}
		if n == 0 {
			DispatchQueue.main.async(execute: work)
		} else {
			DispatchQueue.main.asyncAfter(deadline: .now() + 0.016, execute: work)
		}
	}

	// قبل التبديل: نصور الصفحة الحالية
	private func willSwitch(_ source: String) {
		guard !inCallback, let tbc = tabController, let vc = tbc.selectedViewController else { return }
		liquidLog("willSwitch[\(source)] phase=\(phase)")
		switch phase {
		case .armed:
			return
		case .running:
			// انتقال شغال: صورة الصفحة الحالية هي نفسها صورة نهاية الانتقال
			if let img = imageB, let box = container {
				cached = Cached(image: img, vc: vc, index: tbc.selectedIndex,
								frame: tbc.view.convert(box.bounds, from: box), time: CACurrentMediaTime())
			}
		case .idle:
			if let c = cached, CACurrentMediaTime() - c.time < 0.15, c.vc === vc { return }
			inCallback = true
			capture()
			inCallback = false
		}
	}

	// بعد التبديل: نبدأ الانتقال
	@discardableResult
	private func didSwitch(_ source: String) -> Bool {
		guard !inCallback, phase != .armed, let tbc = tabController,
			  let c = cached, let vc = tbc.selectedViewController, c.vc !== vc,
			  CACurrentMediaTime() - c.time < 4 else { return false }
		liquidLog("didSwitch[\(source)] phase=\(phase) \(c.index)->\(tbc.selectedIndex)")
		watchToken += 1
		if phase == .running { teardown() }
		arm(c, newPage: vc.isViewLoaded ? vc.view : nil)
		return true
	}

	private func capture() {
		guard let tbc = tabController, let vc = tbc.selectedViewController,
			  vc.isViewLoaded, vc.view.window != nil,
			  let img = snapshot(vc.view, afterUpdates: false) else {
			cached = nil
			return
		}
		cached = Cached(image: img, vc: vc, index: tbc.selectedIndex,
						frame: vc.view.convert(vc.view.bounds, to: tbc.view), time: CACurrentMediaTime())
	}

	// MARK: - تجهيز الطبقة

	// نحط صورة الصفحة القديمة فوق المحتوى فورا، حتى ما تظهر الجديدة قبل الانتقال
	private func arm(_ c: Cached, newPage: UIView?) {
		guard let tbc = tabController else { return }
		let box = UIView(frame: c.frame)
		box.isUserInteractionEnabled = false
		box.clipsToBounds = true
		let iv = UIImageView(image: c.image)
		iv.frame = box.bounds
		box.addSubview(iv)
		place(box, frameInHost: c.frame, tbc: tbc, content: newPage)

		container = box
		phase = .armed
		cached = nil
		token += 1
		let mine = token
		watchdog(after: 3)
		begin(c, mine: mine, attempt: 0)
	}

	// صمام أمان: مهما صار، الطبقة تتشال بعد المدة هذي (كل نداء جديد يلغي اللي قبلو)
	private func watchdog(after seconds: Double) {
		dogToken += 1
		let mine = dogToken
		DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
			guard let self = self, self.dogToken == mine, self.container != nil else { return }
			liquidLog("watchdog")
			self.cancel()
		}
	}

	// نحط الطبقة فوق المحتوى وتحت شريط التبويبات، وين ما كان الشريط في الشجرة
	private func place(_ box: UIView, frameInHost: CGRect, tbc: UITabBarController, content: UIView?) {
		let host: UIView = tbc.view
		let bar: UIView = tbc.tabBar
		var parent = host
		var below: UIView?
		if bar.isDescendant(of: host), bar !== host {
			while true {
				guard let branch = parent.subviews.first(where: { $0 !== box && bar.isDescendant(of: $0) }) else { break }
				if branch !== bar, let content = content, content !== branch, content.isDescendant(of: branch) {
					parent = branch
					continue
				}
				below = branch
				break
			}
		}
		box.frame = parent.convert(frameInHost, from: host)
		if let below = below {
			parent.insertSubview(box, belowSubview: below)
		} else {
			parent.addSubview(box)
		}
	}

	// ننتظر لين التبديل يوصل للشاشة فعلا (تحت الطبقة)، وبعدها نصور الصفحة الجديدة ونبدأ.
	// نستعمل Timer موش GCD: الـTimer يتنادى بعد ما الواجهة تتحدث، فنصورو الصفحة الجديدة
	// بدون ما نجبرو تحديث للشاشة (التحديث المجبور كان يبيّن الصفحة الجديدة لحظة قبل الانتقال).
	private func begin(_ c: Cached, mine: Int, attempt: Int) {
		let timer = Timer(timeInterval: attempt == 0 ? 0.03 : 0.016, repeats: false) { [weak self] _ in
			guard let self = self, self.phase == .armed, self.token == mine else { return }
			guard let tbc = self.tabController, let vc = tbc.selectedViewController else {
				self.cancel()
				return
			}
			if vc !== c.vc, vc.isViewLoaded, vc.view.window != nil, vc.view.bounds.width > 0 {
				self.start(from: c, to: vc)
			} else if attempt < 12 {
				self.begin(c, mine: mine, attempt: attempt + 1)
			} else {
				liquidLog("begin timeout")
				self.cancel()
			}
		}
		RunLoop.main.add(timer, forMode: .common)
	}

	private func start(from c: Cached, to vc: UIViewController) {
		// الصفحة الجديدة موجودة تحت الطبقة: نصوروها كيما هي، بدون تحديث مجبور
		guard let tbc = tabController, let device = device, let box = container,
			  let imgB = snapshot(vc.view, afterUpdates: false) ?? snapshot(vc.view, afterUpdates: true),
			  let a = texture(c.image), let b = texture(imgB) else {
			liquidLog("start FAILED")
			cancel()
			return
		}
		texA = a
		texB = b
		imageB = imgB
		// نتأكد أن الطبقة فوق الصفحة الجديدة وتحت الشريط
		place(box, frameInHost: c.frame, tbc: tbc, content: vc.view)

		// الاتجاه: الصفحة تجي من نفس جهة التبويب الجديد
		let rtl = UIView.userInterfaceLayoutDirection(for: tbc.view.semanticContentAttribute) == .rightToLeft
		let newIdx = tbc.selectedIndex
		var fromLeft = false
		if newIdx != NSNotFound, c.index != NSNotFound, newIdx != c.index {
			fromLeft = rtl ? (newIdx > c.index) : (newIdx < c.index)
		}
		uniforms = LiquidUniforms()
		uniforms.flip = fromLeft ? 1 : 0

		let scale = min(box.window?.screen.scale ?? UIScreen.main.scale, 2)
		let mv = LiquidLayerView(frame: box.bounds)
		mv.isUserInteractionEnabled = false
		let ml = mv.metal
		ml.device = device
		ml.pixelFormat = .bgra8Unorm
		ml.framebufferOnly = true
		// شفافة لين يوصل أول إطار: صورة الصفحة القديمة تبقى باينة تحتها (بدون أي وميض)
		ml.isOpaque = false
		mv.isOpaque = false
		mv.backgroundColor = .clear
		ml.contentsScale = scale
		ml.drawableSize = CGSize(width: (box.bounds.width * scale).rounded(),
								 height: (box.bounds.height * scale).rounded())
		box.addSubview(mv)
		metalView = mv

		phase = .running
		watchdog(after: duration + 1.2)
		startTime = 0
		lastTime = 0
		lastPos = 0
		frames = 0
		skipped = 0
		noDrawable = 0
		changes = 0
		lastDrawable = nil
		let parentName = box.superview.map { String(describing: type(of: $0)) } ?? "nil"
		liquidLog("start \(c.index)->\(newIdx) flip=\(fromLeft) size=\(Int(ml.drawableSize.width))x\(Int(ml.drawableSize.height)) parent=\(parentName)")

		draw()

		let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
		l.preferredFramesPerSecond = 60
		l.add(to: .main, forMode: .common)
		link = l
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
		draw()
		if t >= 1 { finish() }
	}

	private func finish() {
		liquidLog("finish frames=\(frames) skipped=\(skipped) noDrawable=\(noDrawable) drawableChanges=\(changes) time=\(String(format: "%.2f", CACurrentMediaTime() - startTime))")
		link?.invalidate()
		link = nil
		let mine = token
		UIView.animate(withDuration: 0.12, delay: 0, options: [.curveEaseOut]) { [weak self] in
			self?.container?.alpha = 0
		} completion: { [weak self] _ in
			guard let self = self, self.token == mine else { return }
			self.cancel()
		}
	}

	// يشيل الطبقة فقط (الصورة المحفوظة تبقى)
	private func teardown() {
		token += 1
		dogToken += 1
		link?.invalidate()
		link = nil
		container?.removeFromSuperview()
		container = nil
		metalView = nil
		texA = nil
		texB = nil
		imageB = nil
		phase = .idle
	}

	private func cancel() {
		teardown()
		cached = nil
	}

	// MARK: - الرسم

	private func draw() {
		guard let ml = metalView?.metal, let queue = queue, let pso = pipeline,
			  let a = texA, let b = texB else { return }
		// ما نرسم إلا لو الـGPU فاضي: ما نوقفوش الواجهة أبدا
		guard inflight.wait(timeout: .now()) == .success else {
			skipped += 1
			return
		}
		guard let drawable = ml.nextDrawable(), let cb = queue.makeCommandBuffer() else {
			noDrawable += 1
			inflight.signal()
			return
		}
		let rpd = MTLRenderPassDescriptor()
		rpd.colorAttachments[0].texture = drawable.texture
		rpd.colorAttachments[0].loadAction = .dontCare
		rpd.colorAttachments[0].storeAction = .store
		guard let enc = cb.makeRenderCommandEncoder(descriptor: rpd) else {
			inflight.signal()
			return
		}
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
		frames += 1
		// نعد كم مرة تبدل الـdrawable (لازم يتبدل كل إطار)
		let oid = ObjectIdentifier(drawable)
		if oid != lastDrawable { changes += 1 }
		lastDrawable = oid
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
		do {
			return try loader.newTexture(cgImage: cg, options: options)
		} catch {
			liquidLog("texture error \(error)")
			return nil
		}
	}

	// MARK: - فحص (نسخة التجربة فقط)

	#if DEBUG
	// نتأكد من سبب المشكلة القديمة: هل MTKView يرجع نفس الـdrawable لو ما ناديناش draw()؟
	private func probeMTKView(step: Int, view: MTKView?) {
		guard let device = device, let win = tabController?.view.window else { return }
		let v: MTKView
		if let view = view {
			v = view
		} else {
			v = MTKView(frame: CGRect(x: 0, y: 0, width: 16, height: 16), device: device)
			v.isPaused = true
			v.enableSetNeedsDisplay = false
			v.alpha = 0.02
			v.isUserInteractionEnabled = false
			win.addSubview(v)
		}
		let d = v.currentDrawable
		let ptr = d.map { String(describing: Unmanaged.passUnretained($0 as AnyObject).toOpaque()) } ?? "nil"
		liquidLog("probe MTKView step=\(step) drawable=\(ptr)")
		d?.present()
		if step < 3 {
			DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
				self?.probeMTKView(step: step + 1, view: v)
			}
		} else {
			v.removeFromSuperview()
		}
	}
	#endif
}
