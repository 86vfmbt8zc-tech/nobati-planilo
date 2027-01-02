// الأثواب: سبعة أشكال لكل ما فوق الخريطة. لكل شكل أيقوناته ومادته وحركته وصوته، والخريطة تحته لا تتغير
import dots from './dots.json'
const ORDER = ['close', 'layers', 'where', 'camera', 'north', 'search', 'bell', 'list', 'ticket', 'star', 'bus', 'train', 'home', 'work', 'swap', 'heli']
export const GOWNS = [['none', 'العادي'], ['wax', 'الشمع'], ['gold', 'الكنوز'], ['dot', 'النقطة الحية'], ['paper', 'الورق المقصوص'], ['board', 'لوحة المحطة'], ['ice', 'الجليد']]
const HOSTS = [['#close', 'close'], ['#layers', 'layers'], ['#where', 'where'], ['#camb', 'camera'], ['#needle', 'north'], ['#search', 'search'], ['#rideb', 'bell'], ['#allbtn', 'list'], ['#buybtn', 'ticket'], ['#swap', 'swap'], ['#nh', 'home'], ['#nw', 'work']]
const calm = matchMedia('(prefers-reduced-motion:reduce)'), pos = k => { const i = ORDER.indexOf(k); return `${i % 4 * 100 / 3}% ${(i >> 2) * 100 / 3}%` }
let now_ = 'none', base = ''

/// رسمة الأيقونة في هذا الشكل
export function art(k, g = now_) {
  const s = document.createElement('span'); s.className = 'gi g-' + g; s.dataset.k = k
  const leaf = (n, c) => `<i class="${c}" style="background-image:url(${base}gown-${n}.webp);background-position:${pos(k)}"></i>`
  if (g === 'paper') s.innerHTML = leaf('pit', 'pit') + leaf('rim', 'rim')
  else if (g === 'dot') s.innerHTML = leaf('dot', 'ink') + dots.at[k].map(([x, y, r]) => `<b style="left:${x - r}%;top:${y - r}%;width:${r * 2}%;height:${r * 2}%;--h:${dots.hue[k]}"></b>`).join('')
  else if (g !== 'none') s.innerHTML = leaf(g, 'ink')
  return s }

