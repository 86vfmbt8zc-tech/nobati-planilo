"""شعار خزنة بأسلوب ختم ذهبي قديم على قماش أحمر: لونان لا غير، بنّي مذهّب وضربات صفراء فوقه، وحافة رفيعة باهتة.
كل شكل مرسوم هنا بنقاط من عندنا. النسر واقف على مفتاح، وعلى صدره نجمة فيها ثقب القفل"""
import random
import sys
from math import atan2, cos, hypot, pi, sin

import cairocffi as C
import numpy as np
import uharfbuzz as hb
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageFilter

A, N = 2 * pi, 2048
TEETH = ((300, 1146), (346, 1172))
TALL = .152                                                 # ارتفاع اسم الراية
NAME, MARK = 'ألـــفـــا', 'خـزنـة'      # الراية، ثم حزام التاج
R = random.Random(3)


def lerp(a, b, t): return a + (b - a) * t
def spline(p, n=14, close=False):
    o = []; m = len(p); g = (lambda i: p[i % m]) if close else (lambda i: p[max(0, min(m - 1, i))])
    for i in range(m if close else m - 1):
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for k in range(n): t = k / n; o.append(tuple(.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in (0, 1)))
    return o if close else o + [p[-1]]
def on(p, t):
    """نقطة على خط منحن"""
    q = max(0, min(1, t)) * (len(p) - 1); i = min(len(p) - 2, int(q)); return tuple(lerp(p[i][j], p[i + 1][j], q - i) for j in (0, 1))
def offset(p, w):
    L, Q = [], []; n = len(p)
    for i, (x, y) in enumerate(p):
        a, b = p[max(0, i - 1)], p[min(n - 1, i + 1)]; dx, dy = b[0] - a[0], b[1] - a[1]; k = hypot(dx, dy) or 1; z = w(i / (n - 1)); L.append((x - dy / k * z, y + dx / k * z)); Q.append((x + dy / k * z, y - dx / k * z))
    return L, Q


class Print:
    """ثلاث طبقات في صورة واحدة: الأحمر ضربات الضوء، والأخضر الخطوط الداكنة، والأزرق الحافة الباهتة"""
    def __init__(s, n=N): s.n = n; s.s = C.ImageSurface(C.FORMAT_ARGB32, n, n); s.c = c = C.Context(s.s); c.scale(n / 2, n / 2); c.translate(1, 1); c.set_line_join(C.LINE_JOIN_ROUND); c.set_line_cap(C.LINE_CAP_ROUND); s.u = 1.0
    def path(s, p, close=True): [(s.c.line_to if i else s.c.move_to)(*q) for i, q in enumerate(p)]; s.c.close_path() if close else None
    def shape(s, p, h=0.0, rim=.0065, line=0.0):
        """قطعة جديدة فوق ما قبلها. rim: خيط باهت حول حافتها"""
        c = s.c; s.path(p); c.set_source_rgb(h, 0, 0); c.fill()
        if rim: s.hold(p); s.path(p); c.set_source_rgb(h * .5, 0, 1); c.set_line_width(rim * s.u * 2); c.stroke(); c.restore()
        if line: s.path(p); c.set_source_rgb(0, 1, 0); c.set_line_width(line * s.u); c.stroke()
    def hold(s, p): s.c.save(); s.path(p); s.c.clip()
    def brush(s, p, w0, w1, h=1.0, a=1.0, peak=.45):
        """ضربة فرشاة: رفيعة، ثم تعرض، ثم تنتهي مدببة"""
        n = len(p); L, Q = offset(p, lambda t: lerp(w0, w1, max(0, sin(pi * (t / (2 * peak) if t < peak else .5 + (t - peak) / (2 * (1 - peak))))) ** .8) * (1 + .22 * sin(t * 17 + w1 * 900))); s.path(L + Q[::-1]); s.c.set_source_rgba(h, 0, 0, a); s.c.fill()
    def line(s, p, w=.0040, a=.95, close=False):
        L, Q = offset(p, lambda t: w * s.u * (.35 + .65 * max(0, sin(pi * t)) ** .5) / 2); s.path(L + Q[::-1]); s.c.set_source_rgba(0, 1, 0, a); s.c.fill()
    def gap(s, p): c = s.c; c.set_operator(C.OPERATOR_DEST_OUT); s.path(p); c.set_source_rgba(0, 0, 0, 1); c.fill(); c.set_operator(C.OPERATOR_OVER)
def ring(x, y, r, n=26): return [(x + r * cos(i * A / n), y + r * sin(i * A / n)) for i in range(n)]
def star(x, y, r, *_): return ring(x, y, r * .90, 16)        # كانت نجمة، ولم تعجب صاحبها: دائرة مكانها في كل موضع


# ———— الكتابة: حروف حقيقية مشكّلة، تُلفّ على انحناء ما كُتبت عليه
import os
FONT = os.environ.get('CREST_FONT', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'fonts', 'amiri-arabic-700-normal.ttf'))
def words(text, high, gap=0.0):
    """حدود الحروف حول الصفر، وارتفاعها high. gap: فسحة زائدة بين الكلمات"""
    face = hb.Face(hb.Blob.from_file_path(FONT)); f = hb.Font(face); t = TTFont(FONT); gs = t.getGlyphSet(); order = t.getGlyphOrder(); out, x = [], 0
    for w in reversed(text.split()):
        b = hb.Buffer(); b.add_str(w); b.guess_segment_properties(); hb.shape(f, b)
        for i, q in zip(b.glyph_infos, b.glyph_positions):
            pen = DecomposingRecordingPen(gs); gs[order[i.codepoint]].draw(pen); c = []; ox, oy = x + q.x_offset, q.y_offset; P = lambda a: (a[0] + ox, -(a[1] + oy))
            for op, a in pen.value:
                if op == 'moveTo': c = [P(a[0])]
                elif op == 'lineTo': z, e = c[-1], P(a[0]); c += [(lerp(z[0], e[0], k / 6), lerp(z[1], e[1], k / 6)) for k in range(1, 7)]
                elif op == 'qCurveTo':
                    pts = [P(v) for v in a]
                    for k in range(len(pts) - 1):
                        z, m, e = c[-1], pts[k], pts[k + 1] if k == len(pts) - 2 else ((pts[k][0] + pts[k + 1][0]) / 2, (pts[k][1] + pts[k + 1][1]) / 2); c += [((1 - h) ** 2 * z[0] + 2 * h * (1 - h) * m[0] + h * h * e[0], (1 - h) ** 2 * z[1] + 2 * h * (1 - h) * m[1] + h * h * e[1]) for h in [j / 8 for j in range(1, 9)]]
                elif op == 'curveTo': z = c[-1]; m, o, e = map(P, a); c += [tuple((1 - h) ** 3 * z[j] + 3 * h * (1 - h) ** 2 * m[j] + 3 * h * h * (1 - h) * o[j] + h ** 3 * e[j] for j in (0, 1)) for h in [v / 10 for v in range(1, 11)]]
                elif op in ('closePath', 'endPath') and len(c) > 2: out.append(c)
            x += q.x_advance
        x += 260 + gap
    xs, ys = [q[0] for c in out for q in c], [q[1] for c in out for q in c]; k = high / (max(ys) - min(ys)); mx, my = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2; return [[((a - mx) * k, (b - my) * k) for a, b in c] for c in out]
