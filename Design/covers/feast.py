import math, random
def star8(cx, cy, r, q=.7654):    # نجمة ثمانية: مربعان متداخلان
    p = []
    for i in range(16):
        a = math.radians(i * 22.5 - 90); R = r if i % 2 == 0 else r * q
        p.append(f'{cx+R*math.cos(a):.2f} {cy+R*math.sin(a):.2f}')
    return 'M' + 'L'.join(p) + 'z'
def lattice(w, h, s):             # شبكة نجوم وصلبان
    g = ''
    for j in range(-1, int(h / s) + 2):
        for i in range(-1, int(w / s) + 2): g += f'<path d="{star8(i*s, j*s, s*.5)}"/>'
    return g
GOLD = '<linearGradient id="gd" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff2c9"/><stop offset=".35" stop-color="#dcb364"/><stop offset=".6" stop-color="#f7e2a8"/><stop offset="1" stop-color="#a8792f"/></linearGradient><linearGradient id="gv" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fbe9b8"/><stop offset=".5" stop-color="#d1a14c"/><stop offset="1" stop-color="#8f6425"/></linearGradient>'
GR = '<filter id="cl" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".9 .35" numOctaves="3" seed="9" result="a"/><feDiffuseLighting in="a" lighting-color="#fff" surfaceScale=".9" result="l"><feDistantLight azimuth="235" elevation="60"/></feDiffuseLighting><feComposite in="SourceGraphic" in2="l" operator="arithmetic" k1="1.12" k2=".06"/></filter><filter id="em"><feDropShadow dx=".5" dy="1.1" stdDeviation=".7" flood-color="#000" flood-opacity=".65"/></filter><filter id="glow" x="-200%" y="-200%" width="500%" height="500%"><feGaussianBlur stdDeviation="16"/></filter>'
def page(n, body, extra=''):
    open(f'art-{n}.html', 'w').write(f'<!doctype html><meta charset="utf-8"><style>html,body{{margin:0}}svg{{display:block}}</style><svg width="361" height="228" viewBox="0 0 361 228"><defs>{GOLD}{GR}{extra}</defs>{body}</svg>')
def lantern(x, y, s, top):        # فانوس
    return f'''<path d="M{x} {top}V{y-34*s}" stroke="#dcb870" stroke-width="1.1"/><ellipse cx="{x}" cy="{y+4*s}" rx="{34*s}" ry="{38*s}" fill="#ffb84d" opacity=".42" filter="url(#glow)"/>
<g transform="translate({x} {y}) scale({s})" filter="url(#em)"><circle cy="-31" r="3.4" fill="none" stroke="url(#gd)" stroke-width="1.8"/><path d="M-13-14C-12-22-5-24 0-29C5-24 12-22 13-14z" fill="url(#gd)"/><rect x="-15" y="-15" width="30" height="4" rx="1.4" fill="url(#gd)"/>
<path d="M-13-11L-17 14L-11 24H11L17 14L13-11z" fill="#ffcf7a"/><path d="M-13-11L-17 14L-11 24H11L17 14L13-11z" fill="none" stroke="url(#gd)" stroke-width="2"/><path d="M-5-11L-6 24M5-11L6 24M-17 14H17" stroke="url(#gd)" stroke-width="1.5"/><path d="{star8(0, 3, 6.5)}" fill="#a3331f" stroke="url(#gd)" stroke-width="1"/>
<rect x="-12" y="24" width="24" height="3.6" rx="1.2" fill="url(#gd)"/><path d="M-6 28L0 37L6 28z" fill="url(#gd)"/></g>'''
# رمضان: ليل، قوس، هلال وفوانيس
R = random.Random(4); st = ''.join(f'<circle cx="{R.uniform(4,190):.0f}" cy="{R.uniform(6,190):.0f}" r="{R.uniform(.4,1.3):.1f}" fill="#fff4d6" opacity="{R.uniform(.3,.9):.2f}"/>' for _ in range(46))
arch = 'M18 240V96C18 60 58 54 97 18C136 54 176 60 176 96V240z'
page('ramadan', f'''<rect width="361" height="228" fill="url(#bg)" filter="url(#cl)"/><g fill="none" stroke="#e8c67e" stroke-width=".7" opacity=".17">{lattice(361, 228, 30)}</g>
<g filter="url(#em)"><path d="{arch}" fill="url(#sk)"/></g><g clip-path="url(#ar)">{st}<circle cx="104" cy="104" r="42" fill="#ffdf9c" opacity=".40" filter="url(#glow)"/><path d="M112 66a38 38 0 1 0 30 56a31 31 0 1 1-30-56z" fill="url(#gd)" filter="url(#em)"/>
<g fill="#0a0c2c"><path d="M0 228V204h34v-10c0-12 8-16 14-21c6 5 14 9 14 21v10h20V176l4-10 4 10v28h22v-12c0-8 6-11 10-15c4 4 10 7 10 15v12h48v24z"/></g></g>
<path d="{arch}" fill="none" stroke="url(#gd)" stroke-width="3.2" filter="url(#em)"/><path d="M25 240V98C25 66 62 60 97 28C132 60 169 66 169 98V240" fill="none" stroke="url(#gd)" stroke-width="1" opacity=".7"/>
{lantern(56, 116, .60, 58)}{lantern(150, 98, .50, 62)}<rect x="6" y="6" width="349" height="216" rx="13" fill="none" stroke="url(#gd)" stroke-width="1.2" opacity=".75"/>''',
 f'<linearGradient id="bg" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2b1c5c"/><stop offset=".6" stop-color="#1a1346"/><stop offset="1" stop-color="#0d0a2a"/></linearGradient><linearGradient id="sk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0c1140"/><stop offset=".6" stop-color="#27347f"/><stop offset="1" stop-color="#8c5a8f"/></linearGradient><clipPath id="ar"><path d="{arch}"/></clipPath>')
