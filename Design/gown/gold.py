import numpy as np, math, skia
from scipy import ndimage as nd
from relief import *
from glyph import ORDER, star as starp
G = (1.0, .60, .17); RUBY = (.62, .01, .03); SAPH = (.02, .12, .62); EMER = (.0, .36, .14); ENAM = (.30, .01, .02); GLASS = (.30, .55, .72)
class Work:
    """طبقات فوق بعضها: ذهب، ثم مينا، ثم حجر"""
    def __init__(s): s.H = np.zeros((S, S), np.float32); s.m = np.zeros((S, S), np.float32); s.c = np.tile(np.float32(G), (S, S, 1)); s.g = np.zeros((S, S), np.float32)
    def lay(s, f, h=2., r=3., flat=False, base=None):
        a = canvas(f); k = a > .5; b = float(np.percentile(s.H[k], 60)) if base is None and k.any() else (base or 0); z = (np.clip(dist(a) / r, 0, 1) if flat else dome(a, r)) * h + b; s.H = np.where(k, np.maximum(s.H, z), s.H); s.m = np.maximum(s.m, a); return s
    def cutout(s, f): a = canvas(f); s.m *= 1 - a; s.H *= a < .5; return s
    def dig(s, f, h=1.): a = nd.gaussian_filter(canvas(f), 1.6); s.H -= a * h; return s
    def enamel(s, f, col, h=.5):
        a = canvas(f); k = nd.gaussian_filter(a, .8)[..., None]; s.c = s.c * (1 - k) + np.float32(col) * k; s.g = np.maximum(s.g, a); s.H -= a * h; return s
    def gem(s, x, y, r, col, sides=8):
        a = canvas(lambda c: c.drawCircle(x, y, r, P())); yy, xx = np.mgrid[0:S, 0:S] * 100 / S; t = (np.arctan2(yy - y, xx - x) + .2) % (2 * np.pi / sides) - np.pi / sides; q = np.hypot(xx - x, yy - y) * np.cos(t) / r; f = np.clip((1 - q) / .42, 0, 1) * r * .42; k = a > .5; s.H = np.where(k, f + 2.2, s.H); s.m = np.maximum(s.m, a); s.c = np.where(k[..., None], np.float32(col), s.c); s.g = np.maximum(s.g, a); return s
    def done(s, scale=9):
        ham = nd.gaussian_filter(noise(S, 46, 5), 3) * .05 + nd.gaussian_filter(noise(S, 150, 9), 1) * .012; H = nd.gaussian_filter(s.H, 1.1) + ham; a = nd.gaussian_filter(s.m, .7); A = shade(H, a, s.c, metal=1, rough=.20, scale=scale, ao=1.3); B = shade(H, a, s.c, metal=0, rough=.06, scale=scale, amb=.34, ao=.6); B[..., :3] += (np.clip(s.c * 1.4, 0, 1) * np.clip(nd.gaussian_filter(s.g, 10) - .3, 0, 1)[..., None] * .25); k = nd.gaussian_filter(s.g, .8)[..., None]; o = A * (1 - k) + B * k; o[..., 3] = a; return tone(o)
ring = lambda c, x, y, r, w: c.drawCircle(x, y, r, P(w))
beads = lambda c, x, y, r, n, q: [c.drawCircle(x + r * math.cos(i * 2 * math.pi / n), y + r * math.sin(i * 2 * math.pi / n), q, P()) for i in range(n)]
F = lambda d: (lambda c: c.drawPath(svg(d), P())); L = lambda d, w: (lambda c: c.drawPath(svg(d), P(w)))
def mirror(d): return lambda c: (c.drawPath(svg(d), P()), c.save(), c.translate(100, 0), c.scale(-1, 1), c.drawPath(svg(d), P()), c.restore())
def search():
    w = Work(); w.lay(L('M60 60 L84 84', 9), 4, 4).lay(lambda c: [c.drawCircle(63 + i * 4.6, 63 + i * 4.6, 5.6 - (i % 2) * 1.300, P()) for i in range(5)], 5, 5).lay(lambda c: c.drawCircle(85, 85, 7, P()), 5, 6).lay(lambda c: ring(c, 41, 41, 25, 9), 4.6, 4.4).lay(lambda c: beads(c, 41, 41, 25, 22, 2.3), 2.1, 2.2); w.lay(F('M41 5 C45 9 45 13 41 17 C37 13 37 9 41 5 Z'), 4, 3).lay(F('M5 41 C9 37 13 37 17 41 C13 45 9 45 5 41 Z'), 4, 3)
    a = canvas(lambda c: c.drawCircle(41, 41, 20.6, P())); w.m = np.maximum(w.m, a); w.H = np.where((a > .5) & (w.H < .5), dome(a, 20) * 3.4, w.H); k = (a > .5) & (canvas(lambda c: ring(c, 41, 41, 25, 9)) < .5); w.c = np.where(k[..., None], np.float32(GLASS) * .55, w.c); w.g = np.maximum(w.g, k.astype(np.float32)); return w
