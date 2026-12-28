"""شعار خزنة: نسر بجناحين مرفوعين، على صدره درع فيه مفتاح الخزنة. رسم أصلي، ليس شعار أي دولة"""
import sys
from math import atan2, cos, hypot, pi, sin

import cairocffi as cairo

A = 2 * pi
GOLD = [(0, (1.0, .955, .80)), (.35, (.945, .80, .47)), (.72, (.80, .60, .27)), (1, (.60, .40, .15))]
PALE = [(0, (1.0, .98, .90)), (.45, (.98, .88, .60)), (1, (.80, .60, .28))]
LINE = (.13, .085, .05)


def lerp(a, b, t): return a + (b - a) * t
def bz(p, t):
    f = [(1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3]; return sum(f[i] * p[i][0] for i in range(4)), sum(f[i] * p[i][1] for i in range(4))


class Pen:
    def __init__(s, n, back=None):
        s.n = n; s.s = cairo.ImageSurface(cairo.FORMAT_ARGB32, n, n); s.c = c = cairo.Context(s.s)
        c.scale(n / 2, n / 2); c.translate(1, 1); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND)

    def paint(s, stops, x0, y0, x1, y1, line=.0055, tone=LINE):
        c = s.c; g = cairo.LinearGradient(x0, y0, x1, y1)
        for t, k in stops: g.add_color_stop_rgb(t, *k)
        c.set_source(g); c.fill_preserve()
        if line: c.set_source_rgb(*tone); c.set_line_width(line); c.stroke()
        else: c.new_path()

    def feather(s, x, y, a, l, w, stops=GOLD, bend=0.0, cuts=0, line=.0055, tip=.5):
        """ريشة: عمود في وسطها، وطرف مدبب، وشقوق على حافتها"""
        c = s.c; c.save(); c.translate(x, y); c.rotate(a)
        def form(): c.move_to(0, -w * .30); c.curve_to(l * .25, -w * 1.05, l * .74, -w * 1.02 + bend * .7, l, bend); c.curve_to(l * .88, w * tip + bend, l * .45, w * 1.0, 0, w * .34); c.close_path()
        form(); s.paint(stops, 0, -w, l, w * .8, line); form(); c.clip()
        c.move_to(l * .02, 0); c.curve_to(l * .35, -w * .06, l * .7, bend * .55 - w * .10, l * .95, bend * .96); c.set_source_rgba(*LINE, .72); c.set_line_width(line * .8); c.stroke()
        for i in range(cuts):
            t = .42 + i * .5 / max(cuts, 1); c.move_to(l * t, bend * t * t - w * .05); c.line_to(l * (t + .10), bend * t * t + w * .74); c.set_source_rgba(*LINE, .42); c.set_line_width(line * .62); c.stroke()
            c.move_to(l * t, bend * t * t - w * .05); c.line_to(l * (t + .10), bend * t * t - w * .84); c.set_source_rgba(1, .97, .85, .40); c.stroke()
        c.restore()


def wing(p):
    """الجناح الأيمن. نرسم الريش من الخارج إلى الجسم، ثم الصفوف الأقصر فوقه"""
    arm = [(.13, -.20), (.24, -.44), (.40, -.60), (.60, -.66)]
    # القوادم: تفتح كالمروحة من الأعلى إلى الأسفل
    n = 13
    for i in range(n):
        t = i / (n - 1); x, y = bz(arm, lerp(1, .10, t ** .92)); a = lerp(-1.02, 1.50, t ** .80); l = lerp(.40, .57, sin(min(1, t * 1.25) * pi / 2)) * (1 - .20 * max(0, t - .72) / .28); p.feather(x, y, a, l, .056, bend=.030 - .05 * t, cuts=5)
    n = 11
    for i in range(n):
        t = i / (n - 1); x, y = bz(arm, lerp(.98, .12, t)); a = lerp(-.92, 1.52, t ** .82); p.feather(x, y, a, lerp(.235, .335, sin(t * pi * .72)), .043, PALE, bend=.02 - .03 * t, cuts=3, line=.005)
    n = 10
    for i in range(n):
        t = i / (n - 1); x, y = bz(arm, lerp(.97, .14, t)); a = lerp(-.80, 1.55, t ** .85); p.feather(x, y, a, lerp(.135, .185, sin(t * pi * .7)), .037, GOLD, cuts=0, line=.0048)
    # عظم الجناح
    c = p.c; c.move_to(.085, -.19); c.curve_to(.16, -.42, .33, -.68, .60, -.722); c.curve_to(.665, -.725, .69, -.68, .655, -.652); c.curve_to(.625, -.632, .60, -.652, .612, -.672); c.curve_to(.40, -.60, .28, -.42, .205, -.16); c.close_path(); p.paint(PALE, .1, -.6, .45, -.3, .0065)
    for k in range(7):
        x, y = bz([(.13, -.21), (.21, -.44), (.36, -.61), (.57, -.69)], .10 + k * .125); c.new_sub_path(); c.arc(x, y, .012, 0, A); c.set_source_rgb(.62, .42, .17); c.fill_preserve(); c.set_source_rgb(*LINE); c.set_line_width(.004); c.stroke()


