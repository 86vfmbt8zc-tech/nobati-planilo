import UIKit
import Metal
import MetalKit
import QuartzCore
import UIKit.UIGestureRecognizerSubclass

// انتقال «القطرة» بين التبويبات: الصفحة الجديدة تتفتح من الزر اللي ضغطته.
//
// نصوّر الصفحة القديمة فقط، ونرسمها بطبقة Metal فوق المحتوى وتحت شريط التبويبات.
// الطبقة شفافة من داخل القطرة: اللي يبان هناك هو الصفحة الجديدة الحقيقية، فما فماش انتظار قبل الحركة.
// الرسم يمشي في خيط خاص بيه على 120 إطار في الثانية، فما يتقطعش وقت الواجهة تحضّر الصفحة.
// كل ضغطة على الشريط تبدأ من حالة نظيفة: الانتقال الجاري يكمل في لحظتو والجديد ياخذ مكانو.

private struct LiquidUniforms {
	var progress: Float = 0
	var originX: Float = 0.5
	var originY: Float = 0.94
	var aspect: Float = 2
	var blur: Float = 0
	var lens: Float = 1
	var shine: Float = 1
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

// سجل للتجربة في المحاكي فقط. في نسخة الهاتف ما يكتب شي
func liquidLog(_ text: @autoclosure () -> String) {
	#if DEBUG
	let line = String(format: "%.3f ", CACurrentMediaTime()) + text() + "\n"
	liquidLogQueue.async {
		guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
		let url = dir.appendingPathComponent("liquid.log")
		if let h = try? FileHandle(forWritingTo: url) {
			h.seekToEndOfFile()
			h.write(line.data(using: .utf8) ?? Data())
			try? h.close()
		} else {
			try? line.write(to: url, atomically: true, encoding: .utf8)
		}
	}
	#endif
}
#if DEBUG
private let liquidLogQueue = DispatchQueue(label: "miqat.liquid.log", qos: .utility)
#endif

/// انتقال واحد. يرسم في خيط خاص بيه، وما يلمس من الواجهة حتى شي
private final class LiquidRun: NSObject {
	let layer: CAMetalLayer
	let armedAt = CACurrentMediaTime()
	var onDone: ((Int, Double) -> Void)?      // في الخيط الرئيسي: عدد الإطارات والمدة

	private let texture: MTLTexture
	private let queue: MTLCommandQueue
	private let pipeline: MTLRenderPipelineState
	private let sampler: MTLSamplerState
	private let uniforms: LiquidUniforms
	private let duration: Double

	private let lock = NSLock()
	private var stopped = false
	private var link: CADisplayLink?

	// خيط الرسم فقط
	private var startTime: CFTimeInterval = 0
	private var last: Float = 0
	private var frames = 0

	init(layer: CAMetalLayer, texture: MTLTexture, queue: MTLCommandQueue, pipeline: MTLRenderPipelineState,
		 sampler: MTLSamplerState, uniforms: LiquidUniforms, duration: Double) {
		self.layer = layer
		self.texture = texture
		self.queue = queue
		self.pipeline = pipeline
		self.sampler = sampler
		self.uniforms = uniforms
		self.duration = duration
	}

	// أول إطار (الصفحة القديمة كاملة) يطلع مع نفس تحديث الواجهة: ما فماش وميض
	func drawFirst() -> Bool {
		layer.presentsWithTransaction = true
		guard let drawable = layer.nextDrawable(), let cb = encode(drawable, progress: 0, blur: 0) else { return false }
		cb.commit()
		cb.waitUntilScheduled()
		drawable.present()
		return true
	}

	func start() {
		layer.presentsWithTransaction = false
		let thread = Thread { [self] in
			let l = CADisplayLink(target: self, selector: #selector(step(_:)))
			l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
			l.add(to: .current, forMode: .default)
			lock.lock()
			link = l
			let dead = stopped
			lock.unlock()
			if dead { l.invalidate() }
			// الحلقة تخرج وحدها كي يتوقف الـdisplay link
			while RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.2)) {
				if isStopped { break }
			}
		}
		thread.name = "miqat.liquid"
		thread.qualityOfService = .userInteractive
		thread.start()
	}

	// من الخيط الرئيسي
	func stop() {
		onDone = nil
		lock.lock()
		stopped = true
		let l = link
		link = nil
		lock.unlock()
		l?.invalidate()
	}

	private var isStopped: Bool {
		lock.lock()
		defer { lock.unlock() }
		return stopped
	}

	// بداية ناعمة قصيرة من الزر، بعدها سريعة، وتهدّي في الآخر
	private func ease(_ t: Double) -> Double { 1 - pow(1 - pow(t, 1.35), 2.6) }