def add():
    # دينار ينزل في شقّ الصندوق
    w = Work(); w.lay(F('M10 62 C10 56 90 56 90 62 L86 94 H14 Z'), 5, 5).enamel(F('M17 67 H83 L80 89 H20 Z'), ENAM, .8).lay(lambda c: [c.drawCircle(x, 62, 2.2, P()) for x in (15, 24, 76, 85)], 1.8, 2).lay(lambda c: [c.drawPath(svg(f'M{x} 72 L{x + 5} 78 L{x} 84 L{x - 5} 78 Z'), P()) for x in (28, 39, 50, 61, 72)], 1.8, 2)
    a = canvas(lambda c: c.drawCircle(50, 34, 27, P())); b = canvas(lambda c: c.drawRect(skia.Rect(0, 0, 100, 60), P())); coin = lambda c: (c.clipRect(skia.Rect(0, 0, 100, 60.5)), c.drawCircle(50, 36, 29, P())); w.lay(coin, 2.6, 3, base=0).lay(lambda c: (c.clipRect(skia.Rect(0, 0, 100, 60)), ring(c, 50, 36, 26.5, 3.4)), 1.7, 1.7, base=2.4).lay(lambda c: (c.clipRect(skia.Rect(0, 0, 100, 60)), beads(c, 50, 36, 21.5, 30, 1.25)), 1.2, 1.2, base=2.4).lay(lambda c: [(c.save(), c.clipRect(skia.Rect(0, 0, 100, 60)), c.translate(50, 36), c.rotate(i * 45), c.drawPath(svg('M0 -16 C4 -10 3 -5 0 0 C-3 -5 -4 -10 0 -16 Z'), P()), c.restore()) for i in range(8)], 1.8, 2.2, base=2.4)
    return w.dig(lambda c: c.drawRoundRect(skia.Rect(18, 58.5, 82, 62.5), 2, 2, P()), 3.2)
def more():
    w = Work(); w.lay(L('M27 62 Q50 20 73 62 Q50 84 27 62', 4), 2.4, 2); 
    for x, y, c in ((50, 31, EMER), (27, 63, RUBY), (73, 63, SAPH)): w.lay(lambda k, x=x, y=y: k.drawCircle(x, y, 18, P()), 3.6, 4).lay(lambda k, x=x, y=y: beads(k, x, y, 16.2, 20, 1.5), 1.5, 1.4).gem(x, y, 13, c)
    return w.lay(lambda c: c.drawCircle(50, 54, 4.5, P()), 4, 4)
def lock():
    w = Work(); w.lay(L('M32 46 V30 C32 8 68 8 68 30 V46', 9), 4.2, 4).lay(lambda c: [c.drawCircle(50 + 18 * math.cos(a), 30 + 20 * math.sin(a) * .9, 2.3, P()) for a in np.arange(math.pi, 2 * math.pi + .01, math.pi / 8)], 1.2, 2); w.lay(F('M20 44 C30 40 70 40 80 44 C86 60 82 82 50 94 C18 82 14 60 20 44 Z'), 5, 5).enamel(F('M26 49 C36 46 64 46 74 49 C78 62 74 77 50 86.500 C26 77 22 62 26 49 Z'), ENAM, .9).lay(lambda c: beads(c, 50, 64, 15, 18, 1.5), 1.6, 1.4)
    w.lay(lambda c: c.drawCircle(50, 64, 11, P()), 2, 3); w.dig(lambda c: (c.drawCircle(50, 61, 4.2, P()), c.drawPath(svg('M48 62 L46 72 H54 L52 62 Z'), P())), 5); return w
