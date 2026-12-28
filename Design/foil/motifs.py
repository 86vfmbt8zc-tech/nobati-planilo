"""أشكال اللمعة: رسم من خزنة لكل بلد، زهرته أو شجرته أو نجمته أو نقشته.
ليست نسخة من ختم أي وثيقة رسمية. تُرسم مرة واحدة هنا وتدخل التطبيق صورًا جاهزة"""
import os
from math import cos, pi, sin

import cairocffi as cairo

N, A = 256, 2 * pi


class Pen:
    """لوحة وحدتها نصف قطر الشكل: من -1 إلى 1"""
    def __init__(s, n=N):
        s.s = cairo.ImageSurface(cairo.FORMAT_A8, n, n)
        s.c = c = cairo.Context(s.s)
        c.translate(n / 2, n / 2)
        c.scale(n * 0.47, n * 0.47)
        c.set_line_join(cairo.LINE_JOIN_ROUND)
        c.set_line_cap(cairo.LINE_CAP_ROUND)

    def poly(s, p):
        for i, (x, y) in enumerate(p): (s.c.line_to if i else s.c.move_to)(x, y)
        s.c.close_path()

    def fill(s): s.c.fill()

    def cut(s, w=0.045, fill=False):
        """خط محفور داخل الشكل"""
        s.c.set_operator(cairo.OPERATOR_DEST_OUT)
        s.c.set_line_width(w)
        s.c.fill() if fill else s.c.stroke()
        s.c.set_operator(cairo.OPERATOR_OVER)

    def halo(s, w):
        """شكل فوق شكل: يفصل بينهما خط رفيع"""
        s.c.set_operator(cairo.OPERATOR_DEST_OUT)
        s.c.set_line_width(w)
        s.c.stroke_preserve()
        s.c.set_operator(cairo.OPERATOR_OVER)
        s.c.fill()

    def line(s, w): s.c.set_line_width(w); s.c.stroke()
    def dot(s, x, y, r): s.c.new_sub_path(); s.c.arc(x, y, r, 0, A)

    def leaf(s, x, y, a, l, w, vein=0.03, bend=0.0):
        """ورقة مدببة تبدأ من نقطة وتتجه إلى زاوية"""
        c = s.c
        c.save(); c.translate(x, y); c.rotate(a)
        c.move_to(0, 0); c.curve_to(l * .30, -w, l * .72, -w * .85 + bend, l, bend); c.curve_to(l * .72, w * .85 + bend, l * .30, w, 0, 0)
        c.fill()
        if vein: c.move_to(l * .12, 0); c.curve_to(l * .4, 0, l * .6, bend * .5, l * .82, bend); s.cut(vein)
        c.restore()


def ngon(k, r, r2, o=-pi / 2): return [((r if i % 2 == 0 else r2) * cos(o + i * pi / k), (r if i % 2 == 0 else r2) * sin(o + i * pi / k)) for i in range(2 * k)]


def five(p, x=0.0, y=0.0, r=1.0, o=-pi / 2, cut=True):
    p.poly([(x + a, y + b) for a, b in ngon(5, r, r * .382, o)]); p.fill()
    if cut:
        for i in range(5):
            t = o + i * A / 5; p.c.move_to(x, y); p.c.line_to(x + r * .80 * cos(t), y + r * .80 * sin(t))
        p.cut(0.035 * r)


def star5(p): five(p)


def crescent(p):
    p.dot(-.06, 0, .92); p.fill()
    p.dot(.17, 0, .735); p.cut(fill=True)
    p.c.new_sub_path(); p.c.arc(-.06, 0, .835, .75, A - .75); p.cut(.032)
    five(p, .27, 0, .46, pi, False)


def star8(p):
    p.poly(ngon(8, 1, .765, 0)); p.fill()
    for o in (0, pi / 4):
        p.poly([(.80 * cos(o + i * pi / 2), .80 * sin(o + i * pi / 2)) for i in range(4)]); p.cut(.05)
    p.dot(0, 0, .30); p.cut(.05)
    p.poly(ngon(8, .20, .10, 0)); p.cut(fill=True)


def star12(p):
    """نجمة من اثني عشر رأسًا داخل أقواس متقاطعة، كبلاط الساحات القديمة"""
    c = p.c
    for i in range(12):
        t = i * A / 12
        c.new_sub_path(); c.arc(.5 * cos(t), .5 * sin(t), .47, 0, A); p.line(.034)
    p.dot(0, 0, .965); p.line(.05)
    p.dot(0, 0, .34); p.fill()
    p.poly(ngon(12, .30, .19)); p.cut(fill=True)
    p.dot(0, 0, .10); p.fill()


def petals(p, k, r0, l, w, o=-pi / 2, vein=.03, bend=0.0):
    for i in range(k):
        t = o + i * A / k; p.leaf(r0 * cos(t), r0 * sin(t), t, l, w, vein, bend)