# عيد الفطر: أخضر زمردي، نجوم ذهبية معلقة بشرائط
def drop(x, y, r, c='url(#gd)'):
    return f'<path d="M{x} 0V{y-r}" stroke="#dcb870" stroke-width="1.1"/><g filter="url(#em)"><path d="{star8(x, y, r)}" fill="{c}"/><path d="{star8(x, y, r*.72)}" fill="#0b4a37"/><path d="{star8(x, y, r*.60)}" fill="none" stroke="url(#gd)" stroke-width="1"/><circle cx="{x}" cy="{y}" r="{r*.22}" fill="url(#gd)"/></g>'
conf = ''.join(f'<rect x="{R.uniform(8,200):.0f}" y="{R.uniform(100,214):.0f}" width="{R.uniform(2,4.5):.1f}" height="{R.uniform(1.4,2.4):.1f}" transform="rotate({R.uniform(0,180):.0f} 100 160)" fill="{R.choice(["#f7e2a8","#dcb364","#e9736a","#f6f0df"])}" opacity=".85"/>' for _ in range(34))
page('fitr', f'''<rect width="361" height="228" fill="url(#bg)" filter="url(#cl)"/><g fill="none" stroke="#f0d79a" stroke-width=".8" opacity=".20" mask="url(#fd)">{lattice(361, 228, 36)}</g><g clip-path="url(#k)">{conf}</g>
{drop(44, 74, 27)}{drop(104, 124, 36)}{drop(161, 60, 21)}<path d="M18 200a18 18 0 1 0 22-22a14.500 14.500 0 1 1-22 22z" fill="url(#gd)" filter="url(#em)" transform="translate(14 -6)"/>
<rect x="6" y="6" width="349" height="216" rx="13" fill="none" stroke="url(#gd)" stroke-width="1.2" opacity=".75"/>''',
 '<linearGradient id="bg" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#127056"/><stop offset=".6" stop-color="#0a4a38"/><stop offset="1" stop-color="#052a20"/></linearGradient><linearGradient id="fg" x1="0" x2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#555"/></linearGradient><mask id="fd"><rect width="361" height="228" fill="url(#fg)"/></mask><clipPath id="k"><rect x="8" y="8" width="345" height="212" rx="12"/></clipPath>')
# عيد الأضحى: نسيج أسود وشريط مطرّز بالذهب، زخرفة هندسية بلا كتابة
wv = ''.join(f'<path d="M{-20+i*24} -6' + ''.join(f'l12 9l12 -9' for _ in range(0)) + '"/>' for i in range(1)); chev = ''.join(f'<path d="M-10 {y}' + 'l14 8l14 -8' * 15 + '"/>' for y in range(-10, 240, 11))
band = ''
for i in range(11):
    x = i * 38 - 8; band += f'<path d="{star8(x, 164, 14)}" fill="url(#gd)"/><path d="{star8(x, 164, 9.6)}" fill="#15130f"/><circle cx="{x}" cy="164" r="3" fill="url(#gd)"/><path d="M{x+19} 153l6 11l-6 11l-6-11z" fill="url(#gd)"/><path d="M{x+19} 158l3 6l-3 6l-3-6z" fill="#15130f"/>'
page('adha', f'''<rect width="361" height="228" fill="url(#bg)" filter="url(#cl)"/><g fill="none" stroke="#fff" stroke-width="1.1" opacity=".075">{chev}</g><g fill="none" stroke="#000" stroke-width="1.1" opacity=".5" transform="translate(0 1.6)">{chev}</g>
<rect y="139" width="361" height="50" fill="#15130f"/><g filter="url(#em)"><rect y="137" width="361" height="3.2" fill="url(#gd)"/><rect y="142.500" width="361" height="1.2" fill="url(#gd)"/><rect y="188" width="361" height="3.2" fill="url(#gd)"/><rect y="184.500" width="361" height="1.2" fill="url(#gd)"/>{band}</g><rect y="137" width="361" height="54" fill="url(#th)" opacity=".5"/>
<rect width="361" height="228" fill="url(#vg)"/>''',
 '<linearGradient id="bg" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a2824"/><stop offset=".6" stop-color="#191814"/><stop offset="1" stop-color="#0c0b09"/></linearGradient><pattern id="th" width="1.6" height="3" patternUnits="userSpaceOnUse"><rect width=".7" height="3" fill="#000" opacity=".5"/></pattern><linearGradient id="vg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".07"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".25"/></linearGradient>')