	@objc private func step(_ link: CADisplayLink) {
		if isStopped { link.invalidate(); return }
		autoreleasepool {
			if startTime == 0 { startTime = link.timestamp }
			// نحسبو على وقت ظهور الإطار، موش وقت رسمو: الحركة تبقى منتظمة
			let t = min(max((link.targetTimestamp - startTime) / duration, 0), 1)
			let p = Float(ease(t))
			if let drawable = layer.nextDrawable(), let cb = encode(drawable, progress: p, blur: p - last) {
				cb.present(drawable)
				cb.commit()
				frames += 1
			}
			last = p
			guard t >= 1 else { return }
			link.invalidate()
			lock.lock()
			stopped = true
			lock.unlock()
			let count = frames, time = CACurrentMediaTime() - startTime
			DispatchQueue.main.async { [self] in onDone?(count, time) }
		}
	}

	private func encode(_ drawable: CAMetalDrawable, progress: Float, blur: Float) -> MTLCommandBuffer? {
		guard let cb = queue.makeCommandBuffer() else { return nil }
		let rpd = MTLRenderPassDescriptor()
		rpd.colorAttachments[0].texture = drawable.texture
		rpd.colorAttachments[0].loadAction = .dontCare
		rpd.colorAttachments[0].storeAction = .store
		guard let enc = cb.makeRenderCommandEncoder(descriptor: rpd) else { return nil }
		var u = uniforms
		u.progress = progress
		u.blur = blur
		enc.setRenderPipelineState(pipeline)
		enc.setFragmentTexture(texture, index: 0)
		enc.setFragmentSamplerState(sampler, index: 0)
		enc.setFragmentBytes(&u, length: MemoryLayout<LiquidUniforms>.stride, index: 0)
		enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
		enc.endEncoding()
		return cb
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

	// Metal
	private let device = MTLCreateSystemDefaultDevice()
	private var queue: MTLCommandQueue?
	private var pipeline: MTLRenderPipelineState?
	private var sampler: MTLSamplerState?
	private var loader: MTKTextureLoader?

	// الربط مع شريط التبويبات
	private weak var tabController: UITabBarController?
	private var observations: [NSKeyValueObservation] = []
	private var watcher: TouchWatcher?
	private var tries = 0
	private var listening = false
	private var cached: Cached?            // صورة الصفحة اللي قدّامك، جاهزة للتبديل الجاي
	private var capturing = false
	private var touchInBar = false
	private var watchToken = 0
	private var lastTouch: (point: CGPoint, time: CFTimeInterval)?   // بإحداثيات النافذة

	// الانتقال الجاري
	private var run: LiquidRun?
	private var container: UIView?
	private var boxFrame = CGRect.zero
	private weak var settled: UIView?
	private var token = 0
	private var dogToken = 0
	private let duration: Double = 0.30

	// MARK: - التركيب

	func install() {
		liquidLog("install ios=\(UIDevice.current.systemVersion) reduceMotion=\(UIAccessibility.isReduceMotionEnabled) fps=\(UIScreen.main.maximumFramesPerSecond)")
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
		if ProcessInfo.processInfo.arguments.contains("-liquidRapid") { rapidDemo() }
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
			prepare(source, fromTouch: false)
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
		touchInBar = isInTabBar(t)
		guard touchInBar else { return }
		lastTouch = (t.location(in: nil), CACurrentMediaTime())
		watchToken += 1          // أي متابعة قديمة تتلغى
		prepare("touch", fromTouch: true)
	}

	private func touchEnded(_ t: UITouch) {
		guard touchInBar else { return }
		touchInBar = false
		guard let tbc = tabController else { return }
		let now = CACurrentMediaTime()
		lastTouch = (t.location(in: nil), now)
		if run == nil {
			if let c = cached, c.vc !== tbc.selectedViewController {
				// التبويب تبدل قبل ما ترفع صبعك
				if now - c.time < 0.35, didSwitch("touchUp") { return }
				cached = nil
				return
			} else if cached == nil || now - (cached?.time ?? 0) > 0.25 {
				capture()        // الصفحة تنجم تتبدل والصبع محطوط
			}
		}
		watchToken += 1
		watchStep(watchToken, 0)
	}

	// بعد رفع الصبع نتبعو التبويب لمدة قصيرة: لو تبدل وما وصلتناش الإشارة نبدأ الانتقال
	private func watchStep(_ mine: Int, _ n: Int) {
		let work = { [weak self] in
			guard let self = self, mine == self.watchToken, self.run == nil else { return }
			if self.didSwitch("watch\(n)") { return }
			if n < 30 { self.watchStep(mine, n + 1) }
		}
		if n == 0 {
			DispatchQueue.main.async(execute: work)
		} else {
			DispatchQueue.main.asyncAfter(deadline: .now() + 0.016, execute: work)
		}
	}

	// قبل التبديل: الانتقال الجاري يكمل في لحظتو، ونصوّرو الصفحة اللي قدّامك
	private func prepare(_ source: String, fromTouch: Bool) {
		guard !capturing, let tbc = tabController, let vc = tbc.selectedViewController else { return }
		let now = CACurrentMediaTime()
		if let r = run {
			// نفس التبديل يبعث أكثر من إشارة: ما نقطعوش انتقال توّا بدا
			if !fromTouch, now - r.armedAt < 0.12 { return }
			liquidLog("prepare[\(source)] cuts the running transition")
			teardown()
		}
		if let c = cached, c.vc === vc, now - c.time < 0.6 { return }
		capture()
	}

	// بعد التبديل: نبدأ الانتقال
	@discardableResult
	private func didSwitch(_ source: String) -> Bool {
		guard !capturing, let tbc = tabController, let c = cached,
			  let vc = tbc.selectedViewController, c.vc !== vc else { return false }
		guard CACurrentMediaTime() - c.time < 4, !UIAccessibility.isReduceMotionEnabled else {
			cached = nil
			return false
		}
		watchToken += 1
		if run != nil { teardown() }
		arm(c, to: vc, index: tbc.selectedIndex, source: source)
		return true
	}

	private func capture() {
		capturing = true
		defer { capturing = false }
		guard let tbc = tabController, let vc = tbc.selectedViewController,
			  vc.isViewLoaded, vc.view.window != nil, let img = snapshot(vc.view) else {
			cached = nil
			return
		}
		cached = Cached(image: img, vc: vc, index: tbc.selectedIndex,
						frame: vc.view.convert(vc.view.bounds, to: tbc.view), time: CACurrentMediaTime())
	}

	// MARK: - الانتقال

	// الطبقة تتحط فوق المحتوى في نفس لحظة التبديل، وفيها الصفحة القديمة كاملة
	private func arm(_ c: Cached, to vc: UIViewController, index: Int, source: String) {
		cached = nil
		guard let tbc = tabController, let device = device, let queue = queue, let pipeline = pipeline,
			  let sampler = sampler, c.frame.width > 0, c.frame.height > 0, let tex = texture(c.image) else { return }
		let box = UIView(frame: c.frame)
		box.isUserInteractionEnabled = false
		box.clipsToBounds = true
		let mv = LiquidLayerView(frame: box.bounds)
		mv.isUserInteractionEnabled = false
		mv.isOpaque = false
		mv.backgroundColor = .clear
		let scale = min(tbc.view.window?.screen.scale ?? UIScreen.main.scale, 2)
		let ml = mv.metal
		ml.device = device
		ml.pixelFormat = .bgra8Unorm
		ml.framebufferOnly = true
		ml.isOpaque = false
		ml.contentsScale = scale
		ml.drawableSize = CGSize(width: (c.frame.width * scale).rounded(), height: (c.frame.height * scale).rounded())
		box.addSubview(mv)
		place(box, frameInHost: c.frame, tbc: tbc, content: vc.isViewLoaded ? vc.view : nil)

		// القطرة تبدأ من مكان الضغطة، ولو ما فماش ضغطة قريبة تبدأ من وسط الشريط
		var u = LiquidUniforms()
		u.aspect = Float(c.frame.height / c.frame.width)
		if let touch = lastTouch, CACurrentMediaTime() - touch.time < 1.5 {
			let q = box.convert(touch.point, from: nil)
			u.originX = Float(min(max(q.x / c.frame.width, 0), 1))
			u.originY = Float(min(max(q.y / c.frame.height, 0), 1))
		}

		let r = LiquidRun(layer: ml, texture: tex, queue: queue, pipeline: pipeline,
						  sampler: sampler, uniforms: u, duration: duration)
		guard r.drawFirst() else {
			box.removeFromSuperview()
			liquidLog("first frame FAILED")
			return
		}
		run = r
		container = box
		boxFrame = c.frame
		token += 1
		watchdog(after: 1.5)
		liquidLog("arm[\(source)] \(c.index)->\(index) origin=\(u.originX),\(u.originY) size=\(Int(ml.drawableSize.width))x\(Int(ml.drawableSize.height))")
		begin(mine: token, attempt: 0)
	}

	// ننتظر لين الصفحة الجديدة توصل للشاشة تحت الطبقة (في العادة أول دورة)، وبعدها تبدأ القطرة.
	// نستعمل Timer موش GCD: الـTimer يتنادى بعد ما الواجهة تتحدث.
	private func begin(mine: Int, attempt: Int) {
		let timer = Timer(timeInterval: 0.006, repeats: false) { [weak self] _ in
			guard let self = self, self.token == mine, let r = self.run else { return }
			guard let vc = self.tabController?.selectedViewController else {
				self.teardown()
				return
			}
			if vc.isViewLoaded, vc.view.window != nil, vc.view.bounds.width > 0 {
				self.start(r, page: vc)
			} else if attempt < 40 {
				self.begin(mine: mine, attempt: attempt + 1)
			} else {
				liquidLog("begin timeout")
				self.teardown()
			}
		}
		RunLoop.main.add(timer, forMode: .common)
	}

	private func start(_ r: LiquidRun, page vc: UIViewController) {
		guard let tbc = tabController, let box = container else {
			teardown()
			return
		}
		// نتأكد أن الطبقة فوق الصفحة الجديدة وتحت الشريط
		place(box, frameInHost: boxFrame, tbc: tbc, content: vc.view)

		// الصفحة الجديدة تستقر من تكبير بسيط (يحركها النظام نفسو، موش الخيط الرئيسي)
		let settle = CABasicAnimation(keyPath: "transform.scale")
		settle.fromValue = 1.03
		settle.toValue = 1.0
		settle.duration = duration * 0.85
		settle.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.7, 0.2, 1)
		settle.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
		vc.view.layer.add(settle, forKey: "liquidSettle")
		settled = vc.view

		r.onDone = { [weak self, weak r] frames, time in
			guard let self = self, let r = r, self.run === r else { return }
			liquidLog("finish frames=\(frames) time=\(String(format: "%.3f", time)) fps=\(Int((Double(frames) / max(time, 0.001)).rounded()))")
			self.teardown()
		}
		watchdog(after: duration + 1)
		liquidLog("start wait=\(String(format: "%.3f", CACurrentMediaTime() - r.armedAt))")
		r.start()
	}

