"""إشارات خريطة المواصلات: ستة عشر رسمًا بسيطًا في مربع مئة، يلبسها كل شكل بمادته"""
import skia, math
from relief import P, svg
def st(c, d, w): c.drawPath(svg(d), P(w))
def fl(c, d): c.drawPath(svg(d), P())
def circ(c, x, y, r, w=0): c.drawCircle(x, y, r, P(w))
def rr(c, a, b, d, e, r): c.drawRoundRect(skia.Rect(a, b, d, e), r, r, P())
def cut(c, f): c.saveLayer(None, skia.Paint(BlendMode=skia.BlendMode.kDstOut)); f(); c.restore()
def star(n, R, r, x=50, y=50, t=0): return 'M' + ' L'.join(f'{x + (R if i % 2 == 0 else r) * math.sin(i * math.pi / n + t):.2f} {y - (R if i % 2 == 0 else r) * math.cos(i * math.pi / n + t):.2f}' for i in range(2 * n)) + ' Z'
GLYPH = {
 'close': lambda c: (st(c, 'M34 34 L66 66 M66 34 L34 66', 7)),
 'layers': lambda c: (fl(c, 'M50 24 L78 38 L50 52 L22 38 Z'), st(c, 'M24 51 L50 64 L76 51', 5), st(c, 'M24 63 L50 76 L76 63', 5)),
 'where': lambda c: fl(c, 'M76 24 L24 46 L46 54 L54 76 Z'),
 'camera': lambda c: (rr(c, 22, 34, 60, 66, 7), fl(c, 'M64 46 L79 36 V64 L64 54 Z')),
 'north': lambda c: (fl(c, 'M50 18 L68 74 L50 63 L32 74 Z')),
 'search': lambda c: (circ(c, 45, 45, 15, 5.8), st(c, 'M57 57 L71 71', 7)),
 'bell': lambda c: (fl(c, 'M50 26 C62 26 66 35 66 45 C66 56 69 60 74 65 H26 C31 60 34 56 34 45 C34 35 38 26 50 26 Z'), circ(c, 50, 72, 5), circ(c, 50, 24, 4)),
 'list': lambda c: [(circ(c, 70, y, 4.6), st(c, f'M28 {y} H56', 6)) for y in (33, 50, 67)],
 'ticket': lambda c: (rr(c, 20, 33, 80, 67, 6), cut(c, lambda: (circ(c, 20, 50, 7), circ(c, 80, 50, 7), [circ(c, 60, y, 1.9) for y in (38, 44, 50, 56, 62)]))),
 'star': lambda c: fl(c, star(5, 28, 12.5, y=53)),
 'bus': lambda c: (rr(c, 29, 24, 71, 69, 8), rr(c, 34, 66, 42, 77, 2), rr(c, 58, 66, 66, 77, 2), cut(c, lambda: (rr(c, 35, 31, 65, 49, 3), circ(c, 38.5, 59, 3.1), circ(c, 61.5, 59, 3.1)))),
 'train': lambda c: (fl(c, 'M50 22 C66 22 70 30 70 40 V60 C70 66 66 70 60 70 H40 C34 70 30 66 30 60 V40 C30 30 34 22 50 22 Z'), st(c, 'M40 70 L32 80 M60 70 L68 80', 5), cut(c, lambda: (rr(c, 37, 33, 63, 49, 4), circ(c, 40, 59, 3.1), circ(c, 60, 59, 3.1)))),
 'home': lambda c: (fl(c, 'M50 22 L79 48 H71 V76 H29 V48 H21 Z'), cut(c, lambda: rr(c, 43, 56, 57, 78, 3))),
 'work': lambda c: (rr(c, 22, 38, 78, 73, 6), st(c, 'M40 38 V31 C40 28 42 27 44 27 H56 C58 27 60 28 60 31 V38', 5), cut(c, lambda: (st(c, 'M22 54 H78', 3), rr(c, 46, 50, 54, 59, 2)))),
 'swap': lambda c: (st(c, 'M37 72 V30 M26 41 L37 29 L48 41', 6), st(c, 'M63 28 V70 M52 59 L63 71 L74 59', 6)),
 'heli': lambda c: (fl(c, 'M30 46 C38 36 56 36 62 46 L86 48 V53 L62 58 C56 68 36 68 28 58 C26 53 27 49 30 46 Z'), st(c, 'M22 30 H74 M48 30 V40 M34 74 H62', 4.600)),
}
ORDER = list(GLYPH)
