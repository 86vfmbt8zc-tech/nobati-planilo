# يرسم قطع الأغلفة الجديدة الثابتة: باب الخزنة وقرصها، ورسم المخطط، ولوح الزخرفة، والمشبك. الكتابة والألوان تبقى للتطبيق
import math, json, numpy as np
from PIL import Image
from new import W, H, star, FX, CLIP
JOBS = []
def page(name, w, h, body):
    open(f'b-{name}.html', 'w').write(f'<meta charset=utf8><style>*{{margin:0}}body{{background:transparent}}</style><svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" style="display:block"><defs>{FX}</defs>{body}</svg>'); JOBS.append((name, w, h))

# باب الخزنة: لمعة وإطار وبراغٍ ومفصلان. الخدوش تُضاف بعد التصوير
o = f'<linearGradient id="shn" x1="0" y1="0" x2="1" y2=".5"><stop offset=".18" stop-color="#fff" stop-opacity="0"/><stop offset=".34" stop-color="#fff" stop-opacity=".13"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/></linearGradient><rect width="{W}" height="{H}" fill="url(#shn)"/>'
o += f'<linearGradient id="dk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".16"/><stop offset=".5" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".30"/></linearGradient><rect width="{W}" height="{H}" fill="url(#dk)"/>'
o += f'<rect x="6.5" y="6.5" width="{W - 13}" height="{H - 13}" rx="8.5" fill="none" stroke="#000" stroke-opacity=".42"/><rect x="7.5" y="7.5" width="{W - 15}" height="{H - 15}" rx="7.5" fill="none" stroke="#fff" stroke-opacity=".16"/>'
for x, y, a in ((19, 19, 25), (W - 19, 19, -40), (19, H - 19, 70), (W - 19, H - 19, 10)):
    o += f'<g transform="translate({x} {y})"><circle r="4" fill="#7b818a" stroke="#000" stroke-opacity=".5" stroke-width=".8"/><circle r="3.2" fill="none" stroke="#fff" stroke-opacity=".28" stroke-width=".6"/><path d="M-2.6 0H2.6" stroke="#22252a" stroke-width="1.1" transform="rotate({a})"/></g>'
for y in (34, 166):
    o += f'<linearGradient id="hg{y}" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#8b9099"/><stop offset=".5" stop-color="#c3c7cd"/><stop offset="1" stop-color="#5d6168"/></linearGradient><rect x="{W - 10}" y="{y}" width="7.5" height="28" rx="2" fill="url(#hg{y})" stroke="#000" stroke-opacity=".55" stroke-width=".7"/>' + ''.join(f'<rect x="{W - 10}" y="{y + 6.6 + k * 7}" width="7.5" height=".8" fill="#000" opacity=".45"/>' for k in range(3))
page('door', W, H, o)

# القرص: حلقتان وتدريج وأرقام ومقبض محزّز. مركزه وسط الصورة
lt, cx, cy = '#e8ebef', 66, 66
d = f'<g filter="url(#cut)" fill="none" stroke="{lt}"><circle cx="{cx}" cy="{cy}" r="58" stroke-width="1.3"/><circle cx="{cx}" cy="{cy}" r="52.5" stroke-width=".6" stroke-opacity=".7"/>'
for i in range(100):
    r0 = 45 if i % 10 == 0 else 48 if i % 5 == 0 else 50; sw = 1.2 if i % 10 == 0 else .8 if i % 5 == 0 else .5
    d += f'<path d="M{cx} {cy - 52.5}V{cy - r0}" stroke-width="{sw}" transform="rotate({i * 3.6} {cx} {cy})" stroke-opacity="{1 if i % 5 == 0 else .7}"/>'
d += '</g>'
for i in range(10):
    a = math.radians(i * 36); d += f'<text x="{cx + 39 * math.sin(a):.1f}" y="{cy - 39 * math.cos(a) + 2.6:.1f}" font-family="Helvetica Neue,Arial" font-size="7.4" font-weight="700" fill="{lt}" fill-opacity=".9" text-anchor="middle">{i * 10}</text>'
d += f'<radialGradient id="kn" cx=".4" cy=".3" r=".8"><stop offset="0" stop-color="#868c95"/><stop offset="1" stop-color="#3c4046"/></radialGradient><circle cx="{cx}" cy="{cy}" r="29" fill="url(#kn)" stroke="#000" stroke-opacity=".5"/><g stroke="#000" stroke-opacity=".32" stroke-width=".9">'
for i in range(48): d += f'<path d="M{cx} {cy - 29}V{cy - 25.6}" transform="rotate({i * 7.5} {cx} {cy})"/>'
d += f'</g><circle cx="{cx}" cy="{cy}" r="25" fill="none" stroke="#fff" stroke-opacity=".22" stroke-width=".7"/><circle cx="{cx}" cy="{cy}" r="19.5" fill="#34373d" stroke="#000" stroke-opacity=".45" stroke-width=".8"/>'
page('dial', 132, 132, d)

