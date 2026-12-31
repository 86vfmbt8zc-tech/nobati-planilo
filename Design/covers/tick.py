# ستة أشكال لتذكرة الطائرة. البيانات مخترعة، والرمز رسم فقط
import math, random
from alt import CSS
W, H = 361, 586
def t(s, x, y, z, f='#fff', w=500, a='start', k=0, o=1, ls=0, r=1):
    return f'<text x="{x}" y="{y}" font-family="{"Kufi" if k else "Plex"}" font-size="{z}" font-weight="{w}" fill="{f}" text-anchor="{a}" direction="{"rtl" if r else "ltr"}" opacity="{o}" letter-spacing="{ls}">{s}</text>'
def n(s, x, y, z, f='#fff', w=600, a='middle', **q): return lat(s, x, y, z * .96, f, w, a, fam='Inter')
def lat(s, x, y, z, f='#fff', w=700, a='middle', ls=0, o=1, fam='Inter Display'): return f'<text x="{x}" y="{y}" font-family="{fam}" font-size="{z}" font-weight="{w}" fill="{f}" text-anchor="{a}" direction="ltr" letter-spacing="{ls}" opacity="{o}">{s}</text>'
def qr(x, y, s, c, seed=3, m=29):
    R = random.Random(seed); u = s / m; g = ''
    def fin(i, j): return (i < 8 and j < 8) or (i > m - 9 and j < 8) or (i < 8 and j > m - 9)
    for j in range(m):
        for i in range(m):
            if not fin(i, j) and R.random() < .48: g += f'<rect x="{x+i*u:.2f}" y="{y+j*u:.2f}" width="{u+.15:.2f}" height="{u+.15:.2f}"/>'
    for i, j in ((0, 0), (m - 7, 0), (0, m - 7)):
        X, Y = x + i * u, y + j * u
        g += f'<path fill-rule="evenodd" d="M{X} {Y}h{7*u}v{7*u}h{-7*u}zM{X+u} {Y+u}v{5*u}h{5*u}v{-5*u}z"/><rect x="{X+2*u}" y="{Y+2*u}" width="{3*u}" height="{3*u}"/>'
    return f'<g fill="{c}">{g}</g>'
# طائرة من فوق، أنفها إلى اليسار، مركزها الصفر
PL = 'M-15 0c0-1.3 2.4-2.2 5-2.2h6.2L3.4-13.4h3L2.6-2.2h6l2.6-3.8h2L11.6 0l1.6 6h-2L8.6 2.2h-6l3.8 11.2h-3L-3.8 2.2H-10c-2.6 0-5-.9-5-2.2z'
def plane(x, y, s, f, r=0): return f'<path d="{PL}" fill="{f}" transform="translate({x} {y}) rotate({r}) scale({s})"/>'
def facts(l, y, c1, c2, x0=338, x1=23, z=17):
    g = ''; step = (x0 - x1) / len(l)
    for i, (a, b) in enumerate(l):
        x = x0 - i * step
        g += t(a, x, y, 11, c1) + n(b, x, y + 21, z, c2, 600, 'end')
    return g
F = [('الرحلة', 'KZ 204'), ('البوابة', 'B12'), ('الصعود', '18:05'), ('المقعد', '14A')]

