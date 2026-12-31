# غلاف بطاقة المواصلات: صباح في وادٍ جبلي، وقطار جهوي يعبره. القطار طبقة وحدها فيتحرك
import random, math
R = random.Random(11)
W, H = 361, 228
def ridge(pts): return 'M' + ' L'.join(f'{x:.1f} {y:.1f}' for x, y in pts)
def rough(a, b, n, amp):          # خط صخري بين نقطتين
    out = []
    for i in range(n + 1):
        t = i / n; k = 0 if i in (0, n) else 1
        out.append((a[0] + (b[0]-a[0])*t + R.uniform(-amp, amp)*k*.6, a[1] + (b[1]-a[1])*t + R.uniform(-amp, amp)*k))
    return out
def chain(knots, n, amp):
    o = []
    for a, b in zip(knots, knots[1:]): o += rough(a, b, n, amp)[:-1]
    return o + [knots[-1]]
# القمة الكبيرة وجارتاها
big = chain([(-10,136),(18,104),(34,92),(52,63),(66,54),(82,36),(93,43),(106,57),(118,66),(132,86),(150,97),(170,120),(190,140)], 5, 1.7)
left = chain([(-10,118),(8,96),(22,90),(40,108),(62,132)], 5, 1.6)
right = chain([(120,140),(150,112),(168,104),(182,90),(196,98),(214,113),(236,118),(258,108),(276,99),(292,110),(318,122),(340,116),(371,128),(371,150)], 4, 1.5)
def close(p, y=170): return ridge(p) + f' L{p[-1][0]} {y} L{p[0][0]} {y}z'
def shade(p, peak, side):         # الوجه المظلل من القمة إلى الأسفل
    i = min(range(len(p)), key=lambda k: abs(p[k][0]-peak)); q = p[i:]
    inner = [(p[i][0]-2, p[i][1])]
    x, y = p[i]
    while y < 165: x += R.uniform(-5, 7.5); y += R.uniform(6, 11); inner.append((x, y))
    return ridge(q) + ' L' + ' L'.join(f'{a:.1f} {b:.1f}' for a, b in [(q[-1][0], 170)] + inner[::-1]) + 'z'
def gullies(p, x0, x1, y0, n, c, o):   # أخاديد
    s = ''
    for _ in range(n):
        i = R.randrange(len(p)); x, y = p[i]
        if not x0 < x < x1: continue
        y += R.uniform(3, y0); d = f'M{x:.1f} {y:.1f}'
        for _ in range(R.randint(3, 6)): x += R.uniform(-3, 4.5); y += R.uniform(4, 8); d += f'L{x:.1f} {y:.1f}'
        s += f'<path d="{d}" stroke="{c}" stroke-width="{R.uniform(.5,1.3):.1f}" fill="none" opacity="{o}"/>'
    return s
