import { BufferAttribute, BufferGeometry, Frustum, GLSL3, LinearFilter, LinearMipmapLinearFilter, Matrix4, Mesh, ShaderMaterial, Sphere, Texture, Vector3, Vector4 } from 'three'
import { R, D, at, clamp } from './geo.js'

const DEEP = 13, KEEP = 170
const key = (z, x, y) => z * 67108864 + x * 8192 + y
const latOf = (y, n) => Math.atan(Math.sinh(Math.PI * (1 - 2 * y / n))) / D

export const AIR = /* glsl */`
uniform vec3 uSun; uniform vec3 uEye; uniform float uHigh;
const vec3 RAY = vec3(.030, .066, .150);
float mass(float s) { float e = max(0., asin(clamp(s, -1., 1.)) * 57.2958); return 1. / (max(s, 0.) + .15 * pow(e + 3.885, -1.253)); }
vec3 glow(float m, float day) { return (1. - exp(-m * RAY)) * mix(vec3(.05, .07, .13), vec3(.80, .89, .985), day); }`

const vert = /* glsl */`
uniform vec4 uv4; out vec2 vUv; out vec3 vN; out vec3 vW;
void main() { vUv = uv * uv4.zw + uv4.xy; vN = normal; vec4 w = modelMatrix * vec4(position, 1.); vW = w.xyz; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }`
const frag = /* glsl */`
precision highp float; uniform sampler2D map; uniform float uIce; in vec2 vUv; in vec3 vN; in vec3 vW; out vec4 o; ${AIR}
float hash(vec3 p) { p = fract(p * .3183099 + .1); p *= 17.; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3. - 2. * f); return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y), mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
void main() {
  vec3 n = normalize(vN), v = normalize(uEye - vW);
  vec3 c = uIce > .5 ? vec3(.80, .86, .92) : texture(map, vUv).rgb;
  float up = dot(n, uSun), day = smoothstep(-.10, .12, up), wet = smoothstep(.03, .13, c.b - max(c.r, c.g * .9));
  // موج خفيف يظهر حين نقترب، ولمعة الشمس على البحر
  float t = length(uEye - vW), w1 = 1. - smoothstep(120., 900., t), wave = wet > .01 && w1 > 0. ? (noise(vW * .55) + noise(vW * 1.7) * .6 + noise(vW * 5.) * .35 * (1. - smoothstep(40., 260., t)) - .95) * w1 : 0.;
  c += c * wave * wet * .16;
  vec3 h = normalize(v + uSun); float s = max(dot(n, h), 0.);
  float shine = (pow(s, 420.) * .5 * (1. + wave * 1.6) + pow(s, 40.) * .22 * (1. + wave * .9)) * wet * smoothstep(0., .12, up);
  c = c * mix(vec3(.36, .42, .60), vec3(1.05), day);
  c += shine * vec3(1., .94, .82);
  // هواء بيننا وبين الأرض: يزيد كلما مال النظر
  float a = mass(max(dot(n, v), .0)) - 1.; a *= .62 * (1. - exp(-uHigh / 9.));
  float f = 1. - exp(-a * .118);
  c = mix(c, glow(26., day), f);
  o = vec4(c, 1.);
}`