def write(p, W, at, cut=True, v=1.0, fat=.0):
    """at تنقل كل نقطة إلى مكانها المنحني. cut: الحروف مفرّغة فيظهر القماش منها"""
    c = p.c; c.new_path()
    for q in W: [(c.line_to if i else c.move_to)(*at(*z)) for i, z in enumerate(q)]; c.close_path()
    if cut: c.set_operator(C.OPERATOR_DEST_OUT); c.set_source_rgba(0, 0, 0, 1); c.set_line_width(fat); c.stroke_preserve() if fat else None; c.fill(); c.set_operator(C.OPERATOR_OVER)
    else: c.set_source_rgb(0, 1, 0); c.set_line_width(.0066 + fat); c.stroke_preserve(); c.set_source_rgb(v, 0, 0); c.set_line_width(max(fat, .0001)); c.stroke_preserve(); c.fill()


# ———— الغار
def leaf(p, x, y, a, l, w, curl=.25, m=1, lit=1.0, tear=False):
    """ورقة عريضة طرفها مدبب ينثني إلى الخارج"""
    ca, sa = cos(a), sin(a); rib = []
    for i in range(41): t = i / 40; u, v = l * (t - .10 * curl * t ** 3), m * l * (-.13 * sin(pi * t) * (1 - t) + curl * t ** 2.7); rib.append((x + u * ca - v * sa, y + u * sa + v * ca))
    f = lambda t: w * max(0, sin(pi * t ** .92)) ** .66 * (1 - .20 * t) + .0012; L, Q = offset(rib, f); o = L + Q[::-1]; p.shape(o); p.hold(o); side, other = (L, Q) if m > 0 else (Q, L)
    mix = lambda s, t, k: tuple(lerp(on(rib, t)[j], on(s, t)[j], k) for j in (0, 1)); J = R.random
    p.brush([on(rib, lerp(-.05, .56 + .2 * J(), k / 18)) for k in range(19)], .0022, w * .21, peak=.22, a=lit)
    b = .14 + J() * .08; p.brush([mix(other, lerp(b, b + .56, k / 16), .60) for k in range(17)], .0008, w * (.20 + .16 * J()), peak=.55, a=lit)
    if J() < .6: b = .34 + J() * .10; p.brush([mix(side, lerp(b, b + .40, k / 14), .52) for k in range(15)], .0008, w * (.10 + .10 * J()), peak=.5, a=lit)
    p.brush([mix(side, lerp(.62, .97, k / 10), .60) for k in range(11)], .0006, w * .08, a=.8 * lit); p.line([mix(side, lerp(.10, .55, k / 12), .20) for k in range(13)], .0028, .5)
    if tear:
        for _ in range(3): q, z = .28 + J() * .34, (J() - .3) * .5; c = mix(other, q, z); r = w * (.07 + .11 * J()); p.c.save(); p.c.reset_clip(); p.gap(spline([(c[0] + cos(t) * r * (1.5 + .5 * J()), c[1] + sin(t) * r * (.6 + .5 * J())) for t in [e * A / 6 for e in range(6)]], 4, True)); p.c.restore()
    p.c.restore()


def berry(p, x, y, a, l, bend):
    q = [(x + cos(a + bend * t) * l * t, y + sin(a + bend * t) * l * t) for t in [k / 14 for k in range(15)]]; L, Q = offset(q, lambda t: .0042); p.shape(L + Q[::-1], .1, .0020); p.brush(q[3:], .0006, .0016); u, v = q[-1]; o = ring(u, v, .0200); p.shape(o, 0, .0056); p.hold(o); p.brush([(u - .006, v - .013), (u - .012, v - .003), (u - .007, v + .008)], .0008, .0046); p.c.restore(); p.path(ring(u + .003, v + .001, .0048)); p.c.set_source_rgba(0, 1, 0, .8); p.c.fill()


def branch(p, m):
    p.c.save(); p.c.scale(m, 1); S = spline([(.030, .650), (.225, .640), (.395, .578), (.528, .456), (.614, .295), (.650, .112), (.644, -.080), (.594, -.262), (.512, -.412)], 20)
    def at(q): a, b = on(S, q - .01), on(S, q + .01); x, y = on(S, q); return x, y, atan2(b[1] - a[1], b[0] - a[0])
    J = lambda s: (R.random() - .5) * s
    for i, q in enumerate((.830, .672, .518, .372, .245)):   # من الأعلى إلى الأسفل، فتغطي كل باقة أصل التي فوقها
        x, y, d = at(q); k = 1.08 - .26 * q; a, b = on(S, q), on(S, min(1, q + .21)); L, Q = offset([on(S, lerp(q, min(1, q + .21), e / 20)) for e in range(21)], lambda t: .0105 * (1 - .35 * t)); p.shape(L + Q[::-1], .1, .0034); p.brush([on(S, lerp(q, min(1, q + .20), e / 20)) for e in range(21)], .001, .0048)
        if i == 0: u, v, e = at(1); leaf(p, u, v, e - .50, .150, .036, .30, -1); leaf(p, u, v, e + .52, .150, .036, .30, 1, 1, True); leaf(p, u, v, e + J(.1), .165, .034, .10, 1)
        berry(p, x, y, d - .66 + J(.12), .262 * k, .22); (berry(p, x, y, d + .60 + J(.12), .250 * k, -.10))
        leaf(p, x, y, d + .50 + J(.12), .225 * k, .047 * k, .42, 1, .95, i == 1); leaf(p, x, y, d - .50 + J(.12), .235 * k, .049 * k, .42, -1, .95, i == 3)
        leaf(p, x, y, d + .17 + J(.1), .232 * k, .043 * k, .26, 1, 1, i == 2); leaf(p, x, y, d - .17 + J(.1), .240 * k, .044 * k, .26, -1, 1, i == 4)
    p.c.restore()