def fir(x, y, s, c): return ''.join(f'<path d="M{x} {y-s*k:.1f}l{s*w:.2f} {s*.42:.1f}h-{2*s*w:.2f}z" fill="{c}"/>' for k, w in ((1.0,.17),(.76,.24),(.5,.31)))
firs = lambda n, x0, x1, y, s, c: ''.join(fir(round(R.uniform(x0, x1), 1), round(y + R.uniform(-2, 2), 1), R.uniform(s*.7, s*1.25), c) for _ in range(n))
# مصاطب التفاح
rows = ''.join(f'<path d="M{150+i*3} {158+i*4.6:.1f}Q250 {147+i*4.4:.1f} 371 {152+i*5.0:.1f}" stroke="#2c6a4d" stroke-width="{1.5+i*.12:.1f}" stroke-dasharray="{2.4+i*.1:.1f} {2.1+i*.1:.1f}" fill="none" opacity=".75"/>' for i in range(8))
church = '''<g transform="translate(184 157) scale(.8)"><path d="M-26 0V-13H-9V0z" fill="#e6d6b8"/><path d="M-26 -13v-3h3v2h3v-2h3v2h3v-2h3v3z" fill="#e6d6b8"/><path d="M12 0V-17H30V0z" fill="#efe2c8"/><path d="M10 -16.500L21 -25L32 -16.500z" fill="#a4432f"/><path d="M-10 0V-35H12V0z" fill="#f4ead6"/><path d="M2 0V-35H12V0z" fill="#d6c19c"/>
<path d="M-12 -35v-6h4v3h4v-3h4v3h4v-3h4v3h4v-3h2.500v6z" fill="#f4ead6"/><path d="M2 -35v-3h2v3zM2 -38h2v0h4v-3h2v0h4v6H2z" fill="#d6c19c"/><path d="M-5 -28h2.600v5H-5zM5 -28h2.600v5H5zM-5 -17h2.600v5H-5zM5 -17h2.600v5H5z" fill="#5a4632"/><path d="M16 -12h2.400v3.600H16zM23 -12h2.400v3.600H23zM-22 -8h2.200v3h-2.200zM-16 -8h2.200v3H-16z" fill="#7b6750"/>
<path d="M1 -41V-53" stroke="#e9d9b4" stroke-width=".9"/><path d="M1.400 -53C5 -55 8 -50.500 12 -52.500V-46.500C8 -44.500 5 -49 1.400 -47z" fill="#f3b83c"/></g>
<g transform="translate(286 158) scale(.95)"><path d="M0 0V-8L8 -13L16 -8V0z" fill="#eadcc0"/><path d="M-1.600 -7.500L8 -14.500L17.600 -7.500L16.400 -6.200L8 -12L.4 -6.200z" fill="#8d3b2a"/><path d="M4 -5h2v3H4zM10 -5h2v3h-2z" fill="#6d5a45"/></g><g transform="translate(252 159) scale(.8)"><path d="M0 0V-8L8 -13L16 -8V0z" fill="#e2d2b4"/><path d="M-1.600 -7.500L8 -14.500L17.600 -7.500L16.400 -6.200L8 -12L.4 -6.200z" fill="#7f3426"/><path d="M4 -5h2v3H4zM10 -5h2v3h-2z" fill="#6d5a45"/></g>'''
mast = ''.join(f'<path d="M{x} 201V157M{x} 160.500h11M{x} 166l9 -5.500" stroke="#0b2b33" stroke-width="1.3" fill="none"/>' for x in (36, 148, 260))
sleepers = ''.join(f'<rect x="{x}" y="201.500" width="4" height="2.400" fill="#3b3330"/>' for x in range(-2, 364, 8))
stones = ''.join(f'<circle cx="{R.uniform(0,361):.0f}" cy="{R.uniform(203.500,209):.1f}" r="{R.uniform(.5,1.1):.1f}" fill="{R.choice(["#8b8377","#6d665d","#a59c8d"])}"/>' for _ in range(330))
flowers = ''.join(f'<circle cx="{R.uniform(0,361):.0f}" cy="{R.uniform(212,227):.1f}" r="{R.uniform(.6,1.4):.1f}" fill="{R.choice(["#ffd66b","#f4f0e2","#ef7f6a","#ffd66b"])}" opacity=".9"/>' for _ in range(70))
grass = ''.join(f'<path d="M{x:.1f} 229q{R.uniform(-2,2):.1f} -{R.uniform(6,12):.1f} {R.uniform(-3,3):.1f} -{R.uniform(12,19):.1f}" stroke="{R.choice(["#0f3c33","#16503f","#0b2f2b"])}" stroke-width="1.1" fill="none"/>' for x in [i*1.6+R.uniform(-1,1) for i in range(228)])
body = f'''<rect width="{W}" height="{H}" fill="url(#sky)"/><circle cx="196" cy="112" r="46" fill="#ffd9a0" opacity=".55" filter="url(#b)"/>
<g opacity=".55" fill="#fff" filter="url(#c)"><ellipse cx="150" cy="88" rx="46" ry="3.600"/><ellipse cx="185" cy="96" rx="60" ry="3"/><ellipse cx="28" cy="70" rx="34" ry="3"/></g>
<path d="{close(right)}" fill="url(#far)"/>{gullies(right,140,350,10,40,'#4f7f8d',.35)}
<path d="{close(big)}" fill="url(#snow)"/><path d="{shade(big, 82, 1)}" fill="url(#cold)"/>{gullies(big,20,150,18,70,'#3f6f82',.42)}{gullies(big,40,120,6,26,'#ffffff',.6)}
<path d="{close(left)}" fill="url(#near)"/>{gullies(left,-5,60,12,22,'#2a5866',.5)}
<rect y="118" width="{W}" height="46" fill="url(#mist)"/>
<path d="M-5 150Q40 128 92 141T190 143T290 137T366 142V200H-5z" fill="#2b6b62"/>{firs(46,-4,150,150,13,'#1d5350')}{firs(30,300,364,146,11,'#235d57')}
<path d="M-5 166Q70 150 150 160T366 152V206H-5z" fill="#3d8159"/>{rows}{church}{firs(22,0,120,168,17,'#174840')}{firs(8,322,362,166,16,'#1a4f45')}
<path d="M-5 184Q120 174 366 180V204H-5z" fill="#2f6e4e"/><path d="M-5 163.500H366" stroke="#0b2b33" stroke-width=".7"/><path d="M-5 160.500H366" stroke="#0b2b33" stroke-width=".5" opacity=".7"/>{mast}
<rect y="202" width="{W}" height="9" fill="#5d564d"/>{stones}{sleepers}<rect y="200" width="{W}" height="1.700" fill="#c9c6bf"/><rect y="201.500" width="{W}" height=".8" fill="#4a4540"/>
<path d="M-5 212Q90 206 180 210T366 208V229H-5z" fill="#1a5743"/>{flowers}{grass}
<rect width="{W}" height="{H}" fill="url(#top)" mask="url(#dn)"/>'''
defs = '''<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#083b49"/><stop offset=".28" stop-color="#136074"/><stop offset=".47" stop-color="#6fb0b4"/><stop offset=".60" stop-color="#ffe0b0"/></linearGradient>
<linearGradient id="top" x1="1" y1="0" x2=".36" y2=".12"><stop offset="0" stop-color="#052f3b" stop-opacity=".9"/><stop offset=".6" stop-color="#07394a" stop-opacity=".62"/><stop offset="1" stop-color="#07394a" stop-opacity="0"/></linearGradient>
<linearGradient id="dnv" x1="0" y1="0" x2="0" y2="1"><stop offset=".45" stop-color="#fff"/><stop offset=".70" stop-color="#000"/></linearGradient><mask id="dn"><rect width="361" height="228" fill="url(#dnv)"/></mask><linearGradient id="snow" x1="0" y1="0" x2=".25" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset=".5" stop-color="#fff0da"/><stop offset=".85" stop-color="#d6c6b2"/><stop offset="1" stop-color="#8aa5a6"/></linearGradient>
<linearGradient id="cold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#cfe3ea"/><stop offset=".45" stop-color="#7fa9b8"/><stop offset="1" stop-color="#4c7f87"/></linearGradient>
<linearGradient id="far" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8fb4b8"/><stop offset="1" stop-color="#78a59f"/></linearGradient><linearGradient id="near" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#d9d5c8"/><stop offset=".4" stop-color="#7d9b9b"/><stop offset="1" stop-color="#3f7470"/></linearGradient>
<linearGradient id="mist" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffe9c9" stop-opacity="0"/><stop offset=".65" stop-color="#ffe9c9" stop-opacity=".55"/><stop offset="1" stop-color="#ffe9c9" stop-opacity="0"/></linearGradient>
<filter id="b" x="-100%" y="-100%" width="300%" height="300%"><feGaussianBlur stdDeviation="15"/></filter><filter id="c" x="-20%" y="-200%" width="140%" height="500%"><feGaussianBlur stdDeviation="2.200"/></filter>'''
open('art-transit.html','w').write(f'<!doctype html><meta charset="utf-8"><style>html,body{{margin:0}}svg{{display:block}}</style><svg width="361" height="228" viewBox="0 0 361 228"><defs>{defs}</defs>{body}</svg>')
# القطار: عربتان، أنفه إلى اليسار
TW, TH = 300, 44
def car(x, w, nose):
    y0, y1 = 9, 36
    if nose: d = f'M{x+w} {y0}H{x+34}C{x+20} {y0} {x+13} {y0+5} {x+7} {y0+13}C{x+2} {y0+19} {x} {y0+22} {x} {y1-3}Q{x} {y1} {x+4} {y1}H{x+w}z'
    else: d = f'M{x} {y0}H{x+w-34}C{x+w-20} {y0} {x+w-13} {y0+5} {x+w-7} {y0+13}C{x+w-2} {y0+19} {x+w} {y0+22} {x+w} {y1-3}Q{x+w} {y1} {x+w-4} {y1}H{x}z'
    cid = 'cn' if nose else 'ct'; s = f'<clipPath id="{cid}"><path d="{d}"/></clipPath><g clip-path="url(#{cid})"><rect x="{x}" y="{y0}" width="{w}" height="{y1-y0}" fill="url(#bd)"/>'
    a, b = (x+31, x+w) if nose else (x, x+w-31)
    s += f'<rect x="{a}" y="13.500" width="{b-a}" height="11" fill="#0d2830"/>'
    s += f'<path d="M{x} 29.500H{x+w}V33H{x}z" fill="#0f8f86"/><path d="M{x} 33H{x+w}V36H{x}z" fill="#0a5f63"/>'
    if nose: s += f'<path d="M{x+29} 12.500H{x+21}C{x+15} 13 {x+11} 17 {x+7.500} 22.500H{x+26}Q{x+29} 22.500 {x+29} 20z" fill="#0d2830"/><path d="M{x} 29.500L{x+22} 29.500L{x+44} 9H{x+37}L{x+14} 26z" fill="#0f8f86" opacity="0"/>'
    else: s += f'<path d="M{x+w-29} 12.500H{x+w-21}C{x+w-15} 13 {x+w-11} 17 {x+w-7.500} 22.500H{x+w-26}Q{x+w-29} 22.500 {x+w-29} 20z" fill="#0d2830"/>'
    n = 7; door = (2, 5) ; step = (b - a - 4) / n
    for i in range(n):
        wx = a + 3 + i*step
        if i in door: s += f'<rect x="{wx+1:.1f}" y="12.500" width="{step-4:.1f}" height="23.500" fill="#f3b83c"/><rect x="{wx+2.4:.1f}" y="14.500" width="{(step-4)/2-1.9:.1f}" height="10" rx="1" fill="#234d57"/><rect x="{wx+1+(step-4)/2+.5:.1f}" y="14.500" width="{(step-4)/2-1.9:.1f}" height="10" rx="1" fill="#234d57"/><path d="M{wx+1+(step-4)/2:.1f} 12.500V36" stroke="#a87613" stroke-width=".8"/>'
        else: s += f'<rect x="{wx:.1f}" y="14.700" width="{step-2.4:.1f}" height="8.600" rx="1.400" fill="url(#gl)"/>'
    s += f'<rect x="{x}" y="{y0}" width="{w}" height="2.200" fill="#fff" opacity=".85"/></g>'
    s += ''.join(f'<rect x="{x+k-11}" y="35.500" width="22" height="3.200" rx="1" fill="#1c2f35"/><circle cx="{x+k-6}" cy="38.800" r="3.500" fill="#22363d"/><circle cx="{x+k-6}" cy="38.800" r="1.500" fill="#8ea3a8"/><circle cx="{x+k+6}" cy="38.800" r="3.500" fill="#22363d"/><circle cx="{x+k+6}" cy="38.800" r="1.500" fill="#8ea3a8"/>' for k in ((38, w-22) if nose else (22, w-38)))
    return s
