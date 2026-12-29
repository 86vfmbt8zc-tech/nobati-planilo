import { build, track, T, C } from './scene.js'
import { route, long, GATES, UP, wings, shops, lounge, desks as ISLES } from './place.js'

const $ = q => document.querySelector(q), { Vector3, MathUtils: M } = T
const K = Object.assign({ arabic: true, desk: '', desks: '', gate: 0, schengen: false, step: -1, top: 0 }, window.KHAZNA || {}, window.KHAZNA_TEXT || {})
// كل كلام يمر من هنا: التطبيق يعطينا ترجمته بلغته
const W = (t, ...a) => { let i = 0; const s = K.words?.[t] ?? t; return s.replace(/%(?:(\d)\$)?@/g, (_, n) => a[n ? n - 1 : i++] ?? '') }
const num = s => K.arabic ? String(s).replace(/[0-9]/g, d => '٠١٢٣٤٥٦٧٨٩'[d]) : String(s)
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches
const ICON = {
  bag: '<path d="M9 7V4.8C9 3.8 9.8 3 10.8 3h2.4c1 0 1.8.8 1.8 1.8V7M6.5 7h11A1.5 1.5 0 0 1 19 8.500v9a1.500 1.500 0 0 1-1.500 1.500h-11A1.500 1.500 0 0 1 5 17.500v-9A1.500 1.500 0 0 1 6.500 7ZM9 10.500v5M15 10.500v5M8 19v2M16 19v2"/>',
  stairs: '<path d="M3.500 19H7l9.500-11H20.500M12 4.500h5.500M17.500 4.500V10" />',
  check: '<path d="M12 3l7 2.600v5.400c0 4.600-2.900 8-7 10-4.100-2-7-5.400-7-10V5.600L12 3ZM8.800 12l2.300 2.300 4.200-4.600"/>',
  stamp: '<path d="M9.500 4.800a2.500 2.500 0 1 1 5 0c0 2-1.200 2.800-1.200 5.200h3.200A2.500 2.500 0 0 1 19 12.500V15H5v-2.500A2.500 2.500 0 0 1 7.500 10h3.200c0-2.400-1.200-3.200-1.200-5.200ZM5 19h14"/>',
  gate: '<path d="M2.800 18.500h18.400M20.300 8.200c.5 1-.2 2-1.300 2.400L6.300 14.700 3 11.200l1.700-.6 2 1 4-1.300L7 5.500l1.800-.6 5.800 4 3.700-1.300c.9-.3 1.700-.1 2 .6Z"/>',
}
ICON.hall = ICON.gate
const MORE = {
  shop: '<path d="M5 9.500V19h14V9.500M3.500 9l1.700-4.500h13.600L20.500 9c0 1.400-1 2.400-2.200 2.400S16 10.500 16 9.300c0 1.200-1 2.100-2.200 2.100S12 10.500 12 9.300c0 1.200-.7 2.100-1.900 2.100S8 10.500 8 9.300c0 1.200-1 2.100-2.200 2.100S3.500 10.400 3.500 9ZM10 19v-4.500h4V19"/>',
  cup: '<path d="M5 8h11v6.500a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4V8ZM16 9.500h1.800a2.200 2.200 0 0 1 0 4.500H16M8 3v2M11 3v2M14 3v2"/>',
  sofa: '<path d="M4 11.500V9a2.500 2.500 0 0 1 2.500-2.500h11A2.500 2.500 0 0 1 20 9v2.500M3.500 11.500A1.700 1.700 0 0 1 7 12v2h10v-2a1.700 1.700 0 0 1 3.500-.5V17a1 1 0 0 1-1 1h-15a1 1 0 0 1-1-1v-5.500ZM6 18v1.500M18 18v1.500"/>',
}

let stops = [], S, R, step = -1, view = { t: new Vector3(), yaw: 0, pitch: 1, d: 400 }, fly = null, dirty = true, touched = false, labels = [], runner, segs = [], beam

