"""شعار ميقات: ساعة بأرقام عربية بين جناحين، حولها غار، و«ميقات» على التاج و«ألفا» على الراية.
الذهب نفسه من antique.py (شعار خزنة)، والقماش بترولي. العقربان في صورتين وحدهما ليدورا إلى الوقت الحقيقي.
python3 -B crest.py مجلد_الصور"""
import colorsys
import os
import sys
sys.dont_write_bytecode = True
from math import cos, pi, sin

import numpy as np
from PIL import Image, ImageFilter

import antique as a
from antique import A, K, R, lerp, offset, ring, spline, tone, words, write

DIAL = .790                                   # نصف قطر الساعة في مساحة الوسط


def dark(p, q, w=.0044, al=.9, close=False): p.path(q, close); p.c.set_source_rgba(0, 1, 0, al); p.c.set_line_width(w); p.c.stroke()
def solid(p, o, v, w=.0052): tone(p, o, v); dark(p, o, w, .92, True)
def bar(p, t, r0, r1, w, v, line=.0): q = [(cos(t) * r0, sin(t) * r0), (cos(t) * r1, sin(t) * r1)]; L, Q = offset(q, lambda _: w); o = L + Q[::-1]; tone(p, o, v); dark(p, o, line, .9, True) if line else None


def carve(p, W, x, y):
    """رقم محفور بلون الظل"""
    c = p.c; c.new_path(); [([(c.line_to if i else c.move_to)(u + x, v + y) for i, (u, v) in enumerate(q)], c.close_path()) for q in W]; c.set_source_rgb(0, 1, 0); c.set_line_width(.0060); c.stroke_preserve(); c.fill()
def face(p):
    """الإطار ثلاث حلقات، والوجه فاتح وعليه الأرقام محفورة"""
    solid(p, ring(0, 0, DIAL, 120), .22, .010)
    p.hold(ring(0, 0, DIAL, 120)); p.brush([(cos(t) * DIAL * .955, sin(t) * DIAL * .955) for t in [lerp(2.35, 4.85, i / 40) for i in range(41)]], .012, .040, 1); p.brush([(cos(t) * DIAL * .955, sin(t) * DIAL * .955) for t in [lerp(-.35, .95, i / 30) for i in range(31)]], .004, .020, .85, .8); p.c.restore()
    for i in range(72): t = i * A / 72; tone(p, ring(cos(t) * DIAL * .868, sin(t) * DIAL * .868, .0135, 12), .95); dark(p, ring(cos(t) * DIAL * .868, sin(t) * DIAL * .868, .0135, 12), .0030, .7, True)
    solid(p, ring(0, 0, DIAL * .820, 120), .30, .008); solid(p, ring(0, 0, DIAL * .782, 120), .95, .009); p.hold(ring(0, 0, DIAL * .782, 120))
    for t0, t1, w in ((2.5, 4.4, .05), (-.4, .9, .035)): p.brush([(cos(t) * DIAL * .70, sin(t) * DIAL * .70) for t in [lerp(t0, t1, i / 30) for i in range(31)]], .004, w, .70, .5)
    p.c.restore()
    for i in range(60): t = i * A / 60; big = i % 5 == 0; bar(p, t, DIAL * (.690 if big else .712), DIAL * .752, .0060 if big else .0026, 0); q = [(cos(t) * DIAL * r, sin(t) * DIAL * r) for r in ((.690 if big else .712), .752)]; dark(p, q, .0120 if big else .0055, .95)
    for i, n in enumerate('١٢ ١ ٢ ٣ ٤ ٥ ٦ ٧ ٨ ٩ ١٠ ١١'.split()):
        t = -pi / 2 + i * A / 12; x, y = cos(t) * DIAL * .555, sin(t) * DIAL * .555; carve(p, words(n[::-1], DIAL * (.150 if len(n) > 1 else .166 if n != '٥' else .140)), x, y)
    dark(p, ring(0, 0, DIAL * .395, 90), .0034, .55, True); dark(p, ring(0, 0, DIAL * .372, 90), .0022, .45, True)
    for i in range(24): t = i * A / 24; dark(p, [(cos(t) * DIAL * .10, sin(t) * DIAL * .10), (cos(t) * DIAL * .345, sin(t) * DIAL * .345)], .0020, .28)


def hand(p, t, long):
    """عقرب بريشة في طرفه، لونه لون الظل ليُقرأ فوق الوجه الفاتح"""
    p.c.save(); p.c.rotate(t); l, w = (DIAL * .640, .0165) if long else (DIAL * .430, .0240)
    o = spline([(-w * .5, .085), (-w * .62, .02), (-w * .50, -l * .40), (-w * .55, -l * .55), (-w * 1.9, -l * .66), (-w * 1.15, -l * .80), (0, -l), (w * 1.15, -l * .80), (w * 1.9, -l * .66), (w * .55, -l * .55), (w * .50, -l * .40), (w * .62, .02), (w * .5, .085)], 8, True)
    p.path(o); p.c.set_source_rgb(0, 1, 0); p.c.fill(); L, Q = offset([(-w * .10, -.02), (-w * .10, -l * .45)], lambda _: w * .16); tone(p, L + Q[::-1], .9); p.c.restore()