def window():
    cl = ''; R = random.Random(8)
    for i in range(46):
        x, y = R.uniform(60, 300), R.uniform(232, 330); cl += f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="{R.uniform(18,46):.0f}" ry="{R.uniform(6,15):.0f}" fill="{R.choice(["#ffd9b8","#f7b99a","#fff0dc","#e79a8c","#c9839a"])}" opacity="{R.uniform(.35,.8):.2f}"/>'
    return f'''<defs><linearGradient id="wl" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f4f3f0"/><stop offset=".5" stop-color="#e4e2dd"/><stop offset="1" stop-color="#cfccc6"/></linearGradient>
<linearGradient id="sk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#14295f"/><stop offset=".38" stop-color="#4c5fa3"/><stop offset=".60" stop-color="#e79a7c"/><stop offset=".72" stop-color="#ffd59a"/><stop offset="1" stop-color="#b9788f"/></linearGradient>
<linearGradient id="bz" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b9b6b0"/><stop offset=".5" stop-color="#f6f5f2"/><stop offset="1" stop-color="#ffffff"/></linearGradient>
<linearGradient id="wg" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#dfe4ee"/><stop offset="1" stop-color="#6d7690"/></linearGradient>
<filter id="b3"><feGaussianBlur stdDeviation="5"/></filter><filter id="b1"><feGaussianBlur stdDeviation="1.6"/></filter><clipPath id="wc"><rect x="82" y="34" width="197" height="290" rx="92"/></clipPath></defs>
<rect width="{W}" height="{H}" fill="url(#wl)"/>
<rect x="56" y="10" width="249" height="340" rx="116" fill="#fff" opacity=".55"/><rect x="58" y="13" width="245" height="336" rx="114" fill="url(#bz)"/>
<rect x="70" y="23" width="221" height="313" rx="102" fill="#cbc8c2"/><rect x="72" y="26" width="217" height="309" rx="101" fill="#efeeea"/>
<g clip-path="url(#wc)"><rect x="82" y="34" width="197" height="290" fill="url(#sk)"/><circle cx="118" cy="232" r="44" fill="#fff1c9" opacity=".5" filter="url(#b3)"/><circle cx="118" cy="236" r="13" fill="#fff6dc"/>
<g filter="url(#b1)">{cl}</g>
<path d="M300 322 L300 262 L150 214 L132 208 L128 190 L134 189 L146 206 L300 238z" fill="url(#wg)"/><path d="M300 262 L150 214 L132 208 L146 206 L300 238z" fill="#fff" opacity=".35"/><path d="M212 233l-9 20 M252 246l-10 25" stroke="#5b647e" stroke-width="1.4" opacity=".7"/><circle cx="131" cy="190" r="2.6" fill="#ff5a4d"/><circle cx="131" cy="190" r="8" fill="#ff5a4d" opacity=".35" filter="url(#b1)"/>
<rect x="82" y="34" width="197" height="50" fill="#e9e7e2"/><rect x="82" y="78" width="197" height="6" fill="#cfccc5"/><rect x="156" y="64" width="49" height="7" rx="3.5" fill="#c4c1ba"/><rect x="156" y="64" width="49" height="2.4" rx="1.2" fill="#a8a59e"/>
<path d="M96 300 Q120 90 200 60" stroke="#fff" stroke-width="26" opacity=".07" fill="none"/></g>
<rect x="82" y="34" width="197" height="290" rx="92" fill="none" stroke="#a19e98" stroke-width="2.2"/><circle cx="180" cy="311" r="1.8" fill="#8c98ad"/>
{t('روما', 338, 398, 31, '#1b2140', 600, k=1)}{t('إسطنبول', 23, 398, 31, '#1b2140', 600, 'end', k=1)}
{n('18:40', 338, 419, 15, '#4a5070', 600, 'end')}{n('22:15', 23, 419, 15, '#4a5070', 600, 'start')}
<path d="M262 387H152" stroke="#1b2140" stroke-width="1.3" stroke-dasharray="1.5 5" stroke-linecap="round"/>{plane(206, 387, .78, '#1b2140')}
<path d="M23 440H338" stroke="#000" opacity=".13"/><path d="M23 441H338" stroke="#fff" opacity=".8"/>
{facts(F[:2], 470, '#7a7c86', '#1b2140', 338, 122)}{facts(F[2:], 523, '#7a7c86', '#1b2140', 338, 122)}{qr(23, 460, 94, '#1b2140')}'''

def flap(x, y, w, h, s, z, c='#f4efe2', k=0, fam='Inter Display'):
    m = y + h / 2
    tx = t(s, x + w / 2, m + z * .30, z, c, 600, 'middle', k=1) if k else lat(s, x + w / 2, m + z * .355, z, c, 700, fam=fam)
    return f'<g><rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{min(5,h*.1)}" fill="#000"/><rect x="{x+.8}" y="{y+.8}" width="{w-1.6}" height="{h/2-1.4}" rx="{min(4,h*.09)}" fill="url(#f1)"/><rect x="{x+.8}" y="{m+.6}" width="{w-1.6}" height="{h/2-1.4}" rx="{min(4,h*.09)}" fill="url(#f2)"/>{tx}<rect x="{x}" y="{m-.7}" width="{w}" height="1.5" fill="#000"/><rect x="{x}" y="{m+.8}" width="{w}" height=".6" fill="#fff" opacity=".13"/>{"" if w < 30 else f'<rect x="{x-1}" y="{m-h*.07}" width="2.6" height="{h*.14}" rx="1" fill="#666"/><rect x="{x+w-1.6}" y="{m-h*.07}" width="2.6" height="{h*.14}" rx="1" fill="#666"/>'}</g>'
