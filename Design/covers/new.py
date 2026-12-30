# نماذج الأشكال الستة الجديدة لبطاقات خزنة. كل بطاقة مرسومة على ٣٦١ × ٢٢٨ كما في التطبيق
import math, random
W, H = 361, 228
T, N, NO, WHEN, YEAR, KIND = 'بطاقة إقامة', 'سليم بن عمر', 'KZ 204 417', 'تنتهي بعد شهرين', '2026', 'بطاقة إقامة'
AMBER = '#ffcc73'

def txt(x, y, s, size, fill, font='Plex', w=500, a='start', extra=''):
    return f'<text x="{x}" y="{y}" font-family="{font}" font-size="{size}" font-weight="{w}" fill="{fill}" direction="rtl" text-anchor="{a}" {extra}>{s}</text>'
def num(x, y, s, size, fill, w=600, a='end', extra=''):
    return f'<text x="{x}" y="{y}" font-family="Plex" font-size="{size}" font-weight="{w}" fill="{fill}" text-anchor="{a}" style="direction:ltr" {extra}>{s}</text>'
def bars(x, y, w, h, fill, seed=4):
    r = random.Random(seed); o = ''; c = x
    while c < x + w:
        b = r.choice([1, 1, 1.8, 2.6])
        if c + b > x + w: break
        o += f'<rect x="{c:.1f}" y="{y}" width="{b}" height="{h}" fill="{fill}"/>'; c += b + r.choice([1, 1.4, 2.2])
    return o
def star(cx, cy, R, r, n, rot=0):
    return ' '.join(f'{cx + (R if i % 2 == 0 else r) * math.sin(math.pi * i / n + rot):.2f},{cy - (R if i % 2 == 0 else r) * math.cos(math.pi * i / n + rot):.2f}' for i in range(2 * n))
def house(x, y, z, c, sw=1.7):
    k = z / 24
    return f'<g transform="translate({x - z / 2} {y - z / 2}) scale({k})" fill="none" stroke="{c}" stroke-width="{sw / k}" stroke-linecap="round" stroke-linejoin="round"><path d="M3 11.2 12 3.8l9 7.4"/><path d="M5.6 9.6V20h12.8V9.6"/><path d="M10 20v-5.6h4V20"/></g>'
def lock(x, y, c, z=11):
    k = z / 12
    return f'<g transform="translate({x} {y - z}) scale({k})" fill="{c}"><path d="M3.2 5.4V4a2.8 2.8 0 0 1 5.6 0v1.4h.5c.6 0 1 .4 1 1V11c0 .6-.4 1-1 1H2.7c-.6 0-1-.4-1-1V6.4c0-.6.4-1 1-1zm1.2 0h3.2V4a1.6 1.6 0 0 0-3.2 0z"/></g>'
def bell(x, y, c=AMBER, z=15):
    k = z / 16
    return f'<g transform="translate({x} {y - z}) scale({k})"><path d="M8 1.2c.5 0 .9.3 1.2.7l6.3 11c.5.9-.1 2-1.2 2H1.7c-1.1 0-1.7-1.1-1.2-2l6.3-11c.3-.4.7-.7 1.2-.7z" fill="{c}"/><path d="M8 5.4v4.2" stroke="#1a1207" stroke-width="1.5" stroke-linecap="round"/><circle cx="8" cy="12" r=".95" fill="#1a1207"/></g>'