const far = () => K.schengen ? [1, 16] : [17, 24]
function words(s, i) {
  const g = num(s.gate || '')
  switch (s.kind) {
    case 'bag': return [W('سلّم حقيبتك'), K.desks ? (K.desks.includes('-') ? W('المكاتب %1$@ إلى %2$@، الصف %3$@', ...num(K.desks).split('-'), K.desk) : W('المكتب %1$@، الصف %2$@', num(K.desks), K.desk)) : W('الصف %@', K.desk), W('حولك: صيدلية، صرّاف آلي، ومقهى لا يغلق.')]
    case 'stairs': return [K.desk ? W('اصعد السلّم') : W('ادخل واصعد السلّم'), K.desk ? W('السلّم الكهربائي إلى الطابق الأول') : W('المكاتب تظهر هنا حين يعلنها المطار'), W('بجانب السلّم فوق: مكتب صرف العملات.')]
    case 'check': return [W('التفتيش'), W('امشِ مع الواجهة حتى أجهزة التفتيش'), W('جهّز رمز بطاقة الصعود، فبه تفتح البوابات الآلية.')]
    case 'stamp': return [W('خذ اليمين لختم الجواز'), W('اليسار لرحلات أوروبا، ليس طريقك'), W('جهّز الجواز وبطاقة الصعود معًا.')]
    case 'gate': return [W('البوابة %@', g), K.schengen ? (s.gate < 14 ? W('خذ اليسار بعد التفتيش') : W('أمامك بعد التفتيش')) : W('اعبر بين المحلات، والبوابة على يسارك'), K.schengen ? W('في هذه الصالة: السوق الحرة ومطاعم وشواحن.') : W('في هذه الصالة: محلات وشواحن، وركن للأطفال عند البوابة %@.', num(22))]
    case 'hall': if (K.gate) return [W('البوابة %@', num(K.gate)), W('اتبع اللافتات إليها بعد ختم الجواز'), '']
      return [W('بوابتك بين %1$@ و%2$@', num(far()[0]), num(far()[1])), W('تضيء هنا حين يعلنها المطار'), '']
  }
}

function paint() {
  const last = stops.at(-1), set = (m, c) => { for (const x of [].concat(m.material)) x.color.set(c) }
  set(S.zone.east, K.schengen ? C.off : C.gate); set(S.zone.west, K.schengen ? C.gate : C.off); S.veil.glass.m.material[0].color.set(K.schengen ? C.gate : C.off)
  for (const k of ['west', 'east']) for (const m of S.booths[k]) set(m, (k === 'east') !== K.schengen ? C.shop : C.offShop)
  for (const [k, [m, b]] of Object.entries(S.isles)) { const mine = !K.desk || k === K.desk; set(m, mine ? C.desk : C.deskOff); b.forEach(d => d.material = S.matte(mine && K.desk ? C.route : C.white)) }
  for (const [g, m] of Object.entries(S.doors)) { const mine = last.kind === 'gate' && +g === last.gate, side = +g >= far()[0] && +g <= far()[1]; m.material = S.matte(mine ? C.route : side ? 0x2f8f6b : 0x8b8f95); m.scale.set(1, mine ? 1.35 : 1, 1) }
}

