"""أيقونة ميقات: الشعار نفسه مرسومًا للحجم الصغير. ساعة تملأ الوسط، وغار وتاج أسمك. python3 -B icon.py مجلد_المشروع"""
import os
import sys
sys.dont_write_bytecode = True
from math import atan2

import numpy as np
from PIL import Image, ImageFilter

import antique as a
import crest as c
from antique import R, leaf, lerp, offset, on, spline

BOLD = 1.6


class Heavy:
    """قلم خطوطه أسمك"""
    def __init__(s, pen, k): s.__dict__.update(pen=pen, k=k)
    def __getattr__(s, n): return getattr(s.pen, n)
    def set_line_width(s, w): s.pen.set_line_width(w * s.k)


def laurel(p, m):
    """باقات كبيرة تصعد من خلف الراية إلى التاج"""
    p.c.save(); p.c.scale(m, 1); S = spline([(.34, .80), (.585, .66), (.725, .44), (.790, .18), (.788, -.08), (.730, -.30), (.640, -.46)], 20); J = lambda s: (R.random() - .5) * s
    def at(t): q, b = on(S, t - .01), on(S, t + .01); x, y = on(S, t); return x, y, atan2(b[1] - q[1], b[0] - q[0])
    for i, t in enumerate((.80, .61, .42, .23)):
        x, y, d = at(t); k = 1.10 - .20 * t; e = min(1, t + .24); L, Q = offset([on(S, lerp(t, e, v / 20)) for v in range(21)], lambda v: .0150 * (1 - .35 * v)); p.shape(L + Q[::-1], .35, .0050)
        if i == 0: u, v, z = at(1); leaf(p, u, v, z - .42, .175, .048, .30, -1); leaf(p, u, v, z + .46, .175, .048, .30, 1)
        leaf(p, x, y, d + .56 + J(.1), .245 * k, .062 * k, .40, 1); leaf(p, x, y, d - .56 + J(.1), .205 * k, .058 * k, .40, -1); leaf(p, x, y, d + J(.1), .280 * k, .056 * k, .12, 1 if i % 2 else -1)
    p.c.restore()


def ornament(p):
    R.seed(5); p.u = 1.35; p.c.scale(.945, .945); laurel(p, 1); laurel(p, -1); k = p.c; k.save(); k.translate(0, -.190); k.scale(.80, .80); a.crown(p); k.restore(); k.save(); k.translate(0, -.050); k.scale(1.32, 1.32); a.scroll(p); k.restore()
def middle(p):
    R.seed(11); p.c = Heavy(p.c, BOLD); p.u = 1.6; p.c.scale(.945, .945); p.c.translate(0, -.030); p.c.scale(.560, .560)
    for m in (-1, 1): p.c.save(); p.c.translate(m * .030, -.060); p.c.scale(m, 1); a.wing(p); p.c.restore()
    p.c.translate(0, .040); c.face(p); c.hand(p, (10 / 12 + 9 / 720) * a.A, False); c.hand(p, 9 / 60 * a.A, True); c.boss(p)


def make(n=a.N):
    a.MARK, a.ornament, a.bird = '', ornament, middle; g, al = a.ink(n); g = c.gold(g); b = c.cloth(n); b = b * (1 - .22 * a.soft(al, 7 * n / 2048)[..., None]); im = b * (1 - al[..., None]) + g * al[..., None]
    return Image.fromarray(np.clip(im, 0, 255).astype(np.uint8), 'RGB').filter(ImageFilter.GaussianBlur(.7 * n / 2048)), g, al


if __name__ == '__main__':
    root = sys.argv[1]; im, g, al = make(); os.makedirs(root + '/AppIcon.icon/Assets', exist_ok=True); os.makedirs(root + '/App/Assets.xcassets/AppIcon.appiconset', exist_ok=True)
    layer = np.dstack([np.clip(g, 0, 255), np.clip(al, 0, 1)[..., None] * 255]).astype(np.uint8); layer[layer[..., 3] < 4] = 0
    Image.fromarray(layer, 'RGBA').resize((1024, 1024), Image.LANCZOS).save(root + '/AppIcon.icon/Assets/crest.png', optimize=True)
    Image.fromarray(c.cloth().astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(root + '/AppIcon.icon/Assets/cloth.png', optimize=True); im.resize((1024, 1024), Image.LANCZOS).save(root + '/App/Assets.xcassets/AppIcon.appiconset/icon.png', optimize=True)
    c.asset(im, 'IconGold', 360, root + '/App/Assets.xcassets')