def plane():
    W = 'M50 30 C60 24 74 12 97 10 C95 20 90 27 82 31 C88 31 91 31 94 30 C90 39 83 43 75 44 C80 46 83 46 86 45 C80 54 70 56 62 54 L55 62 L50 60 Z'
    w = Work(); w.lay(mirror(W), 3, 5); [w.dig(lambda c, d=d: mirror_line(c, d), .9) for d in ('M58 36 Q76 30 92 15', 'M58 41 Q76 38 88 32', 'M58 46 Q72 46 82 43')]; w.lay(F('M50 20 C57 20 59 28 58 36 C60 50 57 64 50 74 C43 64 40 50 42 36 C41 28 43 20 50 20 Z'), 5, 6).lay(F('M50 66 L64 88 L56 86 L50 93 L44 86 L36 88 Z'), 3, 3).lay(lambda c: c.drawCircle(50, 21, 8.5, P()), 5, 7).lay(F('M47 24 H53 L50 32 Z'), 3, 2).enamel(F('M50 38 C55 42 54 54 50 60 C46 54 45 42 50 38 Z'), RUBY, .4); w.dig(lambda c: (c.drawCircle(46.5, 20, 1.4, P()), c.drawCircle(53.5, 20, 1.4, P())), 2); return w
def mirror_line(c, d): c.drawPath(svg(d), P(1.3)); c.save(); c.translate(100, 0); c.scale(-1, 1); c.drawPath(svg(d), P(1.3)); c.restore()
def airport():
    w = Work(); w.lay(F('M40 44 H60 L67 92 H33 Z'), 4, 6).lay(F('M28 84 H72 L76 95 H24 Z'), 4, 3).lay(F('M26 26 H74 L66 46 H34 Z'), 5, 4).enamel(F('M31 30 H69 L64 42 H36 Z'), GLASS, .8).lay(lambda c: [c.drawLine(x, 29, 50 + (x - 50) * .72, 43, P(1.7)) for x in (40.5, 50, 59.5)], 1.6, .8).lay(F('M30 18 H70 L75 27 H25 Z'), 4, 3).lay(L('M50 18 V6', 3), 3, 1.5).lay(lambda c: c.drawCircle(50, 6, 4, P()), 4, 4); [w.dig(lambda c, y=y: c.drawLine(39, y, 61, y, P(1.1)), .8) for y in (54, 62, 70, 78)]; w.gem(50, 66, 5, RUBY); return w
def bus():
    w = Work(); W = 'M52 44 C62 24 78 14 98 12 C95 24 88 31 78 35 C86 35 90 35 95 33 C90 44 80 50 66 50 C76 53 80 52 86 50 C80 61 68 63 56 58 Z'; w.lay(F(W), 3, 5); [w.dig(L(d, 1.3), .9) for d in ('M58 42 Q76 32 92 17', 'M62 46 Q78 44 89 37')]
    w.lay(lambda c: ring(c, 38, 58, 27, 8), 4.6, 4).lay(lambda c: beads(c, 38, 58, 27, 20, 2), 1.5, 2).lay(lambda c: [c.drawLine(38, 58, 38 + 25 * math.cos(a), 58 + 25 * math.sin(a), P(3.6)) for a in np.arange(0, 6.28, math.pi / 4)], 3, 2).lay(lambda c: c.drawCircle(38, 58, 9, P()), 5, 5).gem(38, 58, 5.5, SAPH); return w
