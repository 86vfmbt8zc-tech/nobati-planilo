import { build, track, T, C } from './scene.js'
import { route, long, GATES, UP, wings, shops, lounge, desks as ISLES } from './place.js'
import { SPOTS, find, near, node, height } from './spots.js'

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

// ما تبحث عنه في المطار: لكل نوع صورة واسم ولون
const SEEK = [
  ['wc', 'أقرب حمام', 'حمام', C.wc, '<path d="M7.5 5.200a1.300 1.300 0 1 0 0-.01M5.500 8.500h4l1 5.500H9l-.4 5.500H6.400L6 14H4.500l1-5.500ZM16.500 5.200a1.300 1.300 0 1 0 0-.01M14.500 8.500h4v6h-1.200v5h-1.600v-5h-1.200v-6ZM12 4v16"/>'],
  ['water', 'أقرب ماء', 'ماء', C.wc, '<path d="M12 3.500c3 3.700 5 6.300 5 9.200a5 5 0 0 1-10 0c0-2.900 2-5.500 5-9.200ZM9.700 13.200c.2 1.200 1 2 2.100 2.200"/>'],
  ['charge', 'أقرب شاحن', 'شاحن', 0xf5cf5e, '<path d="M13 3 6.500 13H11l-1 8 7.500-11H13l0-7Z"/>'],
  ['cafe', 'أقرب مقهى', 'مقهى', C.shop, MORE.cup],
  ['food', 'أقرب مطعم', 'مطعم', C.food, '<path d="M7 3.500v5.500a2 2 0 0 0 4 0V3.500M9 3.500V20.500M16.500 3.500c-1.700 1-2.500 3.300-2.500 6 0 1.800.8 3 2.500 3v8V3.500Z"/>'],
  ['shop', 'أقرب محل', 'محلات', C.shop, MORE.shop],
  ['atm', 'أقرب صرّاف آلي', 'صرّاف آلي', C.pharmacy, '<path d="M3.500 6h17v9h-17V6ZM12 12.500a2 2 0 1 0 0-4 2 2 0 0 0 0 4ZM6 18h12M8 20.500h8"/>'],
  ['change', 'صرف العملات', 'صرف عملات', C.pharmacy, '<path d="M4 8.500h13M14 5l3.500 3.500L14 12M20 15.500H7M10 12l-3.500 3.500L10 19"/>'],
  ['lift', 'أقرب مصعد', 'مصعد', C.steel, '<path d="M5 3.500h14v17H5v-17ZM9.500 10 12 7l2.500 3M9.500 14l2.500 3 2.500-3"/>'],
  ['pharmacy', 'الصيدلية', 'صيدلية', C.pharmacy, '<path d="M9.500 4h5v5.500H20v5h-5.500V20h-5v-5.500H4v-5h5.500V4Z"/>'],
  ['kids', 'ركن الأطفال', 'أطفال', C.stamp, '<path d="M12 8.500a2.500 2.500 0 1 0 0-5 2.500 2.500 0 0 0 0 5ZM5 8l4 3h6l4-3M9 11v5l-1.500 4.500M15 11v5l1.500 4.500M9 16h6"/>'],
  ['info', 'مكتب المعلومات', 'معلومات', C.check, '<path d="M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18ZM12 11v5.500M12 7.500v.3"/>'],
  ['assist', 'مساعدة المسافرين', 'مساعدة', C.check, '<path d="M10.500 5.200a1.400 1.400 0 1 0 0-.01M10.500 8.500v5.500h5l2.500 5M10.500 11h4M8 12.200a4.700 4.700 0 1 0 6.300 6.200"/>'],
  ['aid', 'الإسعاف', 'إسعاف', C.aid, '<path d="M4 7.500h16v11.500H4V7.500ZM9 7.500V5h6v2.500M12 10.500v5.500M9.200 13.200h5.600"/>'],
  ['wrap', 'تغليف الحقائب', 'تغليف حقائب', C.desk, ICON.bag],
  ['big', 'الحقائب الكبيرة', 'حقائب كبيرة', C.desk, ICON.bag],
  ['lounge', 'صالة الأعمال', 'صالة الأعمال', C.lounge, MORE.sofa],
  ['taxi', 'التاكسي', 'تاكسي', 0xf5cf5e, '<path d="M4 16.500v-4l2-5.500h12l2 5.500v4H4ZM4 12.500h16M7 16.500v2M17 16.500v2M10 7V4.500h4V7"/>'],
  ['bus', 'الحافلات', 'حافلة', C.check, '<path d="M5 4.500h14v12.500H5V4.500ZM5 11h14M8 17v2.500M16 17v2.500M8 14h.3M15.700 14h.3"/>'],
  ['train', 'القطار المعلّق', 'القطار المعلّق', C.check, '<path d="M3 4h18M12 4v3M6 7h12a1.500 1.500 0 0 1 1.500 1.500V16A2.500 2.500 0 0 1 17 18.500H7A2.500 2.500 0 0 1 4.500 16V8.500A1.500 1.500 0 0 1 6 7ZM4.500 13h15"/>'],
]
const QIBLA = '<path d="M5 9.500 12 6l7 3.500V19H5V9.500ZM5 12l7 3 7-3M12 15v4"/>', MECCA = 125
let seek = null, hit = null, way2 = null, me = null, dot = null, arrow = null, level = 1
let stops = [], S, R, step = -1, view = { t: new Vector3(), yaw: 0, pitch: 1, d: 400 }, fly = null, dirty = true, touched = false, labels = [], runner, segs = [], beam

