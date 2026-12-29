import { InstancedMesh, Matrix4, BackSide, CanvasTexture, Sprite, SpriteMaterial, Scene, PerspectiveCamera, WebGLRenderer, Color, Fog, HemisphereLight, DirectionalLight, Shape, ExtrudeGeometry, ShapeGeometry, Mesh, MeshStandardMaterial, MeshBasicMaterial, LineSegments, Line, LineBasicMaterial, EdgesGeometry, BufferGeometry, Float32BufferAttribute, Vector3, Vector2, Group, TubeGeometry, CurvePath, LineCurve3, QuadraticBezierCurve3, SphereGeometry, CylinderGeometry, ConeGeometry, BoxGeometry, PlaneGeometry, CapsuleGeometry, RingGeometry, CircleGeometry, PCFShadowMap, ShadowMaterial, GreaterDepth, OrthographicCamera, WebGLRenderTarget, DoubleSide, SRGBColorSpace, MathUtils } from 'three'
import * as P from './place.js'
import { concourse, rooms, steps } from './spots.js'

// ألوان المناطق: كل عمل له لون، كما في خرائط المطارات. الأرض غامقة والمبنى فاتح، فيُقرأ من أول نظرة
export const C = { night: 0x14181e, apron: 0x2a313b, road: 0x20262e, grass: 0x22362b, tree: 0x3f7a54, floor: 0xece6da, wall: 0xffffff, glass: 0x9cc3d8, side: 0x8fa5b3, off: 0xbdb9b0, offShop: 0xa7a39b,
  desk: 0xf5cf5e, deskOff: 0xe6ddc4, check: 0x7db7ea, stamp: 0xb795ec, shop: 0xf2a46c, gate: 0x86cf97, lounge: 0xcdb48a, route: 0xc4111e, find: 0x1673e6, wc: 0x79bdf0, food: 0xa8c46b, pharmacy: 0x62c08c, cars: 0xd29a94, info: 0xe58a84, aid: 0xe86a62, dark: 0x3b424c, steel: 0xc3c9cf, white: 0xfbfbf9, skin: 0x5d6673 }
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
  try { for (const type of [PCFShadowMap]) { r.shadowMap.type = type; if (look(true) > look(false) * .85 && px[0] > 8) { good = type; break } } } catch { }
  t.dispose(); r.shadowMap.enabled = good !== null; if (good !== null) r.shadowMap.type = good
  return good
}