def flaps(s, x, y, w, h, z, gap=4, c='#f4efe2'): return ''.join(flap(x + i * (w + gap), y, w, h, ch, z, c) if ch != ' ' else '' for i, ch in enumerate(s))
def board():
    g = f'''<defs><linearGradient id="f1" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#33363b"/><stop offset="1" stop-color="#212327"/></linearGradient><linearGradient id="f2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#191b1e"/><stop offset="1" stop-color="#2a2d31"/></linearGradient><linearGradient id="bd" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#17191c"/><stop offset="1" stop-color="#0c0d0f"/></linearGradient></defs>
<rect width="{W}" height="{H}" fill="url(#bd)"/><rect width="{W}" height="52" fill="#ffcb2e"/>{t('المغادرة', 338, 34, 20, '#17191c', 700)}{t('12 مارس', 23, 33, 15, '#17191c', 600, 'end')}{plane(248, 27, .72, '#17191c', 35)}'''
    g += t('روما', 338, 86, 17, '#ffcb2e', 600, k=1) + flaps('FCO', 23 + 0, 98, 101, 92, 74, 6)
    g += t('إسطنبول', 338, 222, 17, '#ffcb2e', 600, k=1) + flaps('IST', 23, 234, 101, 92, 74, 6)
    # الساعتان على صف العنوان
    g += flaps('18', 23, 66, 17, 25, 17, 2) + lat(':', 65, 84, 17, '#f4efe2') + flaps('40', 70, 66, 17, 25, 17, 2)
    g += flaps('22', 23, 202, 17, 25, 17, 2) + lat(':', 65, 220, 17, '#f4efe2') + flaps('15', 70, 202, 17, 25, 17, 2)
    g += '<rect x="0" y="342" width="361" height="2" fill="#000"/><rect x="0" y="344" width="361" height="1" fill="#fff" opacity=".10"/>'
    rows = [('الرحلة', 'KZ204'), ('البوابة', 'B12'), ('الصعود', '1805'), ('المقعد', '14A')]
    for i, (a, b) in enumerate(rows):
        y = 360 + i * 52; g += t(a, 338, y + 26, 15, '#a9adb4')
        g += flaps(b, 272 - len(b) * 26 + 0, y, 24, 38, 23, 2)
    g += '<rect x="23" y="372" width="112" height="112" rx="8" fill="#f4efe2"/>' + qr(32, 381, 94, '#101215') + t('سليم المثال', 23, 512, 14, '#f4efe2', 600, 'end') + t('الدرجة السياحية', 23, 533, 12, '#8b9098', 500, 'end')
    for x in (11, 350):
        for y in (64, 575): g += f'<circle cx="{x}" cy="{y}" r="3.2" fill="#3a3d42"/><path d="M{x-2} {y-1.4}l4 2.8" stroke="#0a0b0c" stroke-width="1"/>'
    return g