# ———— الشريط
V = lambda l: [((x - 620) * .00074, .678 + (y - 330) * .00076) for x, y in l]
def silk(p, pts, w, hi, wd=None):
    S = spline(pts, 18); L, Q = offset(S, (lambda t: w * wd(t)) if wd else (lambda t: w)); o = L + Q[::-1]; p.shape(o, 0, .0058); p.hold(o)
    for b, e, k, z, a in hi: p.brush([tuple(lerp(L[int(t)][j], Q[int(t)][j], k) for j in (0, 1)) for t in [lerp(b, e, i / 24) * (len(S) - 1) for i in range(25)]], .001, w * z, a=a)
    p.c.restore()
def bow(p):
    for m in (-1, 1):
        p.c.save(); p.c.scale(m, 1)
        silk(p, V([(910, 545), (850, 585), (775, 595), (728, 630), (722, 700)]), .0215, [(.06, .60, .34, .36, 1), (.70, .97, .62, .22, 1)], lambda t: .78 + .32 * t); p.gap(V([(700, 735), (724, 672), (752, 738)]))
        silk(p, V([(628, 380), (650, 470), (715, 512), (790, 470), (860, 415), (935, 400), (988, 448), (984, 515), (920, 548)]), .0205, [(.06, .26, .34, .30, 1), (.30, .52, .62, .34, 1), (.62, .80, .34, .30, 1), (.84, .98, .60, .26, 1)], lambda t: .80 + .30 * sin(pi * t))
        silk(p, V([(616, 344), (700, 366), (795, 404), (882, 470), (965, 565), (1042, 668)]), .0205, [(.04, .34, .62, .22, 1), (.40, .97, .40, .36, 1)], lambda t: .92 + .18 * sin(pi * t) - .98 * max(0, t - .62) / .38); p.c.restore()
    scroll(p)


def scroll(p):
    """راية منحنية طرفاها مطويان إلى الخلف، وعليها الاسم"""
    W, Hh, y0, up = .345, .106, .622, .074; f = lambda x: y0 - up * (x / W) ** 2
    for m in (-1, 1):
        p.c.save(); p.c.scale(m, 1); y = f(W); o = [(W - .075, y - Hh + .066), (W + .055, y - Hh + .036), (W + .142, y - Hh - .008), (W + .096, y + .012), (W + .150, y + Hh - .022), (W + .064, y + Hh + .030), (W - .075, y + Hh + .066)]; p.shape(o, 0, .0070, .0050); p.hold(o); p.brush(spline([(W + .020, y - Hh + .064), (W + .074, y - Hh + .050), (W + .126, y - Hh + .022)], 8), .001, .0095); p.brush(spline([(W + .030, y + Hh + .040), (W + .080, y + Hh + .022), (W + .134, y + Hh - .006)], 8), .001, .0080); [p.line([(W + .026 + i * .020, y - .02), (W + .030 + i * .020, y + .07)], .0030, .5) for i in range(4)]; p.c.restore()
        o = [(W - .072, f(W - .072) + Hh - .004), (W, y + Hh - .002), (W - .072, y + Hh + .076)]; p.shape(o, 0, .0050); p.path(o); p.c.set_source_rgba(0, 1, 0, .75); p.c.fill(); p.c.restore()
    xs = [lerp(-W, W, i / 60) for i in range(61)]; a, b = [(x, f(x) - Hh) for x in xs], [(x, f(x) + Hh) for x in xs]; o = a + b[::-1]; p.shape(o, .96, .0066); p.hold(o)
    for m in (-1, 1): p.brush([(m * (W - .012), f(W) - Hh), (m * (W - .016), f(W)), (m * (W - .012), f(W) + Hh)], .010, .030, 0, .95); p.brush([(m * (W - .062), f(W) - Hh + .02), (m * (W - .066), f(W) + .01), (m * (W - .060), f(W) + Hh)], .001, .0070, 0, .8)
    for d in (-Hh + .0165, Hh - .0165): p.path([(x, f(x) + d) for x in xs], False); p.c.set_source_rgba(0, 1, 0, .85); p.c.set_line_width(.0042); p.c.stroke()
    p.c.restore(); write(p, words(NAME, TALL), lambda x, y: (x * 1.06, y + f(x * 1.06) - .004), fat=.0040)


