"""الحرف العربي هو الزر، ونقطته هي الجزء الحي"""
import numpy as np, skia
from relief import *
from glyph import ORDER
TF = skia.Typeface.MakeFromFile('../../Resources/Fonts/KhaznaKufi.ttf') if hasattr(skia.Typeface, 'MakeFromFile') else skia.FontMgr().makeFromFile('../../Resources/Fonts/KhaznaKufi.ttf')
LET = dict(close='غ', layers='ظ', where='ن', camera='ز', north='ش', search='ب', bell='ج', list='ث', ticket='ت', star='ف', bus='و', train='ق', home='ي', work='خ', swap='ض', heli='ذ')
HUE = dict(close=(.90, .05, .05), layers=(.45, .12, .75), where=(.05, .30, .90), camera=(.95, .55, .05), north=(.90, .05, .05), search=(.05, .42, .85), bell=(.95, .62, .03), list=(.02, .55, .45), ticket=(.85, .10, .35), star=(.98, .60, .02), bus=(.42, .70, .02), train=(.02, .52, .46), home=(.05, .45, .85), work=(.60, .25, .85), swap=(.02, .55, .22), heli=(.95, .30, .02))
def letter(k):
    f = skia.Font(TF, 92); g = f.textToGlyphs(LET[k]); p = f.getPath(g[0]) if hasattr(f, 'getPath') else skia.Path(); b = p.computeTightBounds(); s = 78 / max(b.width(), b.height()); s = min(s, 1.25)
    full = canvas(lambda c: (c.translate(50, 52), c.scale(s, s), c.translate(-b.centerX(), -b.centerY()), c.drawPath(p, P()))); lb, n = nd.label(full > .5); sz = nd.sum(full > .5, lb, range(1, n + 1)) if n else []; main = int(np.argmax(sz)) + 1; body = full * (nd.binary_dilation(lb == main, iterations=3)); dots = full * (1 - body > .5) * (nd.binary_dilation((lb > 0) & (lb != main), iterations=3)); yy, xx = np.mgrid[0:S, 0:S] * 100 / S; C = []
    for i in range(1, n + 1):
        if i != main: q = lb == i; C.append((float(xx[q].mean()), float(yy[q].mean()), max(6.2, float(np.sqrt(q.sum() / np.pi)) * 100 / S * 1.25)))
    if C: mx = max(q[2] for q in C); C = [q for q in C if q[2] > mx * .82] if k != 'close' else [min(C, key=lambda q: q[1])]
    if not C: ys, xs = np.nonzero(body > .5); C = {'plane': [(62, 20, 7.5)], 'bus': [(36, 80, 7.5)]}.get(k, [(50, 88, 7)])
    return body, C
def point(k):
    body, C = letter(k); H = dome(body, 5) * 5; ivory = np.float32((.93, .90, .84)); o = shade(nd.gaussian_filter(H, 1.2) + nd.gaussian_filter(noise(S, 60, 2), 2) * .02, nd.gaussian_filter(body, .7), ivory, rough=.10, scale=10, amb=.30, sss=.3, ao=.8)
    for x, y, r in C: a = canvas(lambda c: c.drawCircle(x, y, r, P())); D = dome(a, r) * r; q = shade(D, nd.gaussian_filter(a, .7), np.float32(HUE[k]), rough=.05, scale=9, amb=.35, sss=.4); over(o, q, 0, 0)
    return tone(o)
