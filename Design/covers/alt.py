# ستة بدائل للأشكال التي لم تعجب أمين: أشياء حقيقية من جلد ونحاس وورق، بلا رمز في دائرة. البيانات مخترعة
import math, re, io, base64
import numpy as np
from PIL import Image
from new import W, H, T, N, NO, WHEN, YEAR, KIND, AMBER, txt, num, bell, lock, bars
MARK = 'خزنة · نسخة رقمية'
FX = '''<filter id="paper" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".9 .7" numOctaves="4" seed="3" result="n"/><feDiffuseLighting in="n" lighting-color="#fff" surfaceScale=".55"><feDistantLight azimuth="225" elevation="62"/></feDiffuseLighting></filter>
<filter id="leather" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".55" numOctaves="3" seed="7" result="n"/><feDiffuseLighting in="n" lighting-color="#fff" surfaceScale="1.15"><feDistantLight azimuth="235" elevation="58"/></feDiffuseLighting></filter>
<filter id="brush" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".006 .85" numOctaves="3" seed="11" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 .5  0 0 0 0 .5  0 0 0 0 .5  1.6 0 0 0 -.3"/></filter>
<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="1.3" numOctaves="2" seed="5" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  .9 0 0 0 -.25"/></filter>
<filter id="worn" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".22" numOctaves="3" seed="12" result="n"/><feColorMatrix in="n" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -5 4.35" result="m"/><feComposite in="SourceGraphic" in2="m" operator="in"/></filter>
<filter id="sh" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="2" stdDeviation="2.6" flood-opacity=".5"/></filter>
<filter id="sh1" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="1" stdDeviation="1.1" flood-opacity=".4"/></filter>
<filter id="foil" x="-20%" y="-20%" width="140%" height="140%"><feOffset in="SourceAlpha" dx=".4" dy=".9" result="o"/><feFlood flood-color="#000" flood-opacity=".6"/><feComposite in2="o" operator="in" result="d"/><feMerge><feMergeNode in="d"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="eng" x="-20%" y="-20%" width="140%" height="140%"><feOffset in="SourceAlpha" dx="0" dy=".8" result="o"/><feFlood flood-color="#fff3c8" flood-opacity=".75"/><feComposite in2="o" operator="in" result="d"/><feMerge><feMergeNode in="d"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="dim" x="-5%" y="-5%" width="110%" height="110%"><feGaussianBlur stdDeviation="1.5"/></filter>
<linearGradient id="gold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f6e2ae"/><stop offset=".45" stop-color="#cfa254"/><stop offset=".62" stop-color="#f3dba0"/><stop offset="1" stop-color="#a97b34"/></linearGradient>'''
def tex(f, o, blend='multiply'): return f'<rect width="{W}" height="{H}" filter="url(#{f})" opacity="{o}" style="mix-blend-mode:{blend}"/>'
def png(a):
    b = io.BytesIO(); Image.fromarray(a).save(b, 'PNG'); return 'data:image/png;base64,' + base64.b64encode(b.getvalue()).decode()
def rows(x1, x0, y, l, dim, ink, hot, rule, pitch=28, lab=46, size=13.5, extra=''):
    o = ''
    for i, (a, b, ltr) in enumerate(l):
        yy = y + i * pitch; c = hot if i == len(l) - 1 else ink
        o += txt(x1, yy, a, 9.8, dim, 'Plex', 500, 'start', extra) + (num(x1 - lab, yy, b, size, c, 600, 'end', extra) if ltr else txt(x1 - lab, yy, b, size, c, 'Plex', 600, 'start', extra))
        if rule: o += f'<rect x="{x0}" y="{yy + 8.6}" width="{x1 - x0}" height=".7" {rule}/>'
    return o