FX = '''<filter id="paper" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".9 .7" numOctaves="4" seed="3" result="n"/><feDiffuseLighting in="n" lighting-color="#fff" surfaceScale=".55"><feDistantLight azimuth="225" elevation="62"/></feDiffuseLighting></filter>
<filter id="brush" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".006 .85" numOctaves="3" seed="11" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 .5  0 0 0 0 .5  0 0 0 0 .5  1.6 0 0 0 -.3"/></filter>
<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="1.4" numOctaves="2" seed="5" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  .9 0 0 0 -.25"/></filter>
<filter id="sh" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="2.2" stdDeviation="3" flood-opacity=".45"/></filter>
<filter id="sh1" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="1" stdDeviation="1.1" flood-opacity=".4"/></filter>
<filter id="cut" x="-20%" y="-20%" width="140%" height="140%"><feOffset in="SourceAlpha" dx="0" dy=".8" result="o"/><feFlood flood-color="#000" flood-opacity=".6"/><feComposite in2="o" operator="in" result="d"/><feMerge><feMergeNode in="d"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="soft" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="34"/></filter>
<linearGradient id="gold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f6e2ae"/><stop offset=".45" stop-color="#cfa254"/><stop offset=".62" stop-color="#f3dba0"/><stop offset="1" stop-color="#a97b34"/></linearGradient>'''
def tex(f, o, blend='multiply'): return f'<rect width="{W}" height="{H}" filter="url(#{f})" opacity="{o}" style="mix-blend-mode:{blend}"/>'

CLIP = '<g transform="translate({x} {y})" fill="none" stroke-linecap="round"><path d="M5 12V34a6 6 0 0 0 12 0V8a4.5 4.5 0 0 0-9 0V31a2.2 2.2 0 0 0 4.4 0V13" stroke="#000" stroke-opacity=".3" stroke-width="2.2" transform="translate(.6 .9)"/><path d="M5 12V34a6 6 0 0 0 12 0V8a4.5 4.5 0 0 0-9 0V31a2.2 2.2 0 0 0 4.4 0V13" stroke="#aeb4bd" stroke-width="1.7"/><path d="M5 12V34a6 6 0 0 0 12 0V8" stroke="#eef0f3" stroke-width=".6" transform="translate(-.4 0)"/></g>'