// ————— الحركة: ينكسر، أو يدور، أو ينطّ، أو يتفتح، أو يتقلّب، أو يتشقق
const ease = 'cubic-bezier(.2,.9,.25,1)', spring = 'linear(0,0.062,0.209,0.391,0.574,0.737,0.869,0.966,1.031,1.067,1.082,1.082,1.072,1.058,1.043,1.028,1.016,1.006,1,0.996,0.994,0.995,1)'
const shards = (s, polys, move, ms, back = .46) => { const a = s.querySelector('.ink'); if (!a) return; for (const e of s.querySelectorAll('.shard')) e.remove(); a.getAnimations().forEach(q => q.cancel()); a.animate([{ opacity: 0 }, { opacity: 0, offset: .86 }, { opacity: 1 }], ms); polys.forEach((p, i) => { const c = a.cloneNode(); c.className = 'shard'; c.style.clipPath = `polygon(${p.map(v => v[0] + '% ' + v[1] + '%').join(',')})`; s.append(c); const [x, y, r] = move(p, i); c.animate([{ transform: 'none' }, { transform: `translate(${x}px,${y}px) rotate(${r}deg)`, offset: back, easing: 'cubic-bezier(.6,0,.3,1)' }, { transform: 'none', offset: .88 }, { transform: 'none' }], { duration: ms, easing: ease }).onfinish = () => c.remove() }) }
const mid = p => p.reduce((a, v) => [a[0] + v[0] / p.length, a[1] + v[1] / p.length], [0, 0])
// شقّ متعرّج واحد في الشمع، وخمسة في الجليد
const CRACK = [[[-5, -5], [58, -5], [47, 22], [60, 38], [42, 56], [55, 74], [46, 105], [-5, 105]], [[58, -5], [105, -5], [105, 105], [46, 105], [55, 74], [42, 56], [60, 38], [47, 22]]]
const ICE = [[[-5, -5], [44, -5], [50, 46], [-5, 34]], [[44, -5], [105, -5], [105, 26], [50, 46]], [[105, 26], [105, 80], [50, 46]], [[105, 80], [105, 105], [38, 105], [50, 46]], [[38, 105], [-5, 105], [-5, 34], [50, 46]]]
const bits = (s, n, css, far, ms) => { for (let i = 0; i < n; i++) { const e = document.createElement('u'), a = i / n * 6.283 + Math.random() * .6, d = far * (.55 + Math.random() * .6); e.style.cssText = css(i); s.append(e); e.animate([{ transform: 'translate(-50%,-50%) scale(1)', opacity: 1 }, { transform: `translate(calc(-50% + ${Math.cos(a) * d}px),calc(-50% + ${Math.sin(a) * d + 6}px)) scale(.2) rotate(${a * 90}deg)`, opacity: 0 }], { duration: ms * (.7 + Math.random() * .5), easing: 'cubic-bezier(.1,.7,.4,1)' }).onfinish = () => e.remove() } }
/// بطاقة تنقلب على مفصلها كما في لوحات القطارات
const flap = (a, s, n) => { if (!a) return; for (const e of s.querySelectorAll('.half')) e.remove(); let i = 0; const leaf = (clip, kf, next) => { const h = a.cloneNode(); h.className = 'half'; h.style.clipPath = clip; s.append(h); h.animate(kf, { duration: 64, easing: 'linear' }).onfinish = () => { h.remove(); next() } }, P = 'perspective(220px) rotateX('; const one = () => leaf('inset(0 0 50% 0)', [{ transform: P + '0)', filter: 'brightness(1)' }, { transform: P + '-90deg)', filter: 'brightness(.4)' }], () => leaf('inset(50% 0 0 0)', [{ transform: P + '90deg)', filter: 'brightness(1.5)' }, { transform: P + '0)', filter: 'brightness(1)' }], () => { if (++i < n) one() })); one() }
const glint = (s, ms) => { const a = s.querySelector('.ink'), g = document.createElement('i'); g.className = 'glint'; g.style.cssText = `-webkit-mask-image:${a.style.backgroundImage};-webkit-mask-position:${a.style.backgroundPosition}`; s.append(g); g.animate([{ backgroundPosition: '150% 0' }, { backgroundPosition: '-60% 0' }], { duration: ms, easing: 'ease-in-out' }).onfinish = () => g.remove() }
const HIT = {
  wax(s) { shards(s, CRACK, (p, i) => [i ? 7 : -7, i ? 3 : -1, i ? 13 : -11], 620); bits(s, 9, () => `width:${3 + Math.random() * 4}px;height:${2 + Math.random() * 3}px;background:#a3141d;border-radius:40% 60% 55% 45%`, 42, 560) },
  gold(s) { const a = s.querySelector('.ink'), k = s.dataset.k; if (k === 'bell') a.animate([0, 17, -14, 9, -6, 3, 0].map(r => ({ transform: `rotate(${r}deg)`, transformOrigin: '50% 12%' })), 760); else a.animate([{ transform: 'perspective(260px) rotateY(0)' }, { transform: 'perspective(260px) rotateY(360deg)' }], { duration: 820, easing: 'cubic-bezier(.3,.1,.15,1)' }); glint(s, 820); bits(s, 6, () => 'width:4px;height:4px;background:#ffe9a6;border-radius:50%;box-shadow:0 0 5px #ffd36b', 34, 640) },
  dot(s) { s.querySelectorAll('b').forEach((b, i) => b.animate([{ transform: 'scale(1.25,.7)' }, { transform: 'translateY(-15px) scale(.9,1.12)', offset: .3, easing: 'cubic-bezier(.5,0,.9,.6)' }, { transform: 'translateY(0) scale(1.28,.72)', offset: .55 }, { transform: 'translateY(-5px) scale(.97,1.04)', offset: .72 }, { transform: 'none' }], { duration: 640, delay: i * 70, easing: 'cubic-bezier(.1,.6,.4,1)' })); s.querySelector('.ink').animate([{ transform: 'none' }, { transform: 'scale(1.05,.9) translateY(3px)', offset: .5 }, { transform: 'none' }], { duration: 560, delay: 120, easing: spring }) },
  paper(s) { s.querySelector('.rim').animate([{ transform: 'none' }, { transform: 'scale(1.16) rotate(7deg)', offset: .34 }, { transform: 'none' }], { duration: 680, easing: ease }); s.querySelector('.pit').animate([{ transform: 'none' }, { transform: 'scale(.86) rotate(-9deg)', offset: .3 }, { transform: 'scale(1.05) rotate(2deg)', offset: .66 }, { transform: 'none' }], { duration: 680, easing: ease }) },
  board(s, n = 2) { flap(s.querySelector('.ink'), s, n) },
  ice(s) { shards(s, ICE, p => { const [x, y] = mid(p); return [(x - 50) * .2, (y - 46) * .2, (x - 50) * .16] }, 660, .4); bits(s, 10, () => `width:${2 + Math.random() * 4}px;height:${2 + Math.random() * 4}px;background:#eefaff;clip-path:polygon(50% 0,100% 60%,30% 100%,0 40%)`, 40, 620) },
}
// الظهور أول مرة: واحد بعد واحد، في أقل من نصف ثانية
const COME = { wax: [{ transform: 'scale(1.9) rotate(-9deg)', opacity: 0 }, { transform: 'scale(.9,.94)', opacity: 1, offset: .55 }, { transform: 'none', opacity: 1 }], gold: [{ transform: 'perspective(300px) translateY(-46px) rotateY(-200deg)', opacity: 0 }, { transform: 'perspective(300px) rotateY(12deg)', opacity: 1, offset: .7 }, { transform: 'none', opacity: 1 }], dot: [{ transform: 'translateY(16px)', opacity: 0 }, { transform: 'none', opacity: 1 }], paper: [{ transform: 'perspective(300px) rotateX(-88deg)', opacity: 0 }, { transform: 'perspective(300px) rotateX(14deg)', opacity: 1, offset: .6 }, { transform: 'none', opacity: 1 }], board: [{ opacity: 0 }, { opacity: 1 }], ice: [{ transform: 'scale(.3) rotate(24deg)', opacity: 0, filter: 'blur(5px)' }, { transform: 'scale(1.06)', opacity: 1, filter: 'none', offset: .6 }, { transform: 'none', opacity: 1, filter: 'none' }] }
export function enter() { if (now_ === 'none' || calm.matches) return; [...document.querySelectorAll('.gh>.gi')].filter(e => e.offsetParent && !e.closest('.sheet')).forEach((s, i) => { s.animate(COME[now_], { duration: now_ === 'board' ? 90 : 560, delay: i * 62, easing: now_ === 'paper' || now_ === 'wax' ? ease : spring, fill: 'backwards' }); if (now_ === 'dot') setTimeout(() => HIT.dot(s), i * 62 + 90); if (now_ === 'board') setTimeout(() => HIT.board(s, 3 + i), i * 62) }) }