# ———— التاج: يُرى من تحت، فيظهر باطنه
def crown(p):
    p.c.save(); p.c.translate(0, -.640); p.c.scale(1.14, 1.02); W = .285; f = lambda x, d, b: d + b * (1 - (x / W) ** 2)
    xs = [lerp(-1, 1, i / 40) for i in range(41)]
    rise = spline([(-W * 1.05, .060), (-W * 1.28, -.020), (-W * 1.02, .030), (-W * .76, .026), (-W * .62, -.046), (-W * .47, .020), (-W * .22, .010), (0, -.078), (W * .22, .010), (W * .47, .020), (W * .62, -.046), (W * .76, .026), (W * 1.02, .030), (W * 1.28, -.020), (W * 1.05, .060)], 12); low = [(W * x, f(W * x, .068, -.026)) for x in xs[::-1]]; o = rise + low; p.shape(o, 0, .0055); p.hold(o)
    for m in (1, -1): p.brush([(m * x, y) for x, y in spline([(W * 1.18, .002), (W * .98, .042), (W * .78, .038), (W * .62, -.010)], 10)], .001, .0075); p.brush([(m * x, y) for x, y in spline([(W * .60, -.012), (W * .44, .032), (W * .22, .024), (W * .05, -.048)], 10)], .001, .0085)
    p.c.restore()
    for m in (1, -1):
        p.c.save(); p.c.scale(m, 1)
        s = spline([(W * 1.13, .024), (W * 1.24, -.022), (W * 1.38, -.050), (W * 1.54, -.044), (W * 1.59, -.012), (W * 1.51, .004)], 12); L, Q = offset(s, lambda t: .020 * (1.05 - .55 * t)); p.shape(L + Q[::-1], 0, .005); p.hold(L + Q[::-1]); p.brush([tuple(lerp(s[int(t * (len(s) - 1))][j], Q[int(t * (len(s) - 1))][j], .35) for j in (0, 1)) for t in [lerp(.45, .98, k / 14) for k in range(15)]], .001, .0085); p.c.restore()
        leaf(p, W * 1.16, .004, -1.98, .085, .021, .20, -1); leaf(p, W * 1.18, .006, -1.15, .082, .021, .20, 1); leaf(p, W * 1.10, .022, 2.92, .070, .019, .20, 1); p.shape(ring(W * 1.13, .040, .0145), .1, .0045); p.path(ring(W * 1.13, .038, .005)); p.c.set_source_rgb(1, 0, 0); p.c.fill()
        e = [(W * .62 + .037 * cos(t) - .006 * sin(t), -.088 + .056 * sin(t)) for t in [i * A / 30 for i in range(30)]]; p.shape(e, 0, .0055); p.hold(e); p.brush(spline([(W * .62 - .010, -.122), (W * .62 - .020, -.090), (W * .62 - .010, -.056)], 8), .001, .0095); p.brush(spline([(W * .62 + .022, -.100), (W * .62 + .016, -.066), (W * .62 + .002, -.048)], 8), .001, .0052); p.c.restore(); p.shape(ring(W * .62 + .004, -.156, .0150), .05, .0048); p.path(ring(W * .62, -.160, .0045)); p.c.set_source_rgb(1, 0, 0); p.c.fill(); p.c.restore()
    # الزهرة الوسطى حول نجمة
    for a, l, w in ((-pi / 2 - 1.95, .092, .032), (-pi / 2 + 1.95, .092, .032), (-pi / 2 - 1.02, .108, .034), (-pi / 2 + 1.02, .108, .034), (-pi / 2, .158, .046)):
        x, y = .0, -.104; tip = (x + cos(a) * l, y + sin(a) * l); q = (x + cos(a) * l * .45, y + sin(a) * l * .45); n = (-sin(a), cos(a)); o = spline([(x, y), (q[0] + n[0] * w * .8, q[1] + n[1] * w * .8), (lerp(q[0], tip[0], .55) + n[0] * w * .72, lerp(q[1], tip[1], .55) + n[1] * w * .72), tip, (lerp(q[0], tip[0], .55) - n[0] * w * .72, lerp(q[1], tip[1], .55) - n[1] * w * .72), (q[0] - n[0] * w * .8, q[1] - n[1] * w * .8)], 8, True); p.shape(o, 0, .0055); p.hold(o); p.brush([(lerp(x, tip[0], t) - n[0] * w * .34, lerp(y, tip[1], t) - n[1] * w * .34) for t in [lerp(.34, .86, k / 10) for k in range(11)]], .001, w * .24); p.brush([(lerp(x, tip[0], t) + n[0] * w * .42, lerp(y, tip[1], t) + n[1] * w * .42) for t in [lerp(.40, .74, k / 10) for k in range(11)]], .0008, w * .10); [p.line([(lerp(x, tip[0], t) + n[0] * w * .1, lerp(y, tip[1], t) + n[1] * w * .1), (lerp(x, tip[0], t + .02) + n[0] * w * .6, lerp(y, tip[1], t + .02) + n[1] * w * .6)], .0028, .6) for t in (.36, .44, .52)]; p.c.restore()
    p.shape(star(0, -.104, .046), .1, .0050); p.hold(star(0, -.104, .046)); p.brush(spline([(-.018, -.132), (-.024, -.108), (-.012, -.086)], 6), .001, .0090); p.c.restore(); p.path(ring(.003, -.103, .0095)); p.c.set_source_rgba(0, 1, 0, .85); p.c.fill()
    # الحزام ثم الباطن
    a = [(W * 1.06 * x, f(W * x, .052, -.030)) for x in xs]; b = [(W * .97 * x, f(W * x, .132, -.030)) for x in xs]; o = a + b[::-1]; p.shape(o, 0, .0062); p.hold(o); p.brush([tuple(lerp(a[i][j], b[i][j], .13) for j in (0, 1)) for i in range(1, 40)], .0022, .0050); p.brush([tuple(lerp(a[i][j], b[i][j], .86) for j in (0, 1)) for i in range(1, 40)], .0022, .0050)
    if MARK: write(p, words(MARK, .068), lambda x, y: (x * 1.05, y + f(x * 1.05, .092, -.030) - .001), False, fat=.0036)
    else: y = f(0, .092, -.030); p.shape(star(0, y, .026), .98, 0, .0042); p.path(ring(0, y, .008)); p.c.set_source_rgb(0, 1, 0); p.c.fill()
    for m in (-1, 1):
        for z, h in ((.80, .0165), (.655, .0095)): x = m * W * z; y = f(x, .092, -.030); p.shape(star(x, y, h), .95, 0, .0030); p.path(ring(x, y, h * .3)); p.c.set_source_rgb(0, 1, 0); p.c.fill()
    p.c.restore(); q = [(W * .955 * x, f(W * x, .1285, -.030)) for x in xs]; d = [(W * .955 * x, f(W * x, .134, .040)) for x in xs]; o = q + d[::-1]; p.shape(o, 0, .0060); p.hold(o)
    for i in range(44):
        t = lerp(.30, .97, i / 43); k = min(39, int(t * 40)); x = lerp(q[k][0], q[k + 1][0], t * 40 - k); y0, y1 = q[k][1] + .008, d[k][1] - .004; h = sin(pi * (t - .30) / .70) ** .5 if .30 < t < 1 else 0; p.brush([(x, lerp(y0, y1, .06)), (x, lerp(y0, y1, .5)), (x + .001, lerp(y0, y1, .98))], .0012, .0034 * h + .0004, a=.95)
    p.c.restore(); p.c.restore()