def jasmine(p):
    petals(p, 5, .06, .92, .33, vein=.035, bend=.10)
    p.dot(0, 0, .19); p.cut(fill=True); p.dot(0, 0, .125); p.fill()


def edelweiss(p):
    petals(p, 9, .10, .86, .17, vein=.028); petals(p, 9, .10, .58, .14, -pi / 2 + pi / 9, .024)
    p.dot(0, 0, .27); p.cut(fill=True)
    for i in range(6): p.dot(.155 * cos(i * A / 6), .155 * sin(i * A / 6), .062)
    p.dot(0, 0, .062); p.fill()


def sakura(p):
    c = p.c
    for i in range(5):
        c.save(); c.rotate(i * A / 5)
        c.move_to(0, -.08); c.curve_to(-.46, -.30, -.44, -.80, -.17, -.97); c.line_to(0, -.80); c.line_to(.17, -.97); c.curve_to(.44, -.80, .46, -.30, 0, -.08); c.fill()
        for k in (-.10, 0, .10): c.move_to(k * .4, -.22); c.line_to(k, -.50)
        p.cut(.026); c.restore()
    p.dot(0, 0, .10); p.cut(fill=True); p.dot(0, 0, .06); p.fill()


def rose(p):
    c = p.c
    for r, o, q in ((.60, 0, .39), (.25, pi / 5, .19)):
        if r < .5: p.dot(0, 0, .49); p.cut(fill=True)
        for i in range(5):
            t = -pi / 2 + o + i * A / 5; p.dot(r * cos(t), r * sin(t), q)
        p.fill()
        for i in range(5):
            t = -pi / 2 + o + pi / 5 + i * A / 5; c.move_to(r * .55 * cos(t), r * .55 * sin(t)); c.line_to((r + q) * .95 * cos(t), (r + q) * .95 * sin(t))
        p.cut(.035)
    p.dot(0, 0, .13); p.cut(fill=True); p.dot(0, 0, .075); p.fill()


def olive(p):
    c = p.c; P = (-.78, -.35, .15, .62), (.72, .40, .05, -.70)
    c.move_to(-.78, .72); c.curve_to(-.35, .40, .15, .05, .62, -.70); p.line(.05)
    at = lambda q, t: (1 - t) ** 3 * q[0] + 3 * (1 - t) ** 2 * t * q[1] + 3 * (1 - t) * t * t * q[2] + t ** 3 * q[3]
    for t, s in ((.10, 1), (.26, -1), (.42, 1), (.58, -1), (.74, 1), (.88, -1)):
        p.leaf(at(P[0], t), at(P[1], t), -.85 + s * .78 - t * .15, .60 - t * .10, .105, .022)
    p.leaf(.60, -.66, -1.05, .36, .08, .02)
    for x, y in ((-.02, .56), (.38, .22)):
        c.save(); c.translate(x, y); c.rotate(.6); c.scale(1, .74); p.dot(0, 0, .155); c.restore(); p.fill()


def laurel(p):
    for m in (1, -1):
        c = p.c; c.save(); c.scale(m, 1)
        c.new_sub_path(); c.arc(0, .02, .74, -.95, pi / 2 - .06); p.line(.035)
        for i in range(8):
            t = pi / 2 - .22 - i * .30
            x, y = .74 * cos(t), .02 + .74 * sin(t)
            p.leaf(x, y, t - pi / 2 + .55, .34, .075, .018); p.leaf(x, y, t - pi / 2 - .55, .32, .07, .018)
        c.restore()
    five(p, 0, -.02, .40, cut=False)


def oak(p):
    c = p.c; side = [(0, -.98), (.17, -.90), (.24, -.74), (.12, -.62), (.36, -.58), (.44, -.40), (.18, -.28), (.50, -.20), (.56, .02), (.20, .10), (.42, .22), (.40, .42), (.12, .44), (.05, .62)]
    pts = side + [(-x, y) for x, y in reversed(side)]; n = len(pts)
    mid = lambda a, b: ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    q = mid(pts[-1], pts[0]); c.move_to(*q)
    for i in range(n):                                  # منحنى ناعم يمر بين النقاط
        a, b = pts[i], mid(pts[i], pts[(i + 1) % n])
        c.curve_to(q[0] + 2 / 3 * (a[0] - q[0]), q[1] + 2 / 3 * (a[1] - q[1]), b[0] + 2 / 3 * (a[0] - b[0]), b[1] + 2 / 3 * (a[1] - b[1]), *b); q = b
    c.fill(); c.move_to(0, .55); c.line_to(0, .98); p.line(.06)
    c.move_to(0, .55); c.line_to(0, -.78)
    for y, x in ((.36, .24), (.04, .36), (-.34, .28), (-.64, .13)):
        for m in (1, -1): c.move_to(0, y + .10); c.line_to(m * x, y - .06)
    p.cut(.034)


