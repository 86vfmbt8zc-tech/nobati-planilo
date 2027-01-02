import numpy as np, math
from scipy import ndimage as nd
from relief import *
from glyph import GLYPH, ORDER
def blob(seed, drips=()):
    """بقعة شمع: لا واحدة تشبه الأخرى"""
    r = np.random.default_rng(seed); t = np.linspace(0, 2 * np.pi, S * 4, endpoint=False); q = sum(r.uniform(.3, 1) / (k ** 1.1) * np.sin(k * t + r.uniform(0, 7)) for k in range(2, 9)); q = 37.5 + q / np.abs(q).max() * 4.4
    yy, xx = np.mgrid[0:S, 0:S] * 100 / S; a = np.arctan2(yy - 48, xx - 50) % (2 * np.pi); rad = np.hypot(xx - 50, yy - 48); m = (rad < q[(a / (2 * np.pi) * len(t)).astype(int) % len(t)]).astype(np.float32)
    for x, l, w in drips: m = np.maximum(m, canvas(lambda c: (c.drawLine(x, 60, x, 82 + l, P(w)), c.drawCircle(x, 82 + l, w * .66, P()))))
    f = nd.gaussian_filter(m, S * .012); return (f > .5).astype(np.float32)
def seed(k):
    i = ORDER.index(k); r = np.random.default_rng(70 + i); return 100 + i * 7, [(float(r.uniform(30, 70)), float(r.uniform(1, 9)), float(r.uniform(5, 7.5))) for _ in range(int(r.integers(0, 3)))]
def wax(k, col=(.34, .008, .014)):
    sd, dr = seed(k); m = blob(sd, dr); H = dome(m, 9) * 5.2 + nd.gaussian_filter(noise(S, 14, sd), 4) * .22; disc = canvas(lambda c: c.drawCircle(50, 48, 27.5, P())); rim = canvas(lambda c: c.drawCircle(50, 48, 27.5, P(1.6))); H = H * (1 - nd.gaussian_filter(disc, 5)) + (2.5 + nd.gaussian_filter(noise(S, 30, sd + 1), 3) * .06) * nd.gaussian_filter(disc, 5); H += nd.gaussian_filter(rim, 3.5) * .9
    g = canvas(lambda c: (c.translate(50, 48), c.scale(.8, .8), c.translate(-50, -50), GLYPH[k](c))); H += dome(g, 2.6) * 1.9 * (g > .3); dots = canvas(lambda c: [c.drawCircle(50 + 24.6 * math.cos(a), 48 + 24.6 * math.sin(a), .62, P()) for a in np.arange(0, 6.28, 6.2832 / 40)]); H += nd.gaussian_filter(dots, 1.5) * .7
    c = np.asarray(col, np.float32) * (1 + .5 * np.clip(H / 7, 0, 1))[..., None]; gl = nd.gaussian_filter((g > .5).astype(np.float32), 1.6)[..., None] * (.80 + .2 * np.clip(nd.gaussian_filter(noise(S, 120, sd + 3), 1), -1, 1))[..., None]; c = c * (1 - gl) + np.float32((.96, .70, .36)) * gl; return tone(shade(H, nd.gaussian_filter(m, .8), c, rough=.22, sss=.25, scale=15, amb=.16))
