import { Scene, PerspectiveCamera, WebGLRenderer, Color, Fog, HemisphereLight, DirectionalLight, Shape, ExtrudeGeometry, ShapeGeometry, Mesh, MeshStandardMaterial, MeshBasicMaterial, LineSegments, Line, LineBasicMaterial, EdgesGeometry, BufferGeometry, Float32BufferAttribute, Vector3, Vector2, Group, TubeGeometry, CurvePath, LineCurve3, QuadraticBezierCurve3, SphereGeometry, CylinderGeometry, ConeGeometry, BoxGeometry, PlaneGeometry, CapsuleGeometry, RingGeometry, PCFShadowMap, BasicShadowMap, ShadowMaterial, GreaterDepth, OrthographicCamera, WebGLRenderTarget, DoubleSide, SRGBColorSpace, MathUtils } from 'three'
import * as P from './place.js'

const INK = 0xf5e3ad, NIGHT = 0x0b1146, APRON = 0x101a63, DIM = 0x18236f, WALL = 0x222f8d, OURS = 0x3447bb, SHOP = 0x2a39a4
const v = ([x, y, z = 0]) => new Vector3(x, z, -y)
const flat = pts => { const s = new Shape(); pts.forEach(([x, y], i) => i ? s.lineTo(x, y) : s.moveTo(x, y)); s.closePath(); return s }
const matte = (color, o = {}) => new MeshStandardMaterial({ color, roughness: .92, metalness: 0, ...o })

// بعض الأجهزة تحسب الظل خطأً فتُظلم الأرض كلها. نجرّب على لوح صغير، ونأخذ الطريقة التي تصدق أو نستغني عن الظل
function shade(r) {
  const s = new Scene(), c = new OrthographicCamera(-4, 4, 4, -4, 1, 40), l = new DirectionalLight(0xffffff, 1), t = new WebGLRenderTarget(16, 16), px = new Uint8Array(4)
  const p = new Mesh(new BoxGeometry(12, 1, 12), new MeshStandardMaterial({ color: 0xffffff })), b = new Mesh(new BoxGeometry(1.5, 1.5, 1.5), p.material)
  c.position.set(0, 20, 0); c.lookAt(0, 0, 0); l.position.set(-6, 12, 4); Object.assign(l.shadow.camera, { left: -8, right: 8, top: 8, bottom: -8, near: 1, far: 40 }); l.shadow.mapSize.set(256, 256); l.shadow.bias = -.002; l.shadow.normalBias = .05
  p.castShadow = p.receiveShadow = b.castShadow = true; b.position.set(2.6, 1.3, -2.6); s.add(p, b, l)
  const look = on => { l.castShadow = on; r.shadowMap.needsUpdate = true; r.setRenderTarget(t); r.clear(); r.render(s, c); r.readRenderTargetPixels(t, 3, 4, 1, 1, px); r.setRenderTarget(null); return px[0] }
  let good = null
  try { for (const type of [PCFShadowMap, BasicShadowMap]) { r.shadowMap.type = type; if (look(true) > look(false) * .85 && px[0] > 8) { good = type; break } } } catch { }
  t.dispose(); r.shadowMap.enabled = good !== null; if (good !== null) r.shadowMap.type = good
  return good
}