def linden(p):
    c = p.c
    c.move_to(0, .92); c.curve_to(-.30, .45, -.92, .32, -.86, -.26); c.curve_to(-.82, -.74, -.24, -.80, 0, -.50); c.curve_to(.24, -.80, .82, -.74, .86, -.26); c.curve_to(.92, .32, .30, .45, 0, .92); c.fill()
    c.move_to(0, -.50); c.curve_to(.02, -.70, .06, -.84, .16, -.96); p.line(.055)
    c.move_to(0, -.48); c.line_to(0, .70)
    for y, x, d in ((-.36, .60, -.10), (-.10, .56, .02), (.18, .40, .14)):
        for m in (1, -1): c.move_to(0, y); c.line_to(m * x, y + d)
    p.cut(.034)


def maple(p):
    h = [(0, -1), (.13, -.72), (.31, -.80), (.24, -.36), (.50, -.62), (.56, -.47), (.84, -.52), (.75, -.25), (.93, -.14), (.46, .24), (.53, .42), (.07, .36)]
    p.poly(h + [(-x, y) for x, y in reversed(h[1:])]); p.fill()
    c = p.c; c.move_to(0, .30); c.line_to(0, .92); p.line(.07)
    c.move_to(0, .28); c.line_to(0, -.74)
    for m in (1, -1): c.move_to(0, .24); c.line_to(m * .64, -.32); c.move_to(0, .28); c.line_to(m * .40, .32)
    p.cut(.034)


def shamrock(p):
    c = p.c
    c.move_to(.02, .06); c.curve_to(.04, .45, .10, .70, .34, .92); p.line(.085)
    for t in (0, A / 3 * 1.02, -A / 3 * 1.02):
        c.save(); c.rotate(t); c.move_to(0, .04)
        c.curve_to(-.16, -.16, -.56, -.36, -.47, -.72); c.curve_to(-.40, -.98, -.08, -.98, 0, -.74); c.curve_to(.08, -.98, .40, -.98, .47, -.72); c.curve_to(.56, -.36, .16, -.16, 0, .04); c.fill()
        c.move_to(0, -.08); c.line_to(0, -.58); p.cut(.035); c.restore()


def tulip(p):
    c = p.c
    c.move_to(0, .05); c.line_to(0, .96); p.line(.06)
    p.leaf(0, .92, -2.30, .82, .12, .026, -.12); p.leaf(0, .92, -.84, .82, .12, .026, .12)
    c.move_to(0, .18); c.curve_to(-.52, .16, -.54, -.36, -.44, -.92); c.line_to(-.20, -.58); c.line_to(0, -.98); c.line_to(.20, -.58); c.line_to(.44, -.92); c.curve_to(.54, -.36, .52, .16, 0, .18); c.fill()
    for m in (1, -1): c.move_to(m * .20, -.56); c.curve_to(m * .30, -.20, m * .16, .02, 0, .14)
    p.cut(.036)


def lotus(p):
    c = p.c
    for d, l, w in ((-1.18, .86, .16), (1.18, .86, .16), (-.80, .98, .19), (.80, .98, .19), (-.40, 1.08, .20), (.40, 1.08, .20), (0, 1.22, .22)):
        c.save(); c.translate(0, .52); c.rotate(-pi / 2 + d)
        c.move_to(0, 0); c.curve_to(l * .3, -w * 1.25, l * .72, -w, l, 0); c.curve_to(l * .72, w, l * .3, w * 1.25, 0, 0); p.halo(.07)
        c.move_to(l * .15, 0); c.line_to(l * .72, 0); p.cut(.022); c.restore()
    for y, w in ((.68, .62), (.82, .40)): c.move_to(-w, y); c.curve_to(-w * .4, y + .10, w * .4, y + .10, w, y); p.line(.05)


def lily(p):
    c = p.c
    c.move_to(0, -1); c.curve_to(.30, -.62, .24, -.30, .12, .14); c.line_to(-.12, .14); c.curve_to(-.24, -.30, -.30, -.62, 0, -1); c.fill()
    for m in (1, -1):
        c.move_to(m * .17, .14); c.curve_to(m * .20, -.30, m * .44, -.62, m * .72, -.50); c.curve_to(m * 1.0, -.38, m * .96, -.02, m * .70, .02); c.curve_to(m * .82, -.16, m * .66, -.30, m * .54, -.16); c.curve_to(m * .44, -.04, m * .42, .06, m * .42, .14); c.close_path(); c.fill()
        c.move_to(m * .12, .30); c.curve_to(m * .16, .56, m * .30, .74, m * .52, .74); c.curve_to(m * .40, .90, m * .10, .82, 0, .56); c.line_to(0, .30); c.close_path(); c.fill()
    p.poly([(-.10, .30), (.10, .30), (.10, .70), (0, .98), (-.10, .70)]); p.fill()
    c.rectangle(-.48, .17, .96, .10); c.fill()
    c.move_to(0, -.78); c.line_to(0, .06); p.cut(.034)