const far = () => K.schengen ? [1, 16] : [17, 24]
function words(s, i) {
  const g = num(s.gate || '')
  switch (s.kind) {
    case 'bag': return [W('سلّم حقيبتك'), K.desks ? (K.desks.includes('-') ? W('المكاتب %1$@ إلى %2$@، الصف %3$@', ...num(K.desks).split('-'), K.desk) : W('المكتب %1$@، الصف %2$@', num(K.desks), K.desk)) : W('الصف %@', K.desk), W('حولك: صرّاف آلي، وتغليف حقائب، ومقهى لا يغلق.')]
    case 'stairs': return [K.desk ? W('اصعد السلّم') : W('ادخل واصعد السلّم'), K.desk ? W('السلّم الكهربائي إلى الطابق الأول') : W('المكاتب تظهر هنا حين يعلنها المطار'), W('بجانب السلّم فوق: مكتب صرف العملات.')]
    case 'check': return [W('التفتيش'), W('امشِ مع الواجهة حتى أجهزة التفتيش'), W('جهّز رمز بطاقة الصعود، فبه تفتح البوابات الآلية.')]
    case 'stamp': return [W('در مع الممر حتى ختم الجواز'), W('اليسار لرحلات أوروبا، ليس طريقك'), W('جهّز الجواز وبطاقة الصعود معًا.')]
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
  const add = (cls, html, p, rank, when = () => true, i = -1) => { const n = document.createElement(i >= 0 || cls === 'srv' ? 'button' : 'span'); n.className = cls; n.innerHTML = html; if (i >= 0) { n.onclick = () => go(i); n.setAttribute('aria-label', words(stops[i], i)[0]) } box.append(n); labels.push({ n, p, rank, when, i, w: 0, h: 0 }); return n }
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
  // الخدمات: علامة صغيرة لكل واحدة، تظهر حين نقترب أو حين تبحث عنها
  const zones = () => step < 0 ? 'gl' : { bag: 'g', stairs: 'gl', check: 'l', stamp: 's' }[stops[step].kind] || (K.schengen ? 's' : 'n')
  for (const [k, , t, c, icon] of SEEK) for (const [x, y, z] of SPOTS[k]) { const n = add('srv', `<em style="background:#${c.toString(16).padStart(6, '0')}"><svg viewBox="0 0 24 24">${icon}</svg></em>`, S.v([x, y, height(z) + 3.2]), 12, () => seek ? seek === k && (z === 'g') === !level : view.d < 330 && step >= 0 && zones().includes(z) && (z === 'g' ? x < -62 : true)); n.dataset.k = k; n.setAttribute('aria-label', W(t)); n.onclick = () => look(k) }
  const last = stops.at(-1)
  for (const [g, [x, y]] of Object.entries(GATES)) if (last.gate !== +g) add('num' + (+g >= far()[0] && +g <= far()[1] ? ' mine' : ''), num(g), S.v([x, y, UP + 5.5]), 10 - Math.abs(+g - (last.gate || 20)) / 30, () => view.d < 620)
  labels.forEach(l => { l.w = l.n.offsetWidth; l.h = l.n.offsetHeight }); labels.sort((a, b) => b.rank - a.rank)
}
function place(w, h) {
  const q = new Vector3(), used = [], cut = h - pad.bottom + 6
  for (const l of labels) {
    q.copy(l.p).project(S.cam)
    const x = (q.x + 1) / 2 * w, y = (1 - q.y) / 2 * h, a = x - l.w / 2, b = y - l.h, f = l.i >= 0 && l.i === step ? 8 : 3
    const ok = (!seek || l.n.classList.contains('srv') || l.goal) && l.when() && q.z < 1 && a > 4 && a + l.w < w - 4 && b > K.top + 4 + (K.extra ? K.extra + 44 : 0) && y < cut && !used.some(u => a < u[2] + f && a + l.w > u[0] - f && b < u[3] + 2 && b + l.h > u[1] - 2)
    l.n.style.transform = `translate(${a.toFixed(1)}px,${b.toFixed(1)}px)`; l.n.classList.toggle('hide', !ok); if (l.i >= 0) l.n.classList.toggle('on', l.i === step)
    if (ok) used.push([a, b, a + l.w, b + l.h])
  }
}

// الكاميرا
const notch = document.createElement('i'); notch.style.cssText = 'position:fixed;visibility:hidden;padding-top:env(safe-area-inset-top)'; document.body.append(notch)
const inset = () => { K.top = parseFloat(getComputedStyle(notch).paddingTop) || 0; pad.top = K.top + 58 + (K.extra || 0) }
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
  if (seek) calmDown(); floor(1)
  step = Math.max(-1, Math.min(stops.length - 1, i)); touched = false
  const all = step < 0, m = Math.max(3, Math.round(stops.reduce((n, s) => n + long(s.path), 0) / 70))
  const [t, d, e] = all ? [W('طريقك من الباب إلى البوابة'), W('نحو %@ دقائق مشيًا دون الطوابير. الرمادي ليس طريقك.', num(m)), K.rail ? W('من القطار المعلّق يوصلك ممر مغطّى إلى الطابق الأول. تسليم الحقيبة في الطابق الأرضي.') : ''] : words(stops[step], step)
  say(t, d, e)
  $('#next').textContent = all ? W('ابدأ') : step === stops.length - 1 ? W('المطار كله') : W('التالي')
  document.querySelectorAll('#rail button').forEach((b, k) => { b.classList.toggle('on', k === step); b.classList.toggle('past', k < step); b.setAttribute('aria-current', k === step ? 'step' : 'false') })
  segs.forEach((g, k) => { const on = all || k === step, near = Math.abs(k - step) === 1; g.material.opacity = on ? 1 : near ? .3 : .12; g.children[0].material.opacity = on ? .34 : near ? .07 : 0; g.userData.edge.material.opacity = on ? 1 : near ? .35 : .15; g.userData.tip.visible = all ? k === stops.length - 1 : on && stops[k].kind !== 'stairs' })
  const low = !all && (stops[step].kind === 'bag' || stops[step].kind === 'stairs')
  S.veil.glass.want = low ? 0 : all || !K.schengen ? .2 : 1; S.veil.strip.want = !all && stops[step].kind === 'bag' ? 0 : 1
  room(); to(shot(step), ms); dirty = true
}
const room = () => { pad.bottom = innerHeight - $('#dock').getBoundingClientRect().top + 18; inset() }