# ———— النسر: مظلل بنعومة، وتفصل بين ريشه خطوط رفيعة. النقاط بمقياس 600 من وسطه
K = lambda l: [(x / 600, (y - 560) / 600) for x, y in l]
G = lambda v, a=1.0: (v, 0, 0, a)
def tone(p, o, v, a=1.0): p.path(o); p.c.set_source_rgba(v, 0, 0, a); p.c.fill()
def feather(p, a0, b0, a1, b1, ext, bend=0, hi=.92, core=.8, k0=.06, k1=.80, wide=.56, lw=.0060, sharp=1.25):
    """ريشة بين حدّين مشتركين مع جارتيها، فلا يبقى بينها فراغ"""
    def edge(a, b): dx, dy = b[0] - a[0], b[1] - a[1]; return [(a[0] + dx * t - dy * bend * sin(pi * t), a[1] + dy * t + dx * bend * sin(pi * t)) for t in [i / 20 for i in range(21)]]
    L, Q = edge(a0, a1), edge(b0, b1); cx, cy = (a1[0] + b1[0]) / 2, (a1[1] + b1[1]) / 2; mx, my = (L[-3][0] + Q[-3][0]) / 2, (L[-3][1] + Q[-3][1]) / 2; dx, dy = cx - mx, cy - my; z = hypot(dx, dy) or 1; hx, hy = (a1[0] - b1[0]) / 2, (a1[1] - b1[1]) / 2
    cap = [(cx + hx * cos(t) + dx / z * ext * sin(t) ** sharp, cy + hy * cos(t) + dy / z * ext * sin(t) ** sharp) for t in [pi * i / 14 for i in range(1, 14)]]; o = L + cap + Q[::-1]; tone(p, o, hi); p.hold(o)
    mid = lambda t, s=.5: tuple(lerp(L[int(t * 20)][j], Q[int(t * 20)][j], s) for j in (0, 1)); w = hypot(hx, hy)
    if core: q = [mid(lerp(k0, k1, i / 16), .5 + .02 * sin(i * .7)) for i in range(17)]; A1, A2 = offset(q, lambda t: w * wide * max(0, sin(pi * (.10 + .84 * t))) ** .7); tone(p, A1 + A2[::-1], .0, min(1, core)); B1, B2 = offset(q, lambda t: w * wide * 1.25 * max(0, sin(pi * (.04 + .92 * t))) ** .8); tone(p, B1 + B2[::-1], .25, .35 * min(1, core))
    for s in (.32, .5, .66): R.random() < .5 and p.line([mid(lerp(.15, .8, i / 10), s) for i in range(11)], .0022, .30)
    p.c.restore(); p.line(L[1:] + cap + Q[::-1][:-1], lw, .95) if 0 else None; p.path(L[1:] + cap + Q[::-1][:-1], False); p.c.set_source_rgba(0, 1, 0, 1); p.c.set_line_width(lw * .74); p.c.stroke()
def tier(p, top, tips, n, ext, bend, light, core, **k):
    a, b = spline(K(top), 14), spline(K(tips), 14); ts = [i / n + (R.random() - .5) * .16 / n * (0 < i < n) for i in range(n + 1)]
    for i in range(n): t = (i + .5) / n; feather(p, on(a, ts[i]), on(a, ts[i + 1]), on(b, ts[i]), on(b, ts[i + 1]), ext * (1.15 + .5 * R.random()), bend(t), light(t), core(t) * (.75 + .4 * R.random()), **k)


def wing(p):
    arm = [(128, 430), (205, 398), (292, 335), (362, 284), (392, 250), (386, 180), (408, 128), (440, 118), (492, 150), (538, 205), (574, 262), (592, 330), (596, 420)]
    hull = spline(K([(120, 380), (300, 260), (400, 110), (500, 130), (612, 300), (618, 600), (600, 1040), (440, 940), (330, 800), (262, 690), (150, 640)]), 10, True); tone(p, hull, .3)
    tier(p, [(200, 540), (330, 540), (440, 500), (530, 500), (612, 480)], [(262, 720), (312, 812), (378, 908), (462, 962), (540, 1000), (598, 1018)], 12, .040, lambda t: -.02 - .02 * t, lambda t: .72 + .24 * sin(3 + t * 7) ** 2, lambda t: .55 + .45 * cos(t * 6.5) ** 2, k0=.06, k1=.86, wide=.60, sharp=1.5)
    for i in range(5): t = .15 + i * .18; a, b = on(spline(K([(230, 700), (400, 680), (600, 640)]), 8), t), on(spline(K([(290, 800), (440, 900), (590, 960)]), 8), t); p.brush([(lerp(a[0], b[0], e / 10), lerp(a[1], b[1], e / 10)) for e in range(11)], .001, .010, 1, .75)
    tier(p, [(128, 440), (260, 420), (380, 360), (480, 340), (604, 360)], [(150, 610), (205, 655), (265, 668), (330, 650), (400, 612), (460, 575), (520, 560), (604, 572)], 10, .042, lambda t: -.03, lambda t: .86 + .12 * sin(t * 9), lambda t: 1.1 - .45 * max(0, sin(t * 4.4 - .6)), k0=.34, k1=.94, wide=.68, sharp=1.6)
    tier(p, arm, [(142, 508), (190, 545), (240, 545), (292, 512), (345, 470), (392, 440), (438, 448), (484, 488), (530, 520), (572, 548), (606, 560)], 11, .040, lambda t: -.02 + .05 * t, lambda t: .84 + .14 * cos(t * 7), lambda t: 1.1 - .62 * sin(pi * min(1, max(0, t - .34) / .42)) if t < .76 else .9, k0=.10, k1=.86, wide=.64, sharp=1.6)
    out = [(112, 392), (152, 366), (205, 366), (278, 306), (342, 252), (352, 200), (372, 108), (424, 62), (482, 84), (542, 160), (594, 246), (614, 330), (616, 460)]; a, b = spline(K(out), 14), spline(K(arm), 14); o = a + b[::-1]; tone(p, o, .10); p.hold(o); n = len(a)
    band = lambda b0, e0, k: [tuple(lerp(a[int(t)][j], b[int(t)][j], k) for j in (0, 1)) for t in [lerp(b0, e0, i / 30) * (n - 1) for i in range(31)]]
    p.brush(band(.02, .44, .26), .003, .0150, 1, .95, .35); p.brush(band(.46, .99, .18), .002, .0090, 1, .9, .5); p.brush(band(.10, .55, .90), .001, .0042, 1, .8); p.line(band(.04, .60, .56), .0044, .55); p.c.restore(); p.path(b, False); p.c.set_source_rgba(0, 1, 0, .9); p.c.set_line_width(.0040); p.c.stroke(); p.path(a, False); p.c.set_source_rgba(.2, 0, .8, .9); p.c.set_line_width(.0060); p.c.stroke()