def alert():
    w = Work(); w.lay(F('M24 8 H76 V18 H24 Z'), 4, 3).lay(F('M24 82 H76 V92 H24 Z'), 4, 3).lay(lambda c: [c.drawLine(x, 16, x, 84, P(4)) for x in (28, 72)], 3.5, 2)
    g = 'M35 18 H65 C65 36 56 42 53 50 C56 58 65 64 65 82 H35 C35 64 44 58 47 50 C44 42 35 36 35 18 Z'; a = canvas(F(g)); w.m = np.maximum(w.m, a); k = a > .5; w.H = np.where(k, dome(a, 14) * 5, w.H); w.c = np.where(k[..., None], np.float32((.16, .2, .24)), w.c); w.g = np.maximum(w.g, a); w.enamel(F('M39 30 C50 34 52 30 61 30 C60 37 54 42 51 50 H49 C46 42 40 37 39 30 Z'), (.8, .03, .02), 0).enamel(F('M37 81 C38 72 46 70 50 62 C54 70 62 72 63 81 Z'), (.8, .03, .02), 0).lay(lambda c: [c.drawCircle(x, y, 3.400, P()) for x in (28, 72) for y in (50,)], 4, 3); return w
def close():
    """مفتاحان متقاطعان"""
    w = Work()
    for s in (-1, 1):
        def key(c, f, s=s): c.save(); c.translate(50, 50); c.rotate(45 * s); c.translate(-50, -50); f(c); c.restore()
        b = 0 if s < 0 else 2.2
        w.lay(lambda c, s=s: key(c, lambda c: c.drawRoundRect(skia.Rect(46.2, 28, 53.800, 90), 3, 3, P())), 3.6, 3.6, base=b).lay(lambda c, s=s: key(c, lambda c: (c.drawRect(skia.Rect(53, 76, 65, 81), P()), c.drawRect(skia.Rect(53, 84.500, 62, 89.500), P()))), 3, 2, base=b).lay(lambda c, s=s: key(c, lambda c: ring(c, 50, 18, 11, 6.500)), 4.2, 3.4, base=b).lay(lambda c, s=s: key(c, lambda c: c.drawRoundRect(skia.Rect(43, 30, 57, 35), 2, 2, P())), 4.6, 2.6, base=b).lay(lambda c, s=s: key(c, lambda c: [c.drawCircle(50 + 11 * math.cos(a), 18 + 11 * math.sin(a), 2, P()) for a in np.arange(0, 6.28, math.pi / 4)]), 1.3, 2, base=b + 3.6)
    return w.gem(50, 50, 7, RUBY)
def layers():
    w = Work()
    for i, (y, col) in enumerate(((68, SAPH), (52, EMER), (36, None))):
        d = f'M50 {y - 19} L88 {y} L50 {y + 19} L12 {y} Z'; w.lay(F(d.replace(f'{y - 19}', f'{y - 15}').replace(f'{y + 19}', f'{y + 23}')), 1.5, 2, base=i * 2.6).lay(F(d), 2.6, 3, base=i * 2.6 + 1.2)
        if col is not None: w.enamel(F(f'M50 {y - 13} L77 {y} L50 {y + 13} L23 {y} Z'), col, .6)
    w.lay(lambda c: (c.save(), c.translate(50, 36), c.scale(1, .5), ring(c, 0, 0, 17, 2.400), c.restore()), 1.3, 1.2); return w.gem(50, 36, 7.5, RUBY)
def where():
    w = Work(); w.lay(F('M84 16 L14 45 L44 55 L54 86 Z'), 3.4, 6); w.dig(L('M80 20 L46 54', 1.6), 2.4); w.lay(L('M84 16 L14 45 L44 55 L54 86 Z', 4), 2, 1.9); return w.gem(50, 50, 6.5, SAPH)
def camera():
    """عين ذهب بحجر أزرق"""
    w = Work(); w.lay(F('M6 50 C22 22 78 22 94 50 C78 78 22 78 6 50 Z'), 3.4, 4).enamel(F('M16 50 C30 30 70 30 84 50 C70 70 30 70 16 50 Z'), (.85, .82, .74), .7).lay(lambda c: ring(c, 50, 50, 15, 4), 3, 2).gem(50, 50, 13, SAPH, 10); w.lay(lambda c: [c.drawLine(50 + x * .78, 33 - (1 - (x / 40) ** 2) * 2, 50 + x, 19 + abs(x) * .18, P(3.4)) for x in (-34, -17, 0, 17, 34)], 2.6, 1.7); return w