def vault():   # الخزنة: باب فولاذ بقرص أرقام محفور
    lt, dim = '#e8ebef', '#a9afb8'
    o = f'<linearGradient id="st" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#666c75"/><stop offset=".5" stop-color="#454950"/><stop offset="1" stop-color="#2b2e33"/></linearGradient><rect width="{W}" height="{H}" fill="url(#st)"/>'
    o += f'<rect width="{W}" height="{H}" filter="url(#brush)" opacity=".5" style="mix-blend-mode:overlay"/>'
    o += f'<linearGradient id="shn" x1="0" y1="0" x2="1" y2=".5"><stop offset=".18" stop-color="#fff" stop-opacity="0"/><stop offset=".34" stop-color="#fff" stop-opacity=".13"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/></linearGradient><rect width="{W}" height="{H}" fill="url(#shn)"/>'
    o += f'<rect x="6.5" y="6.5" width="{W - 13}" height="{H - 13}" rx="8.5" fill="none" stroke="#000" stroke-opacity=".42"/><rect x="7.5" y="7.5" width="{W - 15}" height="{H - 15}" rx="7.5" fill="none" stroke="#fff" stroke-opacity=".16"/>'
    for x, y, a in ((19, 19, 25), (W - 19, 19, -40), (19, H - 19, 70), (W - 19, H - 19, 10)):
        o += f'<g transform="translate({x} {y})"><circle r="4" fill="#7b818a" stroke="#000" stroke-opacity=".5" stroke-width=".8"/><circle r="3.2" fill="none" stroke="#fff" stroke-opacity=".28" stroke-width=".6"/><path d="M-2.6 0H2.6" stroke="#22252a" stroke-width="1.1" transform="rotate({a})"/></g>'
    for y in (34, 166):
        o += f'<linearGradient id="hg" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#8b9099"/><stop offset=".5" stop-color="#c3c7cd"/><stop offset="1" stop-color="#5d6168"/></linearGradient><rect x="{W - 10}" y="{y}" width="7.5" height="28" rx="2" fill="url(#hg)" stroke="#000" stroke-opacity=".55" stroke-width=".7"/>' + ''.join(f'<rect x="{W - 10}" y="{y + 6.6 + k * 7}" width="7.5" height=".8" fill="#000" opacity=".45"/>' for k in range(3))
    cx, cy = 84, 126
    d = f'<g filter="url(#cut)" fill="none" stroke="{lt}"><circle cx="{cx}" cy="{cy}" r="58" stroke-width="1.3"/><circle cx="{cx}" cy="{cy}" r="52.5" stroke-width=".6" stroke-opacity=".7"/>'
    for i in range(100):
        a = i * 3.6; r1 = 52.5; r0 = 45 if i % 10 == 0 else 48 if i % 5 == 0 else 50; sw = 1.2 if i % 10 == 0 else .8 if i % 5 == 0 else .5
        d += f'<path d="M{cx} {cy - r1}V{cy - r0}" stroke-width="{sw}" transform="rotate({a} {cx} {cy})" stroke-opacity="{1 if i % 5 == 0 else .7}"/>'
    d += '</g>'
    for i in range(10):
        a = math.radians(i * 36); d += f'<text x="{cx + 39 * math.sin(a):.1f}" y="{cy - 39 * math.cos(a) + 2.6:.1f}" font-family="Plex" font-size="7.4" font-weight="600" fill="{lt}" fill-opacity=".9" text-anchor="middle">{i * 10}</text>'
    d += f'<radialGradient id="kn" cx=".4" cy=".3" r=".8"><stop offset="0" stop-color="#868c95"/><stop offset="1" stop-color="#3c4046"/></radialGradient><circle cx="{cx}" cy="{cy}" r="29" fill="url(#kn)" stroke="#000" stroke-opacity=".5"/><g stroke="#000" stroke-opacity=".32" stroke-width=".9">'
    for i in range(48): d += f'<path d="M{cx} {cy - 29}V{cy - 25.6}" transform="rotate({i * 7.5} {cx} {cy})"/>'
    d += f'</g><circle cx="{cx}" cy="{cy}" r="25" fill="none" stroke="#fff" stroke-opacity=".22" stroke-width=".7"/><circle cx="{cx}" cy="{cy}" r="19.5" fill="#34373d" stroke="#000" stroke-opacity=".45" stroke-width=".8"/>'
    d += f'<g filter="url(#cut)">{house(cx, cy, 21, lt, 1.6)}</g><path d="M{cx - 5} {cy - 66}h10l-5 7z" fill="{AMBER}"/>'
    o += d
    o += f'<g filter="url(#cut)">{txt(W - 20, 45, T, 25, lt, "Kufi", 400)}</g>' + bell(170, 40) + num(22 + 13, 40, YEAR, 13, dim, 600, 'start')
    o += f'<rect x="166" y="58" width="{W - 20 - 166}" height=".8" fill="#000" opacity=".4"/><rect x="166" y="58.8" width="{W - 20 - 166}" height=".7" fill="#fff" opacity=".13"/>'
    for i, (a, b, ltr) in enumerate((('الاسم', N, 0), ('الرقم', NO, 1), ('الصلاحية', WHEN, 0))):
        y = 85 + i * 29
        o += txt(W - 20, y, a, 9.8, dim) + (num(W - 66, y, b, 13.5, lt, 600, 'end') if ltr else txt(W - 66, y, b, 13.5, AMBER if i == 2 else lt, 'Plex', 600))
        o += f'<rect x="166" y="{y + 9}" width="{W - 20 - 166}" height=".8" fill="#000" opacity=".34"/><rect x="166" y="{y + 9.8}" width="{W - 20 - 166}" height=".6" fill="#fff" opacity=".1"/>'
    o += txt(W - 20, 207, 'خزنة · نسخة رقمية', 10.5, dim, 'Plex', 500) + lock(166, 207, dim)
    return o