def tail(p):
    for a, l in ((.62, .33), (-.62, .33), (.42, .385), (-.42, .385), (.22, .42), (-.22, .42), (0, .44)): p.feather(sin(a) * .03, .36, pi / 2 - a, l, .055, bend=0, cuts=5, tip=1.0)
    for a in (.36, -.36, .13, -.13): p.feather(sin(a) * .04, .33, pi / 2 - a, .19, .046, PALE, cuts=2, tip=1.0)


def leg(p, hold=True):
    c = p.c
    for i in range(5): t = i / 4; p.feather(.085 + t * .10, .26 - abs(t - .5) * .02, lerp(1.35, .86, t), .22, .040, GOLD if i % 2 else PALE, cuts=0, line=.005, tip=.9)
    c.move_to(.205, .40); c.line_to(.262, .505); c.line_to(.300, .485); c.line_to(.255, .385); c.close_path(); p.paint(PALE, .2, .4, .3, .5, .0055)
    for a, l in ((2.25, .095), (1.45, .110), (.80, .115), (.10, .095)):
        x, y = .282, .497; c.save(); c.translate(x, y); c.rotate(a); c.move_to(0, -.019); c.curve_to(l * .4, -.030, l * .8, -.026, l, .002); c.curve_to(l * 1.16, .022, l * 1.14, .048, l * 1.02, .066); c.curve_to(l * 1.02, .034, l * .86, .022, l * .7, .020); c.curve_to(l * .4, .024, l * .2, .022, 0, .018); c.close_path(); p.paint(PALE, 0, -.03, l, .05, .005); c.restore()


def body(p):
    c = p.c
    c.move_to(0, -.40); c.curve_to(.13, -.36, .215, -.20, .20, .02); c.curve_to(.19, .20, .12, .34, 0, .42); c.curve_to(-.12, .34, -.19, .20, -.20, .02); c.curve_to(-.215, -.20, -.13, -.36, 0, -.40); c.close_path(); p.paint(GOLD, -.2, -.3, .2, .4, .007)
    # ريش الصدر كالقشور
    for r in range(11):
        y = .36 - r * .066; w = .19 * (1 - ((y + .02) / .47) ** 2) ** .5 if abs((y + .02) / .47) < 1 else 0; k = max(1, int(w / .030))
        for i in range(-k, k + 1):
            if (i + r) % 2: continue
            x = i * w / (k + .3); q = .030; c.move_to(x - q, y - .055); c.curve_to(x - q * 1.2, y - .01, x - q * .5, y + .022, x, y + .034); c.curve_to(x + q * .5, y + .022, x + q * 1.2, y - .01, x + q, y - .055); c.close_path(); p.paint(PALE if r % 2 else GOLD, x - q, y - .05, x + q, y + .05, .0042)