def north():
    """أسطرلاب"""
    w = Work(); w.lay(lambda c: ring(c, 50, 52, 36, 8), 4, 4).lay(lambda c: beads(c, 50, 52, 36, 36, 1.5), 1.4, 1.5).enamel(lambda c: c.drawCircle(50, 52, 31, P()), (.01, .03, .16), 0); a = canvas(lambda c: c.drawCircle(50, 52, 32, P())); w.m = np.maximum(w.m, a); w.H = np.where((a > .5) & (w.H < .4), .6, w.H)
    w.lay(F('M50 18 L60 52 L50 86 L40 52 Z'), 3, 5, base=.6).lay(lambda c: c.drawPath(svg(starp(4, 17, 6, y=52, t=math.pi / 4)), P()), 2, 3, base=.6).lay(lambda c: ring(c, 50, 10, 5.500, 3), 3, 1.5).enamel(F('M50 22 L58.500 52 H41.500 Z'), RUBY, .1); return w.gem(50, 52, 6, (.8, .75, .6))
def bell():
    w = Work(); w.lay(lambda c: ring(c, 50, 13, 6, 4), 3.4, 2).lay(lambda c: c.drawCircle(50, 83, 7.5, P()), 4, 7).lay(F('M50 18 C68 18 71 34 72 50 C73 63 78 69 84 75 H16 C22 69 27 63 28 50 C29 34 32 18 50 18 Z'), 6.5, 15).lay(F('M13 71 H87 C89 71 89 80 87 80 H13 C11 80 11 71 13 71 Z'), 3, 3); w.lay(L('M30 46 Q50 53 70 46', 3), 1.3, 1.5).lay(lambda c: [c.drawCircle(x, 57 + 4 - abs(x - 50) * .12, 2.2, P()) for x in (34, 42, 50, 58, 66)], 1.5, 2); return w.gem(50, 34, 6, RUBY)
def list():
    """لفافة على عودين"""
    w = Work(); w.lay(F('M26 16 H74 V84 H26 Z'), 1.6, 2).enamel(F('M28 18 H72 V82 H28 Z'), (.80, .66, .42), .2).lay(L('M14 15 H86', 9), 4.4, 4.4).lay(L('M14 85 H86', 9), 4.4, 4.4).lay(lambda c: [c.drawCircle(x, y, 5.6, P()) for x in (12, 88) for y in (15, 85)], 5, 5.500); [w.lay(L(f'M36 {y} H58', 3.6), 1.6, 1.8) for y in (34, 50, 66)]; [w.gem(66, y, 3.9, c) for y, c in ((34, RUBY), (50, SAPH), (66, EMER))]; return w
def ticket():
    w = Work(); N = lambda c: (c.drawRoundRect(skia.Rect(6, 26, 94, 74), 7, 7, P())); w.lay(N, 3.4, 3.4).enamel(lambda c: c.drawRoundRect(skia.Rect(12, 32, 60, 68), 4, 4, P()), ENAM, .7).cutout(lambda c: (c.drawCircle(6, 50, 8, P()), c.drawCircle(94, 50, 8, P()), [c.drawCircle(66, y, 2, P()) for y in (34, 42, 50, 58, 66)])); w.lay(lambda c: c.drawPath(svg(starp(8, 13, 7.5, x=37)), P()), 2.6, 3).gem(37, 50, 5, (.85, .8, .7)); [w.lay(L(f'M73 {y} H84', 3), 1.3, 1.5) for y in (40, 50, 60)]; return w
def star():
    w = Work(); w.lay(lambda c: c.drawPath(svg(starp(5, 45, 20, y=53)), P()), 5.5, 13); [w.dig(L(f'M50 53 L{50 + 42 * math.sin(a):.1f} {53 - 42 * math.cos(a):.1f}', 1.1), .7) for a in np.arange(0, 6.28, 2 * math.pi / 5)]; w.lay(lambda c: [c.drawCircle(50 + 43 * math.sin(a), 53 - 43 * math.cos(a), 3.6, P()) for a in np.arange(0, 6.28, 2 * math.pi / 5)], 3, 3.4); return w.gem(50, 53, 11, RUBY, 10)
