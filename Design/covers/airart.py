# خلفيات تذاكر الطائرة الست، بلا كلام. الكلام يكتبه التطبيق فوقها
import random, math, json, os, re
from tick import retro as _r, tag as _t
os.makedirs('air', exist_ok=True); L = []
def out(n, w, h, body):
    open(f'air/{n}.html', 'w').write(f'<!doctype html><meta charset="utf-8"><style>html,body{{margin:0;background:transparent}}svg{{display:block}}</style><svg width="{w}" height="{h}" viewBox="0 0 {w} {h}">{body}</svg>'); L.append([n, w, h])

# ---- النافذة
SK = {'dawn': (['#1b3266', '#5f7fbb', '#f0a98f', '#ffe0a8', '#c79fb4'], ['#ffe6cc', '#ffcfb4', '#fff3e2', '#eab0a4', '#d3a3b6'], '#fff3cf'),
      'day': (['#1a62c4', '#4f9ae6', '#a9d4f7', '#e2f2fd', '#cfe3f3'], ['#ffffff', '#f3f9ff', '#ffffff', '#dfeaf5', '#cbdcec'], None),
      'dusk': (['#14295f', '#4c5fa3', '#e79a7c', '#ffd59a', '#b9788f'], ['#ffd9b8', '#f7b99a', '#fff0dc', '#e79a8c', '#c9839a'], '#fff6dc'),
      'night': (['#030718', '#0a1536', '#18265a', '#2a3a74', '#141d44'], ['#3a4a84', '#2c3a70', '#4a5b98', '#202c5a', '#1a254e'], None)}
