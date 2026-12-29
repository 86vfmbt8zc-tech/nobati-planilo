import { DirectionalLight, GLSL3, HemisphereLight, Matrix4, Mesh, PerspectiveCamera, PlaneGeometry, Quaternion, Scene, ShaderMaterial, SRGBColorSpace, Vector3, WebGLRenderer } from 'three'
import { R, D, at, back, clamp, ease, east, km, mix, north, sun, turn } from './geo.js'
import { AIR, Ground } from './tiles.js'
import { craft, shade } from './plane.js'
import { Ribbon } from './ribbon.js'

const canvas = document.getElementById('c'), tags = document.getElementById('tags')
const tell = m => { try { webkit.messageHandlers.khazna.postMessage(m) } catch { } }
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches
const gl = new WebGLRenderer({ canvas, antialias: true, alpha: false, powerPreference: 'default' }); gl.outputColorSpace = SRGBColorSpace; gl.autoClear = false
const scene = new Scene(), sky = new Scene(), cam = new PerspectiveCamera(38, 1, 1, 1e5)
const shared = { uSun: { value: new Vector3(1, 0, 0) }, uEye: { value: new Vector3() }, uHigh: { value: 100 } }

// السماء خلف الأرض: زرقاء عند الأفق وسوداء فوقه، كما تُرى من العلو
const dome = new Mesh(new PlaneGeometry(2, 2), new ShaderMaterial({ glslVersion: GLSL3, depthTest: false, depthWrite: false, uniforms: { ...shared, inv: { value: new Matrix4() } },
  vertexShader: `out vec3 vR; uniform mat4 inv; void main() { vec4 a = inv * vec4(position.xy, 1., 1.); vR = a.xyz; gl_Position = vec4(position.xy, 1., 1.); }`,
  fragmentShader: `precision highp float; in vec3 vR; out vec4 o; ${AIR}
  void main() {
    vec3 d = normalize(vR), u = normalize(uEye); float r = length(uEye), h = r - 6371., s = dot(d, u);
    float H = max(8., min(h * .085, 26.));
    float a = s < 0. ? max(0., r * sqrt(max(0., 1. - s * s)) - 6371.) : h;
    float here = exp(-h / H), m = s < 0. ? max(0., 76. * exp(-a / H) - mass(-s) * here) : mass(s) * here;
    vec3 p = normalize(uEye + d * max(0., -s * r)); float day = smoothstep(-.14, .12, dot(p, uSun));
    vec3 c = glow(m, day);
    float g = max(dot(d, uSun), 0.); c += vec3(1., .90, .72) * (pow(g, 900.) * .9 + pow(g, 24.) * .10) * min(1., m * .05 + .15);
    o = vec4(c, 1.);
  }` })); dome.frustumCulled = false; sky.add(dome)

const keys = (() => { const b = atob(window.KEYS || ''), a = new Uint8Array(b.length); for (let i = 0; i < b.length; i++) a[i] = b.charCodeAt(i); return new Uint32Array(a.buffer) })()
const ground = new Ground(scene, keys, window.BASE || '', shared)
const light = new DirectionalLight('#fff4e2', 2.5), soft = new HemisphereLight('#dfeaff', '#7d8795', 1.55); const fill = new DirectionalLight('#ffffff', 1); scene.add(light, light.target, soft, fill, fill.target)
let plane = craft(), dark = shade(); scene.add(plane, dark)

// ———————————————————————————— الرحلة
const plan = { a: null, b: null, line: [], places: [], ltr: false }
const P = { lat: 44.5, lon: 11.3, h: 0, course: 180, done: 0, air: false, real: true, clock: 0 }   // ما نرسمه الآن
let from = null, to = null, t0 = 0, span = 1000, trail = null, lift = 1, kmpx = 1
const V = { lat: 41, lon: 11, d: 1500, tilt: 24, turn: 0, drop: 0 }           // ما تنظر إليه
let mode = 'route', free = false, zoom = 1, spin = 0, lean = 0, move = null, room = { top: 110, bottom: 330 }, W = 1, H = 1, dirty = 3, ready = false