def scales(p, rows, clip):
    """صفوف من أسفل إلى أعلى: ارتفاع الصف، ونصف عرضه، وحجم الريشة، وضوؤها"""
    p.hold(clip)
    for r, (y, w, s, v) in enumerate(rows):
        n = int(w / s) + 2
        for i in range(-n, n + 1):
            x = (i + (r % 2) * .5) * s * 1.06; e = max(0, 1 - (x / w) ** 2) ** .6; q = spline(K([(x - s * .54, y - s * 1.5), (x - s * .54, y - s * .15), (x - s * .30, y + s * .30), (x + s * .04, y + s * .62), (x + s * .34, y + s * .26), (x + s * .54, y - s * .15), (x + s * .54, y - s * 1.5)]), 5); tone(p, q, lerp(.12, v, e)); p.hold(q)
            tone(p, spline(K([(x - s * .26, y - s * 1.5), (x - s * .30, y - s * .4), (x, y + s * .10), (x + s * .30, y - s * .4), (x + s * .26, y - s * 1.5)]), 5, True), .05, .85 if v < .6 else .22); p.c.restore(); p.path(q[4:28], False); p.c.set_source_rgba(0, 1, 0, .92); p.c.set_line_width(.0034 + .0034 * (s > 40)); p.c.stroke()
    p.c.restore()


def eagle(p):
    tier(p, [(-70, 800), (0, 810), (70, 800)], [(-78, 990), (-30, 1012), (30, 1012), (78, 990)], 6, .03, lambda t: 0, lambda t: .45, lambda t: .7)
    for m in (-1, 1): p.c.save(); p.c.scale(m, 1); wing(p); p.c.restore()
    for m in (-1, 1):                                        # الساق، ثم ريشها المنسدل
        p.c.save(); p.c.scale(m, 1); o = K([(70, 850), (128, 850), (142, 1030), (92, 1030)]); tone(p, o, .25); p.hold(o); [p.line(K([(60, 880 + i * 15), (100, 892 + i * 15), (150, 876 + i * 15)]), .0030, .6) for i in range(9)]; p.brush(K([(104, 880), (112, 930), (116, 985)]), .002, .014, 1, .8); p.c.restore()
        tier(p, [(6, 742), (70, 770), (140, 770), (186, 730)], [(20, 905), (70, 925), (128, 930), (186, 936), (250, 948)], 7, .034, lambda t: -.05, lambda t: .95, lambda t: .30 + .55 * (t > .6), k0=.02, k1=.62, wide=.5, sharp=1.7); p.c.restore()
    body = spline(K([(-66, 128), (-84, 220), (-108, 320), (-150, 420), (-168, 540), (-164, 650), (-120, 730), (0, 770), (120, 730), (164, 650), (168, 540), (150, 420), (112, 320), (92, 230), (84, 160)]), 12); tone(p, body, .15)
    scales(p, [(720, 120, 58, .55), (670, 160, 58, .95), (612, 172, 60, .42), (548, 172, 62, 1.0), (486, 166, 60, .95), (428, 150, 54, .80), (378, 134, 44, .30), (338, 122, 36, .45), (304, 112, 32, .72), (272, 104, 29, .40), (242, 98, 27, .70), (214, 92, 25, .45), (188, 88, 24, .65), (162, 84, 22, .4)], body); p.hold(body)
    for m in (-1, 1): p.brush([(m * x, y) for x, y in spline(K([(96, 300), (138, 400), (158, 520), (156, 650)]), 10)], .006, .030, .06, .60)
    p.c.restore(); p.path(body, False); p.c.set_source_rgba(0, 1, 0, .85); p.c.set_line_width(.0044); p.c.stroke()
    for m in (-1, 1):                                        # الفخذ: كرة ملساء عليها نافذة ضوء
        p.c.save(); p.c.scale(m, 1); o = spline(K([(14, 700), (30, 640), (78, 604), (136, 608), (176, 652), (188, 720), (172, 776), (100, 796), (36, 772)]), 12, True); tone(p, o, .2); p.hold(o); p.c.save(); p.c.translate(100 / 600, 0); R.random(); p.c.save()
        for r, (y, v) in enumerate(((786, .55), (764, .85), (742, .50), (720, .95), (698, .70), (676, 1.0), (654, .80), (632, .55), (610, .35))):
            for i in range(-5, 6):
                x, z = (i + (r % 2) * .5) * 27, 25; q = spline(K([(x - z * .54, y - z * 1.5), (x - z * .54, y - z * .15), (x, y + z * .62), (x + z * .54, y - z * .15), (x + z * .54, y - z * 1.5)]), 5); tone(p, q, lerp(.15, v, max(0, 1 - (x / 100) ** 2))); p.brush(K([(x, y - z), (x, y - z * .4), (x, y + z * .1)]), .002, .010, .05, .8 if v < .7 else .35); p.path(q[4:18], False); p.c.set_source_rgba(0, 1, 0, .85); p.c.set_line_width(.0032); p.c.stroke()
        p.c.restore(); p.c.restore(); p.brush(spline(K([(172, 660), (182, 720), (166, 770)]), 8), .004, .022, .05, .7); p.c.restore(); p.path(o); p.c.set_source_rgba(0, 1, 0, .9); p.c.set_line_width(.0046); p.c.stroke()
        for i in range(9): x = 12 + i * 21; y = 776 + 8 * sin(pi * i / 8); q = K([(x - 11, y - 14), (x - 6, y + 8), (x, y + 26 + 6 * (i % 2)), (x + 6, y + 8), (x + 11, y - 14)]); tone(p, q, .30 if i % 3 else .8); p.path(q, False); p.c.set_source_rgba(0, 1, 0, .85); p.c.set_line_width(.0034); p.c.stroke()
        p.c.restore()
    p.c.save(); p.c.translate(0, 34 / 600); key(p)
    for m in (-1, 1):                                        # القدمان قابضتان على المفتاح
        p.c.save(); p.c.scale(m, 1); o = spline(K([(78, 966), (112, 948), (146, 966), (166, 1004), (150, 1030), (74, 1030), (58, 1004)]), 8, True); tone(p, o, .88); p.path(o); p.c.set_source_rgba(0, 1, 0, .8); p.c.set_line_width(.0036); p.c.stroke()
        for d in (-56, 0, 58): q = spline(K([(112 + d * .4, 990), (112 + d * .92, 1012), (112 + d * 1.10, 1046), (112 + d * 1.0, 1080), (112 + d * .78, 1096)]), 8); L, Q = offset(q, lambda t: .024 * (1 - .80 * t ** 1.4)); o = L + Q[::-1]; tone(p, o, .95); p.hold(o); p.brush(q[16:], .001, .012, .05, .9); p.c.restore(); p.path(o); p.c.set_source_rgba(0, 1, 0, .85); p.c.set_line_width(.0036); p.c.stroke()
        p.c.restore()
    p.c.restore(); head(p); o = star(0, (505 - 560) / 600, .128); c = (505 - 560) / 600; tone(p, o, .12); p.path(o); p.c.set_source_rgba(0, 1, 0, .95); p.c.set_line_width(.0056); p.c.stroke(); o = star(0, c, .100); tone(p, o, 1); p.hold(o); p.brush(spline([(.050, c - .08), (.066, c), (.030, c + .080)], 8), .004, .026, .1, .7); p.c.restore(); p.path(o); p.c.set_source_rgba(0, 1, 0, .85); p.c.set_line_width(.0036); p.c.stroke(); p.gap(ring(0, c - .020, .0245)); p.gap([(-.0100, c - .006), (.0100, c - .006), (.0215, c + .050), (-.0215, c + .050)])