def stub():   # القسيمة: كعب ملوّن وورقة مثقّبة
    acc, ink, cream, X = '#8f1622', '#2a1418', '#f5efe0', 100
    shape = f'M13 0H{X - 8}a8 8 0 0 0 16 0H{W - 13}a13 13 0 0 1 13 13V{H - 13}a13 13 0 0 1-13 13H{X + 8}a8 8 0 0 0-16 0H13a13 13 0 0 1-13-13V13a13 13 0 0 1 13-13z'
    o = f'<clipPath id="tk"><path d="{shape}"/></clipPath><g clip-path="url(#tk)" style="isolation:isolate"><rect width="{W}" height="{H}" fill="{cream}"/><rect width="{X}" height="{H}" fill="{acc}"/>' + tex('paper', .6)
    for i in range(15):   # خطوط متموّجة دقيقة كالتي في الأوراق المالية
        y = 150 + i * 4.2
        o += f'<path d="M{X} {y} ' + ' '.join(f'Q{x + 11} {y + (5 if (x // 22) % 2 else -5)} {x + 22} {y}' for x in range(X, W, 22)) + f'" fill="none" stroke="{acc}" stroke-opacity=".13" stroke-width=".7"/>'
    o += f'<g transform="translate(300 118)" fill="none" stroke="{acc}" stroke-opacity=".12" stroke-width=".7">' + ''.join(f'<ellipse rx="92" ry="34" transform="rotate({a})"/>' for a in range(0, 180, 12)) + '</g>'
    o += num(50, 213, YEAR, 12.5, cream, 600, 'middle', 'opacity=".9"')
    o += f'<path d="M{X} 13V{H - 13}" stroke="#000" stroke-opacity=".42" stroke-width="1.1" stroke-dasharray="3 4.2"/><path d="M{X + 1.1} 13V{H - 13}" stroke="#fff" stroke-opacity=".3" stroke-width=".7" stroke-dasharray="3 4.2"/>'
    o += f'<circle cx="50" cy="58" r="27" fill="none" stroke="{cream}" stroke-width="1.3"/><circle cx="50" cy="58" r="23.4" fill="none" stroke="{cream}" stroke-width=".6" stroke-opacity=".8"/>' + house(50, 58, 25, cream, 1.7)
    o += f'<text transform="translate(55 154) rotate(-90)" font-family="Plex" font-size="15" font-weight="600" fill="{cream}" text-anchor="middle" letter-spacing="2.2" style="direction:ltr">№ 204417</text>'
    o += txt(W - 18, 43, T, 25, ink, 'Kufi', 400) + bell(160, 39, '#b3202c') + num(118, 39, YEAR, 13, ink, 600, 'start')
    o += f'<rect x="118" y="56" width="{W - 18 - 118}" height="1.5" fill="{acc}"/><rect x="118" y="59.4" width="{W - 18 - 118}" height=".6" fill="{acc}"/>'
    o += txt(W - 18, 80, 'الاسم', 9.8, '#7b6a63') + txt(W - 18, 99, N, 16, ink, 'Plex', 700)
    o += txt(W - 18, 122, 'الصلاحية', 9.8, '#7b6a63') + txt(W - 18, 139, WHEN, 13.5, '#a31a26', 'Plex', 600)
    o += txt(W - 150, 122, 'الرقم', 9.8, '#7b6a63') + num(W - 150, 139, NO, 13.5, ink, 600, 'end')
    o += bars(118, 164, W - 18 - 118, 30, ink, 9) + txt(W - 18, 213, 'خزنة · نسخة رقمية', 9.5, '#7b6a63', 'Plex', 500) + lock(118, 213, '#7b6a63', 10)
    return o + '</g>'