def head(p):
    """رأس ينظر إلى اليمين: منقار معقوف، وحاجب شديد، وريش عنق مشعث"""
    c = p.c
    for i, (x, y, a, l) in enumerate([(-.098, -.36, 1.92, .20), (.088, -.37, 1.20, .19), (-.066, -.35, 1.76, .215), (.060, -.355, 1.38, .21), (-.030, -.345, 1.64, .22), (.028, -.345, 1.50, .22), (0, -.34, 1.57, .225)]): p.feather(x, y, a, l, .036, PALE if i % 2 else GOLD, cuts=0, line=.005, tip=.9)
    for x, y, a, l in ((-.085, -.625, 2.42, .115), (-.100, -.575, 2.30, .125), (-.106, -.520, 2.18, .135), (-.108, -.465, 2.06, .145), (-.104, -.410, 1.94, .155)): p.feather(x + .035, y - .02, a, l, .034, GOLD, cuts=0, line=.005, tip=.8)
    c.move_to(-.105, -.39); c.curve_to(-.150, -.50, -.140, -.655, -.035, -.690); c.curve_to(.045, -.712, .105, -.690, .135, -.645); c.curve_to(.135, -.60, .12, -.565, .098, -.535); c.curve_to(.085, -.49, .10, -.44, .115, -.385); c.curve_to(.04, -.345, -.05, -.345, -.105, -.39); c.close_path(); p.paint(PALE, -.12, -.68, .10, -.38, .0065)
    for (x, y, a, l) in [(-.070, -.455, 1.80, .105), (.070, -.455, 1.44, .10), (-.036, -.448, 1.70, .11), (.036, -.448, 1.50, .11), (0, -.445, 1.59, .115)]: p.feather(x, y, a, l, .024, GOLD, cuts=0, line=.0042, tip=.9)
    for (x, y, l) in [(-.078, -.535, .045), (-.050, -.510, .045), (-.020, -.500, .045), (.012, -.505, .045), (-.090, -.585, .04), (-.060, -.560, .04), (-.030, -.548, .04)]: c.move_to(x - .012, y); c.curve_to(x - .010, y + l * .6, x + .004, y + l * .8, x + .010, y + l); c.set_source_rgba(*LINE, .42); c.set_line_width(.0042); c.stroke()
    # المنقار
    c.move_to(.092, -.672); c.curve_to(.165, -.690, .235, -.650, .238, -.580); c.curve_to(.238, -.548, .226, -.520, .208, -.500); c.curve_to(.208, -.535, .196, -.562, .165, -.572); c.curve_to(.140, -.578, .115, -.572, .092, -.566); c.curve_to(.080, -.60, .080, -.64, .092, -.672); c.close_path(); p.paint([(0, (1, .93, .66)), (.5, (.93, .70, .28)), (1, (.62, .38, .10))], .1, -.68, .2, -.5, .0065)
    c.move_to(.094, -.566); c.curve_to(.125, -.572, .155, -.566, .176, -.548); c.curve_to(.165, -.525, .130, -.520, .098, -.534); c.close_path(); p.paint([(0, (.90, .66, .26)), (1, (.60, .36, .10))], .1, -.56, .15, -.52, .0055)
    c.save(); c.translate(.128, -.628); c.scale(1, .6); c.new_sub_path(); c.arc(0, 0, .009, 0, A); c.restore(); c.set_source_rgb(*LINE); c.fill()
    # العين والحاجب
    c.new_sub_path(); c.arc(.043, -.622, .0205, 0, A); c.set_source_rgb(.99, .80, .30); c.fill_preserve(); c.set_source_rgb(*LINE); c.set_line_width(.006); c.stroke(); c.new_sub_path(); c.arc(.047, -.621, .0105, 0, A); c.fill()
    c.move_to(-.035, -.668); c.curve_to(.01, -.672, .06, -.660, .100, -.630); c.curve_to(.07, -.638, .02, -.645, -.030, -.640); c.close_path(); p.paint(GOLD, 0, -.67, .06, -.63, .0055)
    c.move_to(.000, -.590); c.curve_to(.03, -.580, .06, -.582, .085, -.592); c.set_source_rgba(*LINE, .7); c.set_line_width(.0045); c.stroke()


def shield(p, s=1.0, y=.0):
    """درع أزرق ملكي بحافة ذهبية، فيه مفتاح مقبضه نجمة مثمنة"""
    c = p.c; c.save(); c.translate(0, y); c.scale(s, s)
    def form(k):
        w, t, b = .168 * k, -.185 * k, .245 * k
        c.move_to(-w, t); c.curve_to(-w * .55, t - .022 * k, -w * .2, t - .020 * k, 0, t + .004); c.curve_to(w * .2, t - .020 * k, w * .55, t - .022 * k, w, t); c.curve_to(w * 1.06, t + .20 * k, w * .92, b * .62, 0, b); c.curve_to(-w * .92, b * .62, -w * 1.06, t + .20 * k, -w, t); c.close_path()
    form(1.0); p.paint(PALE, -.17, -.18, .17, .22, .0075); form(.885); p.paint([(0, (.16, .25, .66)), (.5, (.075, .125, .45)), (1, (.03, .05, .24))], -.1, -.18, .1, .22, .005)
    c.save(); form(.885); c.clip()
    for i in range(28): t = i * A / 28; c.move_to(0, -.062); c.line_to(cos(t) * .5, -.062 + sin(t) * .5); c.set_source_rgba(.95, .83, .55, .16); c.set_line_width(.003); c.stroke()
    c.restore()
    # النجمة: مقبض المفتاح
    def st(r, r2, k=8, o=0): [(c.line_to if i else c.move_to)(q * cos(o + i * pi / k), -.062 + q * sin(o + i * pi / k)) for i in range(2 * k) for q in [r if i % 2 == 0 else r2]]; c.close_path()
    c.rectangle(-.0125, .0, .025, .158); p.paint(PALE, -.012, 0, .012, .15, .0045)
    for yy, w in ((.098, .042), (.132, .054)): c.rectangle(.010, yy, w, .020); p.paint(PALE, 0, yy, w, yy + .02, .0045)
    c.rectangle(-.022, .012, .044, .014); p.paint(GOLD, -.02, .01, .02, .03, .0045)
    st(.092, .070); p.paint(PALE, -.09, -.15, .09, .03, .0055); st(.061, .0467); c.set_source_rgb(.06, .10, .38); c.fill_preserve(); c.set_source_rgb(*LINE); c.set_line_width(.0035); c.stroke()
    c.new_sub_path(); c.arc(0, -.074, .0195, 0, A); c.set_source_rgb(1, .93, .70); c.fill(); c.move_to(-.0085, -.066); c.line_to(.0085, -.066); c.line_to(.0155, -.026); c.line_to(-.0155, -.026); c.close_path(); c.fill()
    c.restore()