def tag():
    R = random.Random(5); bars = ''; x = 74
    while x < 285:
        w = R.choice([1.4, 1.4, 2.6, 4]); bars += f'<rect x="{x:.1f}" y="300" width="{w}" height="52"/>'; x += w + R.choice([1.5, 2.4, 3.6])
    body = 'M96 66H265L320 121V566Q320 584 302 584H59Q41 584 41 566V121z'
    return f'''<defs><linearGradient id="lt" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#22398f"/><stop offset=".55" stop-color="#142468"/><stop offset="1" stop-color="#0b1442"/></linearGradient>
<filter id="gr" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".55" numOctaves="3" seed="6" result="a"/><feDiffuseLighting in="a" lighting-color="#fff" surfaceScale="1.1" result="l"><feDistantLight azimuth="230" elevation="58"/></feDiffuseLighting><feComposite in="SourceGraphic" in2="l" operator="arithmetic" k1="1.12" k2=".10" result="s"/><feComposite in="s" in2="SourceAlpha" operator="in"/></filter>
<linearGradient id="gd" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff0c0"/><stop offset=".45" stop-color="#d6a94f"/><stop offset="1" stop-color="#8c6320"/></linearGradient><filter id="sh"><feDropShadow dx="0" dy="3" stdDeviation="4" flood-opacity=".5"/></filter></defs>
<path d="M172 104C120 40 118 6 160 4S214 26 190 100" fill="none" stroke="#0b1442" stroke-width="17" stroke-linecap="round" filter="url(#sh)"/><path d="M172 104C120 40 118 6 160 4S214 26 190 100" fill="none" stroke="#22398f" stroke-width="14" stroke-linecap="round"/><path d="M172 104C120 40 118 6 160 4S214 26 190 100" fill="none" stroke="#f0d79a" stroke-width="1" stroke-dasharray="4 3" opacity=".7"/>
<g filter="url(#sh)"><path d="{body}" fill="url(#lt)" filter="url(#gr)"/></g><path d="M99 74H262L312 124V564Q312 576 300 576H61Q49 576 49 564V124z" fill="none" stroke="#f0d79a" stroke-width="1.5" stroke-dasharray="6 4" opacity=".85"/>
<circle cx="180.5" cy="104" r="17" fill="url(#gd)"/><circle cx="180.5" cy="104" r="9.5" fill="#060a20"/><path d="M176 98C168 84 164 76 160 66 M186 97C191 86 193 78 195 66" stroke="#22398f" stroke-width="13"/>
<rect x="62" y="136" width="237" height="428" rx="12" fill="#070d2e"/><rect x="65" y="139" width="231" height="422" rx="10" fill="#f8f4e8"/>
<rect x="65" y="139" width="231" height="34" fill="#b3202c"/><path d="M65 149q0-10 10-10h211q10 0 10 10v24H65z" fill="#b3202c"/>{t('أمتعة المقصورة', 283, 161, 14, '#fff', 600)}{t('12 مارس', 78, 161, 13, '#fff', 500, 'end')}
{lat('IST', 180.5, 252, 92, '#10131f', 900, ls=-2)}{t('إلى إسطنبول', 283, 283, 18, '#10131f', 600, k=1)}{n('22:15', 78, 283, 17, '#10131f', 600, 'start')}
<g fill="#10131f">{bars}</g><path d="M65 366H296" stroke="#10131f" stroke-width="1.2" stroke-dasharray="4 4" opacity=".5"/>
{t('من روما', 283, 393, 17, '#10131f', 600, k=1)}{n('18:40', 78, 393, 17, '#10131f', 600, 'start')}
{facts(F[:2], 424, '#7d7768', '#10131f', 283, 160, 16)}{facts(F[2:], 474, '#7d7768', '#10131f', 283, 160, 16)}{qr(78, 414, 80, '#10131f')}{t('سليم المثال', 283, 536, 15, '#10131f', 600)}<path d="M65 551q0 10 10 10h211q10 0 10-10z" fill="#b3202c"/>'''