// ———————————————————————————— ابحث عن أي مكان
const floor = n => { if (level === n) return; level = n; S.upper.visible = !!n; S.lower.visible = !n; S.r.shadowMap.needsUpdate = true; dirty = true }
/** من أين نبدأ: مكانك إن عرفناه، وإلا أول الخطوة التي أنت فيها */
function here() {
  const k = step < 0 ? 'bag' : stops[step].kind, z = { bag: 'g', stairs: 'g', check: 'l', stamp: 's' }[k] || (K.schengen ? 's' : 'n')
  if (me && me.r < 40) { const [n, d] = near(me.x, me.y, z); if (d < 28) return [n, [me.x, me.y, z], true] }
  const p = step < 0 ? stops[0].path[0] : stops[step].path[0], [n] = near(p[0], p[1], z); return [n, [p[0], p[1], z]]
}
const where = z => ({ g: W('الطابق الأرضي'), l: W('الطابق الأول، قبل التفتيش'), s: W('بعد التفتيش'), n: W('بعد ختم الجواز') })[z]
function clean() { for (const m of [way2, arrow]) if (m) S.s.remove(m); way2 = arrow = null; labels = labels.filter(l => { if (l.goal) l.n.remove(); return !l.goal }) }
function calmDown() { seek = hit = null; clean(); $('#find .on')?.classList.remove('on'); segs.forEach(g => g.visible = true); if (runner) runner.visible = !calm; if (beam) beam.visible = true }
function look(k) {
  if (seek === k) return go(step)
  const c = SEEK.find(q => q[0] === k), [n, p, mine] = here(), l = find(k, n, p, K.schengen), h = l[0]
  $('#find .on')?.classList.remove('on'); const b = $(`#find [data-k="${k}"]`); b?.classList.add('on'); b?.scrollIntoView({ inline: 'center', block: 'nearest', behavior: calm ? 'auto' : 'smooth' })
  clean(); seek = k; hit = h; touched = false; segs.forEach(g => g.visible = false); runner.visible = false; if (beam) beam.visible = false
  if (!h) { say(W(c[1]), W('ليس في الجهة التي أنت فيها. ارجع خطوة لتجده.'), ''); $('#next').textContent = W('طريقي'); return }
  floor(h.z === 'g' ? 0 : 1)
  // نرسم من الطريق ما هو في الطابق الذي ننظر إليه
  const z = height(h.z), pts = h.path.filter(q => q[2] === z), other = h.path.length - pts.length, curve = track(pts.length > 1 ? pts.map(q => [q[0], q[1], q[2] || .5]) : [[pts[0][0] - 1, pts[0][1], z || .5], [pts[0][0], pts[0][1], z || .5]]), m = new T.Group(), len = Math.max(24, Math.ceil(long(pts)) * 2)
  const blue = new T.MeshBasicMaterial({ color: C.find, fog: false }), ghost = new T.MeshBasicMaterial({ color: C.find, transparent: true, opacity: .32, depthFunc: T.GreaterDepth, depthWrite: false, fog: false }), g = new T.TubeGeometry(curve, len, .85, 8, false), a = new T.Mesh(g, blue), x = new T.Mesh(g, ghost), w = new T.Mesh(new T.TubeGeometry(curve, len, 1.3, 8, false), new T.MeshBasicMaterial({ color: 0xffffff, side: T.BackSide, fog: false }))
  a.renderOrder = 6; x.renderOrder = 4; w.renderOrder = 5; m.add(a, x, w); const e = curve.getPoint(1), s0 = curve.getPoint(0)
  for (const [q, c2, k2] of [[s0, 0xffffff, 1.5], [s0, C.find, 1.05]]) { const o = new T.Mesh(new T.SphereGeometry(k2, 20, 14), new T.MeshBasicMaterial({ color: c2, fog: false, side: c2 === 0xffffff ? T.BackSide : T.DoubleSide })); o.position.copy(q); o.renderOrder = 7; m.add(o) }
  S.s.add(m); way2 = m
  const add = (cls, html, p2) => { const d = document.createElement('span'); d.className = cls; d.innerHTML = html; $('#tags').append(d); labels.unshift({ n: d, p: p2, rank: 200, when: () => true, i: -1, goal: true, w: d.offsetWidth, h: d.offsetHeight }) }
  add('aim', `<em style="background:#${c[3].toString(16).padStart(6, '0')}"><svg viewBox="0 0 24 24">${c[4]}</svg></em>${W(c[2])}`, e.clone().setY(e.y + 5)); add('area', mine ? W('أنت هنا تقريبًا') : W('من هنا'), s0.clone().setY(s0.y + 3.5))
  const min = Math.max(1, Math.round(h.far / 72)), more = l.length - 1
  say(W(c[1]), W('نحو %1$@ م، %2$@. %3$@', num(Math.max(5, Math.round(h.far / 5) * 5)), min === 1 ? W('دقيقة مشيًا') : min === 2 ? W('دقيقتان مشيًا') : W('%@ دقائق مشيًا', num(min)), where(h.z)), [other ? (h.z === 'g' ? W('انزل بالسلّم أو المصعد إلى الطابق الأرضي.') : W('اصعد بالسلّم أو المصعد إلى الطابق الأول.')) : '', k === 'lounge' ? W('مكانها قبل التفتيش، فادخلها قبل أن تعبر.') : '', more > 0 ? W('وغيره في المطار: %@', num(more)) : ''].filter(Boolean).join(' '))
  $('#next').textContent = W('طريقي'); room()
  const P2 = curve.getPoints(16); P2.push(e.clone().setY(e.y + 7)); to(fit(P2, s0.distanceTo(e) > 8 ? heading(s0, e) : view.yaw, .92, 165)); dirty = true
}
const say = (t, d, e) => { $('#t').textContent = t; $('#d').textContent = d; $('#e').textContent = e; $('#e').hidden = !e }
/** القبلة من مطار بولونيا: 125 درجة من الشمال */
function qibla() {
  if (seek === 'qibla') return go(step)
  $('#find .on')?.classList.remove('on'); $('#find [data-k="qibla"]').classList.add('on'); clean(); seek = 'qibla'; touched = false; segs.forEach(g => g.visible = false); runner.visible = false; if (beam) beam.visible = false; floor(1)
  const [, p] = here(), a = MECCA * Math.PI / 180, o = S.v([p[0], p[1], height(p[2]) + 3]), dir = new Vector3(Math.sin(a), 0, -Math.cos(a)), g = new T.Group(), gold = new T.MeshBasicMaterial({ color: 0xffd23f, fog: false }), end = o.clone().addScaledVector(dir, 34)
  const rod = new T.Mesh(new T.CylinderGeometry(.75, .75, 34, 14), gold); rod.position.copy(o).addScaledVector(dir, 17); rod.quaternion.setFromUnitVectors(new Vector3(0, 1, 0), dir); const tip = new T.Mesh(new T.ConeGeometry(2.8, 6, 24), gold); tip.position.copy(end); tip.quaternion.copy(rod.quaternion); const ring = new T.Mesh(new T.CylinderGeometry(3, 3, .4, 40), gold); ring.position.copy(o)
  g.add(rod, tip, ring); g.traverse(m => m.renderOrder = 8); S.s.add(g); arrow = g
  const d = document.createElement('span'); d.className = 'aim'; d.innerHTML = `<em style="background:#ffd23f"><svg viewBox="0 0 24 24">${QIBLA}</svg></em>${W('القبلة')}`; $('#tags').append(d); labels.unshift({ n: d, p: end.clone().setY(end.y + 5), rank: 200, when: () => true, i: -1, goal: true, w: d.offsetWidth, h: d.offsetHeight })
  aimed(); $('#next').textContent = W('طريقي'); room(); to(fit([o, end, o.clone().addScaledVector(dir, -14)], Math.atan2(-dir.x, -dir.z), .9, 200)); dirty = true
}
/** كم تدور حتى تستقبلها، من بوصلة الهاتف */
function aimed() {
  if (seek !== 'qibla') return
  let d = W('جنوب شرق، %@ درجة من الشمال', num(MECCA)); if (me && me.a >= 0) { const t = ((MECCA - me.a + 540) % 360) - 180; d = Math.abs(t) < 8 ? W('أنت تستقبلها الآن') : t > 0 ? W('در يمينًا %@ درجة', num(Math.round(t))) : W('در يسارًا %@ درجة', num(Math.round(-t))) }
  if ($('#d').textContent !== d || $('#t').textContent !== W('القبلة')) say(W('القبلة'), d, W('خريطة المطار لا تذكر مصلّى. اسأل مكتب المعلومات في الطابق الأرضي.'))
}
/** مكانك من الهاتف: داخل المبنى يخطئ عشرات الأمتار، فنرسم دائرة الشك حوله */
function you(o) {
  me = o; if (dot) S.s.remove(dot); dot = null; aimed(); dirty = true; if (!o || o.x === undefined || o.r > 90) return
  const z = height(step < 0 || seek && !level ? 'g' : { bag: 'g', stairs: 'g' }[stops[step]?.kind] || 'l') + (level ? .6 : .9), g = new T.Group(), flat = (r, c, a, y) => { const m = new T.Mesh(new T.CircleGeometry(r, 48), new T.MeshBasicMaterial({ color: c, transparent: true, opacity: a, depthTest: false, fog: false })); m.rotation.x = -Math.PI / 2; m.position.y = y; m.renderOrder = 9; g.add(m) }
  flat(Math.max(4, o.r), 0x3d8bff, .16, 0); flat(2.5, 0xffffff, 1, .1); flat(1.8, 0x2f7bff, 1, .2)
  if (o.a >= 0) { const s = new T.Shape(); s.moveTo(0, 8.5); s.lineTo(3.2, 2); s.lineTo(-3.2, 2); s.closePath(); const c = new T.Mesh(new T.ShapeGeometry(s), new T.MeshBasicMaterial({ color: 0x2f7bff, transparent: true, opacity: .5, depthTest: false, fog: false, side: T.DoubleSide })); c.rotation.x = -Math.PI / 2; const h = new T.Group(); h.add(c); h.rotation.y = -o.a * Math.PI / 180; c.renderOrder = 9; g.add(h) }
  g.position.copy(S.v([o.x, o.y, z])); S.s.add(g); dot = g
}
function chips() {
  const box = $('#find'); box.innerHTML = [...SEEK.map(([k, , t, c, icon]) => [k, t, c, icon]).slice(0, 5), ['qibla', 'القبلة', 0xffd23f, QIBLA], ...SEEK.slice(5).map(([k, , t, c, icon]) => [k, t, c, icon])].map(([k, t, c, icon]) => `<button data-k="${k}"><em style="background:#${c.toString(16).padStart(6, '0')}"><svg viewBox="0 0 24 24">${icon}</svg></em>${W(t)}</button>`).join('')
  box.querySelectorAll('button').forEach(b => b.onclick = () => b.dataset.k === 'qibla' ? qibla() : look(b.dataset.k))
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
  if (!calm && runner?.visible) { const all = step < 0, n = all ? stops.reduce((x, s) => x + long(s.path), 0) : long(stops[step].path); let d = (now / 1000 * (all ? 46 : 17)) % (n + (all ? 30 : 9)); let s = all ? stops[0] : stops[step]; if (all) for (const x of stops) { s = x; const l = long(x.path); if (d <= l) break; d -= l } runner.position.copy(s.curve.getPoint(Math.min(1, Math.max(0, d / long(s.path))))); if (beam) beam.material.opacity = .42 + .14 * Math.sin(now / 520) }
  for (const l of Object.values(S.veil)) if (l.o !== l.want) { l.o = calm || Math.abs(l.o - l.want) < .02 ? l.want : l.o + (l.want - l.o) * .14; l.m.material.forEach(x => { x.opacity = l.o; x.depthWrite = l.o > .9 }); l.m.visible = l.o > .01; l.e.children.forEach(c => { c.material.opacity = Math.min(.75, l.o * 1.7) }); dirty = true }
  // الضباب يبعد مع الكاميرا، فلا يختفي المبنى حين نراه كله
  S.s.fog.near = view.d + 20; S.s.fog.far = view.d + 560
  eye(view); S.r.render(S.s, S.cam); place(innerWidth, innerHeight); dirty = Object.values(S.veil).some(l => l.o !== l.want)
}
function loop(now) { if (!document.hidden && (dirty || fly || !calm)) draw(now); requestAnimationFrame(loop) }