def boss(p): solid(p, ring(0, 0, .044, 40), .25, .006); tone(p, ring(-.008, -.009, .020, 24), 1)


def center(hands=None, wings=True):
    def draw(p):
        R.seed(11); a.frame(p); p.c.translate(0, -.052); p.c.scale(.420, .420)
        if wings:
            for m in (-1, 1): p.c.save(); p.c.translate(m * .060, -.085); p.c.scale(m, 1); a.wing(p); p.c.restore()
        p.c.translate(0, .070); face(p)
        if hands: hand(p, hands[0] * A, False); hand(p, hands[1] * A, True)
        boss(p)
    return draw


def gold(g):
    """ذهب أصفى من البرتقالي: الدرجة نحو الأصفر قليلًا، والتشبع أقل"""
    x = np.clip(g, 0, 255) / 255; mx, mn = x.max(-1), x.min(-1); d = np.maximum(mx - mn, 1e-5); r, gg, b = x[..., 0], x[..., 1], x[..., 2]; h = np.where(mx == r, ((gg - b) / d) % 6, np.where(mx == gg, (b - r) / d + 2, (r - gg) / d + 4)) / 6; s = d / np.maximum(mx, 1e-5)
    h = h + (.118 - h) * .62; s = s * .80; v = np.clip(mx * 1.08 + .02, 0, 1); i = np.floor(h * 6).astype(int) % 6; f = h * 6 - np.floor(h * 6); p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    return np.stack([np.choose(i, c) for c in ([v, q, p, p, t, v], [t, v, v, q, p, p], [p, p, t, v, v, q])], -1) * 255


def cloth(n=a.N):
    """قماش بترولي بنفس نسيج قماش خزنة"""
    yy, xx = np.mgrid[0:n, 0:n] / n; d = np.hypot(xx - .5, yy - .5); g = a.noise(n, n // 3, 1) * .6 + a.noise(n, n // 6, 2) * .5; m = 1.06 - .22 * d + .050 * g + .022 * a.noise(n, 5, 3) + .018 * a.noise(n, 26, 4)
    return np.clip(np.array((9, 66, 82), float) * m[..., None] + np.array((5, 12, 14), float) * np.clip(g, 0, 2)[..., None] * .7, 0, 255)


def pack(g, al): return Image.fromarray(np.dstack([np.clip(gold(g), 0, 255), np.clip(al, 0, 1)[..., None] * 255]).astype(np.uint8), 'RGBA')
def alone(draw, n):
    """العقرب وحده: بلا غار ولا تاج"""
    keep = a.ornament, a.bird; a.ornament, a.bird = (lambda p: None), draw; g, z = a.ink(n); a.ornament, a.bird = keep; return pack(g, z)


def asset(im, name, px, res, jpg=False):
    d = f'{res}/{name}.imageset'; os.makedirs(d, exist_ok=True); f = name.lower() + ('.jpg' if jpg else '.png'); im = im.resize((px, px), Image.LANCZOS) if im.width != px else im
    im.convert('RGB').save(f'{d}/{f}', quality=86) if jpg else im.save(f'{d}/{f}', optimize=True)
    open(f'{d}/Contents.json', 'w').write('{"images": [{"idiom": "universal", "filename": "' + f + '", "scale": "3x"}], "info": {"author": "xcode", "version": 1}}')


SIDE = 990
if __name__ == '__main__':
    res = sys.argv[1] if len(sys.argv) > 1 else '../App/Assets.xcassets'; a.MARK = 'ميقات'; n = a.N
    a.bird = center((10 / 12 + 9 / 720, 9 / 60)); full = pack(*a.ink(n)); a.bird = center(); bare = pack(*a.ink(n))
    b = bare.getchannel('A').point(lambda v: 255 * (v > 40)).getbbox(); s = max(b[2] - b[0], b[3] - b[1]) + 40; x, y = (b[0] + b[2]) // 2, (b[1] + b[3]) // 2; box = (x - s // 2, y - s // 2, x + s // 2, y + s // 2)
    asset(full.crop(box), 'Crest', SIDE, res); asset(bare.crop(box), 'CrestBare', SIDE, res)
    # مركز الساعة داخل الصورة، والعقربان في مربع يتوسطه المركز
    k = n / 2; cy = (1 + -.026 + .93 * (-.052 + .420 * .070)) * k; r = int(.93 * .420 * DIAL * k)
    for name, draw in (('HandHour', lambda p: (a.frame(p), p.c.translate(0, -.052), p.c.scale(.420, .420), p.c.translate(0, .070), hand(p, 0, False))), ('HandMinute', lambda p: (a.frame(p), p.c.translate(0, -.052), p.c.scale(.420, .420), p.c.translate(0, .070), hand(p, 0, True)))): h = alone(draw, n).crop((int(k - r), int(cy - r), int(k + r), int(cy + r))); asset(h, name, 300, res)
    print('center', round((cy - box[1]) / s, 4), 'x', round((k - box[0]) / s, 4), 'radius', round(r / s, 4))
    c = Image.fromarray(cloth().astype(np.uint8)); asset(c.resize((1024, 1024), Image.LANCZOS), 'Cloth', 1024, res, True)