export function build(canvas, small) {
  const r = new WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' })
  r.outputColorSpace = SRGBColorSpace
  r.shadowMap.enabled = true; r.shadowMap.autoUpdate = false; const kind = window.KHAZNA?.noShadow ? (r.shadowMap.enabled = false, null) : shade(r)
  const s = new Scene(); s.background = new Color(C.night); s.fog = new Fog(C.night, 500, 900)
  const cam = new PerspectiveCamera(26, 1, 5, 2500)
  s.add(new HemisphereLight(0xffffff, 0x4a4f57, 1.55))
  const sun = new DirectionalLight(0xfff4e2, 2.1); sun.position.set(-150, 260, 110); sun.castShadow = true
  Object.assign(sun.shadow.camera, { left: -210, right: 210, top: 200, bottom: -200, near: 20, far: 620 }); sun.shadow.mapSize.set(small ? 2048 : 3072, small ? 2048 : 3072); sun.shadow.bias = -.0006; sun.shadow.normalBias = .4; sun.shadow.radius = 3
  s.add(sun, sun.target)

  // أدوات الرسم
  // ما يُرسم يذهب إلى طابقه: فنخفي الطابق الأول حين ننظر إلى الأرضي
  const upper = new Group(), lower = new Group(); s.add(upper, lower); lower.visible = false; let into = s
  const mats = {}, M = (c, o) => o ? matte(c, o) : mats[c] ??= matte(c)
  const add = (g, m, p, ry = 0, cast = true) => { const x = new Mesh(g, m); x.position.copy(p); x.rotation.y = ry; x.castShadow = cast; x.receiveShadow = true; into.add(x); return x }
  const box = (w, h, d, c, x, y, z, ry = 0, o) => add(new BoxGeometry(w, h, d), M(c, o), v([x, y, z + h / 2]), ry)
  const slab = (pts, h, z, color, { side = color, cast = true, ...o } = {}) => {
    const g = new ExtrudeGeometry(flat(pts), { depth: h, bevelEnabled: false }); g.rotateX(-Math.PI / 2)
    const m = new Mesh(g, [matte(color, o), matte(side, o)]); m.position.y = z; m.castShadow = cast; m.receiveShadow = true; into.add(m); return m
  }
  const turn = (a, b) => Math.atan2(b[1] - a[1], b[0] - a[0])
  const edges = (pts, skip, f) => pts.forEach((a, i) => { if (skip.includes(i)) return; const b = pts[(i + 1) % pts.length]; f(a, b, Math.hypot(b[0] - a[0], b[1] - a[1]), turn(a, b), i) })
  const rim = (pts, z, o, color = C.white, skip = []) => { const g = new Group(), mat = new MeshBasicMaterial({ color, transparent: true, opacity: o }); edges(pts, skip, (a, b, n, t) => { const m = new Mesh(new BoxGeometry(n + .4, .45, .45), mat); m.position.copy(v([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z])); m.rotation.y = t; g.add(m) }); into.add(g); return g }
  // جدار أبيض منخفض، أو زجاج شفاف نرى من خلاله
  const wall = (pts, z, h, skip = [], glass = false) => edges(pts, skip, (a, b, n, t) => {
    const m = add(new BoxGeometry(n + .5, h, .5), glass ? M(C.glass, { transparent: true, opacity: .3, roughness: .2 }) : M(C.wall), v([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z + h / 2]), t, !glass)
    if (glass) m.receiveShadow = false
  })
  // أشياء كثيرة متشابهة برسمة واحدة: كراسٍ وناس وأعمدة
  const many = (g, color, list) => { const m = new InstancedMesh(g, M(color), list.length), t = new Matrix4(); list.forEach(([x, y, z, ry = 0, k = 1], i) => { t.makeRotationY(ry).scale(new Vector3(k, k, k)).setPosition(v([x, y, z])); m.setMatrixAt(i, t) }); m.castShadow = m.receiveShadow = true; into.add(m); return m }
  let seed = 11; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
  const inside = ([x, y], q) => { let c = false; for (let i = 0, j = q.length - 1; i < q.length; j = i++) { const [a, b] = q[i], [d, e] = q[j]; if ((b > y) !== (e > y) && x < (d - a) * (y - b) / (e - b) + a) c = !c } return c }

  // الأرض: ساحة الطائرات شمالًا، والشارع والعشب جنوبًا
  const paint = (pts, y, color) => { const m = new Mesh(new ShapeGeometry(flat(pts)), new MeshBasicMaterial({ color })); m.rotation.x = -Math.PI / 2; m.position.y = y; s.add(m); return m }
  const land = new Mesh(new PlaneGeometry(1600, 1600), new ShadowMaterial({ color: 0x000000, opacity: .42 })); land.rotation.x = -Math.PI / 2; land.position.y = -.05; land.receiveShadow = true; s.add(land)
  paint([[-190, 60], [-120, 20], [-86, 12], [-40, 38], [-8, 48], [22, 53], [52, 40], [132, 0], [330, -96], [330, 190], [-190, 190]], -.3, C.apron)
  paint([[-160, -190], [-96, -142], [-52, -56], [58, -34], [72, -36], [104, -52], [330, -165], [330, -260], [-160, -260]], -.5, C.grass)
  const street = [[-96, -142], [-52, -56], [58, -34], [72, -36], [104, -52], [330, -165], [330, -186], [70, -57], [-40, -79], [-78, -152]]
  paint(street, -.4, C.road)
  const mark = (a, b, w, color, y = -.3) => { const n = Math.hypot(b[0] - a[0], b[1] - a[1]), m = new Mesh(new PlaneGeometry(n, w), new MeshBasicMaterial({ color })); m.rotation.order = 'YXZ'; m.rotation.set(-Math.PI / 2, turn(a, b), 0); m.position.copy(v([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, y])); s.add(m) }
  const dashes = (a, b, len, gap, w, color) => { const n = Math.hypot(b[0] - a[0], b[1] - a[1]), at = d => [a[0] + (b[0] - a[0]) * d / n, a[1] + (b[1] - a[1]) * d / n]; for (let d = 0; d + len < n; d += len + gap) mark(at(d), at(d + len), w, color) }
  dashes([-87, -146], [-46, -67], 4, 4, .45, 0x74808d); dashes([-46, -67], [66, -45], 4, 4, .45, 0x74808d); dashes([70, -46], [330, -176], 4, 4, .45, 0x74808d)
  for (const [x, y, a, b] of P.stands) dashes([x, y], [a, b], 6, 3, .5, 0xd9b84a)
  // ممر المشاة أمام المدخل
  for (let i = 0; i < 6; i++) mark([-84 + i * .85, -121 + i * 1.65], [-74.5 + i * .85, -126 + i * 1.65], .85, 0xe9ecef, -.25)

  const plane = ([x, y, a, b], tail, k = 1) => {
    const g = new Group(), white = matte(0xf4f5f6, { roughness: .5 }), at = Math.atan2(y - b, x - a)
    const body = new Mesh(new CapsuleGeometry(1.95, 30, 8, 18), white); body.rotation.z = Math.PI / 2; body.position.y = 3.6; g.add(body)
    const wing = new Mesh(new ExtrudeGeometry(flat([[3, 0], [-5, 17], [-7.6, 17], [-4.5, 0], [-7.6, -17], [-5, -17]]), { depth: .5, bevelEnabled: false }), matte(0xd9dde1)); wing.rotation.x = -Math.PI / 2; wing.position.y = 2.7; g.add(wing)
    const back = new Mesh(new ExtrudeGeometry(flat([[-13.5, 0], [-16.5, 6], [-18, 6], [-16.8, 0], [-18, -6], [-16.5, -6]]), { depth: .4, bevelEnabled: false }), white); back.rotation.x = -Math.PI / 2; back.position.y = 4.4; g.add(back)
    const fin = new Mesh(new ExtrudeGeometry(flat([[-11.5, 0], [-16, 7], [-18.4, 7], [-16.6, 0]]), { depth: .4, bevelEnabled: false }), matte(tail)); fin.position.set(0, 5, -.2); g.add(fin)
    const win = new Mesh(new BoxGeometry(24, .45, 3.96), matte(0x39424d)); win.position.set(-1, 4.2, 0); g.add(win)
    const nose = new Mesh(new BoxGeometry(1.6, .7, 2.4), matte(0x39424d)); nose.position.set(15.6, 4.5, 0); g.add(nose)
    for (const z of [-6, 6]) { const e = new Mesh(new CylinderGeometry(1.15, .95, 3.6, 14), matte(0xb9c0c7)); e.rotation.z = Math.PI / 2; e.position.set(-.3, 1.6, z); g.add(e) }
    g.traverse(o => { if (o.isMesh) o.castShadow = true }); g.scale.setScalar(k); g.rotation.y = at
    const d = 21 * k; g.position.copy(v([x - Math.cos(at) * d, y - Math.sin(at) * d])); s.add(g); return g
  }
  const planes = P.stands.map((p, i) => plane(p, [0xc4111e, 0x2f6db5, 0xe0a32e, 0x2f8f6b, 0x7a4fb0][i % 5]))
  // حافلات تنقل الركاب إلى الطائرات، وسيارات أمام الواجهة
  const bus = (x, y, t) => { box(11, 2.7, 2.9, 0xf4f5f6, x, y, .4, t); box(10.4, 1.1, 3, 0x39424d, x, y, 1.6, t); box(11.1, .35, 3, 0xe0a32e, x, y, .9, t) }
  bus(66, 31, -.45); bus(100, 15, -.45); bus(24, 58, .1); bus(-66, 22, .9)
  const car = (x, y, t, c, taxi) => { box(4.3, .9, 1.9, c, x, y, .25, t); box(2.3, .75, 1.7, 0x39424d, x, y, 1.15, t); if (taxi) box(.8, .35, .5, 0xf5cf5e, x, y, 1.9, t) }
  const row = turn([-96, -142], [-52, -56])
  for (let i = 0; i < 7; i++) car(-81 + i * 3.6 - 1, -139 + i * 7, row, i % 3 ? 0xf4f5f6 : 0x5b6876, i % 3 !== 0)
  for (let i = 0; i < 8; i++) car(-28 + i * 9, -57.5 + i * 1.7, .19, [0x7d8b99, 0xc4111e, 0xf4f5f6, 0x2f6db5][i % 4], false)
  const trees = []; for (let i = 0; i < 46; i++) { const f = i / 46; trees.push(i < 16 ? [-74 + f * 80 + rnd() * 3, -164 + f * 230 + rnd() * 3, 0] : [-34 + (i - 16) * 5.4 + rnd() * 2, -91 + (i - 16) * .95 + rnd() * 5, 0]) }
  many(new CylinderGeometry(.35, .45, 2.4, 6).translate(0, 1.2, 0), 0x6b5a48, trees); many(new SphereGeometry(2.3, 10, 8).translate(0, 3.7, 0), C.tree, trees.map(t => [...t, 0, .75 + rnd() * .5]))

  // الطابق الأرضي: قاعة التسجيل مفتوحة السقف
  slab(P.hall, .5, 0, C.floor, { side: C.side })
  wall(P.hall, .5, 3.4, [2, 5, 6]); wall(P.hall, .5, 3, [0, 1, 3, 4, 5, 6], true)
  slab(P.cafe, .25, .5, C.shop)
  // المقهى المفتوح طول الليل: طاولة خدمة ورفوف
  box(12, 1.2, 1.2, C.dark, -86.2, -61.6, .7, turn([-91, -68], [-81, -55]))
  // المدخل: مظلة وباب زجاجي
  { const t = turn([-107.2, -137.7], [-66.7, -73.9]); box(11, .5, 7, C.route, -87.6, -113.8, 5.2, t); for (const [x, y] of [[-88, -119.5], [-82.6, -111]]) box(.5, 5, .5, C.steel, x, y, .1); box(7, 3.6, .4, C.glass, -90.5, -111.4, .5, t, { transparent: true, opacity: .5 }) }
  const isles = {}
  for (const [k, q] of Object.entries(P.desks)) {
    const [a, b, c, e] = q, t = turn(a, b), mid = (p, o, f) => [p[0] + (o[0] - p[0]) * f, p[1] + (o[1] - p[1]) * f], base = slab(q, .3, .5, C.desk), bits = [], n = 11
    // حزام الحقائب في الوسط، والمكاتب على الجانبين وفوق كل مكتب شاشته
    const l0 = mid(a, e, .5), l1 = mid(b, c, .5); box(Math.hypot(l1[0] - l0[0], l1[1] - l0[1]) - 1, .8, 2, C.dark, (l0[0] + l1[0]) / 2, (l0[1] + l1[1]) / 2, .8, t)
    const across = Math.atan2(e[1] - a[1], e[0] - a[0]), ox = Math.cos(across), oy = Math.sin(across)
    for (const [p, o, sgn] of [[a, b, 1], [e, c, -1]]) for (let i = 0; i < n; i++) {
      const [x, y] = mid(p, o, (i + .5) / n), dx = ox * sgn, dy = oy * sgn
      bits.push(box(1.35, 1.15, .75, C.white, x + dx * .9, y + dy * .9, .8, t)); box(1.2, .75, .12, 0x222a34, x + dx * 1.6, y + dy * 1.6, 2.9, t); box(.1, 2.2, .1, C.steel, x + dx * 1.6, y + dy * 1.6, .8, t)
    }
    isles[k] = [base, bits]
  }
  // أجهزة التسجيل الذاتي قرب المدخل
  for (let i = 0; i < 5; i++) { const x = -101.5 + i * 1.6, y = -119.5 + i * 2.9; box(.7, 1.5, .5, C.route, x, y, .5, .5); box(.55, .5, .1, 0x222a34, x, y, 1.6, .5) }

  // الطابق الأرضي خارج قاعة التسجيل: الممر العام وما حوله
  into = lower
  slab(P.body, .3, 0, 0xb9bcc0, { side: C.side }); slab(P.body.slice(0, 1).concat(P.body.slice(1)), .1, .2, 0xb9bcc0, { cast: false }); wall(P.body, .3, 2.2, [22, 23, 24, 25], true)
  slab(concourse, .3, .25, C.floor, { cast: false }); rim(concourse, .6, .8)
  for (const [k, q] of rooms) {
    const c = C[{ cafe: 'food', shop: 'shop', desk: 'cars' }[k] || k]; slab(q, .25, .4, c, { cast: false })
    const cx = q.reduce((n, p) => n + p[0], 0) / q.length, cy = q.reduce((n, p) => n + p[1], 0) / q.length, inn = q.map(([x, y]) => [cx + (x - cx) * .95, cy + (y - cy) * .95])
    edges(inn, [], (a, b, n, t, i) => { if (n > 2.5 && i % 2 === 0) box(n, 2.1, .3, C.wall, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, .6, t) })
  }
  for (const [a, b] of steps) { const n = Math.hypot(b[0] - a[0], b[1] - a[1]); box(4.6, 1.1, n, C.steel, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, .5, turn(a, b) + Math.PI / 2); box(3.6, .5, n - 1, C.dark, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 1.4, turn(a, b) + Math.PI / 2) }
  { const l = []; for (let i = 0; i < 260; i++) { const x = -60 + rnd() * 180, y = -58 + rnd() * 60; if (inside([x, y], concourse) && !rooms.some(([, q]) => inside([x, y], q)) && rnd() < .5) l.push([x, y, .5, rnd() * 6, .95]) } many(new CapsuleGeometry(.3, .75, 3, 7).translate(0, .72, 0), 0x4b5866, l); many(new SphereGeometry(.24, 8, 6).translate(0, 1.62, 0), 0xd9b79a, l) }

  // الطابق الأول: كتلة بواجهة زجاجية
  into = upper
  slab(P.body, P.UP - .3, 0, C.floor, { side: C.side })
  { const posts = []; edges(P.body, [22, 23, 24, 25], (a, b, n, t) => { for (let d = 2; d < n; d += 4) posts.push([a[0] + (b[0] - a[0]) * d / n, a[1] + (b[1] - a[1]) * d / n, 0, -t]) }); many(new BoxGeometry(.3, P.UP - .3, .5).translate(0, (P.UP - .3) / 2, 0), C.white, posts) }
  rim(P.body, P.UP, 1, C.white, [22, 23, 24, 25]); wall(P.body, P.UP, 2.6, [22, 23, 24, 25], true)
  const zone = {}, veil = {}
  const clear = (k, q, color) => { const m = slab(q, .5, P.UP - .5, color, { transparent: true, cast: false }); m.material.forEach(x => x.opacity = 0); m.renderOrder = 2; const e = rim(q, P.UP + .1, .5); veil[k] = { m, e, o: 1, want: 1 } }
  clear('glass', P.glass, C.off); clear('strip', P.strip, C.floor)
  const tint = { land: C.floor, check: C.check, after: C.stamp }
  for (const [k, q] of Object.entries(P.ours)) zone[k] = slab(q, .3, P.UP - .28, tint[k], { cast: false })
  for (const [k, q] of Object.entries(P.wings)) zone[k] = slab(q, .3, P.UP - .29, C.off, { cast: false })
  // حول الختم أرض بنفسجية
  const pass = [[45.5, -.4], [50, 2], [55, .6], [60.5, 12.6], [55, 15.8], [46, 20.5], [39.5, 10.5]]; slab(pass, .3, P.UP - .26, C.stamp, { cast: false }); slab(P.block, 2.3, P.UP, C.white)
  for (const q of P.wash) { slab(q, .3, P.UP, C.wc, { cast: false }); edges(q, [], (a, b, n, t, i) => { if (n > 2.5 && i % 2 === 0) box(n, 2.3, .3, C.wall, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, P.UP + .2, t) }) }
  slab(P.lounge, .35, P.UP, C.lounge, { cast: false }); wall(P.lounge, P.UP + .3, 2.2, [6, 7])
  // المحلات: أرض وجدار خلفي ورفوف ملوّنة، فتُعرف من بعيد
  const booths = { west: [], east: [] }
  for (const k of ['west', 'east']) for (const q of P.shops[k]) {
    const m = slab(q, .3, P.UP, C.shop, { cast: false }); booths[k].push(m)
    const cx = q.reduce((n, p) => n + p[0], 0) / q.length, cy = q.reduce((n, p) => n + p[1], 0) / q.length, inn = q.map(([x, y]) => [cx + (x - cx) * .93, cy + (y - cy) * .93])
    edges(inn, [], (a, b, n, t, i) => { if (n < 3.5) return; if (i % 2 === 0) box(n, 2.5, .35, C.wall, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, P.UP + .3, t); else for (let d = 2; d < n - 1; d += 3.4) { const x = a[0] + (b[0] - a[0]) * d / n, y = a[1] + (b[1] - a[1]) * d / n; if (inside([x, y], q)) box(1.9, .9 + rnd() * .9, .8, [0xc4111e, 0xe0a32e, 0x2f6db5, 0x2f8f6b, 0xf4f5f6][Math.floor(rnd() * 5)], x + (cx - x) * .1, y + (cy - y) * .1, P.UP + .3, t) } })
  }
  // التفتيش: سير أسود يمر في نفق الأشعة، وبجانبه بوابة العبور
  for (const [a, b] of P.belts) {
    const n = Math.hypot(b[0] - a[0], b[1] - a[1]), t = turn(a, b), at = f => [a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f], nx = -(b[1] - a[1]) / n, ny = (b[0] - a[0]) / n
    box(n, .9, 1.6, C.steel, ...at(.5), P.UP, t); box(n - .4, .12, 1.2, 0x222a34, ...at(.5), P.UP + .9, t); box(4.4, 2.1, 2.7, 0x2f6db5, ...at(.5), P.UP + .35, t); box(4.5, .7, 1.3, 0x14181e, ...at(.5), P.UP + 1, t)
    for (const f of [.12, .25, .74, .88]) box(1, .28, .8, [0xf4f5f6, 0xe0a32e, 0xc4111e, 0x5b6876][Math.floor(f * 4)], ...at(f), P.UP + 1.02, t)
    const [gx, gy] = at(.5), px = gx + nx * -2.9, py = gy + ny * -2.9
    for (const o of [-.75, .75]) box(.5, 2.7, .25, C.white, px + nx * o, py + ny * o, P.UP, t); box(.5, .3, 1.8, C.white, px, py, P.UP + 2.6, t)
  }
  // أكشاك ختم الجواز: زجاج وسقف بنفسجي
  const stamp = P.booths.map(([x, y]) => { const t = Math.atan2(4.4, 2.8) + Math.PI / 2; box(3.3, 1.1, 1.7, C.white, x, y, P.UP, t); box(3.1, 1.3, 1.5, C.glass, x, y, P.UP + 1.1, t, { transparent: true, opacity: .45 }); return box(3.6, .3, 2, 0x7a4fb0, x, y, P.UP + 2.4, t) })
  // السلم الكهربائي: سلمان بدرجات ودرابزين زجاجي
  into = s
  { const a = v([-92.3, -88.5, .5]), b = v([-83.4, -68, P.UP]), n = a.distanceTo(b), st = new Group(), mid = a.clone().lerp(b, .5)
    const ramp = new Mesh(new BoxGeometry(4.6, .5, n), M(C.steel)); st.add(ramp)
    for (const x of [-1.15, 1.15]) for (let i = 1; i < 26; i++) { const l = new Mesh(new BoxGeometry(1.8, .16, .5), M(C.dark)); l.position.set(x, .32, (i / 26 - .5) * n); st.add(l) }
    for (const x of [-2.3, 0, 2.3]) { const h = new Mesh(new BoxGeometry(.12, 1.5, n), M(C.glass, { transparent: true, opacity: .45 })); h.position.set(x, .9, 0); st.add(h); const g = new Mesh(new BoxGeometry(.28, .22, n), M(0x222a34)); g.position.set(x, 1.7, 0); st.add(g) }
    st.position.copy(mid); st.lookAt(b); st.traverse(o => { if (o.isMesh) o.castShadow = o.receiveShadow = true }); s.add(st) }
  into = upper

  // البوابات: باب زجاجي ومكتب، وأمامها صفوف مقاعد
  const doors = {}, seats = [], list = Object.entries(P.GATES).map(([g, p]) => [+g, p])
  for (const [g, [x, y]] of list) {
    const o = list.find(l => l[0] === (g === 24 || g === 11 || g === 16 ? g - 1 : g + 1))[1], t = turn([x, y], o), [ix, iy] = P.inward(g), dx = ix - x, dy = iy - y, n = Math.hypot(dx, dy), ux = dx / n, uy = dy / n
    doors[g] = box(3, 2.9, .45, C.gate, x, y, P.UP, t); box(1.7, 1.05, .8, C.white, x + ux * 1.9 - uy * 2.2, y + uy * 1.9 + ux * 2.2, P.UP, t)
    for (const back of [6.4, 8]) for (let i = -2; i <= 2; i++) { const px = x + ux * back - uy * i * 1.05, py = y + uy * back + ux * i * 1.05; if (inside([px, py], P.body) && ![...P.shops.west, ...P.shops.east, P.lounge].some(q => inside([px, py], q))) seats.push([px, py, P.UP, -t]) }
  }
  many(new BoxGeometry(.85, .22, .8).translate(0, .5, 0), 0x2f4a66, seats); many(new BoxGeometry(.85, .8, .14).translate(0, .9, .35), 0x3b5c7e, seats)

  // ناس صغار يعطون الحجم: طابور أمام المكاتب، وأمام التفتيش، وعلى المقاعد وبين المحلات
  const folk = [[], [], [], [], [], [], [], []], who = (x, y, z, k = 1) => folk[Math.floor(rnd() * 4) + (z < 1 ? 4 : 0)].push([x, y, z, rnd() * 6, k * (.92 + rnd() * .16)])
  for (const q of Object.values(P.desks)) { const [a, b, c, e] = q, ax = Math.atan2(e[1] - a[1], e[0] - a[0]); for (const [p, o, g] of [[a, b, -1], [e, c, 1]]) for (let i = 0; i < 11; i++) for (let d = 0; d < 3; d++) if (rnd() < .42) { const f = (i + .5) / 11, x = p[0] + (o[0] - p[0]) * f + Math.cos(ax) * g * (1.6 + d * 1.5), y = p[1] + (o[1] - p[1]) * f + Math.sin(ax) * g * (1.6 + d * 1.5); if (inside([x, y], P.hall)) who(x, y, .5) } }
  for (const [a, b] of P.belts) { const n = Math.hypot(b[0] - a[0], b[1] - a[1]), ux = (b[0] - a[0]) / n, uy = (b[1] - a[1]) / n; for (let i = 0; i < 5; i++) who(a[0] - ux * (1.5 + i * 1.4) + uy * 2.6, a[1] - uy * (1.5 + i * 1.4) - ux * 2.6, P.UP) }
  for (const p of seats) if (rnd() < .3) who(p[0], p[1], P.UP + .35, .82)
  for (let i = 0; i < 260; i++) { const x = -110 + rnd() * 235, y = -60 + rnd() * 100; if ([P.ours.after, P.wings.east, P.wings.west].some(q => inside([x, y], q)) && !P.booths.some(b => Math.hypot(b[0] - x, b[1] - y) < 3) && ![...P.wash, P.block].some(q => inside([x, y], q)) && rnd() < .5) who(x, y, P.UP) }
  folk.forEach((l, i) => { into = i > 3 ? s : upper; if (l.length) { many(new CapsuleGeometry(.3, .75, 3, 7).translate(0, .72, 0), [0x4b5866, 0x8a4b52, 0x3f6b86, 0x7b7062][i % 4], l); many(new SphereGeometry(.24, 8, 6).translate(0, 1.62, 0), 0xd9b79a, l) } })

  return { kind, upper, lower, r, s, cam, sun, zone, veil, isles, booths, doors, stamp, planes, v, matte }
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
export const T = { BackSide, ConeGeometry, GreaterDepth, TubeGeometry, Mesh, MeshBasicMaterial, SphereGeometry, CylinderGeometry, RingGeometry, Vector3, Color, Group, MathUtils, DoubleSide, CircleGeometry, Shape, ShapeGeometry }