function lay() {
  segs.forEach(x => S.s.remove(x)); segs = []; if (runner) S.s.remove(runner); if (beam) S.s.remove(beam)
  stops = route(K); stops.forEach(s => { s.curve = track(s.path); s.end = s.curve.getPoint(1) })
  for (const s of stops) {
    const n = Math.ceil(long(s.path)), g = new T.TubeGeometry(s.curve, Math.max(24, n * 2), .95, 8, false)
    const m = new T.Mesh(g, new T.MeshBasicMaterial({ color: C.route, transparent: true, opacity: 1, fog: false })); const x = new T.Mesh(g, new T.MeshBasicMaterial({ color: C.route, transparent: true, opacity: .3, depthFunc: T.GreaterDepth, depthWrite: false, fog: false })); x.renderOrder = 3; m.add(x); m.renderOrder = 5
    // حافة بيضاء حول الطريق، فيظهر فوق أي لون
    const w = new T.Mesh(new T.TubeGeometry(s.curve, Math.max(24, n * 2), 1.45, 8, false), new T.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 1, side: T.BackSide, fog: false })); w.renderOrder = 4; m.add(w); m.userData.edge = w
    const cap = new T.Mesh(new T.SphereGeometry(.95, 24, 16), m.material); cap.position.copy(s.curve.getPoint(0)); m.add(cap)
    const tip = new T.Mesh(new T.ConeGeometry(2.1, 4.2, 28), m.material), dir = s.curve.getPoint(1).sub(s.curve.getPoint(.985)).normalize(); tip.quaternion.setFromUnitVectors(new Vector3(0, 1, 0), dir); tip.position.copy(s.end).addScaledVector(dir, .6); m.add(tip); m.userData.tip = tip
    S.s.add(m); segs.push(m)
  }
  runner = new T.Mesh(new T.SphereGeometry(1.55, 24, 16), new T.MeshBasicMaterial({ color: 0xffd23f, fog: false })); runner.visible = !calm; S.s.add(runner)
  const e = stops.at(-1)
  if (e.kind === 'gate') { const [x, y] = GATES[e.gate]; beam = new T.Mesh(new T.CylinderGeometry(1.5, 1.5, 26, 20, 1, true), new T.MeshBasicMaterial({ color: 0xffd23f, transparent: true, opacity: .55, side: T.DoubleSide, depthWrite: false, fog: false })); beam.position.copy(S.v([x, y, UP + 13])); S.s.add(beam) } else beam = null
  paint(); tags(); S.r.shadowMap.needsUpdate = true; dirty = true
}

