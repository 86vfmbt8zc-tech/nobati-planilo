"""جبال الألب محفورة بخطوط رفيعة كأوراق النقد: تضاريس محسوبة، ثم خطوط يتبع سُمكها الضوء.
كل منظر صورتان: جسم الجبل (قناع يُلوَّن في التطبيق) وخطوطه الذهبية. python3 -B peaks.py مجلد"""
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

W, H = 2166, 1300                 # ضعفا المقاس النهائي، والتصغير ينعّم الحواف


def noise(rng, n, m, cells):
    g = rng.random((int(n * cells) + 3, int(m * cells) + 3))
    y, x = np.mgrid[0:1:complex(0, 900), 0:1:complex(0, 1500)]
    return map_coordinates(g, [y * n * cells, x * m * cells], order=3, mode='reflect') * 2 - 1


def ridged(rng, octaves, n, m, base=2.2, gain=.52, sharp=1.0):
    """حواف حادة وأودية: قيمة الضجيج تنطوي عند الصفر"""
    out = np.zeros((900, 1500)); amp, w = 1.0, np.ones((900, 1500)); f = base
    for _ in range(octaves):
        v = np.clip(1 - np.abs(noise(rng, n, m, f)), 0, 1); v = v ** (1.7 * sharp) * w; w = np.clip(v * 1.9, 0, 1); out += v * amp; amp *= gain; f *= 2.03
    return out / 1.9


