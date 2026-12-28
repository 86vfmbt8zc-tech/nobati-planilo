"""مناظر الأغلفة: معالم كل بلد وأرضه بخطوط محفورة، ونقشة بلاطه. رسم من خزنة، لا شعار دولة فيه.
مقاس اللوحة مقاس البطاقة: 1200 في 757. الخريطة أسفل اليسار، والاسم أسفل اليمين"""
import random
from math import acos, atan2, cos, hypot, pi, sin

import cairocffi as cairo

W, H, A = 1200, 757, 2 * pi


class Plate:
    def __init__(s):
        s.s = cairo.ImageSurface(cairo.FORMAT_A8, W, H); s.c = c = cairo.Context(s.s)
        c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND)

    def path(s, p, close=False):
        for i, q in enumerate(p):
            if len(q) == 2: (s.c.line_to if i else s.c.move_to)(*q)
            else: s.c.curve_to(*q)
        if close: s.c.close_path()

    def ink(s, w=2.2, a=.95): s.c.set_source_rgba(0, 0, 0, a); s.c.set_line_width(w); s.c.stroke()
    def solid(s, tone=.16, w=2.2, a=.95):
        """جسم يغطي ما خلفه، بظل خفيف وحافة محفورة"""
        c = s.c; c.set_operator(cairo.OPERATOR_DEST_OUT); c.set_source_rgba(0, 0, 0, 1); c.fill_preserve(); c.set_operator(cairo.OPERATOR_OVER)
        c.set_source_rgba(0, 0, 0, tone); c.fill_preserve(); s.ink(w, a) if w else c.new_path()
    def dark(s, a=.62): s.c.set_source_rgba(0, 0, 0, a); s.c.fill()

    def rect(s, x, y, w, h): s.c.rectangle(x, y, w, h)
    def seg(s, x, y, u, v, w=1.6, a=.8): s.c.move_to(x, y); s.c.line_to(u, v); s.ink(w, a)

    def arch(s, x, y, w, h, shoe=0.0):
        """فتحة بقوس. x وسطها، y أسفلها. shoe: حدوة الفرس"""
        c = s.c; r = w / 2; k = r * (1 + shoe * .22); top = y - h + k
        c.move_to(x - r, y); c.line_to(x - r, top + k * shoe * .55); c.arc(x, top, k, pi - shoe * .55, A + shoe * .55); c.line_to(x + r, y); c.close_path()

    def hatch(s, x, y, w, h, step=7, a=.35, lw=1.2, slope=0.0):
        n = int(h / step)
        for i in range(1, n): s.seg(x, y + i * step, x + w, y + i * step + slope * w, lw, a)

    def merlons(s, x, y, w, n, h=11):
        d = w / n
        for i in range(n): s.path([(x + i * d + d * .12, y), (x + i * d + d * .12, y - h * .6), (x + i * d + d * .5, y - h), (x + i * d + d * .88, y - h * .6), (x + i * d + d * .88, y)], True); s.solid(.3, 1.5)

    def dome(s, x, y, r, tall=1.0, ribs=5):
        c = s.c; c.move_to(x - r, y); c.curve_to(x - r * 1.02, y - r * .9 * tall, x - r * .45, y - r * 1.12 * tall, x, y - r * 1.22 * tall); c.curve_to(x + r * .45, y - r * 1.12 * tall, x + r * 1.02, y - r * .9 * tall, x + r, y); c.close_path(); s.solid(.2)
        for i in range(1, ribs):
            t = (i / ribs * 2 - 1); c.move_to(x + r * t, y); c.curve_to(x + r * t * 1.02, y - r * .85 * tall, x + r * t * .45, y - r * 1.08 * tall, x, y - r * 1.2 * tall); s.ink(1.2, .5)
        s.seg(x, y - r * 1.22 * tall, x, y - r * 1.22 * tall - 20, 2); c.new_sub_path(); c.arc(x, y - r * 1.22 * tall - 9, 3.2, 0, A); s.dark(.9)

    # الأرض والماء والسماء
    def sun(s, x, y, r, n=40, reach=2.6):
        s.c.new_sub_path(); s.c.arc(x, y, r, 0, A); s.solid(.10, 2)
        for i in range(n): t = i * A / n; k = reach if i % 2 else reach * .74; s.seg(x + cos(t) * r * 1.22, y + sin(t) * r * 1.22, x + cos(t) * r * k, y + sin(t) * r * k, 1.3, .42)
    def sea(s, y, x0=0, x1=W, rows=8, a=.5):
        for i in range(rows):
            yy = y + i * (9 + i * 1.6); s.c.move_to(x0, yy); L = 38 + i * 7; x = x0 - (i * 23 % L); up = 3 + i * .8
            s.c.save(); s.c.rectangle(x0, yy - 30, x1 - x0, 60); s.c.clip(); s.c.new_path(); s.c.move_to(x, yy)
            while x < x1: s.c.curve_to(x + L * .3, yy - up, x + L * .6, yy - up, x + L * .72, yy); s.c.curve_to(x + L * .8, yy + up * .4, x + L * .9, yy + up * .4, x + L, yy); x += L
            s.ink(1.5, a * (1 - i / rows * .35)); s.c.restore()
    def ridge(s, pts, tone=.12, lines=7, gap=11, a=.34):
        """تل أو كثيب: حافته، وخطوط تنزل معه"""
        if pts[0][0] > 0: pts = [(pts[0][0] - 250, H + 14), (pts[0][0] - 90, pts[0][1] + (H - pts[0][1]) * .42)] + pts
        if pts[-1][0] < W: pts = pts + [(pts[-1][0] + 90, H + 14)]
        def run(d): return [(x, y + d) for x, y in pts]
        c = s.c; smooth(c, run(0)); c.line_to(pts[-1][0], H + 9); c.line_to(pts[0][0], H + 9); c.close_path(); s.solid(tone, 0); smooth(c, run(0)); s.ink(2)
        for i in range(1, lines): c.save(); smooth(c, run(i * gap * (1 + i * .10))); s.ink(1.2, a * (1 - i / lines * .6)); c.restore()

    def palm(s, x, y, h, lean=0.0):
        c = s.c; tx, ty = x + lean * h, y - h; w = h * .035 + 2
        c.move_to(x - w, y); c.curve_to(x - w * .6, y - h * .4, tx - w * .5 - lean * h * .4, ty + h * .3, tx - w * .45, ty); c.line_to(tx + w * .45, ty); c.curve_to(tx + w * .5 - lean * h * .4, ty + h * .3, x + w * .6, y - h * .4, x + w, y); c.close_path(); s.solid(.35, 1.6)
        for d, l in ((-2.75, .40), (-2.35, .47), (-1.95, .46), (-1.57, .40), (-1.18, .46), (-.80, .47), (-.40, .40), (-3.05, .30), (-.10, .30)):
            l *= h; ex, ey = tx + cos(d) * l, ty + sin(d) * l * .72 + l * .22; mx, my = tx + cos(d) * l * .5, ty + sin(d) * l * .72
            c.move_to(tx, ty); c.curve_to(mx, my - l * .10, mx + cos(d) * l * .2, my, ex, ey); c.curve_to(mx + cos(d) * l * .1, my + l * .13, mx, my + l * .06, tx, ty); s.solid(.42, 1.3)
    def cypress(s, x, y, h):
        c = s.c; w = h * .125; c.move_to(x, y - h); c.curve_to(x + w * .9, y - h * .6, x + w * 1.3, y - h * .2, x + w * .3, y - h * .04); c.line_to(x - w * .3, y - h * .04); c.curve_to(x - w * 1.3, y - h * .2, x - w * .9, y - h * .6, x, y - h); s.solid(.42, 1.7)
        for t in (-.45, 0, .45): c.move_to(x + w * t, y - h * .08); c.curve_to(x + w * t * 1.5, y - h * .3, x + w * t, y - h * .6, x + w * t * .2, y - h * .9); s.ink(1, .55)
        s.seg(x, y, x, y - h * .05, 3)
    def tree(s, x, y, r):
        """زيتونة: جذع ملتو وتاج من أوراق"""
        c = s.c; c.move_to(x - r * .14, y); c.curve_to(x - r * .02, y - r * .3, x - r * .16, y - r * .4, x - r * .1, y - r * .75); c.line_to(x + r * .1, y - r * .75); c.curve_to(x + r * .02, y - r * .4, x + r * .2, y - r * .3, x + r * .16, y); c.close_path(); s.solid(.4, 1.7)
        g = random.Random(int(x)); puffs = [(-.52, -.92, .36), (.50, -.95, .38), (0, -1.25, .46), (-.2, -.86, .36), (.24, -.84, .34)]
        for a, b, q in puffs: c.new_sub_path(); c.arc(x + a * r, y + b * r, q * r, 0, A); s.solid(.22, 1.4, .8)
        for a, b, q in puffs:
            for _ in range(int(9 * q / .4)):
                t, k = g.random() * A, g.random() ** .5 * q * r * .78; px, py, d = x + a * r + cos(t) * k, y + b * r + sin(t) * k, g.random() * pi
                l = r * .085; c.save(); c.translate(px, py); c.rotate(d); c.scale(1, .36); c.new_sub_path(); c.arc(0, 0, l, 0, A); c.restore(); s.dark(.55)
    def spray(s, pts, kind='olive', size=46, a=.9):
        """غصن يمتد على منحنى، بأوراقه وثماره"""
        c = s.c; P = curve(pts, 60); smooth(c, P); s.ink(3, a); n = max(6, int(length(P) / (size * .52)))
        for i in range(1, n + 1):
            q = i / n; j = min(len(P) - 2, int(q * (len(P) - 1))); (x, y), (u, v) = P[j], P[j + 1]; t = atan2(v - y, u - x); m = 1 if i % 2 else -1; l = size * (1 - q * .35)
            d = t + m * (.62 if kind == 'olive' else .50)
            c.save(); c.translate(x, y); c.rotate(d); w = l * (.15 if kind == 'olive' else .22); c.move_to(0, 0); c.curve_to(l * .3, -w, l * .7, -w, l, 0); c.curve_to(l * .7, w, l * .3, w, 0, 0); s.solid(.40, 1.5, a); s.seg(l * .1, 0, l * .86, 0, 1, .7); c.restore()
            if kind == 'olive' and i % 3 == 0:
                e = t - m * .9; c.save(); c.translate(x + cos(e) * l * .34, y + sin(e) * l * .34); c.rotate(e); c.scale(1, .72); c.new_sub_path(); c.arc(0, 0, l * .17, 0, A); c.restore(); s.solid(.7, 1.4, a)
    def road(s, x=560, y=560):
        """طريق إلى الأفق، لرخص السياقة وأوراق السيارات. يبدأ واسعًا أمامك ويضيق حتى التل"""
        c = s.c; d = H + 30 - y; mid = curve([(560, H + 30), (640, y + d * .62), (x + 92, y + d * .36), (x + 40, y + d * .17), (x - 16, y + d * .07), (x + 4, y)], 100)
        n = len(mid); wide = lambda k: 4 + 74 * ((mid[k][1] - y) / d) ** 1.15
        left = [(a - wide(k), b) for k, (a, b) in enumerate(mid)]; right = [(a + wide(k), b) for k, (a, b) in enumerate(mid)]
        s.path(left + right[::-1], True); s.solid(.30, 0); s.path(left); s.ink(2.3); s.path(right); s.ink(2.3)
        k = 4
        while k < n - 12:
            q = (mid[k][1] - y) / d; m = min(n - 1, k + 5); w = .8 + 6 * q; s.seg(*mid[k], *mid[m], w, .9); k += 10