def sky():
    R = random.Random(12); st = ''
    for i in range(90):
        x, y = R.uniform(4, 215), R.uniform(8, 250); st += f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{R.uniform(.4,1.4):.1f}" fill="#fff" opacity="{R.uniform(.25,.95)*max(0,1-x/230):.2f}"/>'
    # النهار يمينًا حيث الإقلاع، والليل يسارًا حيث الوصول
    arc = 'M306 318C290 60 72 60 55 318'
    def b(u):
        p = [(306, 318), (290, 60), (72, 60), (55, 318)]; v = 1 - u
        return tuple(v**3*p[0][i] + 3*v*v*u*p[1][i] + 3*v*u*u*p[2][i] + u**3*p[3][i] for i in (0, 1))
    px, py = b(.60); qx, qy = b(.62); an = math.degrees(math.atan2(qy - py, qx - px)) + 180
    done = ' '.join(f'{"M" if i == 0 else "L"}{b(i/60*.60)[0]:.1f} {b(i/60*.60)[1]:.1f}' for i in range(61))
    dome = lambda x, s: f'<g transform="translate({x} 318) scale({s})"><path d="M-30 0V-14H-22C-22-34-8-42 0-46 8-42 22-34 22-14H30V0z"/><path d="M-.8-46h1.6v-9h-1.6z"/><path d="M-41 0V-54l3-7 3 7V0z M35 0V-54l3-7 3 7V0z"/><rect x="-42.5" y="-40" width="9" height="3"/><rect x="33.5" y="-40" width="9" height="3"/></g>'
    col = lambda x, s: f'<g transform="translate({x} 318) scale({s})">' + ''.join(f'<path d="M{-34+i*15} 0v-20q0-6 5-6t5 6V0z" />' for i in range(5)) + '<rect x="-40" y="-34" width="82" height="7"/><path d="M-40-35h82v-3h-82z"/>' + ''.join(f'<path d="M{-32+i*15} -39v-13q0-5 4-5t4 5v13z"/>' for i in range(3)) + '</g>'
    pine = lambda x, s: f'<g transform="translate({x} 318) scale({s})"><path d="M-1.6 0V-34h3.2V0z"/><path d="M-22-34C-18-48 18-48 22-34 10-30-10-30-22-34z"/></g>'
    return f'''<defs><linearGradient id="dn" x1="1" y1="0" x2="0" y2="0"><stop offset="0" stop-color="#ffb36b"/><stop offset=".28" stop-color="#ef7d6a"/><stop offset=".52" stop-color="#8f4a86"/><stop offset=".76" stop-color="#2c2a6b"/><stop offset="1" stop-color="#0a1038"/></linearGradient><linearGradient id="dv" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0a1038" stop-opacity=".62"/><stop offset=".62" stop-color="#0a1038" stop-opacity="0"/><stop offset="1" stop-color="#ffd9a0" stop-opacity=".28"/></linearGradient><filter id="s9"><feGaussianBlur stdDeviation="16"/></filter><linearGradient id="se" x1="1" y1="0" x2="0" y2="0"><stop offset="0" stop-color="#5b2c4e"/><stop offset="1" stop-color="#070b26"/></linearGradient></defs>
<rect width="{W}" height="{H}" fill="#070b26"/><rect width="{W}" height="320" fill="url(#dn)"/><rect width="{W}" height="320" fill="url(#dv)"/>{st}
<circle cx="306" cy="300" r="58" fill="#fff0b8" opacity=".75" filter="url(#s9)"/><circle cx="306" cy="296" r="25" fill="#fff3cd"/>
<path d="M44 78a17 17 0 1 0 17 23a14 14 0 1 1-17-23z" fill="#fdf6de"/>
<path d="{arc}" fill="none" stroke="#fff" stroke-width="1.6" stroke-dasharray="1.5 6" stroke-linecap="round" opacity=".75"/><path d="{done}" fill="none" stroke="#fff" stroke-width="2.6" stroke-linecap="round"/>{plane(px, py, 1.25, '#fff', an)}
<g fill="#2b1431">{col(292, .92)}{pine(238, .85)}{pine(220, .6)}</g><g fill="#050819">{dome(62, 1)}{dome(124, .52)}</g>
<rect y="317" width="{W}" height="{H-317}" fill="url(#se)"/>
{t('الجمعة 12 مارس', 338, 32, 14, '#fff', 500)}{lat('KZ 204', 23, 32, 14, '#fff', 600, 'start')}{n('3:35', 180, 172, 24, '#fff', 700)}{t('ساعات في الجو', 180, 194, 12.5, '#fff', 500, 'middle', o=.85)}
{t('روما', 338, 366, 34, '#fff', 600, k=1)}{t('إسطنبول', 23, 366, 34, '#fff', 600, 'end', k=1)}{n('18:40', 338, 391, 19, '#ffd9a0', 600, 'end')}{n('22:15', 23, 391, 19, '#aab6ff', 600, 'start')}
<path d="M23 414H338" stroke="#fff" opacity=".18"/>{facts(F[1:], 442, '#c9b9d2', '#fff', 338, 136, 20)}{t('سليم المثال', 338, 512, 16, '#fff', 600)}{t('الدرجة السياحية', 338, 534, 12.5, '#c9b9d2')}
<rect x="23" y="430" width="120" height="120" rx="14" fill="#fff"/>{qr(34, 441, 98, '#0a1038')}'''