def smooth(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def cast(h, cam, tilt, zoom, near=.10, far=1.0, light=(-.62, .62, -.48), steps=2600):
    """ينظر إلى التضاريس من الوادي: لكل نقطة من الصورة ضوؤها وبعدها ومكانها"""
    n, m = h.shape; gy, gx = np.gradient(h, 1 / n, 2.4 / m); nrm = np.dstack([-gx, np.ones_like(h), -gy]); nrm /= np.linalg.norm(nrm, axis=2, keepdims=True); l = np.array(light); l = l / np.linalg.norm(l)
    lam = np.clip((nrm @ l), 0, 1); steep = 1 - nrm[..., 1]
    shade = np.zeros((H, W)); depth = np.full((H, W), np.nan); alt = np.zeros((H, W)); rock = np.zeros((H, W)); low = np.full(W, H, int); cols = np.arange(W); u = (cols / W - .5) * 2
    for z in np.geomspace(near, far, steps):
        x = u * (.42 + .78 * z) * zoom; c = (x / 2.4 + .5) * (m - 1); r = np.full(W, (z - near) / (far - near) * (n - 1)); ok = (c >= 0) & (c <= m - 1)
        p = [r, np.clip(c, 0, m - 1)]; e = map_coordinates(h, p, order=1); s = map_coordinates(lam, p, order=1); q = map_coordinates(steep, p, order=1)
        y = np.where(ok, H * tilt - (e - cam) / (z + .16) * H * .62, H).astype(int); y = np.clip(y, 0, H); hit = y < low
        while hit.any():
            low2 = low - 1; i = cols[hit]; j = low2[hit]; shade[j, i] = s[hit]; depth[j, i] = z; alt[j, i] = e[hit]; rock[j, i] = q[hit]; low[hit] -= 1; hit = (y < low)
    return shade, depth, alt, rock, low


def engrave(shade, depth, rock, pitch, bend=26, dark=.95, lite=.16):
    """خطوط شبه أفقية تنثني مع الميل. الحبر ذهب على قماش غامق: تغلظ حيث الضوء وترقّ في الظل"""
    body = ~np.isnan(depth); d = np.where(body, depth, 0); s = gaussian_filter(np.where(body, shade, .5), 1.4)
    yy = np.mgrid[0:H, 0:W][0]; warp = gaussian_filter(np.where(body, rock * 1.0 + (1 - shade) * .75, 0), 5) * bend * 2
    phase = (yy + warp + np.log(d + .2) * 46) / pitch; wave = np.abs(((phase % 1) - .5) * 2)
    ink = lite + (dark - lite) * smooth(.10, .95, s) ** 1.15; line = smooth(1 - ink - .20, 1 - ink + .20, wave)
    return line * body


def crisp(depth, low):
    """حافة كل قمة أمام ما خلفها"""
    d = np.where(np.isnan(depth), 3.0, depth); jump = np.zeros_like(d); jump[1:] = np.abs(d[1:] - d[:-1]) / np.minimum(d[1:], d[:-1]); return gaussian_filter((jump > .055).astype(float), 1.1) * 2.6


def save(name, alpha, out, size):
    a = Image.fromarray((np.clip(alpha, 0, 1) * 255).astype(np.uint8)).resize(size, Image.LANCZOS); im = Image.merge('LA', [Image.new('L', size, 255), a]); im.save(f'{out}/{name}.png', optimize=True)


def summit(X, y, wob, cx, cz, rx, rz, hh, spurs, turn, p=1.12):
    """قمة تتفرع منها حواف كحافة السكين، وبينها أودية"""
    dx, dz = (X - cx) / rx, (y - cz) / rz; d = np.hypot(dx, dz); th = np.arctan2(dz, dx) + turn + wob * (.55 + .9 * d); k = np.abs(((th * spurs / (2 * np.pi)) % 1) - .5) * 2; k = k ** .8
    return hh * np.clip(1 - d * (1.02 + .62 * (1 - k) * smooth(0, .5, d)), 0, 1) ** p


def massif(seed=7):
    """كتلة عالية مثلجة، وقمم أقل منها على الجانبين وخلفها"""
    rng = np.random.default_rng(seed); y, x = np.mgrid[0:1:complex(0, 900), 0:1:complex(0, 1500)]; X = (x - .5) * 2.4
    wx, wy = noise(rng, .9, 1.5, 3.2) * .5 + noise(rng, .9, 1.5, 7) * .22, noise(rng, .9, 1.5, 3.4) * .5 + noise(rng, .9, 1.5, 8) * .22
    Y, Q = y + wy * .055, X + wx * .11; wob = noise(rng, .9, 1.5, 4.5) * .45 + noise(rng, .9, 1.5, 11) * .22
    f = ridged(rng, 6, .9, 1.5, 5.2, .55); g = ridged(rng, 5, 1, 1.7, 13, .55)
    s = lambda *k, **z: summit(Q, Y, wob, *k, **z)
    e = np.maximum.reduce([s(.16, .70, .86, .56, .92, 6, .4), s(-.20, .78, .56, .40, .62, 5, 1.1), s(.56, .74, .54, .40, .58, 5, 2.0), s(-.92, .56, .72, .48, .66, 6, .2), s(1.06, .52, .70, .48, .62, 6, 1.4), s(-.58, .92, .50, .34, .56, 5, .7), s(.90, .94, .5, .34, .52, 5, 2.4), .20 * smooth(.6, 1, y)])
    h = e * (.74 + .36 * f) + .085 * f * smooth(.08, .3, e) + .040 * g * smooth(.10, .36, e)
    return h


def hills(seed=5):
    """تلال مستديرة وراء البحيرة"""
    rng = np.random.default_rng(seed); y, x = np.mgrid[0:1:complex(0, 900), 0:1:complex(0, 1500)]; X = (x - .5) * 2.4; wob = noise(rng, .9, 1.5, 4) * .5; f = ridged(rng, 6, .9, 1.5, 4.4, .52); g = ridged(rng, 5, 1, 1.7, 12, .5)
    s = lambda *k, **z: summit(X + noise(rng, .9, 1.5, 3) * .10, y, wob, *k, **z)
    e = np.maximum.reduce([s(-.62, .80, .92, .5, .50, 6, .3), s(.78, .78, .90, .5, .56, 6, 1.2), s(.10, .95, .7, .36, .44, 5, 2.0), .12 * smooth(.5, .8, y)]); return (e * (.74 + .36 * f) + .06 * f * smooth(.06, .3, e) + .03 * g * smooth(.10, .3, e)) * smooth(.26, .48, y)


def shorelife(shore):
    """صنوبر على الشاطئ، وقارب صغير في الماء. جسم وخطوط"""
    import cairocffi as C
    rng = np.random.default_rng(4)
    def pen(): s = C.ImageSurface(C.FORMAT_A8, W, H); return s, C.Context(s)
    def out(s): return np.frombuffer(s.get_data(), np.uint8).reshape(H, s.get_stride())[:, :W].astype(float) / 255
    (bs, b), (ls, l) = pen(), pen(); clear = lambda c: c.set_operator(C.OPERATOR_CLEAR); draw = lambda c: c.set_operator(C.OPERATOR_OVER); l.set_line_cap(C.LINE_CAP_ROUND)
    def shape(c, p): c.new_path(); [(c.line_to if i else c.move_to)(*q) for i, q in enumerate(p)]; c.close_path()
    def pine(x, y, t):
        """طبقات أغصان متدلية، الضوء من اليسار"""
        n = int(t / 13); L, R = [], []
        for i in range(n + 1):
            k = i / n; w = t * .215 * k ** .82; j = 1 - .30 * ((i * .5) % 1 > .25) + (rng.random() - .5) * .16; yy = y - t + t * .93 * k; L.append((x - w * j, yy + 5)); R.append((x + w * j, yy + 5))
        o = [(x, y - t - 8)] + R + [(x + 5, y - t * .04), (x + 5, y + 3), (x - 5, y + 3), (x - 5, y - t * .04)] + L[::-1]; shape(b, o); b.fill(); clear(l); shape(l, o); l.fill(); draw(l)
        for i in range(1, n + 1):
            (x0, y0), (x1, _) = L[i], R[i]; m = x + (rng.random() - .4) * 5; l.set_line_width(5.6); l.move_to(x0, y0); l.curve_to(x0 + (m - x0) * .4, y0 - 2, m - 4, y0 - 7, m, y0 - 8); l.stroke(); l.set_line_width(1.9); l.move_to(m, y0 - 8); l.curve_to(m + 4, y0 - 7, x1 - (x1 - m) * .4, y0 - 2, x1, y0); l.stroke()
        l.set_line_width(4); l.move_to(x, y - t * .05); l.line_to(x, y + 2); l.stroke()
    for x, y, t in sorted([(1486, shore, 190), (1560, shore + 2, 300), (1630, shore, 236), (1706, shore + 3, 372), (1790, shore + 1, 286), (1872, shore + 3, 330), (1950, shore, 220), (2030, shore + 2, 296), (2106, shore + 1, 250), (2170, shore, 200), (42, shore, 210), (112, shore + 1, 160), (172, shore, 118)], key=lambda q: q[2]): pine(x, y, t)
    # القارب
    cx, y = 760, shore + 96; hull = [(cx - 150, y - 34)]; hull += [(cx - 150 + 300 * i / 30, y - 34 + 20 * np.sin(np.pi * i / 30)) for i in range(31)] + [(cx + 150 - 26 - 248 * i / 30, y + 6 + 16 * np.sin(np.pi * i / 30)) for i in range(31)]; shape(b, hull); b.fill(); clear(l); shape(l, hull); l.fill(); draw(l); l.save(); shape(l, hull); l.clip()
    for i in range(8): d = i * 9; l.set_line_width(5.4 - i * .5); l.new_path(); [(l.line_to if k else l.move_to)(cx - 156 + 312 * k / 30, y - 31 + d + 20 * np.sin(np.pi * k / 30)) for k in range(31)]; l.stroke()
    l.restore(); shape(l, hull); l.set_line_width(4.6); l.stroke()
    for x0, y0, x1, y1 in ((cx - 26, y - 24, cx - 120, y + 34), (cx + 44, y - 24, cx + 146, y + 30)): l.set_line_width(4.4); l.move_to(x0, y0); l.line_to(x1, y1); l.stroke(); l.set_line_width(8); d = .16; l.move_to(x1 - (x1 - x0) * d, y1 - (y1 - y0) * d); l.line_to(x1, y1); l.stroke()
    return out(bs), out(ls)


def lake(out, size):
    """يوم الراحة: بحيرة ساكنة يرتجف فيها انعكاس الجبال"""
    s, d, a, r, low = cast(hills(), .13, .80, .92); shore = 960; line = engrave(s, d, r, 9.0); body = (~np.isnan(d)).astype(float); line[shore:] = 0; body[shore:] = 0; edge = crisp(d, low); edge[shore:] = 0; line = np.maximum(line, np.clip(edge, 0, 1) * .9)
    tb, tl = shorelife(shore); land = np.arange(H)[:, None] < shore + 6; line = line * (1 - tb * land) + tl * land; body = np.maximum(body, tb * land)
    # الماء: خطوط أفقية تتموّج، والانعكاس يقصر ويرتجف
    yy, xx = np.mgrid[0:H, 0:W]; k = np.clip((yy - shore) / (H - shore), 0, 1); wav = np.sin(xx / 61 + yy / 9) * 3.2 + np.sin(xx / 143 - yy / 21) * 5; src = np.clip(shore - (yy - shore) * 1.6, 0, H - 1); shake = np.clip(xx + (np.sin(yy / 5.2) * 9 + np.sin(yy / 13) * 7) * (.2 + k), 0, W - 1)
    refl = map_coordinates(gaussian_filter(line, 5), [src, shake], order=1); solid = map_coordinates(body, [src, shake], order=1); pitch = 10 + 9 * k; ph = np.abs((((yy + wav) / pitch) % 1) - .5) * 2; ink = .10 + .62 * refl + .12 * (1 - solid); water = smooth(1 - ink - .2, 1 - ink + .2, ph) * (yy >= shore)
    line = np.maximum(line, water * (1 - tb)); line = np.where(land, line, np.maximum(line, tl)); body = np.maximum(body, (yy >= shore).astype(float)); save('lake-lines', line * .95, out, size); save('lake-body', gaussian_filter(body, .8), out, size)


if __name__ == '__main__':
    out, size = sys.argv[1], (1083, 650); lake(out, size)
    for name, seed in (('dawn', 7), ('dusk', 12), ('whole', 21)):
        s, d, a, r, low = cast(massif(seed), .16, .93, .92); line = engrave(s, d, r, 9.0); edge = crisp(d, low)
        save(name + '-lines', np.clip(line * .92 + np.clip(edge, 0, 1) * .9, 0, 1), out, size); save(name + '-body', gaussian_filter((~np.isnan(d)).astype(float), .8), out, size)
