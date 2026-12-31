"""القميص والسترة بمقاس الشاشة. الضوء محسوب نقطة نقطة: شريط لمعة على الساتان، وظل على القميص، ونسيج دقيق"""
import sys, numpy as np
from scipy.ndimage import gaussian_filter as blur, gaussian_filter1d as blur1
from scipy.interpolate import PchipInterpolator
from PIL import Image

W, H = 393., 852.
def rgb(h): return np.array([h >> 16 & 255, h >> 8 & 255, h & 255]) / 255.
def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * t[..., None]

CLOTHS = {   # الصوف، ظل الساتان، لمعته، زغب المخمل
    'black': (0x141417, 0x060607, 0x9da0ab, 0), 'navy': (0x1a2234, 0x060913, 0x5b6787, 0), 'grey': (0x43464e, 0x070708, 0x9da0ab, 0),
    'wine': (0x3f0d16, 0x060607, 0x9b9aa4, 1), 'green': (0x103026, 0x060607, 0x9aa2a4, 1), 'ivory': (0xefe9dc, 0xa89f8b, 0xfffdf7, 0)}

def bez(p, n=200):
    t = np.linspace(0, 1, n)[:, None]; p = np.asarray(p, float)
    return (1-t)**3*p[0] + 3*t*(1-t)**2*p[1] + 3*t*t*(1-t)*p[2] + t**3*p[3]

def edges(y):
    a = np.vstack([[(46, -40)], bez([(61, .055*H), (92, .2*H), (112, .34*H), (117, .5*H)]), bez([(117, .5*H), (121, .64*H), (119, .78*H), (112, .93*H)])[1:], [(108, H + 30)]])
    b = np.vstack([[(92, -40)], bez([(203, .38*H), (195, .25*H), (156, .13*H), (116, .03*H)])[::-1], bez([(112, .93*H), (170, .76*H), (214, .56*H), (203, .38*H)])[::-1][1:], [(109, H + 30)]])
    b = b[np.r_[True, np.diff(b[:, 1]) > 0]]
    return PchipInterpolator(a[:, 1], a[:, 0])(y), PchipInterpolator(b[:, 1], b[:, 0])(y)

def field(scale):
    w, h = round(W * scale), round(H * scale)
    x = (np.arange(w) + .5) / scale - W / 2; y = (np.arange(h) + .5) / scale
    return np.meshgrid(x, y)

def noise(shape, seed, sx, sy=None):
    n = blur(np.random.default_rng(seed).standard_normal(shape).astype(np.float32), (sy or sx, sx)); return n / n.std()

def save(path, a):
    a = a + (np.random.default_rng(3).random(a.shape[:2])[..., None] - .5) / 255        # تنقيط يمنع التدرّج المخطّط
    Image.fromarray((np.clip(a, 0, 1) * 255).round().astype('uint8')).save(path)

def shirt(path, scale, start=.352):
    X, Y = field(scale); a = np.abs(X)
    # بياض يعتم نحو السترة، مع ضوء من أعلى اليسار
    side = sm(58, 150, a); c = mix(rgb(0xfefefd), rgb(0xb9bdc7), side * .92)
    c = c * (1 - .030 * sm(.30 * H, H, Y) - .014 * sm(-60, 120, X))[..., None]
    # ثنيات: كل ثنية ظل رفيع عند منشئها ثم تنفتح إلى البياض
    k = sm((start - .002) * H, (start + .040) * H, Y); q = (a - 27) / 12.4; f = q - np.floor(q); on = ((q >= 0) & (q < 9.5))
    crease = np.exp(-(f / .055) ** 1.2) * .34 + np.exp(-f / .22) * .13 - np.exp(-((1 - f) / .16) ** 2) * .05
    c = c * (1 - on * k * crease)[..., None] * np.array([1, 1.001, 1.004])
    # شريط الأزرار: يرتفع قليلًا فيقع ظله على ما حوله
    top = start * H; in_x = 23.2 - a; in_y = Y - top
    out = np.hypot(np.maximum(-in_x, 0), np.maximum(-in_y, 0)); inside = (in_x > 0) & (in_y > 0)
    c = c * (1 - (~inside) * np.exp(-(out / 2.6)) * .20)[..., None]
    near = np.minimum(in_x, in_y)
    face = mix(rgb(0xfefefe), rgb(0xf0f1f3), np.clip((a / 23) ** 3, 0, 1))
    face = face * (1 - .030 * sm(.36 * H, H, Y))[..., None]
    face = face * (1 + .02 * np.exp(-((near - 1.1) / .7) ** 2) - .16 * np.exp(-(near / .45) ** 2))[..., None]
    cov = np.clip(near * scale + .5, 0, 1); c = c * (1 - cov[..., None]) + face * cov[..., None]
    # الغرز: خيوط قصيرة مائلة قليلًا، لكل واحدة ظلها
    p = 7.2; yy = (in_y - 7) % p - 2.2; d = np.hypot(np.maximum(np.abs(yy) - 1.75, 0), (a - 19.5) - yy * .05)
    run = (in_y > 6) & (np.abs(a - 19.5) < 4)
    d2 = np.hypot(np.maximum(np.abs(yy - .5) - 1.75, 0), (a - 19.5) - .45)
    c = c * (1 - run * np.exp(-(d2 / .75) ** 2) * .24)[..., None]
    th = np.clip(.55 - d * 1., 0, 1) * run; c = mix(c, rgb(0xd2d5dc), np.clip(th * 3, 0, 1) * .8)
    # نسيج القطن
    c = c * (1 + .0045 * noise(X.shape, 1, .8, .45 * scale) + .0045 * noise(X.shape, 2, .45 * scale, .8))[..., None]
    save(path, c)