def cockpit():
    cx, cy = 180.5, 300; g = ''; hd = 104
    for a in range(-70, 71, 5):
        r = math.radians(a - 90); big = (a + hd) % 10 == 4 % 10 and False
        v = a + hd; L = 11 if v % 10 == 0 else 6
        for q in ():
            pass
    for v in range(35, 175, 5):
        a = math.radians(v - hd - 90); L = 12 if v % 10 == 0 else 6.5; r = 226
        g += f'<path d="M{cx+r*math.cos(a):.1f} {cy+r*math.sin(a):.1f}L{cx+(r-L)*math.cos(a):.1f} {cy+(r-L)*math.sin(a):.1f}" stroke="#fff" stroke-width="1.5"/>'
        if v % 30 == 0: g += f'<text x="0" y="0" transform="translate({cx+(r-26)*math.cos(a):.1f} {cy+(r-26)*math.sin(a):.1f}) rotate({v-hd})" font-family="Inter" font-size="15" font-weight="600" fill="#fff" text-anchor="middle">{v//10}</text>'
    a0, a1 = [math.radians(v - hd - 90) for v in (35, 170)]
    g += f'<path d="M{cx+226*math.cos(a0):.1f} {cy+226*math.sin(a0):.1f}A226 226 0 0 1 {cx+226*math.cos(a1):.1f} {cy+226*math.sin(a1):.1f}" fill="none" stroke="#fff" stroke-width="1.6"/>'
    for r in (75, 150): g += f'<path d="M{cx-r} {cy}A{r} {r} 0 0 1 {cx+r} {cy}" fill="none" stroke="#fff" stroke-width="1" stroke-dasharray="5 7" opacity=".45"/>'
    def wp(x, y, s, d, c='#fff', ar=None):
        lab = t(ar, x + 13, y + 4, 15, c, 600, 'end') if ar else lat(s, x + 12, y + 4, 12, c, 600, 'start', fam='Inter')
        return f'<path d="M{x} {y-7}Q{x+1.5} {y-1.5} {x+7} {y}Q{x+1.5} {y+1.5} {x} {y+7}Q{x-1.5} {y+1.5} {x-7} {y}Q{x-1.5} {y-1.5} {x} {y-7}z" fill="#000" stroke="{c}" stroke-width="1.5"/>{lab}' + (lat(d, x + 13, y + 19, 11, c, 500, 'start', fam='Inter') if d else '')
    boxes = ''
    for i, (a, b, c) in enumerate([('المسافة', '1374', 'كم'), ('السرعة', '842', 'كم/س'), ('الوصول', '22:15', '')]):
        x = 338 - i * 107; boxes += t(a, x, 364, 11.5, '#46d6e8') + n(b, x, 387, 21, '#56f08a' if i < 2 else '#ff6bf0', 600, 'end')
    return f'''<defs><linearGradient id="bzl" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#4b5058"/><stop offset=".5" stop-color="#2b2f35"/><stop offset="1" stop-color="#1b1e22"/></linearGradient><linearGradient id="gl" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".10"/><stop offset=".42" stop-color="#fff" stop-opacity=".02"/><stop offset=".43" stop-color="#fff" stop-opacity="0"/></linearGradient><clipPath id="sc"><rect x="13" y="13" width="335" height="396" rx="14"/></clipPath></defs>
<rect width="{W}" height="{H}" fill="url(#bzl)"/><rect x="11" y="11" width="339" height="400" rx="16" fill="#0a0b0d"/><g clip-path="url(#sc)"><rect x="13" y="13" width="335" height="396" fill="#010204"/>
<path d="M95 130q22-22 48-8t38 2q10 18-8 28t-46 8-32-30z" fill="#12913c" opacity=".55"/><path d="M112 134q16-14 32-5t22 4q2 12-14 15t-30 0-10-14z" fill="#d9b51c" opacity=".6"/><path d="M258 232q20-10 34 4t4 28-32 2-6-34z" fill="#12913c" opacity=".5"/>
{g}<path d="M180.5 286 L180.5 214 L214 160 L250 108" fill="none" stroke="#ff4fe9" stroke-width="2.6"/><path d="M250 108L276 62" stroke="#ff4fe9" stroke-width="2.6" stroke-dasharray="6 5"/>
{wp(180.5, 214, 'BRD', '19:25')}{wp(214, 160, 'TIR', '20:10')}{wp(250, 108, 'IST', '22:15', '#ff8bf2', 'إسطنبول')}
<path d="M180.5 74l-7-13h14z" fill="none" stroke="#fff" stroke-width="1.6"/><rect x="157" y="30" width="47" height="24" fill="#010204" stroke="#fff" stroke-width="1.4"/>{lat('104', 180.5, 47.5, 16, '#56f08a', 600, fam='Inter')}
<path d="M180.5 284l11 30h-22z" fill="none" stroke="#fff" stroke-width="2"/>{t('روما', 200, 325, 14, '#c9cdd3', 600, 'end')}
{t('الجمعة 12 مارس', 334, 35, 12.5, '#46d6e8')}{lat('KZ 204', 26, 35, 13, '#56f08a', 600, 'start', fam='Inter')}<path d="M13 342H348" stroke="#3a3f46"/>{boxes}<path d="M13 13H348V409H13z" fill="url(#gl)"/></g>
{t('روما', 338, 449, 27, '#fff', 600, k=1)}{t('إسطنبول', 156, 449, 27, '#fff', 600, 'start' , k=1).replace('x="156"','x="252"')}{plane(268, 440, .62, '#ffcb2e')}
{facts([('البوابة','B12'),('الصعود','18:05')], 480, '#9aa1ab', '#fff', 338, 150, 19)}{facts([('المقعد','14A'),('الإقلاع','18:40')], 533, '#9aa1ab', '#fff', 338, 150, 19)}
<rect x="23" y="428" width="118" height="136" rx="10" fill="#0a0b0d"/><rect x="27" y="432" width="110" height="128" rx="7" fill="#dfe6ea"/>{qr(36, 441, 92, '#0a0b0d')}{t('سليم المثال', 82, 551, 11.5, '#0a0b0d', 600, 'middle')}'''