def bez(p, t):
    if t <= .5: a, u = p[0:4], t * 2
    else: a, u = p[3:7], t * 2 - 1
    f = [(1 - u) ** 3, 3 * u * (1 - u) ** 2, 3 * u * u * (1 - u), u ** 3]; return sum(f[i] * a[i][0] for i in range(4)), sum(f[i] * a[i][1] for i in range(4))
def curve(p, n):
    o = []
    for i in range(len(p) - 1):
        a, b, c, d = p[max(0, i - 1)], p[i], p[i + 1], p[min(len(p) - 1, i + 2)]
        for k in range(n // (len(p) - 1)):
            t = k / (n // (len(p) - 1)); f = lambda j: .5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3); o.append((f(0), f(1)))
    return o + [p[-1]]
def smooth(c, p):
    for i, q in enumerate(curve(p, 14 * (len(p) - 1)) if len(p) < 40 else p): (c.line_to if i else c.move_to)(*q)
def length(p): return sum(hypot(a[0] - b[0], a[1] - b[1]) for a, b in zip(p, p[1:]))


# ———— المباني
def minaret(p, x, y, w, h):
    """صومعة مربعة من ثلاث طبقات، كصوامع القيروان القديمة"""
    a, b = h * .60, h * .20
    p.path([(x - w * .5, y), (x - w * .43, y - a), (x + w * .43, y - a), (x + w * .5, y)], True); p.solid(.16); p.hatch(x + w * .12, y - a, w * .32, a, 8, .28)
    for i, k in enumerate((.20, .42, .64)): p.arch(x - w * .04, y - a * k, w * (.17 - i * .02), a * .12, .5); p.dark(.7)
    p.arch(x - w * .02, y, w * .30, a * .13, 1); p.dark(.75); p.merlons(x - w * .46, y - a, w * .92, 7, w * .11)
    y2 = y - a; p.rect(x - w * .29, y2 - b, w * .58, b); p.solid(.18); p.hatch(x + w * .06, y2 - b, w * .22, b, 8, .28)
    for k in (-.15, .15): p.arch(x + w * k, y2 - b * .18, w * .17, b * .56, .8); p.dark(.6)
    p.merlons(x - w * .31, y2 - b, w * .62, 5, w * .09); y3 = y2 - b; q = h * .11
    p.rect(x - w * .17, y3 - q, w * .34, q); p.solid(.2); p.arch(x, y3, w * .16, q * .8, .8); p.dark(.65); p.dome(x, y3 - q, w * .17, 1.1, 5)
def villa(p, x, y, w, h):
    """بيت أبيض بباب مسمّر ومشربية وقبة، كبيوت سيدي بوسعيد"""
    p.rect(x, y - h, w, h); p.solid(.10); p.seg(x - 5, y - h, x + w + 5, y - h, 3.4); p.dome(x + w * .72, y - h, w * .16, .9, 4)
    d = w * .30; X = x + w * .30; p.arch(X, y, d * 1.28, h * .74, .9); p.solid(.10, 2); p.arch(X, y, d, h * .64, .9); p.solid(.46, 2); p.seg(X, y, X, y - h * .62, 1.8)
    for i in range(4):
        for m in (-.34, -.17, .17, .34): p.c.new_sub_path(); p.c.arc(X + d * m, y - h * (.09 + i * .12), 2.1, 0, A); p.dark(1)
    mx, my, mw, mh = x + w * .60, y - h * .74, w * .26, h * .36; p.rect(mx, my, mw, mh); p.solid(.30, 1.8)
    for i in range(1, 5): p.seg(mx + mw * i / 5, my, mx + mw * i / 5, my + mh, 1, .8); p.seg(mx, my + mh * i / 5, mx + mw, my + mh * i / 5, 1, .8)
    p.path([(mx - 5, my), (mx + mw / 2, my - 11), (mx + mw + 5, my)], True); p.solid(.4, 1.5); p.path([(mx - 3, my + mh), (mx + mw * .2, my + mh + 11), (mx + mw * .8, my + mh + 11), (mx + mw + 3, my + mh)], True); p.solid(.4, 1.5)
def column(p, x, y, h, w=20, broken=False):
    p.rect(x - w * .8, y - 7, w * 1.6, 7); p.solid(.3, 1.6); p.rect(x - w / 2, y - h, w, h - 7); p.solid(.12, 1.8)
    for k in (-.25, 0, .25): p.seg(x + w * k, y - h + 2, x + w * k, y - 9, 1, .55)
    if broken: p.path([(x - w / 2, y - h), (x - w * .2, y - h - 9), (x + w * .1, y - h - 2), (x + w / 2, y - h - 12), (x + w / 2, y - h)], True); p.solid(.12, 1.6); return
    p.path([(x - w * .5, y - h), (x - w * .85, y - h - 15), (x + w * .85, y - h - 15), (x + w * .5, y - h)], True); p.solid(.34, 1.7); p.rect(x - w * .95, y - h - 21, w * 1.9, 6); p.solid(.3, 1.6)
def colosseum(p, x, y, w, h):
    """المدرج: ثلاثة صفوف من الأقواس وجدار مكسور"""
    cx = x + w / 2; bow = h * .10; f = lambda t, k: (cx + (w / 2) * sin(t), y - h * k + bow * cos(t) * 1.0 - bow)
    top = [(-pi / 2, 1.0), (-1.2, 1.0), (-.7, 1.0), (-.15, 1.0), (.10, 1.0), (.16, .90), (.34, .86), (.42, .74), (.72, .72), (.95, .70), (1.25, .70), (pi / 2, .70)]
    P = [f(t, k) for t, k in top]; B = [f(t / 20 * pi - pi / 2, 0) for t in range(20, -1, -1)]; p.path(P + B, True); p.solid(.14, 2.3)
    lim = lambda t: next((a[1] + (b[1] - a[1]) * (t - a[0]) / max(b[0] - a[0], 1e-6) for a, b in zip(top, top[1:]) if a[0] <= t <= b[0]), .7)
    for k in (.03, .27, .34, .58, .65, .88): p.path([f(t / 24 * pi - pi / 2, k) for t in range(25) if lim(t / 24 * pi - pi / 2) >= k - .02]); p.ink(1.5, .8)
    n = 17
    for k0, ah, aw in ((.05, .20, .62), (.36, .19, .60), (.68, .11, .36)):
        for i in range(n):
            t = (i + .5) / n * pi - pi / 2
            if lim(t) < k0 + ah + .05: continue
            X, Y = f(t, k0); q = w / n * .5 * pi * .5 * cos(t) * aw
            if q > 2: p.arch(X, Y, q * 1.25, h * ah); p.dark(.66)
def pisa(p, x, y, w, h):
    c = p.c; c.save(); c.translate(x, y); c.rotate(.085); n = 7; d = h * .80 / n
    p.rect(-w / 2, -h * .13, w, h * .13); p.solid(.16)
    for i in range(5): p.arch(-w * .4 + i * w * .2, -2, w * .13, h * .105); p.dark(.5)
    for r in range(n):
        yy = -h * .13 - r * d * .94; p.rect(-w * .47, yy - d * .94, w * .94, d * .94); p.solid(.14, 1.6); p.seg(-w * .53, yy, w * .53, yy, 2.6)
        for i in range(7): p.arch(-w * .39 + i * w * .13, yy - 2, w * .085, d * .72); p.dark(.58)
    yy = -h * .13 - n * d * .94; p.seg(-w * .53, yy, w * .53, yy, 2.6); p.rect(-w * .33, yy - h * .10, w * .66, h * .10); p.solid(.18)
    for i in range(3): p.arch(-w * .2 + i * w * .2, yy, w * .12, h * .075); p.dark(.55)
    c.restore()
def maqam(p, x, y, h):
    """ثلاث سعفات من حجر تلتقي في الأعلى، كمقام في أعالي العاصمة"""
    c = p.c
    for m, tone in ((0, .12), (-1, .20), (1, .28)):
        b = m * h * .30
        if m == 0: c.move_to(x - h * .06, y); c.curve_to(x - h * .02, y - h * .4, x - h * .02, y - h * .7, x - h * .035, y - h); c.line_to(x + h * .035, y - h); c.curve_to(x + h * .02, y - h * .7, x + h * .02, y - h * .4, x + h * .06, y)
        else: c.move_to(x + b - m * h * .02, y); c.curve_to(x + b * .30, y - h * .20, x + m * h * .045, y - h * .55, x + m * h * .012, y - h * 1.0); c.line_to(x + m * h * .070, y - h * 1.0); c.curve_to(x + m * h * .115, y - h * .55, x + b * .72, y - h * .22, x + b + m * h * .12, y)
        c.close_path(); p.solid(tone)
        if m:
            for k in (.3, .55, .8): c.move_to(x + b - m * h * .02 + m * h * .14 * k, y); c.curve_to(x + b * (.30 + .42 * k), y - h * .21, x + m * h * (.045 + .07 * k), y - h * .55, x + m * h * (.012 + .058 * k), y - h * .98); p.ink(1.1, .5)
    p.rect(x - h * .085, y - h * .60, h * .17, h * .05); p.solid(.4, 1.8); p.rect(x - h * .065, y - h * .66, h * .13, h * .06); p.solid(.3, 1.6); p.dome(x, y - h * .66, h * .05, .8, 4)
def casbah(p, x, y, l):
    """بيوت القصبة فوق بعضها، بأقواسها وسطوحها"""
    for a, b, w, h, k in l:
        X, Y = x + a, y - b; p.rect(X, Y - h, w, h); p.solid(.12, 1.9); p.seg(X - 3, Y - h, X + w + 3, Y - h, 2.8); p.hatch(X + w * .74, Y - h, w * .26, h, 8, .30)
        if k == 'dome': p.dome(X + w / 2, Y - h, w * .30, .9, 4)
        if k == 'mer': p.merlons(X, Y - h, w, max(4, int(w / 14)), 9)
        n = max(1, int(w / 34))
        for i in range(n): p.arch(X + w * (i + .5) / n * .74 + w * .02, Y - h * .28, 13, 24, .8); p.dark(.66)
def ship(p, x, y, k):
    """شراع لاتيني، كقوارب قرقنة"""
    c = p.c; c.move_to(x - 46 * k, y - 8 * k); c.curve_to(x - 26 * k, y + 14 * k, x + 28 * k, y + 14 * k, x + 50 * k, y - 14 * k); c.curve_to(x + 20 * k, y - 4 * k, x - 20 * k, y - 4 * k, x - 46 * k, y - 8 * k); p.solid(.45, 1.8)
    p.seg(x, y - 5 * k, x, y - 74 * k, 2.4); c.move_to(x - 40 * k, y - 22 * k); c.curve_to(x - 10 * k, y - 60 * k, x + 14 * k, y - 84 * k, x + 34 * k, y - 104 * k); c.curve_to(x + 40 * k, y - 70 * k, x + 38 * k, y - 40 * k, x + 30 * k, y - 18 * k); c.curve_to(x + 4 * k, y - 26 * k, x - 20 * k, y - 26 * k, x - 40 * k, y - 22 * k); p.solid(.16, 1.8)
def temple(p, x, y, w, h, n=6):
    for i in range(3): p.rect(x - 12 + i * 5, y - 7 * (i + 1), w + 24 - i * 10, 7); p.solid(.24, 1.6)
    b = y - 21; p.rect(x, b - h * .62, w, h * .62); p.solid(.06, 0)
    for i in range(n): column(p, x + w * (i + .5) / n, b, h * .50, w / n * .34)
    t = b - h * .50 - 21; p.rect(x - 5, t - h * .09, w + 10, h * .09); p.solid(.22); p.path([(x - 12, t - h * .09), (x + w / 2, t - h * .33), (x + w + 12, t - h * .09)], True); p.solid(.18, 2.3); p.path([(x + 22, t - h * .115), (x + w / 2, t - h * .28), (x + w - 22, t - h * .115)], True); p.ink(1.4, .7)
def arcade(p, x, y, w, h, n):
    p.rect(x, y - h, w, h); p.solid(.12); p.merlons(x, y - h, w, n * 3, 12); p.seg(x, y - h * .86, x + w, y - h * .86, 1.6); d = w / n
    for i in range(n): X = x + d * (i + .5); p.arch(X, y, d * .74, h * .78, 1); p.solid(.05, 1.8); p.arch(X, y, d * .56, h * .68, 1); p.dark(.52)
    for i in range(n * 3): X = x + d / 3 * (i + .5); p.path([(X - 5, y - h * .925), (X, y - h * .965), (X + 5, y - h * .925), (X, y - h * .885)], True); p.dark(.7)
def mosque(p, x, y, w):
    for m in (-1, 1):
        X = x + m * w * .60; p.rect(X - 7, y - w * .92, 14, w * .92); p.solid(.18, 1.8); p.path([(X - 7, y - w * .92), (X, y - w * 1.14), (X + 7, y - w * .92)], True); p.solid(.5, 1.6)
        for k in (.42, .68): p.rect(X - 11, y - w * k, 22, 6); p.solid(.4, 1.4)
    p.rect(x - w * .46, y - w * .30, w * .92, w * .30); p.solid(.12); p.dome(x - w * .34, y - w * .30, w * .12, .9, 4); p.dome(x + w * .34, y - w * .30, w * .12, .9, 4); p.rect(x - w * .27, y - w * .42, w * .54, w * .12); p.solid(.16); p.dome(x, y - w * .42, w * .26, .92, 7)
    for i in range(7): p.arch(x - w * .39 + i * w * .13, y, w * .075, w * .18, .3); p.dark(.6)


# ———— المناظر
def tunis(p, car):
    p.sea(604, 560, W, 9); ship(p, 1010, 618, .62)
    p.ridge([(330, 640), (470, 610), (600, 616), (760, 640), (900, 676), (1080, 720), (1200, 752)], .10, 7)
    column(p, 838, 668, 92, 17); column(p, 880, 676, 58, 17, True)
    villa(p, 636, 668, 168, 118) if not car else None
    minaret(p, 556, 668 if car else 690, 122, 392)
    if car: p.road(700, 640); p.tree(462, 700, 62); p.tree(838, 740, 50)
    else: p.tree(842, 742, 58)
    p.spray([(26, 560), (70, 660), (170, 726), (330, 738), (470, 712)], 'olive', 60)
def roma(p, car):
    p.ridge([(0, 610), (150, 560), (330, 590), (520, 574), (740, 604), (960, 560), (1200, 610)], .07, 6)
    for x, h in ((1010, 96), (1046, 118), (1084, 90)): p.cypress(x, 612 + (1084 - x) * .05, h)
    if car:
        p.ridge([(380, 700), (560, 640), (760, 636), (980, 676), (1200, 742)], .10, 7); p.road(700, 632)
        for x, y, h in ((520, 668, 150), (478, 690, 176), (566, 652, 122), (812, 672, 130), (856, 688, 156), (905, 706, 176)): p.cypress(x, y, h)
        p.rect(618, 588, 66, 46); p.solid(.14); p.path([(610, 588), (651, 566), (692, 588)], True); p.solid(.4); p.rect(684, 560, 24, 74); p.solid(.16); p.path([(680, 560), (696, 542), (712, 560)], True); p.solid(.4)
    else:
        p.ridge([(330, 712), (560, 690), (800, 694), (1200, 736)], .10, 5); pisa(p, 548, 704, 78, 330); colosseum(p, 630, 716, 330, 176); p.cypress(1000, 726, 130)
    p.spray([(26, 556), (72, 660), (176, 728), (340, 738), (480, 716)], 'laurel', 54)
def djazair(p, car):
    p.ridge([(300, 600), (470, 560), (650, 590), (860, 566), (1200, 640)], .07, 6)
    if not car: casbah(p, 690, 690, [(30, 60, 50, 70, ''), (58, 78, 74, 76, 'dome'), (128, 52, 78, 74, 'mer'), (200, 40, 70, 60, ''), (10, 0, 60, 78, ''), (54, 0, 86, 92, 'mer'), (136, -8, 72, 78, ''), (204, -14, 82, 66, 'dome')])
    maqam(p, 600 if not car else 566, 690 if not car else 636, 372)
    p.ridge([(250, 744), (420, 690), (560, 694), (740, 712), (930, 700), (1200, 752)], .12, 6)
    if car: p.road(720, 676)
    for x, y, h, l in ((906, 716, 150, .05), (954, 730, 112, -.05), (500, 742, 120, -.08)): p.palm(x, y, h, l)
    p.spray([(24, 566), (66, 664), (160, 726), (280, 740), (380, 734)], 'olive', 54)
def firenze(p, car):
    """قبة وبرج جرس وبيوت على النهر، لبطاقات الإقامة"""
    p.ridge([(0, 600), (180, 548), (380, 580), (620, 540), (900, 580), (1200, 556)], .07, 6)
    for a, b, w, h in ((500, 0, 74, 96), (566, 0, 60, 122), (846, 0, 66, 104), (906, 0, 78, 82), (980, 0, 60, 100), (1036, 0, 80, 74)):
        p.rect(a, 664 - h, w, h); p.solid(.12, 1.8); p.path([(a - 5, 664 - h), (a + w / 2, 664 - h - 24), (a + w + 5, 664 - h)], True); p.solid(.36, 1.7)
        for i in range(2):
            for k in range(int(h / 34)): p.rect(a + w * (.22 + i * .36), 664 - h + 12 + k * 30, 11, 17); p.dark(.6)
    p.rect(636, 664 - 262, 50, 262); p.solid(.14); p.seg(630, 402, 692, 402, 3); p.rect(640, 392, 42, 10); p.solid(.3, 1.6)
    for k in range(4):
        p.seg(636, 460 + k * 52, 686, 460 + k * 52, 1.8)
        for i in (0, 1): p.arch(651 + i * 20, 452 + k * 52, 12, 34, .2); p.dark(.62)
    p.rect(690, 664 - 104, 158, 104); p.solid(.13); p.hatch(806, 560, 42, 104, 8, .3)
    for i in range(4): p.arch(712 + i * 38, 650, 18, 56, .2); p.dark(.55)
    p.rect(712, 512, 114, 50); p.solid(.16)
    for i in range(4): p.c.new_sub_path(); p.c.arc(728 + i * 27, 538, 7.5, 0, A); p.dark(.6)
    p.dome(769, 512, 60, 1.16, 7); p.rect(761, 408, 16, 26); p.solid(.3, 1.7); p.path([(757, 408), (769, 386), (781, 408)], True); p.solid(.5, 1.5)
    p.sea(684, 330, W, 6, .55); p.path([(470, 700), (470, 664), (1200, 664), (1200, 676)]); p.ink(2.4)
    for i in range(3): p.arch(560 + i * 112, 704, 92, 34); p.ink(2, .8)
    p.ridge([(300, 748), (560, 728), (900, 736), (1200, 756)], .12, 3)
    for x, y, h in ((476, 720, 150), (444, 732, 112), (1010, 738, 100)): p.cypress(x, y, h)
    p.spray([(26, 556), (72, 660), (176, 728), (340, 738), (470, 722)], 'laurel', 54)
def dunes(p, car):
    p.ridge([(0, 640), (200, 580), (420, 612), (640, 548), (860, 600), (1200, 560)], .07, 8); p.ridge([(300, 700), (520, 628), (720, 664), (960, 616), (1200, 672)], .10, 8); arcade(p, 640, 672, 190, 96, 4) if not car else None
    p.ridge([(0, 700), (260, 690), (520, 716), (800, 684), (1200, 740)], .12, 6)
    if car: p.road(620, 648)
    for x, y, h, l in ((560, 712, 230, -.05), (500, 722, 170, .07), (610, 716, 140, .10), (960, 712, 120, .05)): p.palm(x, y, h, l)
def pyramids(p, car):
    for x, y, w, h in ((900, 676, 250, 160), (690, 690, 330, 232), (520, 700, 210, 132)):
        p.path([(x - w / 2, y), (x, y - h), (x + w / 2, y)], True); p.solid(.10); p.path([(x + w * .10, y), (x, y - h), (x + w / 2, y)], True); p.solid(.28, 1.8)
        for i in range(1, int(h / 13)): k = i * 13 / h; p.seg(x - w / 2 * k, y - h + h * k, x + w / 2 * k, y - h + h * k, 1, .34)
    p.ridge([(0, 716), (300, 690), (560, 706), (860, 692), (1200, 740)], .12, 6)
    if car: p.road(620, 700)
    for x, y, h, l in ((470, 722, 170, -.05), (430, 734, 128, .07), (1010, 726, 120, .05)): p.palm(x, y, h, l)
def riad(p, car):
    p.ridge([(0, 600), (220, 540), (430, 566), (640, 520), (900, 580), (1200, 548)], .07, 7); minaret(p, 548, 700, 118, 380); arcade(p, 620, 704, 330, 138, 5) if not car else None
    p.ridge([(300, 720), (560, 700), (860, 706), (1200, 742)], .12, 5)
    if car: p.road(690, 700)
    p.palm(470, 730, 180, -.06); p.palm(1000, 726, 120, .05)
def alps(p, car):
    for pts in ([(420, 700), (560, 430), (610, 480), (700, 340), (800, 500), (850, 450), (1000, 690)], [(300, 720), (430, 540), (500, 600), (580, 500), (690, 660), (760, 720)], [(740, 720), (900, 540), (960, 590), (1040, 500), (1200, 680), (1200, 757)]):
        p.path(pts + [(pts[-1][0], H), (pts[0][0], H)], True); p.solid(.10, 2.3)
        for i in range(1, len(pts) - 1):
            x, y = pts[i]
            if y < pts[i - 1][1] and y < pts[i + 1][1]:
                p.path([(x, y), (x - 26, y + 44), (x - 10, y + 36), (x + 2, y + 54), (x + 14, y + 34), (x + 30, y + 46)], True); p.solid(.5, 1.5)
                for k in range(1, 9): p.seg(x + k * 7, y + 50 + k * 13, x + k * 11 + 16, y + 74 + k * 14, 1.1, .4)
    p.ridge([(0, 700), (300, 670), (600, 690), (900, 664), (1200, 720)], .12, 6)
    if car: p.road(640, 676)
    for x, y, h in ((500, 706, 92), (470, 716, 74), (532, 704, 66), (840, 694, 84), (872, 700, 62), (985, 706, 76)): p.cypress(x, y, h)
def forum(p, car):
    p.ridge([(0, 610), (220, 566), (480, 596), (760, 560), (1200, 616)], .07, 6)
    if car: p.ridge([(340, 704), (560, 648), (800, 640), (1200, 716)], .10, 6); p.road(700, 640); [p.cypress(x, y, h) for x, y, h in ((500, 676, 130), (548, 662, 100), (850, 664, 110), (896, 676, 140))]
    else: p.ridge([(300, 716), (560, 700), (860, 700), (1200, 740)], .10, 5); temple(p, 560, 706, 330, 236); p.cypress(500, 716, 150); p.cypress(462, 726, 110); p.cypress(960, 722, 124)
def fields(p, car):
    p.ridge([(0, 610), (240, 560), (520, 600), (800, 556), (1200, 610)], .07, 6); p.ridge([(300, 700), (560, 624), (840, 650), (1200, 640)], .10, 9, 12)
    if car: p.road(660, 640)
    else: p.rect(690, 570, 90, 62); p.solid(.14); p.path([(680, 570), (735, 534), (790, 570)], True); p.solid(.4); p.rect(780, 528, 28, 104); p.solid(.16); p.path([(775, 528), (794, 494), (813, 528)], True); p.solid(.42)
    p.ridge([(0, 726), (300, 706), (620, 722), (900, 700), (1200, 742)], .12, 5)
    for x, y, r in ((560, 712, 52), (628, 722, 40), (930, 700, 46), (500, 726, 44)): p.tree(x, y, r)
def coast(p, car):
    p.sea(566, 420, W, 12); ship(p, 640, 616, .9); ship(p, 930, 596, .5); p.ridge([(1200, 590), (1130, 566), (1060, 590), (1000, 640)][::-1], .1, 5); p.ridge([(0, 700), (260, 680), (480, 712), (700, 742), (900, 757)], .12, 5)
    if car: p.road(640, 690)
    p.palm(500, 722, 190, .07); p.palm(450, 728, 140, -.06)
def domes(p, car):
    p.sea(660, 420, W, 6); p.ridge([(300, 690), (520, 640), (760, 628), (1000, 660), (1200, 690)], .10, 5); mosque(p, 690, 656, 230) if not car else p.road(690, 640)
    p.ridge([(300, 744), (560, 716), (900, 722), (1200, 750)], .12, 4); [p.cypress(x, y, h) for x, y, h in ((490, 722, 140), (456, 732, 104), (930, 726, 110))]


SCENES = dict(tunis=tunis, roma=roma, firenze=firenze, djazair=djazair, dunes=dunes, pyramids=pyramids, riad=riad, alps=alps, forum=forum, fields=fields, coast=coast, domes=domes)


# ———— نقشة الخلفية
def tile(kind):
    p = Plate(); c = p.c
    if kind == 'zellij':                                    # نجمة مثمنة وصليب، كبلاط القيروان
        d = 118
        for i in range(-1, 12):
            for j in range(-1, 8):
                x, y = i * d, j * d
                pts = [((d * .5 if k % 2 == 0 else d * .383) * cos(k * pi / 8), (d * .5 if k % 2 == 0 else d * .383) * sin(k * pi / 8)) for k in range(16)]
                p.path([(x + a, y + b) for a, b in pts], True); p.ink(2, .9); p.path([(x + a * .62, y + b * .62) for a, b in pts], True); p.ink(1.3, .7)
                for k in range(8): t = k * pi / 4; c.move_to(x, y); c.curve_to(x + cos(t - .3) * d * .12, y + sin(t - .3) * d * .12, x + cos(t - .2) * d * .2, y + sin(t - .2) * d * .2, x + cos(t) * d * .28, y + sin(t) * d * .28); c.curve_to(x + cos(t + .2) * d * .2, y + sin(t + .2) * d * .2, x + cos(t + .3) * d * .12, y + sin(t + .3) * d * .12, x, y); p.ink(1.2, .7)
                X, Y = x + d / 2, y + d / 2; c.new_sub_path(); c.arc(X, Y, d * .075, 0, A); p.ink(1.3, .7)
    elif kind == 'marble':                                  # أقواس متقاطعة من مركز واحد، كأرض الساحات
        cx, cy, n = 846, 340, 24
        for k in range(1, 8):
            R = 62 * 1.42 ** k
            for i in range(n): t = i * A / n; c.new_sub_path(); c.arc(cx + R * .5 * cos(t), cy + R * .5 * sin(t), R * .5, 0, A) if k in (3, 5, 7) else c.new_path(); p.ink(1.4, .62)
            c.new_sub_path(); c.arc(cx, cy, R, 0, A); p.ink(1.8, .8)
    elif kind == 'girih':                                   # خيط سداسي متشابك
        d = 92; h = d * 3 ** .5
        for i in range(-1, 16):
            for j in range(-1, 7):
                for q in (0, 1):
                    x, y = i * d + q * d / 2, j * h + q * h / 2
                    for r, w in ((.577, 2), (.30, 1.3)): p.path([(x + d * r * cos(k * pi / 3 + pi / 6), y + d * r * sin(k * pi / 3 + pi / 6)) for k in range(6)], True); p.ink(w, .8)
                    for k in range(6): t = k * pi / 3; p.seg(x + d * .26 * cos(t), y + d * .26 * sin(t), x + d * .5 * cos(t), y + d * .5 * sin(t), 1.4, .7)
    elif kind == 'scale':                                   # قشور متراكبة
        d = 84
        for j in range(-1, 20):
            for i in range(-1, 16):
                x, y = i * d + (j % 2) * d / 2, j * d * .5
                for r in (1, .72, .44): c.new_sub_path(); c.arc(x, y, d * .5 * r, 0, pi); p.ink(1.8 if r == 1 else 1.1, .8 if r == 1 else .55)
    elif kind == 'weave':                                   # خطوط مائلة مضفورة
        d = 74
        for i in range(-12, 28):
            for m in (0, 9, 18): p.seg(i * d + m, 0, i * d + m + H, H, 1.4, .7); p.seg(i * d + m, 0, i * d + m - H, H, 1.4, .7)
    elif kind == 'rays':
        for i in range(120): t = i * A / 120; p.seg(846 + cos(t) * 170, 340 + sin(t) * 170, 846 + cos(t) * 1300, 340 + sin(t) * 1300, 1.7, .7)
        for r in range(9): c.new_sub_path(); c.arc(846, 340, 200 + r * r * 13, 0, A); p.ink(1.2, .5)
    return p


def scene(name, car=False): p = Plate(); SCENES[name](p, car); return p
