"""لوحة محطة قديمة: بطاقتان سوداوان بينهما مفصل، والرسمة مطبوعة عليهما"""
import numpy as np, skia, math
from scipy import ndimage as nd
from relief import *
from glyph import GLYPH, ORDER
INK = dict(close=(.90, .045, .03), star=(1., .50, .01), bell=(1., .50, .01), north=(.90, .045, .03), where=(1., .50, .01))
def board(k):
    b = lambda c: c.drawRoundRect(skia.Rect(13, 8, 87, 92), 8, 8, P()); m = canvas(b); yy, xx = np.mgrid[0:S, 0:S] * 100 / S; H = np.clip(dist(m) / 1.6, 0, 1) * 1.1; roll = np.where(yy < 50, np.clip((50 - yy) / 42, 0, 1), np.clip((yy - 50) / 42, 0, 1)); H += (1 - roll) * 0 + np.sin(np.clip(roll, 0, 1) * np.pi) * .55
    g = canvas(lambda c: (c.translate(50, 50), c.scale(1.02, 1.02), c.translate(-50, -50), GLYPH[k](c))); gs = nd.gaussian_filter(g, .8)[..., None]; base = np.full((S, S, 3), .0052, np.float32) * (1 + nd.gaussian_filter(noise(S, 180, 4), 1) * .16)[..., None]; base *= np.where(yy < 50, 1.45, .95)[..., None]; wear = np.clip(.97 + nd.gaussian_filter(noise(S, 120, 9), 1.5) * .05, .8, 1)[..., None]; c = base * (1 - gs) + gs * np.float32(INK.get(k, (.93, .90, .80))) * wear * np.where(yy < 50, 1., .88)[..., None]
    gap = canvas(lambda c: c.drawRect(skia.Rect(0, 49.1, 100, 50.9), P())); H -= nd.gaussian_filter(gap, 1.5) * 2.4; c *= 1 - gap[..., None] * .96; c *= (1 - np.clip(1 - (yy - 50.9) / 5, 0, 1) * (yy > 50.9) * .5)[..., None]
    pin = canvas(lambda c: [c.drawRoundRect(skia.Rect(x, 44.5, x + 5, 55.5), 1.4, 1.4, P()) for x in (11, 84)]); H = np.where(pin > .5, dome(pin, 2.5) * 2.6 + 1, H); c = c * (1 - pin[..., None]) + pin[..., None] * .42; m = np.maximum(m, pin); return tone(shade(H, nd.gaussian_filter(m, .7), c, rough=.30, scale=7, amb=.50, ao=.8))