const lines = {
  under: new Ribbon({ color: '#030d1c', width: 5, soft: 2, alpha: .34, fade: .2, order: 4 }),
  ahead: new Ribbon({ color: '#ffffff', width: 2.6, dash: [7, 6], alpha: .95, fade: .75 }),
  past: new Ribbon({ color: '#ffd069', width: 3.4, halo: 6, fade: .16 })
}; for (const l of Object.values(lines)) scene.add(l)
const O = new Vector3()
/** ارتفاع الطريق عند جزء منه */
const flat = f => { const l = plan.line, n = l.length - 1, x = clamp(f, 0, 1) * n, i = Math.min(n - 1, Math.floor(x)), u = x - i, a = l[i], b = l[i + 1]; return [mix(a[0], b[0], u), mix(a[1], b[1], u), mix(a[2], b[2], u)] }
// الإقلاع والهبوط على خط المدرج: تستدير الطائرة بعده إلى طريقها، وقبله إليه. الأرقام كيلومترات
const STRAIGHT = 6, ROUND = 20
let bends = [null, null], long = 0, fade = 0
const toward = (a, b) => Math.atan2((b[1] - a[1]) * Math.cos((a[0] + b[0]) / 2 * D), b[0] - a[0]) / D
function shape() {
  const { a, b, line } = plan; bends = [null, null]; long = a && b && line.length > 1 ? km(a, b) : 0; fade = Math.min(100, long * .42)
  if (long < 90) return
  bends = [[a.strip, toward(flat(0), flat(.01))], [b.strip, toward(flat(.99), flat(1))]].map(([strip, course]) => {
    if (strip === undefined) return null
    const n = 80, x = [0], y = [0], c = course * D
    for (let i = 1; i <= n; i++) { const u = clamp((ROUND * (i - .5) / n - STRAIGHT) / (ROUND - STRAIGHT), 0, 1), h = turn(strip, course, u * u * (3 - 2 * u)) * D; x.push(x[i - 1] + (Math.sin(h) - Math.sin(c)) * ROUND / n); y.push(y[i - 1] + (Math.cos(h) - Math.cos(c)) * ROUND / n) }
    return s => { if (s >= fade) return [0, 0]; if (s >= ROUND) { const u = (s - ROUND) / (fade - ROUND), w = 1 - u * u * (3 - 2 * u); return [x[n] * w, y[n] * w] } const k = s / ROUND * n, i = Math.min(n - 1, Math.floor(k)); return [mix(x[i], x[i + 1], k - i), mix(y[i], y[i + 1], k - i)] }
  })
}
function bent(p, f) {
  const s = clamp(f, 0, 1) * long, [i, j] = bends, a = i ? i(s) : [0, 0], b = j ? j(long - s) : [0, 0], x = a[0] - b[0], y = a[1] - b[1]
  return x || y ? [p[0] + y / 111.2, p[1] + x / (111.2 * Math.cos(p[0] * D)), p[2]] : p
}
const pointAt = f => bent(flat(f), f)
const heading = f => { const e = .35 / Math.max(long, 1); return toward(pointAt(clamp(f - e, 0, 1 - e)), pointAt(clamp(f + e, e, 1))) }
/** نقاط على جزء من الطريق: أكثر قرب الطائرة وقرب المدينتين */
function steps(s, end) {
  const n = 70, l = []; for (let i = 1; i <= n; i++) l.push(s + (end - s) * (i / n) ** 1.6)
  if (long) for (let k = 1; k < 40; k++) for (const f of [k * 1.1 / long, 1 - k * 1.1 / long]) if (end ? f > s : f < s) l.push(f)
  return l.sort((a, b) => end ? a - b : b - a)
}
let roadAt = -1, roadLift = -1, roadZoom = -1
function road(force) {
  if (!plan.line.length) return
  const s = P.done
  if (!force && Math.abs(s - roadAt) * 900 < kmpx * .8 && Math.abs(lift - roadLift) / lift < .04 && Math.abs(kmpx / roadZoom - 1) < .06) return
  roadAt = s; roadLift = lift; roadZoom = kmpx
  at(P.lat, P.lon, 0, O)
  const low = kmpx * 2.2, hi = h => Math.max(h / 1000 * lift, low), me = [P.lat, P.lon, P.h], r = pointAt(s), dy = P.lat - r[0], dx = P.lon - r[1]
  const ahead = [me]
  for (const f of steps(s, 1)) { const p = pointAt(f), k = ((1 - f) / Math.max(1e-6, 1 - s)) ** 1.5; ahead.push([p[0] + dy * k, p[1] + dx * k, p[2]]) }
  lines.ahead.put(s < .998 ? ahead : [], hi, O)
  // ما مضى: من الطائرة رجوعًا
  let past = [me]
  const real = trail ? trail.filter(p => p[3] <= P.clock) : []
  if (real.length > 1) past.push(...real.reverse()); else if (s > .002) for (const f of steps(s, 0)) past.push(pointAt(f))
  past = past.filter((p, i) => !i || Math.hypot(p[0] - me[0], p[1] - me[1]) * 111 > kmpx * 3)
  const flew = P.air || s >= .998
  lines.past.put(flew ? past : [], hi, O); lines.under.put(flew && P.h > 1500 ? past : [], () => low * .4, O)
}