def retro():
    rays = ''.join(f'<path d="M96 250L{96+520*math.cos(math.radians(a)):.0f} {250+520*math.sin(math.radians(a)):.0f}L{96+520*math.cos(math.radians(a+7)):.0f} {250+520*math.sin(math.radians(a+7)):.0f}z" fill="#f2b23c" opacity=".55"/>' for a in range(-180, 4, 14))
    jet = '''<g transform="translate(182 178) rotate(-9) scale(-1 1)"><path d="M-150 6C-140-14-112-20-84-20H92C122-20 142-8 154 4 160 10 154 17 142 18L-96 22C-128 22-146 16-150 6z" fill="#fbf5e6"/><path d="M-150 6C-146 16-128 22-96 22L142 18C154 17 160 10 154 4L-150 6z" fill="#d9cfb8"/><path d="M-148 1L152 1 155 6-150 7z" fill="#b3202c"/><path d="M-149 8L156 7 154 11-147 12z" fill="#142468"/><path d="M-140-10L-168-66H-142L-98-18z" fill="#b3202c"/><path d="M-152-34L-160-50H-136L-124-34z" fill="#142468"/><path d="M-132 4L-168 18H-150L-104 8z" fill="#8a8371"/><path d="M8 10L-66 74H-40L52 12z" fill="#a79e88"/><path d="M8 10L-66 74H-58L30 11z" fill="#8a8371"/><rect x="-26" y="34" width="40" height="13" rx="6.5" fill="#142468"/><rect x="-46" y="52" width="36" height="12" rx="6" fill="#142468"/><path d="M118-13L138-6 132-3 114-6z" fill="#142468"/>''' + ''.join(f'<circle cx="{-84+i*12}" cy="-8" r="2.6" fill="#142468"/>' for i in range(16)) + '</g>'
    perf = ''.join(f'<circle cx="0" cy="{8+i*15}" r="4.4"/><circle cx="{W}" cy="{8+i*15}" r="4.4"/>' for i in range(39))
    return f'''<defs><mask id="pf"><rect width="{W}" height="{H}" fill="#fff"/><g fill="#000">{perf}</g></mask><filter id="pp" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="3" seed="3" result="a"/><feColorMatrix in="a" values="0 0 0 0 .35 0 0 0 0 .25 0 0 0 0 .1 0 0 0 .22 -.03" result="c"/><feComposite in="c" in2="SourceAlpha" operator="in" result="d"/><feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="d"/></feMerge></filter><clipPath id="po"><rect x="22" y="62" width="317" height="210" rx="4"/></clipPath></defs>
<g mask="url(#pf)"><g filter="url(#pp)"><rect width="{W}" height="{H}" fill="#f6ecd4"/>{t('تذكرة سفر', 338, 44, 24, '#b3202c', 600, k=1)}{t('12 مارس', 23, 42, 15, '#142468', 600, 'end')}
<g clip-path="url(#po)"><rect x="22" y="62" width="317" height="210" fill="#e8963a"/>{rays}<circle cx="96" cy="250" r="62" fill="#f8e3ae"/><circle cx="96" cy="250" r="46" fill="#b3202c"/><path d="M22 246Q90 222 170 244T339 232V272H22z" fill="#142468"/><path d="M22 256Q110 236 190 256T339 246V272H22z" fill="#1f7a78"/>{jet}</g>
{t('روما', 338, 316, 36, '#142468', 600, k=1)}{t('إسطنبول', 23, 316, 36, '#142468', 600, 'end', k=1)}{n('18:40', 338, 341, 18, '#b3202c', 700, 'end')}{n('22:15', 23, 341, 18, '#b3202c', 700, 'start')}<path d="M246 305H176" stroke="#b3202c" stroke-width="2.2"/><path d="M182 299l-8 6 8 6" fill="none" stroke="#b3202c" stroke-width="2.2"/>
<path d="M23 362H338M23 362V416M338 362V416M23 416H338M101.700 362V416M180.500 362V416M259.300 362V416" stroke="#142468" stroke-width="1.3" fill="none"/>''' + ''.join(t(a, 338 - i * 78.75 - 39.4, 381, 11, '#142468', 500, 'middle') + n(b, 338 - i * 78.75 - 39.4, 404, 17, '#b3202c', 700) for i, (a, b) in enumerate(F)) + f'''
<path d="M10 440H351" stroke="#142468" stroke-width="1.6" stroke-dasharray="6 5"/>{t('سليم المثال', 338, 478, 20, '#142468', 600, k=1)}{t('الدرجة السياحية', 338, 501, 13, '#142468')}{t('حقيبة واحدة، 23 كغ', 338, 521, 13, '#142468')}
<g transform="translate(196 505) rotate(-14)" fill="none" stroke="#b3202c" opacity=".78"><circle r="33" stroke-width="2.4"/><circle r="27" stroke-width="1"/></g><g transform="translate(196 505) rotate(-14)" opacity=".8">{t('صالح', 0, 7, 19, '#b3202c', 600, 'middle', k=1)}</g>{qr(23, 455, 108, '#142468')}</g></g>'''