def jacket(path, scale, name):
    wool, dark, hi, nap = CLOTHS[name]; pale = name == 'ivory'
    X, Y = field(scale); a = np.abs(X); right = X > 0; y = Y[:, 0]
    xi, xo = edges(y); xi, xo = xi[:, None], xo[:, None]
    d = a - xi; left = xo - a; wide = xo - xi; s = d / np.maximum(wide, 1)
    phase = np.where(right, 0., 2.1)
    # ----- الصوف
    n1 = noise(X.shape, 11, .55 * scale / 2); n2 = noise(X.shape, 12, .8 * scale); n3 = noise(X.shape, 13, 16 * scale)
    lum = 1.34 - .44 * sm(.05 * H, .95 * H, Y) + .05 * n3 - .16 * sm(150, 200, a)
    lum *= 1 + (n1 * (.115 if not nap else .05) + n2 * (.05 if not nap else .055)) * (.10 if pale else 1)
    lum *= 1 - .55 * np.exp(-np.maximum(-left, 0) / 5.5) * (.45 if pale else 1)                         # ظل طية الصدر
    if nap: lum += .34 * sm(120, 196, a) * sm(.0, .5 * H, Y) + .10 * n2
    if pale: lum = 1 - (1 - lum) * .30
    body = rgb(wool) * lum[..., None]
    # ----- الساتان
    sway = .030 * np.sin(Y / 97 + phase) + .018 * np.sin(Y / 41 + 1.3 + phase)
    c1 = np.where(right, .585, .600) + sway; w1 = .118 + .026 * np.sin(Y / 83 + 1 + phase)
    amp = np.where(right, .80, .56) * (.66 + .34 * sm(0, .30 * H, Y)) * (1 - .60 * sm(.60 * H, .93 * H, Y)) * (1 + .10 * np.sin(Y / 67 + phase))
    t = (s - c1) / w1
    L = amp * (np.exp(-np.abs(t) ** 2.0) * .82 + np.exp(-np.abs(t / 2.3) ** 2) * .30)
    L += .13 * np.exp(-((s - .27 - sway) / .10) ** 2) * (1 + .3 * np.sin(Y / 53))
    fine = noise(X.shape, 21, .42 * scale, 13 * scale); soft = noise(X.shape, 22, 3.2 * scale, 30 * scale)
    L *= 1 + .045 * fine + .07 * soft
    # الحافة ملفوفة: ظل، ثم خيط لمعة، ثم وادٍ
    L += np.where(right, .30, .22) * np.exp(-((d - 2.5) / 1.35) ** 2) * (.75 + .25 * np.sin(Y / 71)) - .06 * np.exp(-((d - 8) / 4) ** 2)
    L += .20 * np.exp(-((left - 1.1) / .55) ** 2); L *= 1 - .75 * np.exp(-(left / .42) ** 2)
    L *= sm(-.4, 1.7, d); L = np.clip(L + .035, 0, 1)
    lap = mix(rgb(dark), rgb(hi), L if not pale else np.clip(.40 + .75 * L, 0, 1))
    in_lap = np.clip(d * scale + .5, 0, 1) * np.clip(left * scale + .5, 0, 1)
    c = body * (1 - in_lap[..., None]) + lap * in_lap[..., None]
    cover = np.clip(d * scale + .5, 0, 1)
    # ----- ظل السترة على القميص
    gone = np.maximum(-d, 0); sh = (.40 * np.exp(-(gone / 5.5)) + .17 * np.exp(-(gone / 21))) * np.where(right, .86, 1.) * (1 - cover)
    al = cover + sh * (1 - cover)
    c = c * (cover / np.maximum(al, 1e-4))[..., None] + rgb(0x10131c) * ((1 - cover) * sh / np.maximum(al, 1e-4))[..., None]
    save(path, np.dstack([c, al]))

if __name__ == '__main__':
    what, path, scale = sys.argv[1], sys.argv[2], float(sys.argv[3])
    shirt(path, scale) if what == 'shirt' else jacket(path, scale, what)