TRIO = [('الاسم', N, 0), ('الرقم', NO, 1), ('الصلاحية', WHEN, 0)]
def page(x, y, w, h):
    """بطاقة هوية تجريبية: صورة ظلّية وسطور"""
    k = w / 100; s = lambda v: v * k
    o = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#eef2f4"/><rect x="{x}" y="{y}" width="{w}" height="{s(9)}" fill="#3e6ea8"/><rect x="{x}" y="{y + s(9)}" width="{w}" height="{s(2)}" fill="#d9a441"/>'
    o += f'<rect x="{x + s(5)}" y="{y + s(16)}" width="{s(27)}" height="{s(35)}" fill="#c9d3dc"/><circle cx="{x + s(18.5)}" cy="{y + s(29)}" r="{s(6.6)}" fill="#7a8896"/><path d="M{x + s(7)} {y + s(51)}c{s(1)}-{s(10)} {s(6)}-{s(13)} {s(11.5)}-{s(13)}s{s(10.5)} {s(3)} {s(11.5)} {s(13)}z" fill="#7a8896"/>'
    for i in range(6): o += f'<rect x="{x + s(38)}" y="{y + s(17 + i * 6.4)}" width="{s([44, 30, 52, 26, 40, 22][i])}" height="{s(1.9)}" fill="{"#46505c" if i % 2 else "#9aa5b1"}"/>'
    return o

def black():   # السوداء: معدن أسود مطفأ وحروف محفورة بالذهب
    o = f'<linearGradient id="bk" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#26272a"/><stop offset=".5" stop-color="#121315"/><stop offset="1" stop-color="#08090a"/></linearGradient><rect width="{W}" height="{H}" fill="url(#bk)"/>'
    o += '<g stroke="#fff" stroke-width=".55" fill="none">' + ''.join(f'<path d="M-30 268L{-30 + 620 * math.cos(math.radians(a)):.1f} {268 - 620 * math.sin(math.radians(a)):.1f}" stroke-opacity="{.030 + .045 * (0.5 + 0.5 * math.sin(a * .55)):.3f}"/>' for a in np.arange(1, 90, 0.9)) + '</g>'
    o += tex('grain', .10, 'soft-light')
    o += f'<linearGradient id="gl" x1="0" y1="0" x2="1" y2=".6"><stop offset=".2" stop-color="#fff" stop-opacity="0"/><stop offset=".38" stop-color="#fff" stop-opacity=".07"/><stop offset=".40" stop-color="#fff" stop-opacity="0"/></linearGradient><rect width="{W}" height="{H}" fill="url(#gl)"/>'
    o += f'<rect x="1" y="1" width="{W - 2}" height="{H - 2}" rx="12" fill="none" stroke="url(#gold)" stroke-width="1.6"/>'
    o += txt(W - 20, 47, T, 28, 'url(#gold)', 'Kufi', 400) + bell(58, 42) + num(20, 41, YEAR, 13, '#cfa254', 600, 'start')
    o += num(W - 20, 134, NO, 31, '#efe6d2', 500, 'end', 'letter-spacing="3.4"')
    o += f'<rect x="20" y="158" width="{W - 40}" height=".7" fill="url(#gold)" opacity=".55"/>'
    o += txt(W - 20, 180, 'صاحبها', 9.8, '#9b927f') + txt(W - 20, 201, N, 16, '#efe6d2', 'Plex', 600)
    o += txt(150, 180, 'الصلاحية', 9.8, '#9b927f') + txt(150, 201, WHEN, 14, AMBER, 'Plex', 600) + lock(20, 201, '#9b927f')
    return o