train = f'''<rect x="147" y="13" width="6" height="22" fill="#152a30"/>{car(2,147,True)}{car(151,147,False)}<g fill="#51676d"><rect x="62" y="6.400" width="24" height="3" rx="1"/><rect x="205" y="6.400" width="34" height="3" rx="1"/></g><path d="M108 9L116 3.500L104 -1M100 -1H112" stroke="#22363d" stroke-width="1.200" fill="none" transform="translate(0 1.600)"/>
<circle cx="7.500" cy="29" r="1.900" fill="#fffbe6"/><circle cx="7.500" cy="29" r="5" fill="#fff2b8" opacity=".45" filter="url(#g)"/><circle cx="292.500" cy="29" r="1.500" fill="#e2453a"/>'''
tdefs = '<linearGradient id="bd" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset=".55" stop-color="#eef3f2"/><stop offset="1" stop-color="#c6d2d2"/></linearGradient><linearGradient id="gl" x1="0" y1="0" x2=".6" y2="1"><stop offset="0" stop-color="#ffe4a6"/><stop offset=".5" stop-color="#e9c988"/><stop offset="1" stop-color="#5f8790"/></linearGradient><filter id="g" x="-200%" y="-200%" width="500%" height="500%"><feGaussianBlur stdDeviation="1.800"/></filter>'
open('art-transit-train.html','w').write(f'<!doctype html><meta charset="utf-8"><style>html,body{{margin:0;background:transparent}}svg{{display:block}}</style><svg width="{TW}" height="{TH}" viewBox="0 0 {TW} {TH}"><defs>{tdefs}</defs>{train}</svg>')
