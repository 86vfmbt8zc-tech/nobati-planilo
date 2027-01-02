"""حجر ثلج منحوت: وجوه مكسورة، وشقوق في الداخل، والرسمة محفورة بيضاء"""
import numpy as np, math, skia
from scipy import ndimage as nd
from relief import *
from glyph import GLYPH, ORDER
def ice(k):
    i = ORDER.index(k); r = np.random.default_rng(31 + i * 5); n = int(r.integers(7, 10)); A = np.sort((np.arange(n) + r.uniform(-.27, .27, n)) * 2 * np.pi / n); R = r.uniform(36, 43.5, n); V = [(50 + q * math.cos(a), 50 + q * math.sin(a)) for a, q in zip(A, R)]
    out = canvas(lambda c: c.drawPath(svg('M' + ' L'.join(f'{x:.2f} {y:.2f}' for x, y in V) + ' Z'), P())); yy, xx = np.mgrid[0:S, 0:S] * 100 / S; H = np.full((S, S), 99., np.float32)
    for j in range(n):  # كل ضلع وجه مائل، والوجه العلوي مسطّح
        (x0, y0), (x1, y1) = V[j], V[(j + 1) % n]; l = math.hypot(x1 - x0, y1 - y0); d = ((x1 - x0) * (yy - y0) - (y1 - y0) * (xx - x0)) / l; H = np.minimum(H, d * r.uniform(.55, .95))
    top = 7.2; H = np.minimum(H, top + (xx - 50) * .012 - (yy - 50) * .018); H = np.maximum(H, 0); flat = nd.gaussian_filter((H > top - .9).astype(np.float32), 2)
    H = nd.gaussian_filter(H, 1.2) + nd.gaussian_filter(noise(S, 20, 3 + i), 6) * .16 + nd.gaussian_filter(noise(S, 90, 8 + i), 2) * .03
    g = canvas(lambda c: (c.translate(50, 50), c.scale(.94, .94), c.translate(-50, -50), GLYPH[k](c))); gs = nd.gaussian_filter(g, 1.4); H -= gs * 1.9
    # الشقوق: خطوط بيضاء مكسورة في العمق
    cr = np.zeros((S, S), np.float32)
    for _ in range(4):
        x, y = V[int(r.integers(n))]; a = math.atan2(50 - y, 50 - x) + r.uniform(-.5, .5); p = [(x, y)]
        for _ in range(int(r.integers(4, 7))): a += r.uniform(-.55, .55); q = r.uniform(5, 11); x += math.cos(a) * q; y += math.sin(a) * q; p.append((x, y))
        cr = np.maximum(cr, canvas(lambda c: c.drawPath(svg('M' + ' L'.join(f'{a:.2f} {b:.2f}' for a, b in p)), P(.7))))
    bub = canvas(lambda c: [c.drawCircle(*r.uniform(18, 82, 2), r.uniform(.3, .9), P()) for _ in range(26)]); t = np.clip((yy - 12) / 76, 0, 1)[..., None]; deep = np.float32((.16, .48, .74)) * (1 - t) + np.float32((.045, .22, .50)) * t; cl = nd.gaussian_filter(noise(S, 7, 40 + i), 8)[..., None]; c = deep * (1 + cl * .22); edge = 1 - np.clip(dist(out) / 3.2, 0, 1); w = np.clip(nd.gaussian_filter(cr, .7) * .5 * (1 - gs) + bub * .35 + edge ** 2 * .55, 0, 1)[..., None]; c = c * (1 - w) + w * np.float32((.80, .92, 1.)); c = c * (1 - gs[..., None] * .96) + gs[..., None] * .96 * np.float32((.93, .97, 1.))
    o = shade(H, nd.gaussian_filter(out, .7), c, rough=.07, sss=.55, scale=8.5, amb=.44, ao=.5); o[..., :3] += (edge ** 3)[..., None] * .12; o[..., 3] *= .93 + .07 * np.clip(edge + gs, 0, 1); return tone(o)