def train():
    """وجه قاطرة"""
    w = Work(); w.lay(F('M50 84 L14 94 L26 72 H74 L86 94 Z'), 3, 3); [w.dig(L(f'M50 76 L{x} 92', 1.3), 1) for x in (26, 38, 50, 62, 74)]; w.lay(F('M42 10 H58 L55 24 H45 Z'), 3.4, 3).lay(lambda c: c.drawCircle(50, 48, 31, P()), 4, 5).lay(lambda c: ring(c, 50, 48, 27, 4), 1.8, 2).lay(lambda c: beads(c, 50, 48, 27, 22, 1.5), 1.2, 1.5).enamel(lambda c: c.drawCircle(50, 48, 22, P()), ENAM, .7).lay(lambda c: [c.drawCircle(x, 76, 6, P()) for x in (26, 74)], 4, 4).lay(lambda c: ring(c, 50, 48, 13, 3), 1.8, 1.5); return w.gem(50, 48, 11, (.9, .72, .25), 10)
def home():
    """دار بقبّة"""
    w = Work(); w.lay(F('M16 54 H84 V90 H16 Z'), 3.4, 3).lay(F('M12 50 H88 V57 H12 Z'), 4.400, 3).lay(F('M26 50 C26 22 74 22 74 50 Z'), 6, 13).lay(L('M50 28 V14', 3), 3, 1.5).lay(lambda c: c.drawCircle(50, 12, 4, P()), 4, 4).enamel(F('M41 90 V72 C41 61 59 61 59 72 V90 Z'), SAPH, .8).enamel(F('M23 82 V72 C23 65 33 65 33 72 V82 Z'), EMER, .6).enamel(F('M67 82 V72 C67 65 77 65 77 72 V82 Z'), EMER, .6).lay(F('M10 88 H90 V95 H10 Z'), 4, 3); [w.dig(L(f'M50 25 Q{x} 34 {x + (x - 50) * .25} 50', 1), .7) for x in (34, 42, 58, 66)]; return w
def work():
    """حقيبة بقفل"""
    w = Work(); w.lay(L('M37 32 V22 C37 16 40 14 45 14 H55 C60 14 63 16 63 22 V32', 7), 4, 3.5).lay(F('M12 32 H88 V86 H12 Z'), 4, 4).enamel(F('M17 37 H83 V53 H17 Z'), ENAM, .6).enamel(F('M17 60 H83 V81 H17 Z'), ENAM, .6).lay(lambda c: [c.drawCircle(x, y, 4, P()) for x in (14, 86) for y in (34, 84)], 4, 4).lay(F('M41 48 H59 V68 H41 Z'), 4, 3); w.dig(lambda c: (c.drawCircle(50, 55, 2.8, P()), c.drawPath(svg('M48.600 56 L47 63 H53 L51.400 56 Z'), P())), 4); return w
def swap():
    w = Work(); [w.lay(F(d), 3.8, 4.4) for d in ('M33 88 V40 H20 L38 12 L56 40 H43 V88 Z', 'M67 12 V60 H80 L62 88 L50 68 L56 60 H57 V12 Z')]; return w.gem(38, 30, 4.5, RUBY).gem(62, 70, 4.5, SAPH)
def heli():
    """يعسوب"""
    w = Work(); [w.lay(mirror(d), 1.6, 2).enamel(mirror(e), (.12, .42, .48), .5) for d, e in (('M52 34 C66 16 88 10 96 18 C98 28 74 40 52 40 Z', 'M58 33 C68 21 86 15 92 20 C92 27 74 36 58 37 Z'), ('M52 42 C72 40 90 48 92 58 C86 66 66 56 52 48 Z', 'M58 44 C72 44 86 50 88 57 C82 61 68 54 58 48 Z'))]; w.lay(F('M50 28 C57 28 57 50 53 62 L51 94 H49 L47 62 C43 50 43 28 50 28 Z'), 4.5, 5).lay(lambda c: c.drawCircle(50, 24, 8, P()), 4.5, 7).lay(lambda c: [c.drawCircle(50, y, 2.6, P()) for y in (66, 73, 80, 87)], 2.6, 2.400); return w.gem(45, 22, 3.6, RUBY).gem(55, 22, 3.6, RUBY)
MAKE = {k: globals()[k] for k in ORDER}
def gold(k): return MAKE[k]().done()
