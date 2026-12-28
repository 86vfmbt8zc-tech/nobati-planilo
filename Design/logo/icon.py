"""أيقونة خزنة: نفس الشعار مرسومًا للحجم الصغير. نسر أطول وأكبر، وريش أقل وأوضح، وراية أكبر. الشعار الكامل في antique.py"""
import sys
import antique as q
import numpy as np
from antique import *

FEW, BOLD = .60, 1.75                       # نسبة ما يبقى من الريش، وسماكة الخطوط


class Heavy:
    """قلم خطوطه أسمك"""
    def __init__(s, c, k): s.__dict__.update(c=c, k=k)
    def __getattr__(s, n): return getattr(s.c, n)
    def set_line_width(s, w): s.c.set_line_width(w * s.k)


_tier, _scales = q.tier, q.scales
def tier(p, top, tips, n, ext, bend, light, core, **k): k['lw'] = .0066; _tier(p, top, tips, max(4, round(n * FEW)), ext * 1.25, bend, light, core, **k)
def scales(p, rows, clip): _scales(p, [(y, w, s * 1.55, v) for y, w, s, v in rows[::2]], clip)


def laurel(p, m):
    """خمس باقات كبيرة، تصعد من خلف الراية إلى مستوى رأس النسر"""
    p.c.save(); p.c.scale(m, 1); S = spline([(.40, .74), (.585, .60), (.705, .41), (.765, .18), (.768, -.06), (.715, -.28), (.625, -.45)], 20); J = lambda s: (R.random() - .5) * s
    def at(t): a, b = on(S, t - .01), on(S, t + .01); x, y = on(S, t); return x, y, atan2(b[1] - a[1], b[0] - a[0])
    for i, t in enumerate((.80, .60, .40, .20)):
        x, y, d = at(t); k = 1.12 - .22 * t; e = min(1, t + .24); L, Q = offset([on(S, lerp(t, e, v / 20)) for v in range(21)], lambda v: .0150 * (1 - .35 * v)); p.shape(L + Q[::-1], .35, .0050)
        if i == 0: u, v, a = at(1); leaf(p, u, v, a - .42, .175, .048, .30, -1); leaf(p, u, v, a + .46, .175, .048, .30, 1); 
        leaf(p, x, y, d + .56 + J(.1), .250 * k, .064 * k, .40, 1); leaf(p, x, y, d - .56 + J(.1), .225 * k, .060 * k, .40, -1); leaf(p, x, y, d + J(.1), .285 * k, .058 * k, .12, 1 if i % 2 else -1)
    p.c.restore()


def ornament(p):
    q.R.seed(5); p.u = 1.35; p.c.scale(.945, .955); laurel(p, 1); laurel(p, -1); c = p.c; c.save(); c.translate(0, -.168); c.scale(.82, .82); q.crown(p); c.restore(); c.save(); c.translate(0, -.128); c.scale(1.42, 1.42); q.scroll(p); c.restore()
def bird(p):
    q.R.seed(11); p.c = Heavy(p.c, BOLD); p.u = 1.7; p.c.scale(.945, .955); p.c.translate(0, -.068); p.c.scale(.535, .553); q.eagle(p)


q.tier, q.scales, q.ornament, q.bird = tier, scales, ornament, bird
q.MARK, q.TEETH = '', ((300, 1108), (348, 1130))
_write = q.write
q.write = lambda p, W, at, cut=True, v=1.0, fat=0: _write(p, W, at, cut, v, fat + .0025)


if __name__ == '__main__': q.make()[0].save(sys.argv[1] if len(sys.argv) > 1 else 'icon.png')