export function build(canvas, small) {
  const r = new WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' })
  r.outputColorSpace = SRGBColorSpace
  r.shadowMap.enabled = true; r.shadowMap.autoUpdate = false; const kind = window.KHAZNA?.noShadow ? (r.shadowMap.enabled = false, null) : shade(r)
  const s = new Scene(); s.background = new Color(NIGHT); s.fog = new Fog(NIGHT, 500, 900)
  const cam = new PerspectiveCamera(26, 1, 5, 2500)
  s.add(new HemisphereLight(0xcfd8ff, 0x18206a, 1.5))
  const sun = new DirectionalLight(0xf4f2ff, 2.6); sun.position.set(-150, 260, 110); sun.castShadow = true
  Object.assign(sun.shadow.camera, { left: -210, right: 210, top: 200, bottom: -200, near: 20, far: 620 }); sun.shadow.mapSize.set(small ? 2048 : 3072, small ? 2048 : 3072); sun.shadow.bias = -.0006; sun.shadow.normalBias = .5; sun.shadow.radius = 3
  s.add(sun, sun.target)

  const slab = (pts, h, z, color, { line = 0, soft = 1, cast = true, ...o } = {}) => {
    const g = new ExtrudeGeometry(flat(pts), { depth: h, bevelEnabled: false }); g.rotateX(-Math.PI / 2)
    const m = new Mesh(g, matte(color, o)); m.position.y = z; m.castShadow = cast; m.receiveShadow = true; s.add(m)
    if (line) { const e = new LineSegments(new EdgesGeometry(g, 20), new LineBasicMaterial({ color: line, transparent: true, opacity: soft })); e.position.y = z; s.add(e) }
    return m
  }
  // خط مذهّب على الحواف كما في رسم التذكرة
  const rim = (pts, z, o, color = INK, skip = []) => { const g = new Group(), mat = new MeshBasicMaterial({ color, transparent: true, opacity: o }); pts.forEach((a, i) => { if (skip.includes(i)) return; const b = pts[(i + 1) % pts.length], n = Math.hypot(b[0] - a[0], b[1] - a[1]), m = new Mesh(new BoxGeometry(n + .4, .4, .4), mat); m.position.copy(v([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z])); m.rotation.y = Math.atan2(b[1] - a[1], b[0] - a[0]); g.add(m) }); s.add(g); return g }
  // جدار رقيق على حافة القاعة، منخفض كي نرى الداخل
  const wall = (pts, z, h, color, skip = []) => pts.forEach((a, i) => {
    if (skip.includes(i)) return
    const b = pts[(i + 1) % pts.length], n = Math.hypot(b[0] - a[0], b[1] - a[1]); const m = new Mesh(new BoxGeometry(n + .6, h, .6), matte(color)); m.position.copy(v([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z + h / 2])); m.rotation.y = Math.atan2(b[1] - a[1], b[0] - a[0]); m.castShadow = m.receiveShadow = true; s.add(m)
  })

  // الأرض والساحة
  const land = new Mesh(new PlaneGeometry(1600, 1600), new ShadowMaterial({ color: 0x02051f, opacity: .5 })); land.rotation.x = -Math.PI / 2; land.position.y = -.1; land.receiveShadow = true; s.add(land)
  const apron = [[-190, 60], [-120, 20], [-86, 12], [-40, 38], [-8, 48], [22, 53], [52, 40], [132, 0], [330, -96], [330, 190], [-190, 190]]
  const ap = new Mesh(new ShapeGeometry(flat(apron)), new MeshBasicMaterial({ color: APRON })); ap.rotation.x = -Math.PI / 2; ap.position.y = -.2; s.add(ap)
  for (const [x, y, a, b] of P.stands) { const l = new Line(new BufferGeometry().setFromPoints([v([x, y, 0]), v([a, b, 0])]), new LineBasicMaterial({ color: INK, transparent: true, opacity: .28 })); s.add(l) }
  const curb = [[-96, -142], [-52, -56], [58, -34], [72, -36], [104, -52], [330, -165], [330, -178], [70, -50], [-46, -72], [-84, -148]]
  const cu = new Mesh(new ShapeGeometry(flat(curb)), new MeshBasicMaterial({ color: APRON })); cu.rotation.x = -Math.PI / 2; cu.position.y = -.25; s.add(cu)

  const plane = ([x, y, a, b], k = 1) => {
    const g = new Group(), white = matte(0xdfe4ff, { roughness: .6 }), at = Math.atan2(y - b, x - a)
    const body = new Mesh(new CapsuleGeometry(1.95, 30, 6, 14), white); body.rotation.z = Math.PI / 2; body.position.y = 3.6; g.add(body)
    const wing = new Mesh(new ExtrudeGeometry(flat([[3, 0], [-5, 17], [-7.6, 17], [-4.5, 0], [-7.6, -17], [-5, -17]]), { depth: .5, bevelEnabled: false }), white); wing.rotation.x = -Math.PI / 2; wing.position.y = 2.7; g.add(wing)
    const tail = new Mesh(new ExtrudeGeometry(flat([[-13.5, 0], [-16.5, 6], [-18, 6], [-16.8, 0], [-18, -6], [-16.5, -6]]), { depth: .4, bevelEnabled: false }), white); tail.rotation.x = -Math.PI / 2; tail.position.y = 4.4; g.add(tail)
    const fin = new Mesh(new ExtrudeGeometry(flat([[-11.5, 0], [-16, 7], [-18.4, 7], [-16.6, 0]]), { depth: .4, bevelEnabled: false }), matte(0xb9c4ff)); fin.position.set(0, 5, -.2); g.add(fin)
    for (const z of [-6, 6]) { const e = new Mesh(new CylinderGeometry(1.1, .9, 3.6, 12), white); e.rotation.z = Math.PI / 2; e.position.set(-.3, 1.6, z); g.add(e) }
    g.traverse(o => { if (o.isMesh) o.castShadow = true }); g.scale.setScalar(k); g.rotation.y = at
    const d = 21 * k; g.position.copy(v([x - Math.cos(at) * d, y - Math.sin(at) * d])); s.add(g); return g
  }
  const planes = P.stands.map(p => plane(p))

  // الطابق الأرضي: قاعة التسجيل مفتوحة السقف
  slab(P.hall, .5, 0, OURS)
  wall(P.hall, .5, 3.2, WALL, [2, 5, 6])
  rim(P.hall, 3.8, .6, INK, [2, 5, 6]); rim(P.hall, .7, .6, INK, [0, 1, 3, 4, 5, 6])
  slab(P.cafe, 2.2, .5, SHOP)
  const isles = {}
  for (const [k, q] of Object.entries(P.desks)) {
    const m = slab(q, 1.1, .5, DIM), [a, b, c, e] = q, bits = new Group()
    for (const [p, t] of [[a, b], [e, c]]) for (let i = 0; i < 11; i++) { const f = (i + .5) / 11; const d = new Mesh(new BoxGeometry(1.1, 1.9, 1.1), matte(SHOP)); d.position.copy(v([p[0] + (t[0] - p[0]) * f, p[1] + (t[1] - p[1]) * f, 1.4])); d.rotation.y = Math.atan2(b[1] - a[1], b[0] - a[0]); d.castShadow = true; bits.add(d) }
    s.add(bits); isles[k] = [m, bits]
  }

  // الطابق الأول
  slab(P.body, P.UP - .3, 0, WALL)
  rim(P.body, P.UP + .1, .75, INK, [22, 23, 24, 25])
  const zone = {}, veil = {}
  const clear = (k, q, color) => { const m = slab(q, .5, P.UP - .5, color, { transparent: true, cast: false }); m.material.opacity = 0; m.renderOrder = 2; const e = rim(q, P.UP + .1, .5); veil[k] = { m, e, o: 1, want: 1 } }
  clear('glass', P.glass, DIM); clear('strip', P.strip, OURS)
  for (const [k, q] of Object.entries(P.ours)) zone[k] = slab(q, .3, P.UP - .28, OURS, { cast: false })
  for (const [k, q] of Object.entries(P.wings)) zone[k] = slab(q, .3, P.UP - .29, DIM, { cast: false })
  slab(P.lounge, 2, P.UP - .3, DIM)
  const booths = { west: [], east: [] }
  for (const k of ['west', 'east']) for (const q of P.shops[k]) booths[k].push(slab(q, 2.4, P.UP, DIM))
  for (const [a, b] of P.belts) { const g = new Group(), n = Math.hypot(b[0] - a[0], b[1] - a[1]); const t = new Mesh(new BoxGeometry(n, 1, 1.5), matte(SHOP)); t.position.y = .5; const h = new Mesh(new BoxGeometry(4, 2.4, 2.6), matte(0xdfe4ff)); h.position.y = 1.2; g.add(t, h); g.position.copy(v([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, P.UP])); g.rotation.y = Math.atan2(b[1] - a[1], b[0] - a[0]); g.traverse(o => { if (o.isMesh) o.castShadow = true }); s.add(g) }
  const stamp = P.booths.map(([x, y]) => { const m = new Mesh(new BoxGeometry(3.2, 2.2, 1.5), matte(0xdfe4ff)); m.position.copy(v([x, y, P.UP + 1.1])); m.rotation.y = Math.atan2(4.4, 2.8) + Math.PI / 2; m.castShadow = true; s.add(m); return m })
  // السلم الكهربائي: منحدر ودرابزينان
  { const a = v([-92.3, -88.5, .5]), b = v([-83.4, -68, P.UP]), n = a.distanceTo(b), st = new Group(), mid = a.clone().lerp(b, .5)
    const ramp = new Mesh(new BoxGeometry(3.4, .5, n), matte(0xb9c4ff)); st.add(ramp)
    for (let i = 1; i < 18; i++) { const l = new Mesh(new BoxGeometry(3.4, .12, .35), matte(0x7f8ee0)); l.position.set(0, .3, (i / 18 - .5) * n); st.add(l) }
    for (const x of [-1.9, 1.9]) { const h = new Mesh(new BoxGeometry(.35, 1.5, n), matte(0xdfe4ff)); h.position.set(x, .6, 0); st.add(h) }
    st.position.copy(mid); st.lookAt(b); st.traverse(o => { if (o.isMesh) o.castShadow = o.receiveShadow = true }); s.add(st) }

  const doors = {}
  for (const [g, [x, y]] of Object.entries(P.GATES)) { const m = new Mesh(new CylinderGeometry(.9, .9, 3, 12), matte(WALL)); m.position.copy(v([x, y, P.UP + 1.5])); s.add(m); doors[g] = m }

  return { kind, r, s, cam, sun, zone, veil, isles, booths, doors, stamp, planes, v, INK, OURS, DIM, SHOP, WALL, matte }
}

// خط الطريق بزوايا مدوّرة
export function track(path) {
  const p = path.map(q => v([q[0], q[1], (q[2] || .5) + 1.1])), c = new CurvePath()
  let last = p[0]
  for (let i = 1; i < p.length; i++) {
    const a = p[i], b = p[i + 1]
    if (!b) { c.add(new LineCurve3(last, a)); break }
    const k = Math.min(3.2, a.distanceTo(p[i - 1]) / 2.2, a.distanceTo(b) / 2.2), x = a.clone().lerp(p[i - 1], k / a.distanceTo(p[i - 1])), y = a.clone().lerp(b, k / a.distanceTo(b))
    c.add(new LineCurve3(last, x)); c.add(new QuadraticBezierCurve3(x, a.clone(), y)); last = y
  }
  return c
}
export const T = { ConeGeometry, GreaterDepth, TubeGeometry, Mesh, MeshBasicMaterial, SphereGeometry, CylinderGeometry, RingGeometry, Vector3, Color, Group, MathUtils, DoubleSide }
