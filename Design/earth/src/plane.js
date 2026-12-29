import { AdditiveBlending, BufferAttribute, BufferGeometry, CanvasTexture, Color, DoubleSide, Group, Mesh, MeshBasicMaterial, MeshStandardMaterial, PlaneGeometry, SRGBColorSpace, Sprite, SpriteMaterial } from 'three'

// طائرة ركاب بمحركين، بالأمتار. الأنف إلى +س، والجناح الأيمن إلى +ع. بلا شعار أي شركة
const curve = (l, t) => { // منحنى ناعم يمر بكل النقاط
  const n = l.length - 1, f = Math.min(n - 1e-6, t * n), i = Math.floor(f), u = f - i, p = k => l[Math.max(0, Math.min(n, k))]
  return p(i).map((_, c) => { const a = p(i - 1)[c], b = p(i)[c], d = p(i + 1)[c], e = p(i + 2)[c]; return .5 * (2 * b + (d - a) * u + (2 * a - 5 * b + 4 * d - e) * u * u + (3 * b - a - 3 * d + e) * u * u * u) })
}
function mesh(P, I, mat, U) { const g = new BufferGeometry(); g.setAttribute('position', new BufferAttribute(new Float32Array(P), 3)); if (U) g.setAttribute('uv', new BufferAttribute(new Float32Array(U), 2)); g.setIndex(I); g.computeVertexNormals(); return new Mesh(g, mat) }

function tube(st, rings, seg, mat, cx = 0, cy = 0, cz = 0) {
  const P = [], I = [], U = []
  for (let i = 0; i <= rings; i++) { const [x, r, y] = curve(st, i / rings); for (let j = 0; j <= seg; j++) { const a = j / seg * Math.PI * 2; P.push(cx + x, cy + y + Math.cos(a) * Math.max(r, .01), cz + Math.sin(a) * Math.max(r, .01)); U.push(i / rings, j / seg) } }
  for (let i = 0; i < rings; i++) for (let j = 0; j < seg; j++) { const a = i * (seg + 1) + j, b = a + seg + 1; I.push(a, a + 1, b, b, a + 1, b + 1) }
  return mesh(P, I, mat, U)
}
/** جناح من مقاطع: [ع، بداية الحافة س، العرض، ص، السماكة] */
function wing(sec, mat, side = 1, up = false) {
  const foil = [[0, 0], [.03, .34], [.12, .47], [.32, .5], [.6, .33], [1, .03], [1, -.03], [.6, -.22], [.32, -.36], [.12, -.36], [.03, -.26]], m = foil.length, P = [], I = []
  for (const [z, x, c, y, t] of sec) for (const [a, b] of foil) { const u = x - a * c, w = b * t; up ? P.push(u, y, w * side) : P.push(u, y + w, z * side) }
  for (let i = 0; i < sec.length - 1; i++) for (let j = 0; j < m; j++) { const a = i * m + j, b = i * m + (j + 1) % m, c = a + m, d = b + m; side > 0 !== up ? I.push(a, c, b, b, c, d) : I.push(a, b, c, b, d, c) }
  const e = (sec.length - 1) * m; for (let j = 1; j < m - 1; j++) I.push(e, e + j, e + j + 1, e, e + j + 1, e + j)
  const g = mesh(P, I, mat); g.geometry = g.geometry.toNonIndexed(); g.geometry.computeVertexNormals(); return g
}
function skin(tail) {
  const c = document.createElement('canvas'); c.width = 2048; c.height = 512; const g = c.getContext('2d'), X = m => (19 - m) / 39 * 2048, Y = d => d / 360 * 512
  g.fillStyle = '#f6f7f9'; g.fillRect(0, 0, 2048, 512)
  g.fillStyle = '#c9ced6'; g.fillRect(0, Y(128), 2048, Y(104))                                   // البطن
  for (const s of [1, -1]) {
    const y = d => s > 0 ? Y(d) : Y(360 - d)
    g.fillStyle = tail; g.fillRect(X(16.4), y(104) - 3, X(-19) - X(16.4), 6)
    g.fillStyle = '#27303d'
    for (let m = 12.6; m > -11.6; m -= .53) if (Math.abs(m - 1.2) > .35) { g.beginPath(); g.roundRect(X(m), y(80) - 8, 12, 16, 5); g.fill() }
    g.strokeStyle = '#8e97a4'; g.lineWidth = 2.5; for (const m of [14.6, -13]) g.strokeRect(X(m), y(88) - 24, 42, 48)
    g.fillStyle = '#1a222d'; g.beginPath(); g.moveTo(X(17.3), y(24)); g.lineTo(X(16.3), y(18)); g.lineTo(X(15.5), y(52)); g.lineTo(X(16.6), y(66)); g.closePath(); g.fill()
  }
  g.fillStyle = '#1a222d'; for (const a of [0, 512]) { g.beginPath(); g.moveTo(X(17.4), a - 34); g.lineTo(X(16.4), a - 26); g.lineTo(X(16.4), a + 26); g.lineTo(X(17.4), a + 34); g.closePath(); g.fill() }
  const t = new CanvasTexture(c); t.colorSpace = SRGBColorSpace; t.anisotropy = 4; return t
}
function dot(color, size) {
  const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'), r = g.createRadialGradient(32, 32, 0, 32, 32, 32)
  r.addColorStop(0, '#fff'); r.addColorStop(.18, color); r.addColorStop(1, 'rgba(0,0,0,0)'); g.fillStyle = r; g.fillRect(0, 0, 64, 64)
  const s = new Sprite(new SpriteMaterial({ map: new CanvasTexture(c), blending: AdditiveBlending, depthWrite: false, transparent: true })); s.scale.setScalar(size); return s
}