def wallet():   # المحفظة: جلد بخيط ظاهر، ونافذة ترى منها الوثيقة نفسها
    o = f'<rect width="{W}" height="{H}" fill="#8b4a22"/><linearGradient id="wl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffd9a8" stop-opacity=".22"/><stop offset=".6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".34"/></linearGradient><rect width="{W}" height="{H}" fill="url(#wl)"/>' + tex('leather', .6)
    st = lambda x, y, w, h, r: f'<rect x="{x}" y="{y + .9}" width="{w}" height="{h}" rx="{r}" fill="none" stroke="#2a1206" stroke-opacity=".7" stroke-width="1.7" stroke-dasharray="5.4 3.2" stroke-linecap="round"/><rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="none" stroke="#f0d9b0" stroke-width="1.35" stroke-dasharray="5.4 3.2" stroke-linecap="round"/>'
    o += st(7, 7, W - 14, H - 14, 8)
    wx, wy, ww, wh = 26, 68, 172, 112
    o += f'<rect x="{wx - 3}" y="{wy - 3}" width="{ww + 6}" height="{wh + 6}" rx="8" fill="#3b1c0a"/><rect x="{wx - 3}" y="{wy - 3}" width="{ww + 6}" height="{wh + 6}" rx="8" fill="none" stroke="#000" stroke-opacity=".45"/><path d="M{wx} {wy + wh + 3.6}h{ww}" stroke="#ffdcae" stroke-opacity=".35"/>'
    o += f'<clipPath id="wn"><rect x="{wx}" y="{wy}" width="{ww}" height="{wh}" rx="5.5"/></clipPath><g clip-path="url(#wn)"><g filter="url(#dim)">{page(wx - 2, wy, ww + 4, wh + 2)}</g><path d="M{wx} {wy + 74}L{wx + 96} {wy}H{wx + 134}L{wx} {wy + 103}Z" fill="#fff" opacity=".20"/><path d="M{wx + 60} {wy + wh}L{wx + ww} {wy + 26}V{wy + 40}L{wx + 78} {wy + wh}Z" fill="#fff" opacity=".12"/><rect x="{wx}" y="{wy}" width="{ww}" height="5" fill="#000" opacity=".28"/></g>'
    o += st(wx - 9, wy - 9, ww + 18, wh + 18, 11)
    o += f'<g filter="url(#foil)">{txt(W - 22, 45, T, 26, "url(#gold)", "Kufi", 400)}</g>' + bell(62, 41) + num(24, 40, YEAR, 13, '#f0d9b0', 600, 'start')
    x1 = W - 22
    for i, (a, b, ltr) in enumerate(TRIO):
        y = 80 + i * 40
        o += txt(x1, y, a, 9.8, '#e2bd92') + (num(x1, y + 18, b, 14, '#fbeed8', 600, 'end', 'filter="url(#foil)"') if ltr else txt(x1, y + 18, b, 14, AMBER if i == 2 else '#fbeed8', 'Plex', 600, 'start', 'filter="url(#foil)"'))
    return o + txt(x1, 207, MARK, 10, '#e2bd92') + lock(26, 207, '#e2bd92')

def visa():   # الأختام: صفحة جواز بخطوطها، وأختام حبر مطبوعة فوق بعضها
    o = f'<linearGradient id="vp" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f4efe2"/><stop offset=".5" stop-color="#eceee6"/><stop offset="1" stop-color="#f3e9e1"/></linearGradient><rect width="{W}" height="{H}" fill="url(#vp)"/><g fill="none" stroke-width=".6">'
    for i in range(46):
        y = -12 + i * 5.6
        o += f'<path d="M0 {y:.1f} ' + ' '.join(f'L{x} {y + 7 * math.sin(x / 31 + i * .10) + 3 * math.sin(x / 11 - i * .22):.1f}' for x in range(0, W + 6, 6)) + f'" stroke="{["#5b8f8a", "#c08a86", "#7d8fb8"][i % 3]}" stroke-opacity=".30"/>'
    o += '</g>' + tex('paper', .5)
    def ink(x, y, a, c, body): return f'<g transform="translate({x} {y}) rotate({a})" fill="none" stroke="{c}" filter="url(#worn)" opacity=".86" style="mix-blend-mode:multiply">{body}</g>'
    t = lambda y, s, z, c, w=700: txt(0, y, s, z, c, 'Plex', w, 'middle', 'stroke="none"')
    b, r, g = '#1c3f94', '#b01f2e', '#1d6b4f'
    o += ink(82, 108, -14, b, '<ellipse rx="66" ry="40" stroke-width="2.4"/><ellipse rx="60" ry="34.5" stroke-width=".8"/><path d="M-56 -11.5H56M-56 11H56" stroke-width="1"/>' + t(-17, 'خزنة', 13, b) + t(6, '30 ديسمبر 2026', 13.5, b) + t(25, 'نسخة رقمية', 10, b))
    o += ink(138, 172, 7, r, '<rect x="-54" y="-25" width="108" height="50" rx="4" stroke-width="2.4"/><rect x="-49.5" y="-20.5" width="99" height="41" rx="2" stroke-width=".8"/>' + t(-3, 'تنتهي بعد شهرين', 11.5, r) + t(14, 'للتجديد', 12.5, r))
    o += ink(38, 190, 18, g, '<path d="M0 -30L34 24H-34Z" stroke-width="2.2" stroke-linejoin="round"/><path d="M0 -21.5L26.5 19.5H-26.5Z" stroke-width=".8" stroke-linejoin="round"/>' + t(8, 'مقبول', 11, g) + t(17, YEAR, 7.5, g))
    o += txt(W - 20, 45, T, 26, '#1b2740', 'Kufi', 400) + num(20, 40, YEAR, 13, '#1b2740', 600, 'start')
    o += f'<rect x="20" y="58" width="{W - 40}" height="1" fill="#1b2740" opacity=".55"/>'
    x1 = W - 20
    for i, (a, bb, ltr) in enumerate((('الاسم', N, 0), ('الرقم', NO, 1), ('النوع', KIND, 0))):
        y = 80 + i * 38
        o += txt(x1, y, a, 9.8, '#6a7180') + (num(x1, y + 17, bb, 14.5, '#1b2740', 600, 'end') if ltr else txt(x1, y + 17, bb, 14.5, '#1b2740', 'Plex', 600))
    return o + txt(x1, 209, MARK, 9.8, '#6a7180') + lock(W - 132, 209, '#6a7180', 10)