def palm(p):
    c = p.c
    c.move_to(-.10, .96); c.curve_to(-.03, .50, -.03, .10, -.02, -.26); c.line_to(.06, -.26); c.curve_to(.08, .10, .10, .50, .16, .96); c.close_path(); c.fill()
    for i in range(6): y = -.02 + i * .16; c.move_to(-.12, y); c.line_to(.02, y + .05); c.line_to(.17, y)
    p.cut(.028)
    for d, l in ((0, .66), (-.62, .80), (.62, .80), (-1.22, .92), (1.22, .92), (-1.85, .82), (1.85, .82)):
        p.leaf(.02, -.28, -pi / 2 + d, l, .11, .024, .16 * ((d > 0) - (d < 0)))
    for x in (-.17, .21): p.dot(x, -.08, .085); p.fill()


def cedar(p):
    c = p.c
    c.rectangle(-.07, .60, .14, .36); c.fill()
    for y, w, h in ((.18, .98, .40), (-.16, .84, .36), (-.46, .68, .34), (-.74, .50, .32), (-.98, .30, .30)):
        c.move_to(0, y); c.curve_to(w * .25, y + h * .55, w * .7, y + h * .75, w, y + h); c.curve_to(w * .6, y + h * .90, w * .45, y + h * 1.18, w * .22, y + h); c.curve_to(w * .1, y + h * 1.2, -w * .1, y + h * 1.2, -w * .22, y + h); c.curve_to(-w * .45, y + h * 1.18, -w * .6, y + h * .90, -w, y + h); c.curve_to(-w * .7, y + h * .75, -w * .25, y + h * .55, 0, y)
        p.halo(.06)


def sun(p):
    for i in range(16):
        t = i * A / 16
        if i % 2: p.leaf(.46 * cos(t), .46 * sin(t), t, .42, .065, 0, .07)
        else: p.poly([(.46 * cos(t - .13), .46 * sin(t - .13)), (.98 * cos(t), .98 * sin(t)), (.46 * cos(t + .13), .46 * sin(t + .13))]); p.fill()
    p.dot(0, 0, .40); p.fill(); p.dot(0, 0, .31); p.cut(.035)
    p.poly(ngon(8, .22, .10)); p.cut(fill=True)


def wheat(p):
    c = p.c
    c.move_to(0, .98); c.line_to(0, -.60); p.line(.045)
    for i in range(6):
        for m in (1, -1): p.leaf(0, .30 - i * .20, -pi / 2 + m * .55, .38, .095, .02)
    p.leaf(0, -.62, -pi / 2, .38, .09, .02)
    for m in (1, -1): p.leaf(0, .86, -pi / 2 + m * .95, .56, .06, .018, m * .10)


def seal(p):
    """نجمة خماسية من خط واحد متشابك"""
    q = [(.90 * cos(-pi / 2 + i * 2 * A / 5), .90 * sin(-pi / 2 + i * 2 * A / 5)) for i in range(5)]
    p.poly(q); p.line(.15); p.poly(q); p.cut(.03)


ALL = {f.__name__: f for f in (crescent, star5, star8, star12, jasmine, edelweiss, sakura, rose, olive, laurel, oak, linden, maple, shamrock, tulip, lotus, lily, palm, cedar, sun, wheat, seal)}


def tile(name):
    p = Pen(); ALL[name](p); return p.s


def png(name, path):
    o = cairo.ImageSurface(cairo.FORMAT_ARGB32, N, N); c = cairo.Context(o)
    c.set_source_rgb(1, 1, 1); c.mask_surface(tile(name), 0, 0); o.write_to_png(path)


if __name__ == '__main__':
    os.makedirs('tiles', exist_ok=True)
    for n in ALL: png(n, f'tiles/{n}.png')
    cols = 8; rows = -(-len(ALL) // cols)
    o = cairo.ImageSurface(cairo.FORMAT_RGB24, cols * 200, rows * 220); c = cairo.Context(o); c.set_source_rgb(.07, .10, .30); c.paint()
    for i, n in enumerate(ALL):
        x, y = i % cols * 200 + 10, i // cols * 220 + 6
        c.save(); c.translate(x, y); c.scale(180 / N, 180 / N); c.set_source_rgb(.95, .82, .5); c.mask_surface(tile(n), 0, 0); c.restore()
        c.set_source_rgb(1, 1, 1); c.move_to(x + 50, y + 200); c.set_font_size(16); c.show_text(n)
    o.write_to_png('sheet.png')