export function update(o) { const k = seek; Object.assign(K, o); const n = stops.length; lay(); rail(); go(n === stops.length ? step : -1, 0); if (k && k !== 'qibla') look(k); if (me) you(me) }
export function start() {
  document.documentElement.lang = K.lang || 'ar'; document.documentElement.dir = K.ltr ? 'ltr' : 'rtl'; $('#foot').textContent = W('الطريق والأثاث تقريبيان داخل القاعات. المبنى © أوبن ستريت ماب')
  S = build($('#c'), innerWidth < 700); size(); lay(); rail(); chips(); hands($('#c'))
  $('#next').onclick = () => seek ? go(step) : go(step === stops.length - 1 ? -1 : step + 1)
  $('#panel').addEventListener('pointerdown', e => { const x = e.clientX, y = e.clientY; const up = u => { const dx = u.clientX - x; if (Math.abs(dx) > 50 && Math.abs(u.clientY - y) < 60) go(step + (dx > 0 ? 1 : -1)); removeEventListener('pointerup', up) }; addEventListener('pointerup', up) })
  $('#c').addEventListener('webglcontextlost', e => { e.preventDefault(); location.reload() })
  addEventListener('resize', () => { size(); labels.forEach(l => { l.w = l.n.offsetWidth; l.h = l.n.offsetHeight }); go(step, 0) })
  // حافة الشاشة العليا تُعرف بعد الفتح بلحظة
  new ResizeObserver(() => { const o = K.top; inset(); if (o !== K.top && !touched) go(step, 0) }).observe(notch, { box: 'border-box' })
  go(K.step, 0); requestAnimationFrame(loop); document.body.classList.add('ready')
  window.webkit?.messageHandlers?.khazna?.postMessage('ready')
}
window.Khazna = { update, go, look, qibla, you, state: () => ({ shade: S.kind, seek, hit, level, step, stops: stops.map(s => s.kind), view, touched }), draw }
start()