def head(p):
    """رأس صغير ممدود، قفاه مرفوع، ومنقاره معقوف مفتوح قليلًا"""
    ink = lambda q, w=.0038, a=.9, c=False: (p.path(q, c), p.c.set_source_rgba(0, 1, 0, a), p.c.set_line_width(w), p.c.stroke())
    low = spline(K([(78, 158), (112, 172), (160, 178), (206, 170), (232, 152), (222, 138), (196, 144), (160, 152), (118, 146), (84, 136)]), 8, True); tone(p, low, .55); p.hold(low); p.brush(spline(K([(100, 166), (156, 170), (214, 156)]), 8), .001, .0075, 1); p.c.restore(); ink(low, .0034, .8, True)
    back = spline(K([(-112, 104), (-60, 88), (0, 62), (70, 48), (110, 60), (100, 110), (84, 160), (70, 204), (10, 216), (-52, 200), (-74, 160), (-72, 128)]), 8, True); tone(p, back, .16); p.hold(back); p.brush(spline(K([(-90, 100), (-20, 78), (50, 58), (100, 62)]), 8), .001, .0120, 1, .95); p.brush(spline(K([(-40, 130), (-10, 170), (30, 200)]), 8), .002, .0130, .8, .8); p.brush(spline(K([(20, 110), (44, 150), (56, 196)]), 8), .001, .0080, .7, .7); [ink(spline(K([(x, y), (x + 6, y + 22), (x + 22, y + 40)]), 5), .0028, .7) for x, y in ((-50, 122), (-24, 116), (4, 112), (-44, 158), (-14, 160), (18, 158))]; p.c.restore(); ink(back, .0036, .85, True)
    face = spline(K([(66, 92), (80, 58), (120, 44), (172, 54), (206, 74), (232, 68), (262, 80), (278, 108), (274, 146), (266, 152), (256, 128), (236, 120), (204, 130), (156, 138), (112, 134), (74, 156), (60, 128)]), 8, True); tone(p, face, .90); p.hold(face); p.brush(spline(K([(70, 120), (120, 118), (180, 110)]), 8), .001, .0110, .2, .55); p.brush(spline(K([(210, 104), (240, 100), (262, 118)]), 8), .001, .0095, .1, .8); p.c.restore(); ink(face, .0036, .85, True)
    ink(spline(K([(150, 138), (182, 112), (204, 74)]), 8), .0036); ink(spline(K([(74, 156), (120, 132), (176, 116)]), 8), .0028, .7); e = spline(K([(88, 92), (108, 80), (134, 86), (124, 100), (102, 102)]), 6, True); p.path(e); p.c.set_source_rgba(0, 1, 0, .95); p.c.fill(); tone(p, ring(*K([(114, 89)])[0], .0062), 1); ink(spline(K([(76, 88), (106, 70), (146, 78)]), 6), .0050, .9); p.path(ring(*K([(236, 92)])[0], .0050)); p.c.set_source_rgba(0, 1, 0, .9); p.c.fill()