def airmail():   # البريد الجوي: ظرف بحافة مخططة، وطابع عليه الوثيقة، وختم بريد
    o = f'<rect width="{W}" height="{H}" fill="#f6f1e6"/>' + tex('paper', .55)
    s = ''
    for i in range(-2, 34): s += f'<path d="M{i * 12} 0h7l-6 8h-7zM{i * 12} {H - 8}h7l-6 8h-7z" fill="{"#b3202c" if i % 2 else "#1f3f8f"}"/>'
    for i in range(0, 19): s += f'<path d="M0 {i * 12 + 5}v7l8-6v-7zM{W - 8} {i * 12 + 5}v7l8-6v-7z" fill="{"#1f3f8f" if i % 2 else "#b3202c"}"/>'
    o += s
    # الطابع: حافة مثقّبة
    x, y, w, h = 26, 24, 116, 86
    holes = ''.join(f'<circle cx="{x + k * w / 14:.2f}" cy="{yy}" r="2.5"/>' for k in range(15) for yy in (y, y + h)) + ''.join(f'<circle cx="{xx}" cy="{y + k * h / 10:.2f}" r="2.5"/>' for k in range(11) for xx in (x, x + w))
    o += f'<mask id="pm"><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#fff"/><g fill="#000">{holes}</g></mask><g filter="url(#sh1)"><g mask="url(#pm)"><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#fff"/><clipPath id="sc"><rect x="{x + 7}" y="{y + 7}" width="{w - 14}" height="{h - 25}"/></clipPath><g clip-path="url(#sc)"><g filter="url(#dim)">{page(x + 5, y + 5, w - 10, h - 14)}</g></g>' + txt(x + w - 8, y + h - 7, 'خزنة', 9.5, '#1b2740', 'Plex', 700) + num(x + 8, y + h - 7, YEAR, 9.5, '#1b2740', 700, 'start') + '</g></g>'
    c = '#22262e'
    o += f'<g fill="none" stroke="{c}" filter="url(#worn)" opacity=".8" style="mix-blend-mode:multiply" transform="rotate(-9 130 118)"><circle cx="130" cy="122" r="27" stroke-width="1.7"/><circle cx="130" cy="122" r="18.5" stroke-width=".9"/>' + ''.join(f'<path d="M22 {108 + k * 7}q8 -5 16 0t16 0 16 0 16 0 16 0" stroke-width="1.5"/>' for k in range(5)) + num(130, 120, '30.12', 10.5, c, 700, 'middle', 'stroke="none"') + num(130, 130.5, YEAR, 8.5, c, 700, 'middle', 'stroke="none"') + '</g>'
    x1 = W - 24
    o += txt(x1, 48, T, 25, '#1b2740', 'Kufi', 400) + bell(172, 44, '#b3202c')
    o += rows(x1, 178, 88, TRIO, '#6b7480', '#1b2740', '#a31a26', 'fill="#1b2740" opacity=".32"', 29)
    o += '<g transform="translate(26 184)"><rect width="74" height="21" rx="2.5" fill="#1f3f8f"/>' + txt(37, 14.8, 'بريد جوي', 11.5, '#fff', 'Plex', 700, 'middle') + '</g>'
    return o + txt(x1, 204, MARK, 9.8, '#6b7480') + lock(178, 204, '#6b7480', 10)