L = [('نافذة الطائرة', window, 1), ('لوحة المغادرة', board, 1), ('بطاقة الحقيبة', tag, 0), ('الشروق والغروب', sky, 1), ('شاشة الطيّار', cockpit, 1), ('تذكرة زمان', retro, 0)]
def card(i, name, f, clip):
    body = f()
    # المعرّفات فريدة لكل بطاقة
    import re
    ids = set(re.findall(r'id="([^"]+)"', body))
    for d in ids: body = body.replace(f'id="{d}"', f'id="k{i}{d}"').replace(f'url(#{d})', f'url(#k{i}{d})')
    cp = f'<clipPath id="k{i}cc"><rect width="{W}" height="{H}" rx="24"/></clipPath>'
    return f'<div class="c"><svg width="{W}" height="{H}" viewBox="0 0 {W} {H}" style="overflow:visible"><defs>{cp}</defs><g {"clip-path=%surl(#k%scc)%s" % (chr(34), i, chr(34)) if clip else ""}>{body}</g></svg><p><b>{i}</b>{name}</p></div>'
if __name__ == '__main__':
    S = CSS + '''body{margin:0;background:#c9ccd2;direction:rtl}.g{display:grid;grid-template-columns:repeat(3,361px);gap:34px 40px;padding:40px}.c p{font:600 22px Plex;margin:14px 0 0;color:#15181d;display:flex;gap:12px;align-items:center}.c b{font-family:Inter;background:#15181d;color:#fff;border-radius:50%;width:36px;height:36px;display:grid;place-items:center;font-size:19px}svg{filter:drop-shadow(0 12px 18px rgba(0,0,0,.28))}'''
    css = S if '<style' not in CSS else None
    st = f'<style>{S}</style>' if css else CSS + '<style>' + S[len(CSS):] + '</style>'
    open('tick.html', 'w').write('<!doctype html><meta charset="utf-8">' + st + '<div class="g">' + ''.join(card(i + 1, *x) for i, x in enumerate(L)) + '</div>')
