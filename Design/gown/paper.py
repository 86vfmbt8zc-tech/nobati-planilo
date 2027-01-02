"""ورق مقصوص فوق بعضه: كل زر نافذة غريبة الشكل، وفي قاعها رسمة"""
import numpy as np, skia, math
from scipy import ndimage as nd
from relief import S, svg, noise, canvas, P, over
from glyph import GLYPH, ORDER, star
C = lambda h, a=255: skia.Color(int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)
GRAIN = None
def grain(h, w):
    global GRAIN
    if GRAIN is None or GRAIN.shape != (h, w): r = np.random.default_rng(4); GRAIN = nd.gaussian_filter(r.standard_normal((h, w)), 1.1) * 2.2 + nd.gaussian_filter(r.standard_normal((h, w)), (.8, 6)) * 1.3
    return GRAIN
def sheet_(c, path, col, k=1., lift=2.2):
    """ورقة واحدة بظلّها وحافتها المضيئة"""
    sh = skia.Paint(AntiAlias=True, Color=C('000000', 130), MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, lift * k * .75)); c.save(); c.translate(0, lift * k * .8); c.drawPath(path, sh); c.restore(); c.drawPath(path, skia.Paint(AntiAlias=True, Color=C('000000', 70), MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, .5))); c.drawPath(path, skia.Paint(AntiAlias=True, Color=C(col)))
    c.save(); c.clipPath(path, skia.ClipOp.kIntersect, True); c.translate(0, .45); c.drawPath(path, skia.Paint(AntiAlias=True, Style=skia.Paint.kStroke_Style, StrokeWidth=.9, Color=C('FFFFFF', 74))); c.restore()
def radial(f, n=360):
    p = skia.Path()
    for i in range(n + 1): a = i * 2 * math.pi / n; r = f(a); (p.moveTo if i == 0 else p.lineTo)(50 + r * math.sin(a), 50 - r * math.cos(a))
    p.close(); return p
def sq(a, n): return 1 / (abs(math.cos(a)) ** n + abs(math.sin(a)) ** n) ** (1 / n)
# شكل النافذة ولونها: لا واحد يشبه الآخر
def _w(i):
    F = [lambda a: 36 + 4.5 * math.cos(3 * a) + 2 * math.cos(2 * a + 1), lambda a: 31 * sq(a + math.pi / 4, 1.5) + 11 * max(0, math.cos(a)) ** 9, lambda a: 36 + 4.6 * math.cos(2 * a + 1.9) + 2 * math.sin(3 * a), lambda a: 36 * sq(a + .28, 3.2), lambda a: 37 + 3.6 * math.cos(8 * a), lambda a: 36 + 5 * math.cos(a * 2 + .5) + 2.4 * math.cos(3 * a), lambda a: 34 + 5.5 * math.cos(6 * a), lambda a: 36.5 * sq(a - .2, 3.6) + 1.6 * math.cos(3 * a), lambda a: 37.5 * sq(a, 3) * (1 - .07 * abs(math.sin(2 * a)) ** 4), lambda a: 33 + 7 * abs(math.cos(a * 2.5)), lambda a: 36 * sq(a + .28, 3.2), lambda a: 37 * sq(a - .3, 2.800), lambda a: 38 * sq(a, 4.5 if abs(a - math.pi) < math.pi / 2 else 2) * (.92 + .14 * max(0, math.cos(a)) ** 14), lambda a: 37 * sq(a, 5) * .94, lambda a: 36.5 + 3.8 * math.cos(4 * a + .6), lambda a: 36 + 3.4 * math.cos(5 * a)]
    f = F[i]; return lambda k: radial(lambda a: k * f(a))