def eagle(p):
    c = p.c; tail(p)
    for m in (1, -1): c.save(); c.scale(m, 1); wing(p); c.restore()
    for m in (1, -1): c.save(); c.scale(m, 1); leg(p); c.restore()
    body(p); c.save(); c.translate(0, -.36); c.scale(.90, .90); c.translate(0, .36); head(p); c.restore(); shield(p, 1.0, .02)


def branch(p, m, r=.86, a0=.62, a1=2.05, n=11, size=.115):
    """غصن زيتون يحيط من الأسفل"""
    c = p.c; c.save(); c.scale(m, 1); c.new_sub_path(); c.arc(0, 0, r, pi / 2 - a1 + .12, pi / 2 - a0 * .25); c.set_source_rgb(.72, .53, .24); c.set_line_width(.012); c.stroke()
    for i in range(n):
        t = i / (n - 1); a = pi / 2 - lerp(a0 * .45, a1, t); x, y = r * cos(a), r * sin(a); d = a - pi / 2
        for k in (1, -1): p.feather(x, y, d + k * .55, size * (1 - .25 * t), .024, GOLD if k > 0 else PALE, cuts=0, line=.0045, tip=1.0)
        if i % 3 == 1: c.new_sub_path(); c.arc(x + cos(a) * .045, y + sin(a) * .045, .019, 0, A); p.paint(PALE, x, y - .02, x, y + .06, .0045)
    c.restore()


def ribbon(p, text, y=.70, w=.62, face=((.16, .25, .66), (.05, .09, .36))):
    """شريط مطوي باسم خزنة"""
    c = p.c
    for m in (1, -1):
        c.save(); c.scale(m, 1)
        c.move_to(w * .74, y - .03); c.curve_to(w * .90, y - .10, w * 1.04, y - .12, w * 1.22, y - .16); c.line_to(w * 1.13, y - .070); c.line_to(w * 1.24, y + .005); c.curve_to(w * 1.05, y + .02, w * .92, y + .05, w * .74, y + .11); c.close_path(); p.paint(GOLD, w * .7, y, w * 1.2, y - .1, .007)
        c.move_to(w * .74, y + .11); c.line_to(w * .84, y + .055); c.line_to(w * .84, y - .03); c.close_path(); p.paint([(0, (.45, .29, .10)), (1, (.32, .20, .07))], w * .7, y, w * .8, y, .006); c.restore()
    def band(d):
        a, b = y - .075 + d, y + .085 - d; q = w * .84 - d
        c.move_to(-q, a); c.curve_to(-q * .5, a + .085, q * .5, a + .085, q, a); c.line_to(q, b); c.curve_to(q * .5, b + .085, -q * .5, b + .085, -q, b); c.close_path()
    band(0); p.paint(PALE, -w, y - .1, w, y + .1, .0075); band(.016); g = cairo.LinearGradient(0, y - .08, 0, y + .14); g.add_color_stop_rgb(0, *face[0]); g.add_color_stop_rgb(1, *face[1]); c.set_source(g); c.fill_preserve(); c.set_source_rgb(*LINE); c.set_line_width(.004); c.stroke()


def rays(p, x=0, y=-.05, r0=.1, n=72, a=.10, tone=(.95, .83, .55)):
    c = p.c
    for i in range(n):
        t = i * A / n; c.move_to(x + r0 * cos(t), y + r0 * sin(t)); c.line_to(x + 2 * cos(t), y + 2 * sin(t)); c.set_source_rgba(*tone, a); c.set_line_width(.004); c.stroke()


if __name__ == '__main__':
    p = Pen(1400); c = p.c; c.set_source_rgb(.055, .095, .36); c.paint(); c.save(); c.scale(.95, .95); eagle(p); c.restore(); p.s.write_to_png(sys.argv[1] if len(sys.argv) > 1 else 'eagle.png')
