"""python3 make.py : يرسم أيقونات الأشكال الستة وأُطرها ويضعها في Resources/Net"""
import numpy as np, json, math, sys, skia
from PIL import Image
from scipy import ndimage as nd
from relief import *
from glyph import ORDER
OUT = '../../Resources/Net/'; N = 192
img = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')
def atlas(name, f, q=86):
    o = Image.new('RGBA', (4 * N, 4 * N))
    for i, k in enumerate(ORDER): o.paste(img(small(f(k), N)), (i % 4 * N, i // 4 * N))
    o.save(f'{OUT}gown-{name}.webp', quality=q, method=6, alpha_quality=92); return o
def frame():
    """إطار نحاس بأربع زوايا وحجر في كل زاوية"""
    W = Work(); F = lambda w, r0: (lambda c: c.drawRoundRect(skia.Rect(r0, r0, 100 - r0, 100 - r0), 15 - r0 * .5, 15 - r0 * .5, P(w))); W.lay(F(5.6, 4.6), 3.6, 2.8).lay(F(1.6, 9.2), 1.7, .9)
    W.lay(lambda c: [c.drawCircle(x, y, .95, P()) for t in np.arange(20, 81, 3.75) for x, y in ((t, 4.6), (t, 95.4), (4.6, t), (95.4, t))], 1.3, .9)
    for x in (9, 91):
        for y in (9, 91): W.lay(lambda c, x=x, y=y: c.drawCircle(x, y, 6.6, P()), 3.6, 4).gem(x, y, 3.9, RUBY if (x < 50) == (y < 50) else SAPH)
    a = small(W.done(), 480); img(a).save(OUT + 'gown-frame.webp', quality=88, method=6)
def parch():
    n = 384; r = lambda k, sd: nd.zoom(np.tile(np.random.default_rng(sd).standard_normal((k, k)), (3, 3)), n / k, order=3)[n:2 * n, n:2 * n]; h = r(4, 1) * .5 + r(9, 2) * .35 + r(24, 3) * .22 + r(96, 4) * .16; f = nd.gaussian_filter(np.random.default_rng(5).standard_normal((n, n)), (.5, 5), mode='wrap') * .9 + nd.gaussian_filter(np.random.default_rng(6).standard_normal((n, n)), (4, .5), mode='wrap') * .7; c = np.float32((.925, .858, .735)) * (1 + (h * .05 + f * .075)[..., None]) + np.float32((.0, -.006, -.016)) * h[..., None]; Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(OUT + 'gown-parch.webp', quality=90, method=6)
def frost():
    """صقيع يزحف من الحواف"""
    W, Hh = 720, 720; r = np.random.default_rng(8); u = skia.Surface(W, Hh); c = u.getCanvas(); c.clear(0)
    def fern(x, y, a, l, w, d):
        if d == 0 or l < 3: return
        X, Y = x + math.cos(a) * l, y + math.sin(a) * l; c.drawLine(x, y, X, Y, skia.Paint(AntiAlias=True, Color=skia.ColorSetARGB(int(min(235, 70 + w * 70)), 255, 255, 255), StrokeWidth=w, Style=skia.Paint.kStroke_Style, StrokeCap=skia.Paint.kRound_Cap)); n = max(3, int(l / 7))
        for i in range(1, n):
            t = i / n
            for s in (-1, 1): fern(x + (X - x) * t, y + (Y - y) * t, a + s * 1.05, l * (1 - t) * .46 * r.uniform(.6, 1.1), w * .62, d - 1)
    for _ in range(58):
        e = int(r.integers(4)); t = r.uniform(0, 1); x, y, a = [(t * W, 0, math.pi / 2), (t * W, Hh, -math.pi / 2), (0, t * Hh, 0), (W, t * Hh, math.pi)][e]; near = abs(t - .5) * 2; fern(x, y, a + r.uniform(-.75, .75), r.uniform(50, 110) + near ** 2 * 90, r.uniform(1.4, 2.4), 3)
    a = u.toarray(colorType=skia.kRGBA_8888_ColorType)[..., 3].astype(np.float32) / 255; yy, xx = np.mgrid[0:Hh, 0:W]; ed = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, Hh - yy)) / 60; a = np.clip(a * .85 + np.clip(1 - ed, 0, 1) ** 2 * .55 * (1 + noise(W, 60, 2) * .3), 0, 1); o = np.ones((Hh, W, 4), np.float32); o[..., 3] = a; img(o).save(OUT + 'gown-frost.webp', quality=60, method=6, alpha_quality=70)
def nest(f):  # النقاط وحدها أرقام، فتقفز وحدها
    import dot; D = {k: [[round(v, 1) for v in q] for q in dot.letter(k)[1]] for k in ORDER}; C = {k: '#%02x%02x%02x' % tuple(int(255 * (c * 1.0) ** (1 / 2.2)) for c in dot.HUE[k]) for k in ORDER}; json.dump({'at': D, 'hue': C}, open('../net/dots.json', 'w'), separators=(',', ':'))
def body(k):
    import dot; b, _ = dot.letter(k); H = dome(b, 5) * 5; return tone(shade(nd.gaussian_filter(H, 1.2) + nd.gaussian_filter(noise(S, 60, 2), 2) * .02, nd.gaussian_filter(b, .7), np.float32((.93, .90, .84)), rough=.10, scale=10, amb=.30, sss=.3, ao=.8))
if __name__ == '__main__':
    from wax import wax; from gold import gold, Work, RUBY, SAPH; from paper import pit, rim; from board import board; from ice import ice
    want = sys.argv[1:] or ['wax', 'gold', 'dot', 'paper', 'board', 'ice', 'frame', 'parch', 'frost']
    for w in want:
        if w in ('wax', 'gold', 'board', 'ice'): atlas(w, dict(wax=wax, gold=gold, board=board, ice=ice)[w])
        if w == 'dot': nest(0); atlas('dot', body)
        if w == 'paper': atlas('pit', pit); atlas('rim', rim)
        if w in ('frame', 'parch', 'frost'): globals()[w]()