// ———————————————————————————— الأسماء
const seen = []
function names() {
  tags.textContent = ''; seen.length = 0
  const add = (o, html, cls) => { const e = document.createElement('div'); e.className = cls + ' off'; e.innerHTML = html; tags.append(e); seen.push({ ...o, e, v: at(o.lat, o.lon, 0), u: at(o.lat, o.lon, 0).normalize(), w: 0, h: 0, on: false }) }
  const esc = s => s.replace(/[&<>]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' })[c])
  for (const [i, e] of [plan.a, plan.b].entries()) if (e) add({ ...e, kind: 'end', last: i, rank: 1e6 }, `<i></i><b>${esc(e.name)}</b>${e.sub ? `<small>${esc(e.sub)}</small>` : ''}`, 'end')
  for (const p of plan.places) if (![plan.a, plan.b].some(e => e && km(e, p) < Math.min(34, p.under * 1.3) && p.kind !== 's')) add({ ...p, rank: p.see * 2 + p.under }, p.kind === 's' ? esc(p.name) : `<i></i><b>${esc(p.name)}</b>`, p.kind === 's' ? 'sea' : p.kind === 'i' ? 'isle' : 'city')
  seen.sort((a, b) => b.rank - a.rank); for (const s of seen) { s.w = s.e.offsetWidth; s.h = s.e.offsetHeight }
}
const q = new Vector3()
function label() {
  const used = [], wide = kmpx * W, eye = cam.position, el = eye.length(), edge = Math.acos(clamp(R / el, -1, 1))
  // الطائرة لا يغطيها اسم
  q.copy(plane.position).project(cam); const px = (q.x + 1) / 2 * W, py = (1 - q.y) / 2 * H; { const r = 34 * plane.scale.x / kmpx * .42; used.push([px - r, py - r * .7, px + r, py + r * .7]) }
  for (const s of seen) {
    let ok = false, x = 0, y = 0, right = true
    const far = s.v.distanceTo(eye), local = kmpx * far / V.d * W                       // كم كيلومترًا في عرض الشاشة عند هذا البعد
    const big = s.kind === 'end' ? true : s.kind === 's' ? s.under * 2 / local * W > 96 && s.under / local < 1.5 : s.under >= 45 ? local < 3600 : s.see >= 100 ? local < 1900 : s.see > 0 ? local < 900 : local < 420
    if (big && s.u.angleTo(q.copy(eye).divideScalar(el)) < edge - .004) {
      q.copy(s.v).project(cam); x = (q.x + 1) / 2 * W; y = (1 - q.y) / 2 * H
      if (q.z < 1 && x > -20 && x < W + 20 && y > room.top - 14 && y < H - room.bottom + 14) {
        const a = [[x + 9, y - s.h / 2], [x - 9 - s.w, y - s.h / 2]], c = s.kind === 's' || s.kind === 'i' && s.under >= 45 ? [[x - s.w / 2, y - s.h / 2]] : (plan.ltr ? a : [a[1], a[0]])
        if (c.length > 1) { if (px < x) c.sort((m, n) => n[0] - m[0]); else c.sort((m, n) => m[0] - n[0]) }
        if (s.kind === 'end') c.push([x - s.w / 2, y + 12], [x - s.w / 2, y - s.h - 12])
        for (const [l, t] of c) {
          const b = [l - 4, t - 1, l + s.w + 4, t + s.h + 1]
          if (l < 6 || l + s.w > W - 6 || t < room.top || t + s.h > H - room.bottom + 6 || used.some(u => u[0] < b[2] && u[2] > b[0] && u[1] < b[3] && u[3] > b[1])) continue
          ok = true; used.push(b, [x - 6, y - 6, x + 6, y + 6]); s.e.style.transform = `translate(${l.toFixed(1)}px,${t.toFixed(1)}px)`; const i = s.e.firstElementChild; if (i && i.tagName === 'I') i.style.transform = `translate(${(x - l).toFixed(1)}px,${(y - t).toFixed(1)}px)`; break
        }
      }
    }
    if (s.kind === 'end') s.e.firstElementChild.style.opacity = Math.hypot(x - px, y - py) < 34 ? 0 : 1
    if (ok !== s.on) { s.on = ok; s.e.classList.toggle('off', !ok) }
  }
}

// ———————————————————————————— أين ننظر
const best = d => Math.max(d, ground.finest(P.lat, P.lon) * H * .62)                    // لا نقترب أكثر مما تسمح به الصورة
const chase = () => { const h = P.h / 1000; return { lat: P.lat, lon: P.lon, d: clamp(best(11 + 33 * Math.min(h, 10.5)) * zoom, 9, 9000), tilt: clamp(mix(58, 68.5, Math.min(1, h / 6)) + lean, 0, 76), turn: P.course + 9 + spin, drop: 36 } }
const above = () => { const c = chase(); return { ...c, tilt: clamp(lean, 0, 76), turn: spin, d: c.d * mix(1.3, 2.7, Math.min(1, P.h / 8000)), drop: 0 } }
let whole = null
function fit() {
  const a = plan.a, b = plan.b; if (!a || !b) return { ...V }
  const m = back(at(a.lat, a.lon).add(at(b.lat, b.lon))), box = [[W * .13, W * .87], [room.top + 42, H - room.bottom - 26]], v = new Vector3(); let lo = 60, hi = 15000, o = { ...m, tilt: 30, turn: 0, d: 0, drop: 0 }
  const keep = { ...V }; for (let k = 0; k < 24; k++) { o.d = Math.sqrt(lo * hi); Object.assign(V, o); look(); const ok = [a, b].every(e => { at(e.lat, e.lon, 0, v).project(cam); const x = (v.x + 1) / 2 * W, y = (1 - v.y) / 2 * H; return x > box[0][0] && x < box[0][1] && y > box[1][0] && y < box[1][1] }); ok ? hi = o.d : lo = o.d }
  o.d = hi; Object.assign(V, keep); look(); return o
}
const goal = () => mode === 'follow' ? chase() : mode === 'top' ? above() : { ...(whole ||= fit()), d: (whole ||= fit()).d * zoom, turn: spin, tilt: clamp(whole.tilt + lean, 0, 74) }
function fly(ms) { move = calm || ms < 20 ? null : { from: { ...V }, t: performance.now(), ms }; free = false; tell({ free: false }); dirty = 3; if (!move) Object.assign(V, goal()) }
const fw = new Vector3(), up = new Vector3(), e1 = new Vector3(), n1 = new Vector3(), tp = new Vector3(), basis = new Matrix4(), quat = new Quaternion()
function look() {
  at(V.lat, V.lon, 0, tp); up.copy(tp).normalize(); east(V.lat, V.lon, e1); north(V.lat, V.lon, n1)
  const b = V.turn * D, t = V.tilt * D; fw.copy(n1).multiplyScalar(Math.cos(b)).addScaledVector(e1, Math.sin(b))
  cam.position.copy(tp).addScaledVector(up, V.d * Math.cos(t)).addScaledVector(fw, -V.d * Math.sin(t)); cam.up.copy(fw).multiplyScalar(Math.cos(t)).addScaledVector(up, Math.sin(t)); cam.lookAt(tp)
  const l = cam.position.length(), h = l - R; cam.near = Math.max(.05, Math.min(h * .25, V.d * .25)); cam.far = Math.sqrt(Math.max(1, l * l - R * R)) + Math.sqrt((R + 40) ** 2 - R * R) + 50
  cam.setViewOffset(W, H, 0, (room.bottom - room.top) / 2 - V.drop, W, H); cam.updateProjectionMatrix(); cam.updateMatrixWorld()
  kmpx = 2 * V.d * Math.tan(cam.fov * D / 2) / H; shared.uEye.value.copy(cam.position); shared.uHigh.value = h
}

function setPlane() {
  const size = mix(104, 46, clamp((kmpx - .55) / 1.2, 0, 1)), k = kmpx * size / 34, wide = 34 * k, h = P.h / 1000, show = Math.max(h, Math.min(1, h * 2.5) * wide * .34)
  lift = h > .3 ? show / h : 1
  east(P.lat, P.lon, e1); north(P.lat, P.lon, n1); at(P.lat, P.lon, 0, tp); up.copy(tp).normalize()
  const strip = (P.done < .5 ? plan.a : plan.b)?.strip ?? P.course, c = (P.pure ? P.course : turn(strip, P.course, clamp(P.h / 900, 0, 1))) * D, f = fw.copy(n1).multiplyScalar(Math.cos(c)).addScaledVector(e1, Math.sin(c)), nose = f.clone(), pitch = (P.pitch || 0) * D
  nose.multiplyScalar(Math.cos(pitch)).addScaledVector(up, Math.sin(pitch)); const y = up.clone().addScaledVector(nose, -up.dot(nose)).normalize(), z = new Vector3().crossVectors(nose, y)
  basis.makeBasis(nose, y, z); plane.quaternion.setFromRotationMatrix(basis); plane.position.copy(tp).addScaledVector(up, show + 3.6 * k); plane.scale.setScalar(k); plane.updateMatrixWorld()
  // الظل حيث تلقيه الشمس، ولا يبتعد كثيرًا
  const S = shared.uSun.value, s = S.dot(up), flat = S.clone().addScaledVector(up, -s), far = s > .08 ? Math.min(show / s, wide * .75) : 0
  dark.position.copy(tp).addScaledVector(flat.lengthSq() ? flat.normalize() : flat, -far * Math.sqrt(Math.max(0, 1 - s * s))).addScaledVector(up, kmpx * .6); basis.makeBasis(f, z.crossVectors(up, f), up); dark.quaternion.setFromRotationMatrix(basis); dark.scale.setScalar(k); dark.updateMatrixWorld(); dark.material.opacity = s > .02 ? .46 : .16
  light.position.copy(tp).addScaledVector(S, 100).addScaledVector(up, 45); light.target.position.copy(tp); light.updateMatrixWorld(); light.target.updateMatrixWorld(); soft.position.copy(up); const day = clamp((s + .1) / .22, 0, 1); light.intensity = mix(.5, 2.5, day); soft.intensity = mix(.9, 1.7, day); fill.position.copy(cam.position); fill.target.position.copy(tp); fill.intensity = mix(.35, 1.15, day); fill.updateMatrixWorld(); fill.target.updateMatrixWorld()
}

let last = 0, sunAt = 0
function frame(now) {
  requestAnimationFrame(frame)
  // بين رسالتين من الهاتف نتحرك بنعومة
  let live = false
  if (to) { const u = clamp((now - t0) / span, 0, 1.15); live = u < 1.1; for (const k of ['lat', 'lon', 'h', 'done', 'pitch']) P[k] = mix(from[k], to[k], u); P.course = turn(from.course, to.course, Math.min(1, u)); P.clock = mix(from.clock, to.clock, u) }
  if (move) { const u = clamp((now - move.t) / move.ms, 0, 1), k = ease(u), g = goal(), hop = Math.min(1, km(move.from, g) / Math.max(move.from.d, g.d) / 1.6); V.lat = mix(move.from.lat, g.lat, k); V.lon = turn(move.from.lon, g.lon, k); V.d = Math.exp(mix(Math.log(move.from.d), Math.log(g.d), k) + Math.sin(Math.PI * u) * .45 * hop); V.tilt = mix(move.from.tilt, g.tilt, k); V.turn = turn(move.from.turn, g.turn, k); V.drop = mix(move.from.drop, g.drop, k); if (u >= 1) move = null; dirty = 3 }
  else if (!free) Object.assign(V, goal())
  glide(now)
  // في الجو الحركة بطيئة على الشاشة: عشر مرات في الثانية تكفي وتحفظ البطارية
  const slow = live && span > 700 && !fingers.size && dirty <= 0
  if (!live && dirty <= 0 && !(P.air && now - last > 100)) return
  if (slow && now - last < 100) return
  last = now; dirty--
  const ms = P.clock || Date.now(); if (Math.abs(ms - sunAt) > 2e4) { sunAt = ms; sun(ms, shared.uSun.value) }
  look(); setPlane(); road(); for (const l of Object.values(lines)) l.material.uniforms.px.value = kmpx; plane.userData.blink(now)
  if (!ground.update(cam, H * gl.getPixelRatio()) || ground.changed) dirty = Math.max(dirty, 2)
  dome.material.uniforms.inv.value.multiplyMatrices(cam.matrixWorld, cam.projectionMatrixInverse); dome.material.uniforms.inv.value.setPosition(0, 0, 0)
  gl.clear(); fixSky(); gl.render(sky, cam); gl.render(scene, cam); label()
  if (!ready && ground.shown.length && !ground.waiting) { ready = true; document.body.classList.add('in'); tell({ ready: true }) }
}
// اتجاه كل نقطة من الشاشة، بلا فقدان دقة
function fixSky() { const p = cam.projectionMatrix.elements, m = cam.matrixWorld.elements, i = dome.material.uniforms.inv.value; i.set(m[0] / p[0], m[4] / p[5], 0, (m[0] * p[8] / p[0] + m[4] * p[9] / p[5] - m[8]), m[1] / p[0], m[5] / p[5], 0, (m[1] * p[8] / p[0] + m[5] * p[9] / p[5] - m[9]), m[2] / p[0], m[6] / p[5], 0, (m[2] * p[8] / p[0] + m[6] * p[9] / p[5] - m[10]), 0, 0, 0, 1) }

// ———————————————————————————— الأصابع
const fingers = new Map(); let vx = 0, vy = 0, slid = 0, tapped = 0, moved = 0
function shift(dx, dy) { const t = V.tilt * D, b = V.turn * D, x = -dx * kmpx, y = dy * kmpx / Math.max(.34, Math.cos(t)); V.lat = clamp(V.lat + (y * Math.cos(b) - x * Math.sin(b)) / 111.2, -80, 80); V.lon += (y * Math.sin(b) + x * Math.cos(b)) / (111.2 * Math.max(.17, Math.cos(V.lat * D))); V.lon = ((V.lon + 540) % 360) - 180 }
const loose = () => { if (!free) { free = true; move = null; tell({ free: true }) } }
function glide(now) { if (fingers.size || Math.hypot(vx, vy) < 12) { vx = vy = 0; slid = now; return } const dt = Math.min(.05, (now - slid) / 1000); slid = now; shift(vx * dt, vy * dt); const k = Math.exp(-dt * 3.6); vx *= k; vy *= k; dirty = 3 }
canvas.addEventListener('pointerdown', e => { canvas.setPointerCapture(e.pointerId); fingers.set(e.pointerId, { x: e.clientX, y: e.clientY, t: e.timeStamp }); vx = vy = 0; moved = fingers.size > 1 ? 99 : 0; dirty = 3 })
canvas.addEventListener('pointermove', e => {
  const f = fingers.get(e.pointerId); if (!f) return
  const dx = e.clientX - f.x, dy = e.clientY - f.y; moved += Math.hypot(dx, dy); if (moved < 5) return
  if (fingers.size === 1) { loose(); shift(dx, dy); const dt = Math.max(8, e.timeStamp - f.t) / 1000; vx = mix(vx, dx / dt, .4); vy = mix(vy, dy / dt, .4) }
  else if (fingers.size === 2) {
    const o = [...fingers].find(([i]) => i !== e.pointerId)[1], a = Math.hypot(f.x - o.x, f.y - o.y), b = Math.hypot(e.clientX - o.x, e.clientY - o.y), r = (Math.atan2(e.clientY - o.y, e.clientX - o.x) - Math.atan2(f.y - o.y, f.x - o.x)) / D, s = clamp(a / Math.max(20, b), .8, 1.25), l = Math.abs(dy) > Math.abs(dx) * 1.4 && Math.abs(b - a) < Math.abs(dy) * .7 ? -dy * .13 : 0, w = ((r + 540) % 360) - 180
    if (free) { V.d = clamp(V.d * s, 9, 14000); V.turn -= w; V.tilt = clamp(V.tilt + l, 0, 74) } else { const c = goal(); if (c.d * s > 9 && c.d * s < 14000) zoom *= s; spin -= w; lean = clamp(lean + l, mode === 'follow' ? -68 : -30, 60) }
  }
  f.x = e.clientX; f.y = e.clientY; f.t = e.timeStamp; dirty = 3
})
const lift1 = e => { const f = fingers.get(e.pointerId); fingers.delete(e.pointerId); if (!f) return; if (e.timeStamp - f.t > 70) vx = vy = 0; if (moved < 6) { if (e.timeStamp - tapped < 320) { tapped = 0; if (free) { const d = V.d; move = null; let n = 0; const go = () => { V.d = clamp(d * Math.exp(-.75 * ease(++n / 16)), 9, 14000); dirty = 3; if (n < 16) requestAnimationFrame(go) }; go() } else { zoom = clamp(zoom * .5, .02, 8); fly(420) } } else tapped = e.timeStamp } }
canvas.addEventListener('pointerup', lift1); canvas.addEventListener('pointercancel', lift1)
canvas.addEventListener('wheel', e => { loose(); V.d = clamp(V.d * Math.exp(e.deltaY * .001), 9, 14000); dirty = 3 }, { passive: true })

function size() { W = innerWidth; H = innerHeight; gl.setPixelRatio(Math.min(devicePixelRatio || 1, 2)); gl.setSize(W, H, false); cam.aspect = W / H; for (const l of Object.values(lines)) l.material.uniforms.size.value.set(W, H); whole = null; dirty = 3 }
addEventListener('resize', size); size()
canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); tell({ lost: true }) })
document.addEventListener('visibilitychange', () => { dirty = 3; roadAt = -1 })