def glass():   # الزجاج: لوح مصنفر فوق ألوان الوثيقة
    o = f'<linearGradient id="gb" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#0d3a55"/><stop offset="1" stop-color="#071f33"/></linearGradient><rect width="{W}" height="{H}" fill="url(#gb)"/>'
    pg = '<rect width="361" height="228" fill="#e9edf2"/><rect width="361" height="46" fill="#2f6fd0"/><rect x="20" y="64" width="96" height="120" fill="#b98a6a"/><rect x="250" y="150" width="90" height="60" fill="#2fb38b"/>' + ''.join(f'<rect x="136" y="{70 + i * 15}" width="{190 - (i % 3) * 30}" height="5" fill="#3b4250"/>' for i in range(9))
    o += f'<filter id="fr" x="-10%" y="-10%" width="120%" height="120%"><feGaussianBlur stdDeviation="17"/></filter><g filter="url(#fr)">{pg}</g><rect width="{W}" height="{H}" fill="#0b3d5c" opacity=".60"/><rect width="{W}" height="{H}" fill="#000" opacity=".10"/><g filter="url(#soft)"><circle cx="310" cy="20" r="80" fill="#49c4ee" opacity=".42"/><circle cx="30" cy="220" r="90" fill="#1fc7a3" opacity=".30"/></g>'
    o += f'<rect width="{W}" height="{H}" fill="#fff" opacity=".07"/><rect width="{W}" height="{H}" filter="url(#grain)" opacity=".1" style="mix-blend-mode:soft-light"/>'
    o += f'<linearGradient id="rim" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".85"/><stop offset=".3" stop-color="#fff" stop-opacity=".12"/><stop offset=".7" stop-color="#fff" stop-opacity=".08"/><stop offset="1" stop-color="#fff" stop-opacity=".4"/></linearGradient><rect x=".75" y=".75" width="{W - 1.5}" height="{H - 1.5}" rx="12.4" fill="none" stroke="url(#rim)" stroke-width="1.5"/>'
    o += f'<linearGradient id="shg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".2"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient><path d="M0 0H{W}V34Q{W / 2} 78 0 52Z" fill="url(#shg)"/>'
    pill = lambda x, y, w, h: f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="13" fill="#fff" fill-opacity=".13" stroke="url(#rim)" stroke-width="1"/>'
    o += f'<circle cx="66" cy="124" r="42" fill="#fff" fill-opacity=".13" stroke="url(#rim)" stroke-width="1.3"/>' + house(66, 123, 38, '#fff', 1.9)
    o += txt(W - 20, 46, T, 26, '#fff', 'Kufi', 400) + bell(166, 41) + num(22 + 34, 40, YEAR, 13, '#fff', 600, 'end', 'opacity=".85"')
    o += pill(128, 66, W - 18 - 128, 44) + txt(W - 31, 83, 'الاسم', 9.8, '#fff', 'Plex', 500, 'start', 'opacity=".72"') + txt(W - 31, 101, N, 15, '#fff', 'Plex', 600)
    o += pill(240.5, 118, W - 18 - 240.5, 44) + txt(W - 31, 135, 'الصلاحية', 9.8, '#fff', 'Plex', 500, 'start', 'opacity=".72"') + txt(W - 31, 153, 'بعد شهرين', 13.5, AMBER, 'Plex', 600)
    o += pill(128, 118, 104.5, 44) + txt(221, 135, 'الرقم', 9.8, '#fff', 'Plex', 500, 'start', 'opacity=".72"') + num(221, 153, NO, 13.5, '#fff', 600, 'end')
    o += txt(W - 20, 207, KIND + ' · نسخة رقمية', 11, '#fff', 'Plex', 500, 'start', 'opacity=".75"') + lock(128, 207, '#ffffffbf')
    return o

def index():   # الفهرس: بطاقة أرشيف مسطّرة، مكتوبة كأنها بالآلة
    acc, ink, dim = '#1f5a4c', '#1b2532', '#6b7480'
    o = f'<rect width="{W}" height="{H}" fill="#f6f1e3"/>' + tex('paper', .6)
    for i in range(7): o += f'<rect y="{87 + i * 24}" width="{W}" height=".8" fill="#6fa6c6" opacity=".6"/>'
    o += f'<rect y="60" width="{W}" height="1.6" fill="#b3202c"/><rect y="63.6" width="{W}" height=".6" fill="#b3202c"/>'
    o += f'<g filter="url(#sh1)"><path d="M16 0H104V30a5 5 0 0 1-5 5H21a5 5 0 0 1-5-5Z" fill="{acc}"/></g>' + house(34, 18, 17, '#f6f1e3', 1.6) + num(94, 23, 'إ · 204', 13, '#f6f1e3', 600, 'end', 'direction="rtl"')
    o += txt(W - 18, 44, T, 25, ink, 'Kufi', 400) + bell(120, 40, '#b3202c')
    for i, (a, b, ltr, c) in enumerate((('الاسم', N, 0, ink), ('الرقم', NO, 1, ink), ('النوع', KIND, 0, ink), ('الصلاحية', WHEN, 0, '#a31a26'))):
        y = 81 + i * 24
        o += txt(W - 18, y, a, 10.2, dim) + (num(W - 70, y, b, 14, c, 600, 'end') if ltr else txt(W - 70, y, b, 14, c, 'Plex', 600))
    o += '<g transform="rotate(-4 52 116)"><g filter="url(#sh1)"><rect x="24" y="76" width="56" height="79" rx="1.5" fill="#fff"/></g><rect x="24" y="76" width="56" height="10" fill="#2f6fd0"/>' + ''.join(f'<rect x="29" y="{93 + i * 6.2}" width="{44 - (i % 3) * 9}" height="1.6" fill="#9aa1ad"/>' for i in range(9)) + '</g>' + CLIP.format(x=58, y=62)
    o += f'<g transform="translate(60 171) rotate(-8)" fill="none" stroke="{acc}" opacity=".82"><rect x="-36" y="-13.5" width="72" height="27" rx="3" stroke-width="1.8"/><rect x="-32.5" y="-10" width="65" height="20" rx="1.5" stroke-width=".6"/>' + txt(0, 5, 'محفوظة', 13, acc, 'Plex', 700, 'middle', 'stroke="none"') + '</g>'
    o += f'<circle cx="{W / 2}" cy="207" r="7.6" fill="#050506"/><circle cx="{W / 2}" cy="207" r="8.1" fill="none" stroke="#000" stroke-opacity=".28"/>'
    o += txt(W - 18, 201, 'خزنة · نسخة رقمية', 9.8, dim, 'Plex', 500) + lock(18, 201, dim, 10) + num(18 + 16, 201, YEAR, 11.5, dim, 600, 'start')
    return o