def marble():
    k = 3; yy, xx = np.mgrid[0:H * k, 0:W * k].astype(float) / k; rng = np.random.default_rng(4)
    dx, dy = np.zeros_like(xx), np.zeros_like(xx)
    for f, a in ((.011, 26), (.023, 13), (.047, 6)):
        p = rng.uniform(0, 6.28, 4); dx += a * np.sin(yy * f * 6 + p[0] + xx * f * 2.2); dy += a * np.sin(xx * f * 5 + p[1] + 1.6 * np.sin(yy * f * 3 + p[2]))
    comb = 13 * np.abs(np.sin((xx + dx * .16) * math.pi / 17)) ** .55
    v = (yy + dy * .75 + comb * 1.15) / 27
    pal = [((.00, .20), (18, 34, 92)), ((.20, .235), (226, 190, 118)), ((.235, .47), (122, 24, 38)), ((.47, .505), (240, 230, 208)), ((.505, .73), (30, 62, 124)), ((.73, .765), (226, 190, 118)), ((.765, .96), (52, 16, 30)), ((.96, 1.01), (240, 230, 208))]
    fr = v % 1; out = np.zeros((H * k, W * k, 3))
    for (a, b), c in pal: out[(fr >= a) & (fr < b)] = c
    out *= (1 + .10 * np.sin(v * 25 + dx * .3))[..., None]
    return png(np.array(Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).resize((W * 2, H * 2), Image.LANCZOS)))
MARBLE = marble()
def ledger():   # السجل: ورق مرمّر وكعب وزوايا جلد، ولصاقة مكتوبة
    o = f'<image href="{MARBLE}" width="{W}" height="{H}" preserveAspectRatio="none"/><rect width="{W}" height="{H}" fill="#000" opacity=".10"/>'
    lth = 'M329 0H361V228H329ZM0 0H44L0 44ZM0 228H44L0 184Z'
    o += f'<clipPath id="lc"><path d="{lth}"/></clipPath><g filter="url(#sh1)"><path d="{lth}" fill="#5a1a20"/></g><g clip-path="url(#lc)" style="isolation:isolate"><rect width="{W}" height="{H}" fill="#6b1d25"/>' + tex('leather', .62) + '</g>'
    o += '<g stroke="url(#gold)" fill="none" stroke-width="1.1" filter="url(#foil)"><path d="M332.5 0V228M0 39L39 0M0 189L39 228"/><path d="M339 22h22M339 27h22M339 201h22M339 206h22"/></g>'
    x, y, w, h = 58, 15, 256, 198
    plate = lambda d, q: f'M{x + d + q} {y + d}h{w - 2 * (d + q)}a{q} {q} 0 0 0 {q} {q}v{h - 2 * (d + q)}a{q} {q} 0 0 0-{q} {q}h-{w - 2 * (d + q)}a{q} {q} 0 0 0-{q}-{q}v-{h - 2 * (d + q)}a{q} {q} 0 0 0 {q}-{q}z'
    o += f'<g filter="url(#sh)"><path d="{plate(0, 9)}" fill="#f4ecd8"/></g><g fill="none" stroke="#7a1824"><path d="{plate(5, 9)}" stroke-width="1.3"/><path d="{plate(8.5, 8.5)}" stroke-width=".5"/></g>'
    x1, x0 = x + w - 22, x + 22
    o += txt(x1, y + 39, T, 25, '#2a1418', 'Kufi', 400) + bell(x0 + 38, y + 35, '#b3202c') + num(x0, y + 34, YEAR, 13, '#2a1418', 600, 'start')
    o += f'<rect x="{x0}" y="{y + 50}" width="{x1 - x0}" height="1.3" fill="#7a1824"/><rect x="{x0}" y="{y + 53}" width="{x1 - x0}" height=".5" fill="#7a1824"/>'
    o += rows(x1, x0, y + 78, TRIO, '#7b6a63', '#2a1418', '#a31a26', 'fill="#7a1824" opacity=".35"', 30, 50, 14.5)
    return o + txt(x1, y + 178, MARK, 9.8, '#7b6a63') + lock(x0, y + 178, '#7b6a63', 10)