# المخطط: شبكة وإطار وورقة بخطوط قياس وبوصلة ومسطرة وجدول. كله أبيض، واللون تحته من التطبيق
wh = '#eaf2ff'; s = W / 40; o = ''
for i in range(1, 40): o += f'<rect x="{i * s - .25:.2f}" width=".5" height="{H}" fill="#fff" opacity="{.15 if i % 4 == 0 else .06}"/>'
for i in range(1, 26): o += f'<rect y="{i * s - .25:.2f}" width="{W}" height=".5" fill="#fff" opacity="{.15 if i % 4 == 0 else .06}"/>'
o += f'<rect x="8.5" y="8.5" width="{W - 17}" height="{H - 17}" fill="none" stroke="{wh}" stroke-opacity=".7"/><rect x="11.5" y="11.5" width="{W - 23}" height="{H - 23}" fill="none" stroke="{wh}" stroke-opacity=".28" stroke-width=".5"/>'
px, py, pw, ph = 46, 78, 78, 104
g = f'<g fill="none" stroke="{wh}" stroke-linecap="round" stroke-linejoin="round"><path d="M{px} {py}H{px + pw - 15}L{px + pw} {py + 15}V{py + ph}H{px}Z" stroke-width="1.25"/><path d="M{px + pw - 15} {py}V{py + 15}H{px + pw}" stroke-width=".9"/>'
for i in range(4): g += f'<path d="M{px + 9} {py + 62 + i * 9}H{px + pw - 9 - (22 if i == 3 else 0)}" stroke-width=".7" stroke-opacity=".7"/>'
g += f'<circle cx="{px + pw / 2}" cy="{py + 32}" r="17" stroke-width=".8"/><path d="M{px + pw / 2 - 23} {py + 32}h46M{px + pw / 2} {py + 9}v46" stroke-width=".4" stroke-opacity=".7" stroke-dasharray="5 2 1 2"/>'
g += f'<path d="M{px} {py - 9}H{px + pw / 2 - 11}M{px + pw / 2 + 11} {py - 9}H{px + pw}M{px} {py - 13}v8M{px + pw} {py - 13}v8" stroke-width=".6"/><path d="M{px + 5} {py - 11}l-5 2 5 2M{px + pw - 5} {py - 11}l5 2-5 2" stroke-width=".6"/>'
g += f'<path d="M{px - 10} {py}V{py + ph / 2 - 11}M{px - 10} {py + ph / 2 + 11}V{py + ph}M{px - 14} {py}h8M{px - 14} {py + ph}h8" stroke-width=".6"/><path d="M{px - 12} {py + 5}l2-5 2 5M{px - 12} {py + ph - 5}l2 5 2-5" stroke-width=".6"/></g>'
o += g
o += f'<g fill="none" stroke="{wh}" stroke-width=".7"><circle cx="30" cy="200" r="9"/><path d="M30 187v26M17 200h26" stroke-width=".4"/><path d="M30 189.5l3.2 10.5h-6.4z" fill="{wh}" stroke="none"/></g>'
o += f'<g stroke="{wh}" stroke-width=".7" fill="none"><rect x="52" y="197.5" width="72" height="4"/>' + ''.join(f'<rect x="{52 + k * 18}" y="197.5" width="9" height="4" fill="{wh}" stroke="none"/>' for k in range(4)) + '</g>'
for x, y in ((8.5, 8.5), (W - 8.5, 8.5), (8.5, H - 8.5), (W - 8.5, H - 8.5)): o += f'<path d="M{x - 4} {y}h8M{x} {y - 4}v8" stroke="{wh}" stroke-width="1"/>'
x0, x1, y0, rh = 150, W - 20, 78, 32
o += f'<g fill="none" stroke="{wh}" stroke-width=".9"><rect x="{x0}" y="{y0}" width="{x1 - x0}" height="{rh * 3}"/><path d="M{x0} {y0 + rh}H{x1}M{x0} {y0 + rh * 2}H{x1}M{x1 - 56} {y0}V{y0 + rh * 3}" stroke-width=".6"/></g>'
page('plan', W, H, o)

# الزخرفة: لوح نجوم ثمانية وصلبان بينها، وخطان ذهبيان عند حافته
sz, R = 38, 19; r = R * 0.7654
p = f'<clipPath id="pn"><rect width="126" height="{H}"/></clipPath><g clip-path="url(#pn)"><rect width="126" height="{H}" fill="#000" opacity=".30"/>'
for j in range(-1, 8):
    for i in range(-1, 5):
        x, y = i * sz + 12, j * sz
        p += f'<polygon points="{star(x, y, R, r, 8)}" fill="#fff" fill-opacity=".17" stroke="url(#gold)" stroke-width="1"/><polygon points="{star(x, y, R * .46, R * .46 * .7654, 8, math.pi / 8)}" fill="none" stroke="url(#gold)" stroke-width=".6" stroke-opacity=".85"/><circle cx="{x}" cy="{y}" r="1.6" fill="url(#gold)"/>'
p += f'</g><rect x="126" width="2" height="{H}" fill="url(#gold)"/><rect x="130.6" width=".7" height="{H}" fill="url(#gold)" opacity=".8"/>'
page('girih', 132, H, p)
page('clip', 24, 48, CLIP.format(x=1, y=3))
json.dump(JOBS, open('jobs.json', 'w'))