def blueprint():   # المخطط: رسم هندسي على أزرق
    wh = '#eaf2ff'
    o = f'<linearGradient id="bp" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#17498c"/><stop offset="1" stop-color="#0c2d5e"/></linearGradient><rect width="{W}" height="{H}" fill="url(#bp)"/>' + tex('paper', .45)
    s = W / 40
    for i in range(1, 40): o += f'<rect x="{i * s - .25:.2f}" width=".5" height="{H}" fill="#fff" opacity="{.15 if i % 4 == 0 else .06}"/>'
    for i in range(1, 26): o += f'<rect y="{i * s - .25:.2f}" width="{W}" height=".5" fill="#fff" opacity="{.15 if i % 4 == 0 else .06}"/>'
    o += f'<rect x="8.5" y="8.5" width="{W - 17}" height="{H - 17}" fill="none" stroke="{wh}" stroke-opacity=".7"/><rect x="11.5" y="11.5" width="{W - 23}" height="{H - 23}" fill="none" stroke="{wh}" stroke-opacity=".28" stroke-width=".5"/>'
    px, py, pw, ph = 46, 78, 78, 104
    g = f'<g fill="none" stroke="{wh}" stroke-linecap="round" stroke-linejoin="round"><path d="M{px} {py}H{px + pw - 15}L{px + pw} {py + 15}V{py + ph}H{px}Z" stroke-width="1.25"/><path d="M{px + pw - 15} {py}V{py + 15}H{px + pw}" stroke-width=".9"/>'
    for i in range(4): g += f'<path d="M{px + 9} {py + 62 + i * 9}H{px + pw - 9 - (22 if i == 3 else 0)}" stroke-width=".7" stroke-opacity=".7"/>'
    g += f'<circle cx="{px + pw / 2}" cy="{py + 32}" r="17" stroke-width=".8"/><path d="M{px + pw / 2 - 23} {py + 32}h46M{px + pw / 2} {py + 9}v46" stroke-width=".4" stroke-opacity=".7" stroke-dasharray="5 2 1 2"/>'
    # خطوط القياس
    g += f'<path d="M{px} {py - 9}H{px + pw}M{px} {py - 13}v8M{px + pw} {py - 13}v8" stroke-width=".6"/><path d="M{px + 5} {py - 11}l-5 2 5 2M{px + pw - 5} {py - 11}l5 2-5 2" stroke-width=".6"/>'
    g += f'<path d="M{px - 10} {py}V{py + ph}M{px - 14} {py}h8M{px - 14} {py + ph}h8" stroke-width=".6"/><path d="M{px - 12} {py + 5}l2-5 2 5M{px - 12} {py + ph - 5}l2 5 2-5" stroke-width=".6"/></g>'
    g += house(px + pw / 2, py + 32, 19, wh, 1.4) + num(px + pw / 2, py - 12.5, '210', 7, wh, 500, 'middle') + f'<text transform="translate({px - 13.5} {py + ph / 2}) rotate(-90)" font-family="Plex" font-size="7" font-weight="500" fill="{wh}" text-anchor="middle">297</text>'
    o += g
    o += txt(W - 20, 46, T, 25, wh, 'Kufi', 400) + bell(170, 41) + num(22 + 34, 41, YEAR, 13, wh, 600, 'end', 'opacity=".85"')
    x0, x1, y0, rh = 150, W - 20, 78, 32
    o += f'<g fill="none" stroke="{wh}" stroke-width=".9"><rect x="{x0}" y="{y0}" width="{x1 - x0}" height="{rh * 3}"/><path d="M{x0} {y0 + rh}H{x1}M{x0} {y0 + rh * 2}H{x1}M{x1 - 56} {y0}V{y0 + rh * 3}" stroke-width=".6"/></g>'
    for i, (a, b, ltr, c) in enumerate((('الاسم', N, 0, wh), ('الرقم', NO, 1, wh), ('الصلاحية', WHEN, 0, AMBER))):
        y = y0 + rh * i + 20.5
        o += txt(x1 - 9, y, a, 10, wh, 'Plex', 500, 'start', 'opacity=".72"') + (num(x1 - 65, y, b, 13.5, c, 600, 'end') if ltr else txt(x1 - 65, y, b, 13.5, c, 'Plex', 600))
    o += f'<g fill="none" stroke="{wh}" stroke-width=".7"><circle cx="30" cy="200" r="9"/><path d="M30 187v26M17 200h26" stroke-width=".4"/><path d="M30 189.5l3.2 10.5h-6.4z" fill="{wh}" stroke="none"/></g>'
    o += f'<g stroke="{wh}" stroke-width=".7" fill="none"><rect x="52" y="197.5" width="72" height="4"/>' + ''.join(f'<rect x="{52 + k * 18}" y="197.5" width="9" height="4" fill="{wh}" stroke="none"/>' for k in range(4)) + '</g>'
    for x, y in ((8.5, 8.5), (W - 8.5, 8.5), (8.5, H - 8.5), (W - 8.5, H - 8.5)): o += f'<path d="M{x - 4} {y}h8M{x} {y - 4}v8" stroke="{wh}" stroke-width="1"/>'
    o += txt(x1, 203, 'خزنة · نسخة رقمية · مقياس ١:١', 9.6, wh, 'Plex', 500, 'start', 'opacity=".7"') + lock(x0, 203, '#eaf2ffb3', 10)
    return o