def brass():   # النحاسية: لوحة مكتب من نحاس، حروفها محفورة ومملوءة بالأسود
    ink = '#2b1c08'
    o = f'<linearGradient id="br" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#e9cd8a"/><stop offset=".28" stop-color="#c79a4a"/><stop offset=".5" stop-color="#ecd49a"/><stop offset=".72" stop-color="#bb8c3e"/><stop offset="1" stop-color="#8f6527"/></linearGradient><rect width="{W}" height="{H}" fill="url(#br)"/><rect width="{W}" height="{H}" filter="url(#brush)" opacity=".55" style="mix-blend-mode:overlay"/>'
    o += f'<rect x=".8" y=".8" width="{W - 1.6}" height="{H - 1.6}" rx="12.2" fill="none" stroke="#fff6d8" stroke-opacity=".7" stroke-width="1.6"/>'
    fr = lambda d, sw: f'<path d="M{d + 16} {d}H{W - d - 16}a16 16 0 0 0 16 16V{H - d - 16}a16 16 0 0 0-16 16H{d + 16}a16 16 0 0 0-16-16V{d + 16}a16 16 0 0 0 16-16z" fill="none" stroke="{ink}" stroke-width="{sw}"/>'
    o += f'<g filter="url(#eng)">{fr(8, 1.5)}{fr(11.5, .6)}</g>'
    for x, y, a in ((14, 14, 30), (W - 14, 14, -35), (14, H - 14, 65), (W - 14, H - 14, 10)):
        o += f'<g transform="translate({x} {y})" filter="url(#sh1)"><circle r="5" fill="#d8b568"/><circle r="5" fill="none" stroke="#fff3c8" stroke-opacity=".6" stroke-width=".7"/><path d="M-3.4 0H3.4" stroke="{ink}" stroke-width="1.3" transform="rotate({a})"/></g>'
    b = txt(W - 32, 53, T, 28, ink, 'Kufi', 400) + num(32, 48, YEAR, 13.5, ink, 700, 'start') + f'<rect x="32" y="66" width="{W - 64}" height="1.4" fill="{ink}"/><rect x="32" y="69.6" width="{W - 64}" height=".5" fill="{ink}"/>'
    b += txt(W - 32, 101, N, 21, ink, 'Plex', 700) + num(W - 32, 128, NO, 16, ink, 600, 'end', 'letter-spacing="1.6"')
    b += f'<rect x="32" y="146" width="{W - 64}" height=".6" fill="{ink}"/>' + txt(W - 32, 170, WHEN, 15, '#7d1216', 'Plex', 700) + txt(W - 32, 195, MARK, 10.5, ink, 'Plex', 600)
    return o + f'<g filter="url(#eng)">{b}</g>' + bell(72, 49, '#7d1216') + lock(32, 195, ink)

CARDS = [('السوداء', 'معدن أسود، وحروف محفورة بالذهب', black), ('المحفظة', 'جلد بخيط، ونافذة ترى منها وثيقتك', wallet), ('الأختام', 'صفحة جواز، وأختام حبر فوق بعضها', visa),
         ('البريد الجوي', 'طابع عليه وثيقتك، وختم بريد', airmail), ('السجل', 'ورق مرمّر وزوايا جلد ولصاقة', ledger), ('النحاسية', 'لوحة مكتب محفورة', brass)]
def card(i, f, w):
    s = f'<defs>{FX}</defs>{f()}'
    s = re.sub(r'id="(\w+)"', rf'id="\1_{i}"', s); s = re.sub(r'url\(#(\w+)\)', rf'url(#\1_{i})', s)
    return f'<svg class="card" width="{w}" height="{w * H / W}" viewBox="0 0 {W} {H}">{s}</svg>'
CSS = '@font-face{font-family:Kufi;src:url(KhaznaKufi.ttf)}*{box-sizing:border-box;margin:0}body{background:#000;color:#fff;font-family:Plex;direction:rtl}.card{display:block;border-radius:13px;overflow:hidden}'
if __name__ == '__main__':
    cells = ''.join(f'<div><div>{card(i, f, 361)}</div><p><b>{i + 1}. {n}</b><span>{d}</span></p></div>' for i, (n, d, f) in enumerate(CARDS))
    open('alt.html', 'w').write(f'<meta charset=utf8><style>{open("plex.css").read()}{CSS}body{{width:790px;padding:26px 24px 20px}}main{{display:grid;grid-template-columns:361px 361px;gap:26px 20px}}p{{display:flex;gap:10px;align-items:baseline;padding:10px 4px 0;font-size:15px;color:#a9a9ae}}b{{font-weight:600;font-size:19px;color:#fff;white-space:nowrap}}</style><main>{cells}</main>')
