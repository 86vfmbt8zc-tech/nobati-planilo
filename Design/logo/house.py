"""شعارات الشريط في الإعدادات، بنفس ذهب شعار خزنة: «وزارة البرمجة والتعريب» وهي من خيال صاحب التطبيق، وأقراص تطبيقاته.
لا شعار هنا لجهة حقيقية. python3 -B house.py"""
import os, sys
sys.dont_write_bytecode = True
import numpy as np
from math import cos, pi, sin
from PIL import Image, ImageDraw, ImageFilter
import antique as a
from antique import A, K, R, lerp, on, offset, ring, spline, tone, words, write


def dark(p, q, w=.0044, al=.9, close=False): p.path(q, close); p.c.set_source_rgba(0, 1, 0, al); p.c.set_line_width(w); p.c.stroke()
def solid(p, o, v, w=.0052): tone(p, o, v); dark(p, o, w, .92, True)
def sides(p, f):
    for m in (-1, 1): p.c.save(); p.c.scale(m, 1); f(m); p.c.restore()


def book(p):
    """جناحا النسر، وبينهما قلم قصب واقف على كتاب مفتوح"""
    sides(p, lambda m: a.wing(p))
    def half(m):
        cover = spline(K([(0, 1074), (90, 1022), (250, 1008), (420, 1046), (500, 1084), (500, 760), (420, 716), (250, 690), (90, 720), (0, 790)]), 8, True); solid(p, cover, .12, .006)
        for i in range(4):
            d = i * 11; dark(p, spline(K([(8, 1046 - d), (100, 996 - d), (250, 980 - d), (410, 1016 - d), (482, 1052 - d)]), 8), .0036, .7)
        page = spline(K([(4, 1006), (96, 956), (250, 940), (408, 976), (474, 1008), (474, 700), (404, 660), (250, 634), (96, 664), (4, 736)]), 8, True); solid(p, page, .94, .006); p.hold(page)
        p.brush(spline(K([(24, 740), (30, 860), (24, 1000)]), 8), .006, .050, .15, .55); p.brush(spline(K([(452, 700), (458, 840), (450, 990)]), 8), .002, .020, .35, .5); p.c.restore()
        if m < 0:                                            # صفحة البرمجة: قوسان وخط مائل
            for q in ([(196, 760), (112, 818), (196, 876)], [(334, 754), (418, 812), (334, 870)], [(238, 740), (292, 892)]): L, Q = offset(K(q), lambda _: .0125); p.path(L + Q[::-1]); p.c.set_source_rgba(0, 1, 0, .92); p.c.fill()
    sides(p, half)
    write(p, words('ض', .36), lambda x, y: (x * 1.04 + .40, y + (806 - 560) / 600), False, 0.0, .006)
    # القلم
    barrel = K([(-42, 60), (42, 60), (50, 420), (46, 600), (22, 716), (4, 790), (-4, 790), (-22, 716), (-46, 600), (-50, 420)]); solid(p, barrel, .16, .006); p.hold(barrel)
    p.brush(K([(-22, 70), (-28, 400), (-24, 590), (-8, 720)]), .010, .040, 1, 1); p.brush(K([(26, 80), (32, 400), (26, 580)]), .003, .012, .9, .8); p.c.restore()
    dark(p, K([(0, 640), (0, 784)]), .0060); solid(p, ring(0, (632 - 560) / 600, .016), .02, .003)
    for y, h in ((150, 26), (470, 30)): o = K([(-60, y), (60, y), (60, y + h), (-60, y + h)]); solid(p, o, .9, .005); dark(p, K([(-60, y + h / 2), (60, y + h / 2)]), .0036)
    cap = spline(K([(-52, 64), (-60, 26), (-30, -22), (0, -64), (30, -22), (60, 26), (52, 64)]), 8, True); solid(p, cap, .22, .006); p.hold(cap); p.brush(spline(K([(-26, 50), (-34, 18), (-6, -40)]), 8), .003, .024, 1); p.c.restore()


def lit(p, o, v, hi, w=.030):
    solid(p, o, v, .010); p.hold(o); L, Q = offset(hi, lambda _: w * .55); tone(p, L + Q[::-1], .95); p.c.restore()
def house(p):
    lit(p, [(-.62, -.22), (0, -.62), (.62, -.22)], .25, [(-.60, -.235), (0, -.565), (.60, -.235)], .05); solid(p, ring(0, -.33, .075), .95, .008)
    solid(p, [(-.60, -.22), (.60, -.22), (.60, -.12), (-.60, -.12)], .9, .008)
    for x in (-.45, -.15, .15, .45): o = [(x - .065, -.12), (x + .065, -.12), (x + .065, .40), (x - .065, .40)]; lit(p, o, .28, [(x - .028, -.10), (x - .028, .14), (x - .028, .38)], .045); dark(p, [(x + .02, -.10), (x + .02, .38)], .007, .7)
    solid(p, [(-.60, .40), (.60, .40), (.60, .50), (-.60, .50)], .9, .008); solid(p, [(-.70, .50), (.70, .50), (.70, .61), (-.70, .61)], .45, .008)