def ornament():   # الزخرفة: أزرق ملكي ونجوم ثمانية مذهّبة
    cream = '#f3e6cb'
    o = f'<linearGradient id="rb" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#15237a"/><stop offset="1" stop-color="#0a1146"/></linearGradient><rect width="{W}" height="{H}" fill="url(#rb)"/>'
    s, R = 38, 19; r = R * 0.7654
    p = f'<clipPath id="pn"><rect width="126" height="{H}"/></clipPath><g clip-path="url(#pn)"><rect width="126" height="{H}" fill="#0c1454"/>'
    for j in range(-1, 8):
        for i in range(-1, 5):
            x, y = i * s + 12, j * s
            p += f'<polygon points="{star(x, y, R, r, 8)}" fill="#1b2c96" stroke="url(#gold)" stroke-width="1"/><polygon points="{star(x, y, R * .46, R * .46 * .7654, 8, math.pi / 8)}" fill="none" stroke="url(#gold)" stroke-width=".6" stroke-opacity=".85"/><circle cx="{x}" cy="{y}" r="1.6" fill="url(#gold)"/>'
    p += '</g>'
    o += p + f'<rect x="126" width="2" height="{H}" fill="url(#gold)"/><rect x="130.6" width=".7" height="{H}" fill="url(#gold)" opacity=".8"/>'
    o += f'<g filter="url(#sh)"><polygon points="{star(127, 128, 33, 33 * .7654, 8)}" fill="#0f1a62" stroke="url(#gold)" stroke-width="1.6"/></g><polygon points="{star(127, 128, 27.5, 27.5 * .7654, 8)}" fill="none" stroke="url(#gold)" stroke-width=".6"/>' + house(127, 127.5, 24, 'url(#gold)', 1.7)
    o += f'<rect x="139.500" y="8.500" width="{W - 148}" height="{H - 17}" rx="5.500" fill="none" stroke="url(#gold)" stroke-width=".7" stroke-opacity=".55"/>'.replace('.500', '.5')
    o += txt(W - 20, 46, T, 26, 'url(#gold)', 'Kufi', 400) + bell(176, 41) + num(142 + 34, 207, YEAR, 12.5, 'url(#gold)', 600, 'end')
    o += f'<rect x="176" y="59" width="{W - 20 - 176}" height=".9" fill="url(#gold)" opacity=".8"/>'
    for i, (a, b, ltr, c) in enumerate((('الاسم', N, 0, cream), ('الرقم', NO, 1, cream), ('الصلاحية', WHEN, 0, AMBER))):
        y = 86 + i * 29
        o += txt(W - 20, y, a, 9.8, '#b9c0e6') + (num(W - 66, y, b, 13.5, c, 600, 'end') if ltr else txt(W - 66, y, b, 13.5, c, 'Plex', 600))
        o += f'<rect x="176" y="{y + 9}" width="{W - 20 - 176}" height=".7" fill="#f3dba0" opacity=".22"/>'
    o += txt(W - 20, 207, 'خزنة · نسخة رقمية', 10.5, '#b9c0e6', 'Plex', 500) + lock(196, 207, '#b9c0e6')
    return o