export function craft(tail = '#eab54e') {
  const g = new Group(), white = new MeshStandardMaterial({ color: '#eef0f3', roughness: .42, metalness: .05, side: DoubleSide }), grey = new MeshStandardMaterial({ color: '#c3c9d1', roughness: .5, metalness: .12, side: DoubleSide })
  const gold = new MeshStandardMaterial({ color: tail, emissive: '#6b4508', roughness: .42, metalness: .12, side: DoubleSide }), dark = new MeshStandardMaterial({ color: '#1b1f26', roughness: .8, side: DoubleSide }), steel = new MeshStandardMaterial({ color: '#8d949e', roughness: .35, metalness: .6, side: DoubleSide })
  const body = new MeshStandardMaterial({ map: skin(tail), roughness: .4, metalness: .04 })
  g.add(tube([[19, .02, -.5], [18.5, .66, -.44], [17.6, 1.16, -.3], [16.3, 1.6, -.14], [14.6, 1.9, -.03], [12.6, 1.98, 0], [8, 1.98, 0], [3, 1.98, 0], [-2, 1.98, 0], [-7, 1.98, 0], [-10, 1.9, .08], [-13, 1.56, .4], [-16, 1.02, .88], [-18.4, .52, 1.26], [-20, .06, 1.5]], 70, 32, body))
  for (const s of [1, -1]) {
    g.add(wing([[1.2, 4.0, 8.0, -1.05, 1.15], [2.2, 3.4, 7.2, -.98, 1.0], [6.3, 1.1, 4.4, -.62, .58], [11, -1.35, 2.95, -.1, .36], [15.6, -3.75, 1.65, .42, .2]], grey, s))
    g.add(wing([[15.6, -3.75, 1.65, .42, .2], [16.5, -4.35, 1.4, .72, .17], [17.0, -5.0, 1.12, 1.45, .13], [17.25, -5.75, .7, 2.6, .08]], white, s))
    g.add(wing([[.3, -14.4, 3.7, 1.15, .42], [6.2, -17.9, 1.4, 1.62, .15]], grey, s))
    g.add(tube([[4.9, 1.02, 0], [4.75, 1.17, 0], [4.0, 1.28, 0], [2.6, 1.27, 0], [1.0, 1.08, .02], [.2, .92, .04]], 24, 26, white, 0, -2.2, 5.75 * s))
    g.add(tube([[4.62, .02, 0], [4.5, .5, 0], [4.45, 1.0, 0], [4.4, 1.1, 0]], 6, 26, dark, 0, -2.2, 5.75 * s))
    g.add(tube([[.5, .74, 0], [-.4, .6, 0], [-1.3, .3, 0], [-1.7, .02, 0]], 8, 20, steel, 0, -2.16, 5.75 * s))
    g.add(wing([[5.75, 3.2, 4.4, -1.2, .4], [5.75, 1.6, 3.2, -.72, .3]], grey, s, false))
    const p = wing([[0, 3.6, 5.0, -1.35, .34], [0, 1.5, 3.4, -.66, .3]], grey, 1, true); p.position.z = 5.75 * s; g.add(p)
  }
  g.add(wing([[0, -10.2, 7.4, 1.45, .5], [0, -11.9, 5.9, 2.4, .46], [0, -16.9, 2.35, 7.9, .2]], gold, 1, true))
  const l = dot('#ff3b30', 2.5), r = dot('#34e070', 2.5), w = dot('#ffffff', 3.6), b = dot('#ff4438', 3.2)
  l.position.set(-4.6, 1.2, -17.1); r.position.set(-4.6, 1.2, 17.1); w.position.set(-20.2, 1.6, 0); b.position.set(1, 2.3, 0); g.add(l, r, w, b)
  g.userData.blink = ms => { w.material.opacity = ms % 1400 < 90 || (ms % 1400 > 190 && ms % 1400 < 270) ? 1 : .12; b.material.opacity = (ms + 500) % 1500 < 160 ? 1 : 0 }
  g.traverse(o => { o.renderOrder = o.isSprite ? 12 : 11; o.frustumCulled = false })
  return g
}
/** ظلها على الأرض */
export function shade() {
  const c = document.createElement('canvas'); c.width = c.height = 256; const g = c.getContext('2d'), k = 256 / 52, X = x => 128 + x * k, Y = z => 128 + z * k
  g.filter = 'blur(5px)'; g.fillStyle = '#000'
  const poly = l => { g.beginPath(); l.forEach(([x, z], i) => i ? g.lineTo(X(x), Y(z)) : g.moveTo(X(x), Y(z))); g.closePath(); g.fill() }
  g.beginPath(); g.ellipse(X(-.5), Y(0), 19.5 * k, 2.3 * k, 0, 0, 7); g.fill()
  for (const s of [1, -1]) { poly([[4, 1 * s], [-4, 16.8 * s], [-5.6, 16.8 * s], [-3.6, 6 * s], [-4.6, 1 * s]]); poly([[-14.2, 0], [-18, 6.2 * s], [-19.4, 6.2 * s], [-18.4, 0]]) }
  const t = new CanvasTexture(c), m = new Mesh(new PlaneGeometry(52, 52), new MeshBasicMaterial({ map: t, transparent: true, opacity: .5, depthWrite: false, color: new Color('#02060f') }))
  m.renderOrder = 5; m.frustumCulled = false; return m
}