// ———————————————————————————— ما يناديه التطبيق
window.Earth = {
  /** الرحلة: الطرفان، والطريق، والأسماء، ومن أين نبدأ */
  setup(o) {
    Object.assign(plan, o); document.documentElement.dir = plan.ltr ? 'ltr' : 'rtl'; if (o.room) room = o.room
    whole = null; shape(); names(); roadAt = -1; if (o.view) mode = o.view
    if (o.intro && !calm) { Object.assign(V, fit()); Object.assign(V, { d: 15000, tilt: 0, lat: V.lat - 6, lon: V.lon - 8 }); fly(o.intro) } else { Object.assign(V, goal()); move = null }
    dirty = 4
  },
  /** مكان الطائرة. يصل كل ثانية، أو كل لحظة عند الإعادة */
  now(o) {
    const n = performance.now(), v = { lat: o.lat, lon: o.lon, h: o.h, course: o.course, done: o.done, pitch: o.pitch || 0, clock: o.clock || Date.now() }
    P.pure = !!o.pure; if (P.pure && plan.line.length) { [v.lat, v.lon] = bent([v.lat, v.lon, v.h], v.done); v.course = heading(v.done) }   // حساب بالوقت، بلا قمر ملاحة
    P.real = o.real; const was = P.air; P.air = !!o.air; if (o.trail !== undefined) { trail = o.trail; roadAt = -1 }
    if (!to || km(P, v) > 400 || o.jump) { from = { ...v }; Object.assign(P, v); span = 1 } else { from = { lat: P.lat, lon: P.lon, h: P.h, course: P.course, done: P.done, pitch: P.pitch || 0, clock: P.clock }; span = clamp(n - t0, 16, 1200) }
    to = v; t0 = n; if (was !== P.air) roadAt = -1; dirty = Math.max(dirty, 1)
  },
  trail(l) { trail = l; roadAt = -1; dirty = Math.max(dirty, 1) },
  view(m, ms = 1500) { mode = m; zoom = 1; spin = 0; lean = 0; fly(ms) },
  home(ms = 700) { zoom = 1; spin = 0; lean = 0; fly(ms) },
  room(t, b) { if (Math.abs(room.top - t) + Math.abs(room.bottom - b) < 2) return; room = { top: t, bottom: b }; whole = null; dirty = 3 },
  ends(a, b) { if (!plan.a || plan.a.sub === a && plan.b.sub === b) return; plan.a.sub = a; plan.b.sub = b; names(); dirty = 3 },
  _zoom(z, s, l) { zoom = z; spin = s; lean = l; Object.assign(V, goal()); dirty = 4 },
  state: () => ({ mode, free, ready, tiles: ground.shown.length, wait: ground.waiting + ground.busy + ground.queue.length, V: { ...V }, P: { ...P }, W, H, kmpx, names: seen.filter(s => s.on).map(s => s.name) })
}
requestAnimationFrame(frame); tell({ up: true })