WIN = {k: _w(i) for i, k in enumerate(ORDER)}
_C = ['F0A58F D8563F 5A1626', 'C9B8E8 7C63BE 2A1B57', 'A9D3E6 4C97C4 123A66', 'F7C873 EE8A2B 7A1F12', 'F0B7A0 DE7A55 3B1420', 'E9B44C D9822B 163A5F', 'F7D27A E9A72F 5B2A0C', '8FC7A6 2F8F6B 0E3B36', 'F2A9B8 CF4B6E 4A1230', 'F7D27A E9A72F 7A1F12', 'D7E08A 8CAF3A 24421C', '93D6CD 23978A 0B3B40', 'A9D3E6 4C97C4 1A2A4E', 'C9B8E8 7C63BE 22184A', '8FC7A6 2F8F6B 0E3B36', 'F0B7A0 DE7A55 16233F']
RING = {k: ('F3E7CF', *_C[i].split()) for i, k in enumerate(ORDER)}
ACC = {  # القطعة الملونة فوق الورقة الكريمية
 'search': lambda c: c.drawCircle(45, 45, 11, P()), 'bell': lambda c: (c.drawCircle(50, 72, 5, P()), c.drawPath(svg('M33 56 H67 V61 H33 Z'), P())), 'list': lambda c: [c.drawCircle(70, y, 4.6, P()) for y in (33, 50, 67)], 'ticket': lambda c: c.drawCircle(42, 50, 7.5, P()), 'star': lambda c: c.drawPath(svg(star(5, 15, 6.700, y=53)), P()),
 'bus': lambda c: (c.drawCircle(38.5, 60, 5, P()), c.drawCircle(61.5, 60, 5, P())), 'train': lambda c: c.drawPath(svg('M30 52 H70 V56 H30 Z'), P()), 'home': lambda c: c.drawRoundRect(skia.Rect(43, 56, 57, 78), 3, 3, P()), 'work': lambda c: c.drawRoundRect(skia.Rect(44, 48, 56, 61), 2, 2, P()), 'layers': lambda c: c.drawPath(svg('M50 24 L78 38 L50 52 L22 38 Z'), P()), 'camera': lambda c: c.drawCircle(41, 50, 8.5, P()), 'north': lambda c: c.drawPath(svg('M50 18 L68 74 L50 63 Z'), P()), 'where': lambda c: c.drawPath(svg('M76 24 L46 54 L54 76 Z'), P()), 'heli': lambda c: c.drawPath(svg('M58 41 C61 42 62 44 62 46 L62 50 H52 V41 Z'), P()), 'swap': lambda c: c.drawPath(svg('M60 28 H66 V58 L74 56 L63 73 L52 56 L60 58 Z'), P()), 'close': lambda c: c.drawPath(svg('M50 42 L58 50 L50 58 L42 50 Z'), P()),
}
rgb = lambda h: np.float32([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
def put(o, m, col, lift=1.7):
    """ورقة من قناع: ظلّها تحتها وحافتها تلمع"""
    k = S / 100; sh = np.clip(nd.shift(nd.gaussian_filter(m, lift * k * .75), (lift * k * .8, 0), order=1) * .62 + nd.gaussian_filter(m, .5 * k) * .25, 0, 1)[..., None]; a = m[..., None]; o[..., :3] *= 1 - sh * (1 - a); rim = np.clip(m - nd.shift(m, (.55 * k, 0), order=1), 0, 1)[..., None] * .3; o[..., :3] = o[..., :3] * (1 - a) + (rgb(col) * (1 - rim) + rim) * a
def pit(k):
    """القاع والرسمة"""
    u = skia.Surface(S, S); c = u.getCanvas(); c.clear(0); c.scale(S / 100, S / 100); c.drawPath(WIN[k](1.04), skia.Paint(AntiAlias=True, Color=C(RING[k][3]))); o = u.toarray(colorType=skia.kRGBA_8888_ColorType).astype(np.float32) / 255
    f = lambda d: canvas(lambda c: (c.translate(50, 51), c.scale(.86, .86), c.translate(-50, -50), d(c))); put(o, f(GLYPH[k]), 'FBF3E2'); put(o, f(ACC[k]), {'E9B44C': 'D8563F'}.get(RING[k][2], 'E9B44C') if k != 'star' else 'D8563F', 1.3); o[..., :3] = np.clip(o[..., :3] * (1 + grain(S, S)[..., None] * .05), 0, 1); return o
def rim(k):
    """الأوراق المثقوبة فوقه"""
    u = skia.Surface(S, S); c = u.getCanvas(); c.clear(0); c.scale(S / 100, S / 100); col = RING[k]; w = WIN[k]; out = w(1.13)
    def leaf(r, x, lift): o = skia.Path(); o.addPath(out); o.addPath(w(r)); o.setFillType(skia.PathFillType.kEvenOdd); sheet_(c, o, x, lift=lift)
    c.save(); c.clipPath(out, skia.ClipOp.kIntersect, True); leaf(.80, col[2], 2.2); leaf(.90, col[1], 2.2); leaf(1., col[0], 2.2); c.restore(); a = u.toarray(colorType=skia.kRGBA_8888_ColorType).astype(np.float32); a[..., :3] = np.clip(a[..., :3] * (1 + grain(S, S)[..., None] * .05), 0, 255); return a / 255
def cut(k): o = pit(k); r = rim(k); out = np.zeros_like(o); over(out, o, 0, 0); over(out, r, 0, 0); return out