def key(p):
    """ساق المفتاح مغزل مخطط، وفي طرفه نجمة مفرغة، وفي الآخر أسنانه"""
    ink = lambda q, w=.0038, a=.9, c=False: (p.path(q, c), p.c.set_source_rgba(0, 1, 0, a), p.c.set_line_width(w), p.c.stroke())
    for x, l in TEETH: q = K([(x - 17, 1060), (x + 17, 1060), (x + 17, l - 12), (x + 26, l - 8), (x + 26, l), (x - 26, l), (x - 26, l - 8), (x - 17, l - 12)]); tone(p, q, .35); p.brush(K([(x - 6, 1076), (x - 7, l - 14)]), .002, .0120, 1); ink(q, .0036, .85, True)
    o = spline(K([(-392, 1048), (-300, 1026), (-160, 1016), (0, 1014), (160, 1016), (300, 1026), (398, 1050), (300, 1074), (160, 1084), (0, 1086), (-160, 1084), (-300, 1074)]), 8, True); tone(p, o, .20); p.hold(o); q = spline(K([(-380, 1040), (0, 1028), (386, 1042)]), 10); L, Q = offset(q, lambda t: .032 * sin(pi * t) ** .3); tone(p, L + Q[::-1], .95); [ink(K([(x, 1008), (x + 7, 1050), (x + 3, 1092)]), .0034, .85) for x in range(-372, 380, 25)]; p.c.restore(); ink(o, .0036, .85, True)
    for x in (-372, 392): q = spline(K([(x - 13, 1012), (x + 13, 1012), (x + 17, 1050), (x + 13, 1088), (x - 13, 1088), (x - 17, 1050)]), 5, True); tone(p, q, .3); p.brush(K([(x - 4, 1020), (x - 6, 1050), (x - 4, 1080)]), .002, .0100, 1); ink(q, .0036, .85, True)
    x, y = K([(-462, 1050)])[0]; o = [(x + (.112 + .024 * cos(3 * (t - pi))) * cos(t), y + (.112 + .024 * cos(3 * (t - pi))) * sin(t)) for t in [i * A / 48 for i in range(48)]]; tone(p, o, .20); p.hold(o); p.brush(spline([(x - .050, y - .080), (x - .094, y), (x - .060, y + .070)], 8), .002, .0240, 1); p.brush(spline([(x + .030, y - .092), (x + .080, y - .040), (x + .088, y + .020)], 8), .001, .0120, 1); p.c.restore(); ink(o, .0040, .9, True); ink(star(x, y, .092), .0032, .8, True); p.gap(star(x, y, .062))


def layer(n, draw): p = Print(n); draw(p); a = np.frombuffer(p.s.get_data(), np.uint8).reshape(n, n, 4).astype(np.float32) / 255; al = np.maximum(a[..., 3], 1e-3); return a[..., 2] / al, a[..., 1] / al, a[..., 0] / al, a[..., 3]
def frame(p): p.c.translate(0, -.026); p.c.scale(.93, .93)
def ornament(p): R.seed(5); frame(p); branch(p, 1); branch(p, -1); bow(p); crown(p)
def bird(p): R.seed(11); frame(p); p.c.translate(0, -.050); p.c.scale(.408, .408); eagle(p)


def noise(n, k, seed): g = np.random.default_rng(seed).normal(0, 1, (k, k)).astype(np.float32); return np.asarray(Image.fromarray(g, 'F').resize((n, n), Image.BICUBIC))
def soft(a, r): return np.asarray(Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8), 'L').filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255
def cloth(n=N):
    yy, xx = np.mgrid[0:n, 0:n] / n; d = np.hypot(xx - .5, yy - .5); g = noise(n, n // 3, 1) * .6 + noise(n, n // 6, 2) * .5; m = 1.05 - .20 * d + .050 * g + .022 * noise(n, 5, 3) + .018 * noise(n, 26, 4); return np.clip(np.array((114, 1, 3), float) * m[..., None] + np.array((16, 5, 3), float) * np.clip(g, 0, 2)[..., None] * .7, 0, 255)
def ramp(t, c): t = np.clip(t, 0, 1); x = np.linspace(0, 1, len(c)); return np.stack([np.interp(t, x, [q[i] for q in c]) for i in range(3)], -1)
def ink(n=N):
    u = n / 2048; h, l, e, al = layer(n, ornament); v = np.repeat(np.random.default_rng(15).normal(0, 1, (1, n)).astype(np.float32), n, 0); strand = v * .5 + noise(n, n // 3, 16) * .5; wear = noise(n, 34, 14)
    rough = noise(n, n // 5, 11) * .40 + noise(n, n // 14, 12) * .30 + noise(n, 60, 13) * .30; w = soft(h, 2.4 * u) + rough * .13 * (soft(h, 5 * u) > .03); H = np.clip((w - .30) / .50, 0, 1) * np.clip(.86 + .20 * wear, .5, 1.05)
    g = ramp(H, ((148, 84, 22), (176, 118, 40), (208, 170, 72), (230, 206, 104))) * (1 + .055 * strand + .055 * noise(n, 9, 17) + .040 * noise(n, 120, 18))[..., None]
    E = soft(e, 1.2 * u) * np.clip(.62 + .28 * noise(n, 70, 20), .15, 1); LN = np.clip(soft(l, .9 * u) * 1.2, 0, 1); mix = lambda g, c, k: g * (1 - k[..., None]) + np.array(c, float) * k[..., None]; g = mix(mix(g, (204, 146, 74), .60 * E), (78, 48, 12), .72 * LN); a = np.clip((soft(al, 1.0 * u) + rough * .05 - .42) / .20, 0, 1) * np.maximum(np.clip((noise(n, 170, 22) + 3.1) / .35, 0, 1), (np.abs(np.mgrid[0:n, 0:n] / n - np.array([.77, .5])[:, None, None]) < np.array([.07, .17])[:, None, None]).all(0))      # لا نقط بالية فوق الكتابة فتُقرأ حرفًا آخر
    h, l, e, al = layer(n, bird); H = soft(h * al, 2.8 * u) / np.maximum(soft(al, 2.8 * u), .02); H = np.clip(H * (1 + .10 * wear) + .035 * noise(n, 200, 23) + .030 * v, 0, 1); b = ramp(H, ((146, 80, 34), (166, 104, 46), (190, 142, 62), (212, 182, 88), (224, 202, 106))) * (1 + .030 * strand)[..., None]
    b = mix(b, (206, 160, 86), .55 * soft(e, 1.1 * u)); b = mix(b, (80, 60, 14), .90 * np.clip(soft(l, .8 * u) * 1.25, 0, 1)); z = np.clip((soft(al, 1.0 * u) - .40) / .22, 0, 1); g = g * (1 - z[..., None]) + b * z[..., None]; a = np.maximum(a * (1 - z), 0) + z; hole = soft(1 - al, .8 * u); return np.clip(g, 0, 255), soft(a, .7 * u)
def make(n=N):
    g, a = ink(n); b = cloth(n); b = b * (1 - .18 * soft(a, 5 * n / 2048)[..., None]); im = b * (1 - a[..., None]) + g * a[..., None]; return Image.fromarray(np.clip(im, 0, 255).astype(np.uint8), 'RGB').filter(ImageFilter.GaussianBlur(.8 * n / 2048)), g, a


if __name__ == '__main__': make()[0].save(sys.argv[1] if len(sys.argv) > 1 else 'antique.png')