// ————— اللبس
export function wear(g, show) { if (!GOWNS.some(x => x[0] === g)) g = 'none'; now_ = g; const b = document.body, on = g !== 'none'; if (on) b.dataset.gown = g; else delete b.dataset.gown
  const put = (e, k) => { e.querySelector(':scope>.gi')?.remove(); e.classList.toggle('gh', on); if (on) e.prepend(art(k)) }
  for (const [q, k] of HOSTS) { const e = document.querySelector(q); if (e) put(e, k) }
  document.querySelectorAll('.x').forEach(e => put(e, 'close')); if (show) enter() }
/// صف الاختيار: لكل شكل حافلته بمادته
export function rail(box, T) { box.innerHTML = ''; for (const [g, n] of GOWNS) { const b = document.createElement('button'), i = document.createElement('i'), s = document.createElement('span'); b.dataset.wear = g; i.className = 'gt t-' + g; if (g === 'none') i.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" stroke-linecap="round"><rect x="5" y="3.500" width="14" height="14.500" rx="3"/><path d="M5 11h14M8 18v2M16 18v2"/></svg>'; else i.append(art('bus', g)); s.textContent = T(n); b.append(i, s); box.append(b) } return [...box.children] }

export function start(b_) { base = b_ || ''
  // الحركة مع اللمسة نفسها، أيًّا كان ما يفعله الزر
  document.addEventListener('pointerup', e => { if (now_ === 'none' || calm.matches) return; const s = e.target.closest?.('button')?.querySelector('.gi'); if (s) HIT[now_](s) }, { capture: true, passive: true })
  // إمالة الهاتف: الورق بعمق، والذهب والجليد يلمعان
  let tx = 0, ty = 0, zx = null, zy = null, at = 0, asked = false
  const tilt = e => { if (e.beta === null || now_ === 'none' || now_ === 'wax' || now_ === 'board') return; zx ??= e.gamma; zy ??= e.beta; zx += (e.gamma - zx) * .01; zy += (e.beta - zy) * .01; tx = Math.max(-1, Math.min(1, (e.gamma - zx) / 16)); ty = Math.max(-1, Math.min(1, (e.beta - zy) / 16)); const t = performance.now(); if (t - at < 32) return; at = t; for (const s of document.querySelectorAll('.round>.gi,#needle>.gi')) { const a = s.firstChild; if (now_ === 'paper') { a.style.translate = `${tx * 3.2}px ${ty * 3.2}px`; a.nextSibling.style.translate = `${-tx * 1.2}px ${-ty * 1.2}px` } else if (now_ === 'gold') a.style.filter = `brightness(${1 + tx * .22 - ty * .1})`; else if (now_ === 'ice') a.style.filter = `brightness(${1.02 + tx * .16}) saturate(${1 + ty * .2})`; else for (const d of s.querySelectorAll('b')) d.style.translate = `${tx * 2.6}px ${ty * 2.6}px` } }
  document.addEventListener('touchend', () => { if (asked || now_ === 'none') return; asked = true; const D = window.DeviceOrientationEvent; if (!D) return; const go = () => addEventListener('deviceorientation', tilt); D.requestPermission ? D.requestPermission().then(r => r === 'granted' && go(), () => {}) : go() }, { capture: true, passive: true })
  // العدّ في لوحة المحطة يتقلّب مع كل رقم
  const cn = document.getElementById('cn'); cn && new MutationObserver(() => { if (now_ === 'board' && !calm.matches) cn.animate([{ transform: 'perspective(200px) rotateX(-64deg)', filter: 'brightness(.5)' }, { transform: 'none', filter: 'none' }], { duration: 110, easing: 'ease-out' }) }).observe(cn, { childList: true, characterData: true, subtree: true }) }
export const gown = () => now_