// الأسماء فوق المجسم
function tags() {
  const box = $('#tags'); box.textContent = ''; labels = []
  const add = (cls, html, p, rank, when = () => true, i = -1) => { const n = document.createElement(i >= 0 ? 'button' : 'span'); n.className = cls; n.innerHTML = html; if (i >= 0) { n.onclick = () => go(i); n.setAttribute('aria-label', words(stops[i], i)[0]) } box.append(n); labels.push({ n, p, rank, when, i, w: 0, h: 0 }) }
  stops.forEach((s, i) => { const e = s.end.clone(), top = s.kind === 'gate' ? 26 : 6; e.y += top; add('pin' + (s.kind === 'gate' ? ' gate' : ''), s.kind === 'gate' ? num(s.gate) : `<svg viewBox="0 0 24 24">${ICON[s.kind]}</svg>`, e, 100 + i, undefined, i) })
  const no = (t, sub, x, y, z, rank, when) => add('no', `<b>${t}</b>${sub ? `<i>${sub}</i>` : ''}`, S.v([x, y, z]), rank, when)
  if (K.schengen) no(W('ليس طريقك'), W('البوابات %1$@ إلى %2$@', num(17), num(24)), 100, -2, UP + 5, 60)
  else no(W('ليس طريقك'), W('البوابات %1$@ إلى %2$@', num(1), num(16)), -34, 8, UP + 5, 60)
  // أسماء المناطق بلونها وصورتها، فتُعرف قبل أن تُقرأ
  const spot = (t, icon, color, x, y, z, rank, when) => add('area', `<em style="background:#${color.toString(16).padStart(6, '0')}"><svg viewBox="0 0 24 24">${icon}</svg></em>${t}`, S.v([x, y, z]), rank, when)
  const mid = q => [q.reduce((n, p) => n + p[0], 0) / q.length, q.reduce((n, p) => n + p[1], 0) / q.length], on = (...k) => () => step < 0 || k.includes(stops[step].kind)
  spot(W('المدخل'), ICON.stairs.replace(/d="[^"]*"/, 'd="M7 20V5h10v15M4 20h16M14 12.500v.5"'), 0xffffff, -89, -114, 6, 72, on('bag', 'stairs'))
  for (const [k, q] of Object.entries(ISLES)) spot(W('التسجيل %@', k), ICON.bag, C.desk, ...mid(q), 6, k === K.desk ? 71 : 22, () => step >= 0 && ['bag', 'stairs'].includes(stops[step].kind) && k !== K.desk)
  spot(W('التسجيل'), ICON.bag, C.desk, ...mid(ISLES.B), 7, 48, () => step < 0)
  spot(W('مقهى 24 ساعة').replace('24', num(24)), MORE.cup, C.shop, -86, -61, 4, 30, on('bag', 'stairs'))
  spot(W('التفتيش'), ICON.check, C.check, 13, 2, UP + 5, 50, () => step >= 0 && ['stamp', 'gate', 'hall'].includes(stops[step].kind))
  if (!K.schengen) spot(W('ختم الجوازات'), ICON.stamp, C.stamp, 50, 5, UP + 6, 49, () => step >= 0 && ['check', 'gate', 'hall'].includes(stops[step].kind))
  const [w1, w2] = K.schengen ? [shops.west[1], shops.west[0]] : [shops.east[0], shops.east[1]]
  spot(W('محلات ومطاعم'), MORE.shop, C.shop, ...mid(w1), UP + 5, 40, () => step < 0 || ['gate', 'hall', 'stamp'].includes(stops[step].kind))
  spot(W('محلات ومطاعم'), MORE.shop, C.shop, ...mid(w2), UP + 5, 21, () => step >= 0 && ['gate', 'hall'].includes(stops[step].kind))
  if (!K.schengen) spot(W('صالة الأعمال'), MORE.sofa, C.lounge, ...mid(lounge), UP + 5, 24, () => step >= 0 && ['gate', 'hall'].includes(stops[step].kind))
  const last = stops.at(-1)
  for (const [g, [x, y]] of Object.entries(GATES)) if (last.gate !== +g) add('num' + (+g >= far()[0] && +g <= far()[1] ? ' mine' : ''), num(g), S.v([x, y, UP + 5.5]), 10 - Math.abs(+g - (last.gate || 20)) / 30, () => view.d < 620)
  labels.forEach(l => { l.w = l.n.offsetWidth; l.h = l.n.offsetHeight }); labels.sort((a, b) => b.rank - a.rank)
}
function place(w, h) {
  const q = new Vector3(), used = [], cut = h - pad.bottom + 6
  for (const l of labels) {
    q.copy(l.p).project(S.cam)
    const x = (q.x + 1) / 2 * w, y = (1 - q.y) / 2 * h, a = x - l.w / 2, b = y - l.h, f = l.i >= 0 && l.i === step ? 8 : 3
    const ok = l.when() && q.z < 1 && a > 4 && a + l.w < w - 4 && b > K.top + 4 && y < cut && !used.some(u => a < u[2] + f && a + l.w > u[0] - f && b < u[3] + 2 && b + l.h > u[1] - 2)
    l.n.style.transform = `translate(${a.toFixed(1)}px,${b.toFixed(1)}px)`; l.n.classList.toggle('hide', !ok); if (l.i >= 0) l.n.classList.toggle('on', l.i === step)
    if (ok) used.push([a, b, a + l.w, b + l.h])
  }
}

// الكاميرا
const notch = document.createElement('i'); notch.style.cssText = 'position:fixed;visibility:hidden;padding-top:env(safe-area-inset-top)'; document.body.append(notch)
const inset = () => { K.top = parseFloat(getComputedStyle(notch).paddingTop) || 0; pad.top = K.top + 58 }
const pad = { top: 58, bottom: 250, side: 26 }
function eye(o, c = S.cam) { const cp = Math.cos(o.pitch); c.position.set(o.t.x + Math.sin(o.yaw) * cp * o.d, o.t.y + Math.sin(o.pitch) * o.d, o.t.z + Math.cos(o.yaw) * cp * o.d); c.lookAt(o.t); c.updateMatrixWorld() }
function fit(pts, yaw, pitch, least = 90) {
  const w = innerWidth, h = innerHeight, c = S.cam.clone(), o = { t: pts.reduce((a, p) => a.add(p), new Vector3()).divideScalar(pts.length), yaw, pitch, d: 400 }, q = new Vector3()
  const L = pad.side / w * 2 - 1, R_ = 1 - pad.side / w * 2, B = pad.bottom / h * 2 - 1, U = 1 - pad.top / h * 2
  for (let i = 0; i < 14; i++) {
    eye(o, c); let x0 = 9, x1 = -9, y0 = 9, y1 = -9
    for (const p of pts) { q.copy(p).project(c); x0 = Math.min(x0, q.x); x1 = Math.max(x1, q.x); y0 = Math.min(y0, q.y); y1 = Math.max(y1, q.y) }
    const k = Math.max((x1 - x0) / (R_ - L), (y1 - y0) / (U - B)), hh = Math.tan(c.fov * Math.PI / 360) * o.d, dx = (x0 + x1) / 2 - (L + R_) / 2, dy = (y0 + y1) / 2 - (B + U) / 2
    const right = new Vector3(Math.cos(yaw), 0, -Math.sin(yaw)), fwd = new Vector3(-Math.sin(yaw), 0, -Math.cos(yaw))
    o.t.addScaledVector(right, dx * hh * c.aspect).addScaledVector(fwd, dy * hh / Math.sin(pitch)); o.d = Math.min(1100, Math.max(least, o.d * (1 + (k - 1) * .9)))
  }
  return o
}
const heading = (a, b) => Math.atan2(-(b.x - a.x), -(b.z - a.z))
function shot(i) {
  if (i < 0) { const pts = stops.flatMap(s => s.curve.getPoints(6)); pts.push(S.v([-108, -66, UP]), S.v([-40, 30, UP]), S.v([124, -8, UP]), S.v([-20, 44, UP])); if (beam) pts.push(stops.at(-1).end.clone().setY(UP + 27)); return fit(pts, heading(S.v([-100, -92]), S.v([112, 14])), 1.02) }
  const s = stops[i], pts = s.curve.getPoints(24), a = pts[0], b = s.end, from = s.kind === 'check' ? s.curve.getPoint(.15) : a
  // عند الختم ننظر كما يخرج المسافر من التفتيش، فيكون اليمين يمينًا
  if (s.kind === 'stamp') { pts.push(S.v([18, -6, UP]), S.v([10, 24, UP]), S.v([56, 6, UP])); return fit(pts, heading(S.v([18.2, -7.3]), S.v([28.3, 12.5])), .86, 85) }
  if (s.kind === 'gate') pts.push(b.clone().setY(UP + 27))
  if (s.kind === 'hall' && !K.schengen) pts.push(S.v([124, -6, UP]), S.v([61, 25, UP]))
  return fit(pts, heading(from, b), s.kind === 'stairs' ? .8 : .88, 125)
}
function to(o, ms = 1050) {
  if (calm || !ms) { view = o; fly = null; dirty = true; return }
  let y = o.yaw; while (y - view.yaw > Math.PI) y -= 2 * Math.PI; while (y - view.yaw < -Math.PI) y += 2 * Math.PI
  fly = { a: { ...view, t: view.t.clone() }, b: { ...o, yaw: y }, at: performance.now(), ms }
}
function go(i, ms) {
  step = Math.max(-1, Math.min(stops.length - 1, i)); touched = false
  const all = step < 0, m = Math.max(3, Math.round(stops.reduce((n, s) => n + long(s.path), 0) / 70))
  const [t, d, e] = all ? [W('طريقك من الباب إلى البوابة'), W('نحو %@ دقائق مشيًا دون الطوابير. الرمادي ليس طريقك.', num(m)), K.rail ? W('من القطار المعلّق يوصلك ممر مغطّى إلى الطابق الأول. تسليم الحقيبة في الطابق الأرضي.') : ''] : words(stops[step], step)
  $('#t').textContent = t; $('#d').textContent = d; $('#e').textContent = e; $('#e').hidden = !e
  $('#next').textContent = all ? W('ابدأ') : step === stops.length - 1 ? W('المطار كله') : W('التالي')
  document.querySelectorAll('#rail button').forEach((b, k) => { b.classList.toggle('on', k === step); b.classList.toggle('past', k < step); b.setAttribute('aria-current', k === step ? 'step' : 'false') })
  segs.forEach((g, k) => { const on = all || k === step, near = Math.abs(k - step) === 1; g.material.opacity = on ? 1 : near ? .3 : .12; g.children[0].material.opacity = on ? .34 : near ? .07 : 0; g.userData.edge.material.opacity = on ? 1 : near ? .35 : .15; g.userData.tip.visible = all ? k === stops.length - 1 : on && stops[k].kind !== 'stairs' })
  const low = !all && (stops[step].kind === 'bag' || stops[step].kind === 'stairs')
  S.veil.glass.want = low ? 0 : all || !K.schengen ? .2 : 1; S.veil.strip.want = !all && stops[step].kind === 'bag' ? 0 : 1
  const p = $('#panel').getBoundingClientRect(); pad.bottom = innerHeight - p.top + 22; inset()
  to(shot(step), ms); dirty = true
}

function rail() {
  $('#rail').innerHTML = stops.map((s, i) => `<button aria-label="${words(s, i)[0]}"><svg viewBox="0 0 24 24">${ICON[s.kind]}</svg></button>`).join('')
  document.querySelectorAll('#rail button').forEach((b, i) => b.onclick = () => go(i))
}

// الأصابع: إصبع يدور، وإصبعان يقرّبان ويحرّكان
function hands(el) {
  const pts = new Map(); let gap = 0, mid = null, ang = 0, tap = 0
  const two = () => { const [a, b] = [...pts.values()]; return { g: Math.hypot(a.x - b.x, a.y - b.y), m: { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }, a: Math.atan2(b.y - a.y, b.x - a.x) } }
  const pan = (dx, dy) => { const k = 2 * Math.tan(S.cam.fov * Math.PI / 360) * view.d / innerHeight; view.t.addScaledVector(new Vector3(Math.cos(view.yaw), 0, -Math.sin(view.yaw)), -dx * k).addScaledVector(new Vector3(-Math.sin(view.yaw), 0, -Math.cos(view.yaw)), dy * k / Math.sin(view.pitch)); view.t.x = M.clamp(view.t.x, -170, 170); view.t.z = M.clamp(view.t.z, -110, 160) }
  el.addEventListener('pointerdown', e => { el.setPointerCapture(e.pointerId); pts.set(e.pointerId, { x: e.clientX, y: e.clientY }); fly = null; if (pts.size === 2) { const t = two(); gap = t.g; mid = t.m; ang = t.a } const n = performance.now(); if (pts.size === 1) { if (n - tap < 300) go(step); tap = n } })
  el.addEventListener('pointermove', e => {
    const p = pts.get(e.pointerId); if (!p) return
    const dx = e.clientX - p.x, dy = e.clientY - p.y; if (Math.abs(dx) + Math.abs(dy) > 3) tap = 0; p.x = e.clientX; p.y = e.clientY; touched = true
    if (pts.size === 1) { view.yaw -= dx * .0055; view.pitch = M.clamp(view.pitch + dy * .0045, .32, 1.5) }
    else if (pts.size === 2) { const t = two(); view.d = M.clamp(view.d * gap / t.g, 55, 1100); let a = t.a - ang; if (a > Math.PI) a -= 2 * Math.PI; if (a < -Math.PI) a += 2 * Math.PI; view.yaw += a; pan(t.m.x - mid.x, t.m.y - mid.y); gap = t.g; mid = t.m; ang = t.a }
    dirty = true
  })
  const up = e => { pts.delete(e.pointerId); if (pts.size === 1) mid = null }
  el.addEventListener('pointerup', up); el.addEventListener('pointercancel', up)
  el.addEventListener('wheel', e => { e.preventDefault(); fly = null; view.d = M.clamp(view.d * Math.exp(e.deltaY * .0012), 55, 1100); dirty = true }, { passive: false })
}

function size() { const w = innerWidth, h = innerHeight; S.r.setPixelRatio(Math.min(devicePixelRatio || 1, 2.5)); S.r.setSize(w, h, false); S.cam.aspect = w / h; S.cam.updateProjectionMatrix(); dirty = true }
const ease = t => t < .5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2
export function draw(now) {
  if (fly) { const f = Math.min(1, (now - fly.at) / fly.ms), e = ease(f), { a, b } = fly; view.t = a.t.clone().lerp(b.t, e); view.yaw = a.yaw + (b.yaw - a.yaw) * e; view.pitch = a.pitch + (b.pitch - a.pitch) * e; view.d = a.d * Math.pow(b.d / a.d, e); if (f === 1) fly = null; dirty = true }
  if (!calm && runner) { const all = step < 0, n = all ? stops.reduce((x, s) => x + long(s.path), 0) : long(stops[step].path); let d = (now / 1000 * (all ? 46 : 17)) % (n + (all ? 30 : 9)); let s = all ? stops[0] : stops[step]; if (all) for (const x of stops) { s = x; const l = long(x.path); if (d <= l) break; d -= l } runner.position.copy(s.curve.getPoint(Math.min(1, Math.max(0, d / long(s.path))))); if (beam) beam.material.opacity = .42 + .14 * Math.sin(now / 520) }
  for (const l of Object.values(S.veil)) if (l.o !== l.want) { l.o = calm || Math.abs(l.o - l.want) < .02 ? l.want : l.o + (l.want - l.o) * .14; l.m.material.forEach(x => { x.opacity = l.o; x.depthWrite = l.o > .9 }); l.m.visible = l.o > .01; l.e.children.forEach(c => { c.material.opacity = Math.min(.75, l.o * 1.7) }); dirty = true }
  // الضباب يبعد مع الكاميرا، فلا يختفي المبنى حين نراه كله
  S.s.fog.near = view.d + 20; S.s.fog.far = view.d + 560
  eye(view); S.r.render(S.s, S.cam); place(innerWidth, innerHeight); dirty = Object.values(S.veil).some(l => l.o !== l.want)
}
function loop(now) { if (!document.hidden && (dirty || fly || !calm)) draw(now); requestAnimationFrame(loop) }

export function update(o) { Object.assign(K, o); const n = stops.length; lay(); rail(); go(n === stops.length ? step : -1, 0) }
export function start() {
  document.documentElement.lang = K.lang || 'ar'; document.documentElement.dir = K.ltr ? 'ltr' : 'rtl'; $('#foot').textContent = W('الطريق والأثاث تقريبيان داخل القاعات. المبنى © أوبن ستريت ماب')
  S = build($('#c'), innerWidth < 700); size(); lay(); rail(); hands($('#c'))
  $('#next').onclick = () => go(step === stops.length - 1 ? -1 : step + 1)
  $('#panel').addEventListener('pointerdown', e => { const x = e.clientX, y = e.clientY; const up = u => { const dx = u.clientX - x; if (Math.abs(dx) > 50 && Math.abs(u.clientY - y) < 60) go(step + (dx > 0 ? 1 : -1)); removeEventListener('pointerup', up) }; addEventListener('pointerup', up) })
  $('#c').addEventListener('webglcontextlost', e => { e.preventDefault(); location.reload() })
  addEventListener('resize', () => { size(); labels.forEach(l => { l.w = l.n.offsetWidth; l.h = l.n.offsetHeight }); go(step, 0) })
  // حافة الشاشة العليا تُعرف بعد الفتح بلحظة
  new ResizeObserver(() => { const o = K.top; inset(); if (o !== K.top && !touched) go(step, 0) }).observe(notch, { box: 'border-box' })
  go(K.step, 0); requestAnimationFrame(loop); document.body.classList.add('ready')
  window.webkit?.messageHandlers?.khazna?.postMessage('ready')
}
window.Khazna = { update, go, state: () => ({ shade: S.kind, step, stops: stops.map(s => s.kind), view, touched }), draw }
start()