for n, (g, c, sun) in SK.items():
    R = random.Random(8); w, h = 330, 290
    st = ''.join(f'<stop offset="{o}" stop-color="{x}"/>' for o, x in zip((0, .38, .60, .72, 1), g))
    cl = ''.join(f'<ellipse cx="{R.uniform(-10,340):.0f}" cy="{198+R.uniform(0,1)**.8*100:.0f}" rx="{R.uniform(18,50):.0f}" ry="{R.uniform(6,15):.0f}" fill="{R.choice(c)}" opacity="{R.uniform(.35,.85):.2f}"/>' for i in range(86))
    far = ''.join(f'<ellipse cx="{R.uniform(0,330):.0f}" cy="{R.uniform(150,196):.0f}" rx="{R.uniform(20,60):.0f}" ry="{R.uniform(1.2,3):.1f}" fill="{R.choice(c)}" opacity="{R.uniform(.2,.5):.2f}"/>' for i in range(16))
    stars = ''.join(f'<circle cx="{R.uniform(0,330):.0f}" cy="{R.uniform(0,170):.0f}" r="{R.uniform(.35,1.2):.2f}" fill="#fff" opacity="{R.uniform(.3,.95):.2f}"/>' for i in range(110)) if n == 'night' else ''
    moon = '<path d="M232 74a19 19 0 1 0 18 26a15.500 15.500 0 1 1-18-26z" fill="#fdf6de"/>' if n == 'night' else ''
    s = f'<circle cx="120" cy="196" r="52" fill="{sun}" opacity=".55" filter="url(#b)"/><circle cx="120" cy="199" r="13" fill="{sun}"/>' if sun else ''
    out(f'sky-{n}', w, h, f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">{st}</linearGradient><filter id="b" x="-100%" y="-100%" width="300%" height="300%"><feGaussianBlur stdDeviation="14"/></filter><filter id="c" x="-10%" y="-10%" width="120%" height="120%"><feGaussianBlur stdDeviation="2.4"/></filter></defs><rect width="{w}" height="{h}" fill="url(#g)"/>{stars}{moon}{s}{far}<g filter="url(#c)">{cl}</g>')
out('wing', 197, 290, '''<defs><linearGradient id="w" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#e4e9f2"/><stop offset="1" stop-color="#78819b"/></linearGradient><filter id="b" x="-300%" y="-300%" width="700%" height="700%"><feGaussianBlur stdDeviation="3"/></filter></defs>
<g transform="translate(-82 -34)"><path d="M300 322L300 262L150 214L132 208L128 190L134 189L146 206L300 238z" fill="url(#w)"/><path d="M300 262L150 214L132 208L146 206L300 238z" fill="#fff" opacity=".38"/><path d="M212 233l-9 20M252 246l-10 25" stroke="#5b647e" stroke-width="1.3" opacity=".7"/><path d="M160 210L300 250" stroke="#59627c" stroke-width=".8" opacity=".5"/><circle cx="131" cy="190" r="8" fill="#ff5a4d" opacity=".5" filter="url(#b)"/><circle cx="131" cy="190" r="2.6" fill="#ff5a4d"/></g>''')
def win(x, y, w, h, i):
    r = w * .467; f = w / 197
    def rr(d, fill, extra=''): return f'<rect x="{x-d*f:.2f}" y="{y-d*f*.94:.2f}" width="{w+2*d*f:.2f}" height="{h+1.9*d*f:.2f}" rx="{r+d*f:.2f}" fill="{fill}" {extra}/>'
    return rr(26, '#ffffff', 'opacity=".55"') + rr(24, 'url(#bz)') + rr(12, '#c6c3bd') + rr(10, '#efeeea') + rr(2.2, '#a19e98')
def wall(w, h, holes, foot=''):
    m = ''.join(f'<rect x="{x}" y="{y}" width="{a}" height="{b}" rx="{a*.467}" fill="#000"/>' for x, y, a, b in holes)
    return f'''<defs><linearGradient id="wl" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f6f5f2"/><stop offset=".5" stop-color="#e6e4df"/><stop offset="1" stop-color="#d0cdc7"/></linearGradient><linearGradient id="bz" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b7b4ae"/><stop offset=".5" stop-color="#f6f5f2"/><stop offset="1" stop-color="#ffffff"/></linearGradient>
<filter id="gn" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="1.1" numOctaves="2" seed="4"/><feColorMatrix values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 .10 -.02"/></filter><mask id="m"><rect width="{w}" height="{h}" fill="#fff"/>{m}</mask></defs><g mask="url(#m)"><rect width="{w}" height="{h}" fill="url(#wl)"/><rect width="{w}" height="{h}" filter="url(#gn)"/>{foot}{''.join(win(*q, i) for i, q in enumerate(holes))}</g>'''
out('wall', 361, 586, wall(361, 586, [(82, 34, 197, 290)], '<path d="M23 440H338" stroke="#000" opacity=".13"/><path d="M23 441H338" stroke="#fff" opacity=".85"/>'))
out('wall-wide', 361, 228, wall(361, 228, [(30.500, 68, 82, 122), (139.500, 68, 82, 122), (248.500, 68, 82, 122)]))

# ---- بطاقة الحقيبة
def bare(s): return re.sub(r'<text .*?</text>', '', s, flags=re.S)
t = bare(_t()); t = re.sub(r'<g fill="#10131f">.*?</g>', '', t, flags=re.S); t = re.sub(r'<path d="M65 366H296"[^>]*/>', '', t)
out('tag', 361, 586, t)
lt = re.search(r'<defs>.*?</defs>', _t(), re.S).group(0)
out('tag-wide', 361, 228, lt + '<rect width="361" height="228" fill="url(#lt)" filter="url(#gr)"/><rect x="8" y="8" width="345" height="212" rx="12" fill="none" stroke="#f0d79a" stroke-width="1.5" stroke-dasharray="6 4" opacity=".85"/><rect x="17" y="56" width="327" height="152" rx="12" fill="#070d2e"/><rect x="20" y="59" width="321" height="146" rx="10" fill="#f8f4e8"/><path d="M20 191h321v4q0 10-10 10H30q-10 0-10-10z" fill="#b3202c"/>')

# ---- تذكرة زمان
r = _r(); jet = re.search(r'<g transform="translate\(182 178\).*?</g>', r, re.S).group(0)
b = bare(r.replace(jet, '')); b = re.sub(r'<g fill="#142468"><rect.*?</g>', '', b, flags=re.S); b = re.sub(r'<path d="M23 362H338.*?/>', '', b, flags=re.S); b = re.sub(r'<path d="M246 305H176".*?/><path d="M182 299[^>]*/>', '', b, flags=re.S)
b = re.sub(r'<g transform="translate\(196 505\).*?</g><g transform="translate\(196 505\)[^>]*></g>', '', b, flags=re.S)
out('retro', 361, 586, b); out('jet', 350, 200, jet.replace('translate(182 178)', 'translate(178 108)'))
rays = re.search(r'(<path d="M96 250L.*?opacity=".55"/>)+', r, re.S).group(0); pp = re.search(r'<filter id="pp".*?</filter>', r, re.S).group(0)
out('retro-wide', 361, 228, f'<defs>{pp}<clipPath id="p"><rect x="0" y="52" width="361" height="176"/></clipPath></defs><g filter="url(#pp)"><rect width="361" height="228" fill="#f6ecd4"/><g clip-path="url(#p)"><rect y="52" width="361" height="176" fill="#e8963a"/><g transform="translate(-10 -40)">{rays}<circle cx="96" cy="250" r="62" fill="#f8e3ae"/><circle cx="96" cy="250" r="46" fill="#b3202c"/><path d="M0 246Q90 222 170 244T380 226V280H0z" fill="#142468"/><path d="M0 256Q110 236 190 256T380 242V280H0z" fill="#1f7a78"/></g></g><rect y="50" width="361" height="3" fill="#b3202c"/></g>')

# ---- أفق المدن: لون واحد يصبغه التطبيق
def city(n, s): out('city-' + n, 132, 70, f'<g transform="translate(66 70)">{s}</g>')
dome = '<path d="M-30 0V-14H-22C-22-34-8-42 0-46 8-42 22-34 22-14H30V0z"/><path d="M-.8-46h1.6v-9h-1.6z"/><path d="M-43 0V-54l3-7 3 7V0z M37 0V-54l3-7 3 7V0z"/><rect x="-44.500" y="-40" width="9" height="3"/><rect x="35.500" y="-40" width="9" height="3"/><path d="M-64 0v-12h8v-6h9V0zM46 0v-16h9v5h9V0z"/>'
arch = ''.join(f'<path d="M{-34+i*15} 0v-20q0-6 5-6t5 6V0z"/>' for i in range(5)) + '<rect x="-40" y="-34" width="82" height="7"/><path d="M-40-35h82v-3h-82z"/>' + ''.join(f'<path d="M{-32+i*15} -39v-13q0-5 4-5t4 5v13z"/>' for i in range(3)) + '<path d="M50.400 0V-34h3.200V0z"/><path d="M38-34C40-46 64-46 66-34 58-30 46-30 38-34z"/><path d="M-55.200 0V-26h2.400V0z"/><path d="M-64-26C-62-36-46-36-44-26-50-23-58-23-64-26z"/>'
gable = '<path d="M-62 0V-20l9-12 9 12V0zM-42 0V-26l10-14 10 14V0zM-20 0V-18l8-10 8 10V0zM22 0V-24l10-13 10 13V0zM44 0V-18l9-12 9 12V0z"/><path d="M-1 0V-40l9-26 9 26V0z"/><path d="M7.400-66h1.200v-4h-1.200z"/>'
tower = '<path d="M-60 0V-26h13V0zM-45 0V-44h12V0zM-31 0V-32h14V0zM-15 0V-54l6-6 6 6V0zM0 0V-38h13V0zM15 0V-48h11V0zM28 0V-30h14V0zM44 0V-40l6-5 6 5V0z"/><path d="M-9.600-60h1.200v-9h-1.200z"/>'
palm = lambda x, h, s: f'<g transform="translate({x} 0) scale({s})"><path d="M-1.800 0Q-3-20 1-{h}l2.600 .6Q0-20 2.400 0z"/>' + ''.join(f'<path transform="translate(2 -{h}) rotate({a})" d="M0 0Q12-9 26 3Q12-2 0 2z"/>' for a in (-8, 22, -40, 200, 160, 225)) + '</g>'
city('dome', dome); city('arch', arch); city('gable', gable); city('tower', tower)
city('palm', palm(-42, 40, .9) + palm(40, 36, .85) + '<path d="M-28 0V-18h56V0z"/><path d="M-10-18C-10-30-4-34 0-37 4-34 10-30 10-18z"/><path d="M-.6-37h1.200v-6h-1.200zM18 0V-44l2.500-6 2.500 6V0z"/>')
json.dump(L, open('air/list.json', 'w'))