export class Ground {
  constructor(scene, keys, base, shared) {
    this.scene = scene; this.base = base; this.shared = shared
    this.have = new Set(keys); this.deep = new Set()
    for (const k of keys) { let z = Math.floor(k / 67108864), r = k % 67108864, x = Math.floor(r / 8192), y = r % 8192; while (z > 0) { z--; x >>= 1; y >>= 1; const q = key(z, x, y); if (this.deep.has(q)) break; this.deep.add(q) } }
    this.nodes = new Map(); this.shown = []; this.queue = []; this.busy = 0; this.frame = 0; this.waiting = 0
    this.fr = new Frustum(); this.pm = new Matrix4(); this.sp = new Sphere(); this.t = new Vector3()
    // تحت الصورة: كرة بلون الجليد للقطبين
    const g = new BufferGeometry(), P = [], N = [], I = [], m = 48
    for (let i = 0; i <= m; i++) for (let j = 0; j <= m; j++) { at(90 - i * 180 / m, j * 360 / m, 0, this.t).normalize(); N.push(this.t.x, this.t.y, this.t.z); this.t.multiplyScalar(R * .9965); P.push(this.t.x, this.t.y, this.t.z) }
    for (let i = 0; i < m; i++) for (let j = 0; j < m; j++) { const a = i * (m + 1) + j, b = a + m + 1; I.push(a, b, a + 1, b, b + 1, a + 1) }
    g.setAttribute('position', new BufferAttribute(new Float32Array(P), 3)); g.setAttribute('normal', new BufferAttribute(new Float32Array(N), 3)); g.setAttribute('uv', new BufferAttribute(new Float32Array(P.length / 3 * 2), 2)); g.setIndex(I)
    const back = new Mesh(g, this.material(null, new Vector4(0, 0, 1, 1), 1)); back.renderOrder = 1; back.frustumCulled = false; scene.add(back)
  }
  material(map, uv4, ice = 0) { return new ShaderMaterial({ glslVersion: GLSL3, vertexShader: vert, fragmentShader: frag, uniforms: { map: { value: map }, uv4: { value: uv4 }, uIce: { value: ice }, ...this.shared } }) }
  node(z, x, y) {
    const k = key(z, x, y); let n = this.nodes.get(k)
    if (n) return n
    const s = 2 ** z, la = latOf(y + .5, s), lo = (x + .5) / s * 360 - 180, a = latOf(y, s), b = latOf(y + 1, s)
    const c = z ? at(la, lo) : new Vector3(), w = 360 / s, r = z < 2 ? R * (z ? 1.02 : 1.01) : Math.max(at(a, lo - w / 2).distanceTo(c), at(b, lo - w / 2).distanceTo(c))
    n = { z, x, y, k, c, r, dir: z ? c.clone().normalize() : null, ang: r / R, km: 40030 * Math.cos(clamp(la, -80, 80) * D) / s, mine: this.have.has(k), tex: null, state: 0, mesh: null, used: 0 }
    this.nodes.set(k, n); return n
  }
  /** أقرب صورة متوفرة: صورته أو صورة ما فوقه */
  own(n) { while (!n.mine && n.z > 0) n = this.node(n.z - 1, n.x >> 1, n.y >> 1); return n }
  ready(n) { const o = this.own(n); o.used = this.frame; if (o.state === 0) { o.state = 1; this.queue.push(o) } return o.state === 2 }
  pump() {
    this.queue.sort((a, b) => a.z - b.z || b.px - a.px)
    while (this.busy < 8 && this.queue.length) {
      const n = this.queue.shift(); this.busy++
      const im = new Image(); im.decoding = 'async'; im.src = `${this.base}t/${n.z}/${n.x}/${n.y}`
      const done = ok => {
        this.busy--
        if (ok) { const t = new Texture(im); t.flipY = false; t.generateMipmaps = true; t.minFilter = LinearMipmapLinearFilter; t.magFilter = LinearFilter; t.anisotropy = 4; t.needsUpdate = true; n.tex = t; n.state = 2 } else { n.state = 3; n.mine = false }
        this.changed = true
      }
      im.decode().then(() => done(true), () => im.complete && im.naturalWidth ? done(true) : done(false))
    }
  }
  geometry(n) {
    const m = n.z < 2 ? 40 : n.z < 4 ? 24 : n.z < 7 ? 12 : 6, s = 2 ** n.z, P = [], N = [], U = [], I = [], v = this.t, row = m + 3
    // حافة نازلة تخفي الفراغ بين مربعين مختلفي الدقة
    for (let j = -1; j <= m + 1; j++) for (let i = -1; i <= m + 1; i++) {
      const a = clamp(i, 0, m) / m, b = clamp(j, 0, m) / m, low = i < 0 || j < 0 || i > m || j > m
      at(latOf(n.y + b, s), (n.x + a) / s * 360 - 180, 0, v).normalize(); N.push(v.x, v.y, v.z)
      v.multiplyScalar(low ? R - Math.min(n.km * .02, 9) : R).sub(n.c); P.push(v.x, v.y, v.z); U.push(a, b)
    }
    for (let j = 0; j < row - 1; j++) for (let i = 0; i < row - 1; i++) { const a = j * row + i, b = a + row; I.push(a, b, a + 1, b, b + 1, a + 1) }
    const g = new BufferGeometry(); g.setAttribute('position', new BufferAttribute(new Float32Array(P), 3)); g.setAttribute('normal', new BufferAttribute(new Float32Array(N), 3)); g.setAttribute('uv', new BufferAttribute(new Float32Array(U), 2)); g.setIndex(I); return g
  }
  draw(n) {
    const o = this.own(n); if (o.state !== 2) return
    if (!n.mesh) { n.mesh = new Mesh(this.geometry(n), this.material(null, new Vector4(0, 0, 1, 1))); n.mesh.position.copy(n.c); n.mesh.updateMatrixWorld(); n.mesh.matrixAutoUpdate = false; n.mesh.frustumCulled = false; n.mesh.renderOrder = 2 }
    const u = n.mesh.material.uniforms
    if (u.map.value !== o.tex) { u.map.value = o.tex; const q = 1 / 2 ** (n.z - o.z); u.uv4.value.set((n.x - o.x / q) * q, (n.y - o.y / q) * q, q, q) }
    n.used = this.frame
    if (!n.mesh.parent) this.scene.add(n.mesh)
    this.now.push(n)
  }
  visit(n) {
    if (n.z > 1) {
      this.sp.set(n.c, n.r); if (!this.fr.intersectsSphere(this.sp)) return
      if (Math.acos(clamp(n.dir.dot(this.eye), -1, 1)) > this.edge + n.ang) return
    }
    const d = Math.max(n.km * .16, this.pos.distanceTo(n.c) - n.r * .8); n.px = n.km / d * this.focal
    if (n.z < 2 || (n.px > 256 * this.detail && n.z < DEEP && this.deep.has(n.k))) {
      const q = [0, 1, 2, 3].map(i => this.node(n.z + 1, n.x * 2 + (i & 1), n.y * 2 + (i >> 1)))
      let ok = true; for (const c of q) { c.px = n.px / 2; if (!this.ready(c)) ok = false }
      if (ok) { for (const c of q) this.visit(c); return }
      this.waiting++
    }
    this.draw(n)
  }
  update(cam, tall) {
    this.frame++; this.changed = false; this.waiting = 0; this.pos = cam.position
    const l = cam.position.length(); this.eye = cam.position.clone().divideScalar(l); this.edge = Math.acos(clamp(R / l, -1, 1)) + .004
    this.focal = tall / (2 * Math.tan(cam.fov * D / 2)); this.detail = 1.35
    this.fr.setFromProjectionMatrix(this.pm.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse))
    const old = this.shown; this.now = []
    const root = this.node(0, 0, 0); if (this.ready(root)) this.visit(root); else this.waiting++
    for (const n of old) if (n.used !== this.frame) this.scene.remove(n.mesh)
    this.shown = this.now; this.pump()
    if (this.frame % 90 === 0) this.sweep()
    return this.waiting === 0 && !this.busy && !this.queue.length
  }
  /** ما لم نعد نراه نحرّر ذاكرته، ونبقي الصور العامة */
  sweep() {
    const l = [...this.nodes.values()].filter(n => (n.state === 2 || n.mesh) && n.z > 3 && this.frame - n.used > 60).sort((a, b) => a.used - b.used)
    let all = 0; for (const n of this.nodes.values()) if (n.state === 2) all++
    for (const n of l) { if (all <= KEEP) break; if (n.mesh) { n.mesh.geometry.dispose(); n.mesh.material.dispose(); n.mesh = null } if (n.tex) { n.tex.dispose(); n.tex = null; n.state = 0; all-- } }
  }
  /** أدق ما نملكه عند مكان، بالكيلومتر لكل نقطة */
  finest(lat, lon) {
    for (let z = DEEP; z >= 0; z--) { const s = 2 ** z, x = Math.floor((lon + 180) / 360 * s), y = Math.floor((1 - Math.asinh(Math.tan(lat * D)) / Math.PI) / 2 * s); if (this.have.has(key(z, x, y))) return 40030 * Math.cos(lat * D) / s / 256 }
    return 100
  }
}