def clock(p):
    solid(p, ring(0, 0, .66, 60), .30, .010); p.hold(ring(0, 0, .66, 60)); p.brush([(cos(t) * .60, sin(t) * .60) for t in [lerp(2.6, 4.6, i / 30) for i in range(31)]], .01, .060, 1); p.c.restore(); solid(p, ring(0, 0, .53, 60), .06, .010)
    for i in range(12): t = i * A / 12; r = .40 if i % 3 == 0 else .44; q = [(cos(t) * r, sin(t) * r), (cos(t) * .50, sin(t) * .50)]; L, Q = offset(q, lambda _: .020 if i % 3 == 0 else .011); tone(p, L + Q[::-1], 1)
    for t, l, w in ((-pi / 2 - .95, .27, .030), (-pi / 2 + .62, .38, .022)): q = [(-cos(t) * .05, -sin(t) * .05), (cos(t) * l * .5, sin(t) * l * .5), (cos(t) * l, sin(t) * l)]; L, Q = offset(q, lambda z: w * (1 - .6 * z)); solid(p, L + Q[::-1], 1, .005)
    solid(p, ring(0, 0, .050), .5, .008)
def fort(p):
    def tower(x, w, y0, y1, n):
        o = [(x - w, y1), (x - w, y0)]; s = 2 * w / (2 * n - 1)
        for i in range(n): l = x - w + 2 * i * s; o += [(l, y0 - .10), (l + s, y0 - .10)] + ([(l + s, y0), (l + 2 * s, y0)] if i < n - 1 else [])
        o += [(x + w, y0), (x + w, y1)]; lit(p, o, .30, [(x - w * .55, y0 - .04), (x - w * .55, (y0 + y1) / 2), (x - w * .55, y1)], w * .34); return o
    tower(-.46, .17, -.20, .56, 3); tower(.46, .17, -.20, .56, 3); tower(0, .30, -.42, .56, 4)
    for x, y in ((-.46, .06), (.46, .06), (0, -.18)): solid(p, spline([(x - .036, y + .10), (x - .036, y), (x, y - .06), (x + .036, y), (x + .036, y + .10)], 6, True), .02, .004)
    solid(p, [(-.12, .56), (-.12, .28), (-.09, .18), (0, .11), (.09, .18), (.12, .28), (.12, .56)], .02, .008); solid(p, [(-.72, .56), (.72, .56), (.72, .65), (-.72, .65)], .85, .008)


def gold(draw, n):
    """نفس حبر الشعار لرسم مفرد"""
    keep = a.ornament, a.bird; a.ornament = lambda p: None; a.bird = lambda p: (R.seed(4), draw(p)); g, z = a.ink(n); a.ornament, a.bird = keep; return g, z
def medal(g, z, n, small, ground):
    """قرص خمري بحلقة ذهبية، والرسم في وسطه"""
    m = n * 2; yy, xx = np.mgrid[0:m, 0:m] / m * 2 - 1; r = np.hypot(xx, yy); lum = np.clip(1.10 - .55 * np.hypot(xx + .25, yy + .45), .35, 1.2)[..., None]
    c = np.array(ground, float) * lum; rim = np.clip((.955 - np.abs(r - .925) * 0 - r) * m / 2, 0, 1)
    ringy = np.clip(1.6 - np.abs(r - .865) * m / 2 / (m * .0068), 0, 1)[..., None]; c = c * (1 - ringy) + np.array((226, 194, 122), float) * ringy
    k = int(m * small); im = Image.fromarray(np.dstack([np.clip(g, 0, 255), z * 255]).astype(np.uint8), 'RGBA').resize((k, k), Image.LANCZOS); b = Image.fromarray(np.dstack([np.clip(c, 0, 255), np.clip((.985 - r) * m / 2, 0, 1) * 255]).astype(np.uint8), 'RGBA'); b.alpha_composite(im, ((m - k) // 2, (m - k) // 2)); return b.resize((n, n), Image.LANCZOS)


def asset(im, name, px, res):
    """صورة واحدة بثلاثة أضعاف، تكفي كل الهواتف"""
    d = f'{res}/Assets.xcassets/{name}.imageset'; os.makedirs(d, exist_ok=True); im.resize((px, px), Image.LANCZOS).save(f'{d}/{name.lower()}.png', optimize=True)
    open(f'{d}/Contents.json', 'w').write('{"images": [{"idiom": "universal", "filename": "' + name.lower() + '.png", "scale": "3x"}], "info": {"author": "xcode", "version": 1}}')


if __name__ == '__main__':
    res = sys.argv[1] if len(sys.argv) > 1 else '../../Resources'
    a.NAME, a.MARK, a.TALL = 'البرمجة والتعريب', 'وزارة', .114; bird = a.bird
    def center(p): R.seed(11); a.frame(p); p.c.translate(0, -.060); p.c.scale(.400, .400); book(p)
    a.bird = center; g, z = a.ink(1536); im = Image.fromarray(np.dstack([g, z * 255]).astype(np.uint8), 'RGBA'); a.bird = bird
    b = im.getchannel('A').point(lambda v: 255 * (v > 40)).getbbox(); k = max(b[2] - b[0], b[3] - b[1]) + 16; x, y = (b[0] + b[2]) // 2, (b[1] + b[3]) // 2; asset(im.crop((x - k // 2, y - k // 2, x + k // 2, y + k // 2)), 'Ministry', 390, res)
    # في القرص الصغير يكفي وسط الشعار، فيبقى واضحًا
    def alone(f, k, y): return lambda p: (p.c.translate(0, y), p.c.scale(k, k), f(p))
    for k, f, c in (('Alpha', alone(a.eagle, .80, 0), (150, 26, 32)), ('Ministry', alone(book, .84, .06), (18, 98, 72)), ('Holding', house, (28, 46, 140)), ('Miqat', clock, (18, 96, 116)), ('Hisn', fort, (86, 58, 36))): g, z = gold(f, 1024); asset(medal(g, z, 360, .84, c), 'House' + k, 192, res)