CARDS = [('الخزنة', 'باب فولاذ بمفصلين وقرص أرقام يدور', vault), ('القسيمة', 'ورقة مثقّبة بكعب ملوّن ورمز خطوط', stub), ('الزجاج', 'لوح مصنفر فوق صفحة الوثيقة نفسها', glass),
         ('الفهرس', 'بطاقة أرشيف، وصفحتك بمشبك', index), ('المخطط', 'رسم هندسي ببوصلة ومسطرة قياس', blueprint), ('الزخرفة', 'أزرق ملكي ونجوم ثمانية مذهّبة', ornament)]
def card(i, f, w, clip=True):
    s = f(); fx = FX
    for k in ('paper', 'brush', 'grain', 'sh1', 'sh', 'cut', 'soft', 'gold', 'st', 'shn', 'kn', 'tk', 'gb', 'rim', 'shg', 'bp', 'rb', 'pn', 'hg', 'fr'):
        s = s.replace(f'url(#{k})', f'url(#{k}{i})').replace(f'id="{k}"', f'id="{k}{i}"'); fx = fx.replace(f'id="{k}"', f'id="{k}{i}"')
    return f'<svg class="card{"" if f is not stub else " raw"}" width="{w}" height="{w * H / W}" viewBox="0 0 {W} {H}"><defs>{fx}</defs>{s}</svg>'
CSS = '@font-face{font-family:Kufi;src:url(KhaznaKufi.ttf)}*{box-sizing:border-box;margin:0}body{background:#000;color:#fff;font-family:Plex;direction:rtl}.card{display:block;border-radius:13px;overflow:hidden}.card.raw{border-radius:0}'
if __name__ == '__main__':
    cells = ''.join(f'<div><div>{card(i, f, 361)}</div><p><b>{i + 1}. {n}</b><span>{d}</span></p></div>' for i, (n, d, f) in enumerate(CARDS))
    open('six.html', 'w').write(f'<meta charset=utf8><style>{open("plex.css").read()}{CSS}body{{width:790px;padding:26px 24px 20px}}main{{display:grid;grid-template-columns:361px 361px;gap:26px 20px}}p{{display:flex;gap:10px;align-items:baseline;padding:10px 4px 0;font-size:15px;color:#a9a9ae}}b{{font-weight:600;font-size:19px;color:#fff}}</style><main>{cells}</main>')