	// يشيل الطبقة ويوقف الرسم. الصفحة الحقيقية تحتها جاهزة دايما
	private func teardown() {
		token += 1
		dogToken += 1
		run?.stop()
		run = nil
		container?.removeFromSuperview()
		container = nil
		settled?.layer.removeAnimation(forKey: "liquidSettle")
		settled = nil
	}

	// صمام أمان: مهما صار، الطبقة تتشال بعد المدة هذي (كل نداء جديد يلغي اللي قبلو)
	private func watchdog(after seconds: Double) {
		dogToken += 1
		let mine = dogToken
		DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
			guard let self = self, self.dogToken == mine, self.container != nil else { return }
			liquidLog("watchdog")
			self.teardown()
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

	// MARK: - الصور

	private func snapshot(_ v: UIView) -> UIImage? {
		guard v.bounds.width > 0, v.bounds.height > 0 else { return nil }
		let f = UIGraphicsImageRendererFormat.default()
		f.opaque = true
		f.scale = min(UIScreen.main.scale, 2)
		f.preferredRange = .standard
		return UIGraphicsImageRenderer(size: v.bounds.size, format: f).image { _ in
			v.drawHierarchy(in: v.bounds, afterScreenUpdates: false)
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

	// MARK: - تجربة (المحاكي فقط)

	#if DEBUG
	private var rapidStarted = false

	// ضغطات متقاربة بحال صبع سريع، من نفس مسار اللمس: كل وحدة لازم تاخذ انتقالها، وما يبقى شي معلّق
	private func rapidDemo() {
		guard !rapidStarted else { return }
		rapidStarted = true
		let steps: [(Double, Int)] = [(3.0, 1), (4.4, 2), (4.65, 0), (4.8, 1), (4.95, 2), (5.1, 0), (5.2, 1), (6.8, 2)]
		for (at, index) in steps {
			DispatchQueue.main.asyncAfter(deadline: .now() + at) { [weak self] in
				guard let self = self, let tbc = self.tabController else { return }
				liquidLog("rapid tap \(index) running=\(self.run != nil)")
				let bar = tbc.tabBar
				let x = bar.bounds.width * (CGFloat(2 - index) + 0.5) / 3
				self.lastTouch = (bar.convert(CGPoint(x: x, y: bar.bounds.midY), to: nil), CACurrentMediaTime())
				self.prepare("touch", fromTouch: true)
				tbc.selectedIndex = index
				self.didSwitch("rapid")
			}
		}
		DispatchQueue.main.asyncAfter(deadline: .now() + 9) { [weak self] in
			guard let self = self else { return }
			liquidLog("rapid end selected=\(self.tabController?.selectedIndex ?? -1) running=\(self.run != nil) box=\(self.container != nil)")
		}
	}
	#endif
}
