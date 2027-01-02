"""يحوّل رسمة إلى جسم بارز: شمع أو ذهب أو ورق، بضوء استوديو"""
import numpy as np, skia, math
from scipy import ndimage as nd
S = 640
def canvas(f, s=S):
    u = skia.Surface(s, s); c = u.getCanvas(); c.clear(0); c.scale(s / 100, s / 100); f(c); return u.toarray()[..., 3].astype(np.float32) / 255
def P(w=0, **k): return skia.Paint(AntiAlias=True, Color=skia.ColorWHITE, Style=skia.Paint.kStroke_Style if w else skia.Paint.kFill_Style, StrokeWidth=w, StrokeCap=skia.Paint.kRound_Cap, StrokeJoin=skia.Paint.kRound_Join, **k)
def svg(d):
    import re
    p = skia.Path(); t = re.findall(r'[MLHVCQZ]|-?\d*\.?\d+', d); i = 0; x = y = 0.; c = ''
    def n(k):
        nonlocal i
        v = [float(a) for a in t[i:i + k]]; i += k; return v
    while i < len(t):
        if t[i].isalpha(): c = t[i]; i += 1
        if c == 'M': x, y = n(2); p.moveTo(x, y); c = 'L'
        elif c == 'L': x, y = n(2); p.lineTo(x, y)
        elif c == 'H': x, = n(1); p.lineTo(x, y)
        elif c == 'V': y, = n(1); p.lineTo(x, y)
        elif c == 'C': v = n(6); p.cubicTo(*v); x, y = v[4:]
        elif c == 'Q': v = n(4); p.quadTo(*v); x, y = v[2:]
        elif c == 'Z': p.close()
    return p
def dist(m): return nd.distance_transform_edt(m > .5).astype(np.float32) * 100 / (S if m.shape[0] != m.shape[1] else m.shape[0])
def dome(m, r): d = np.clip(dist(m) / r, 0, 1); return np.sqrt(1 - (1 - d) ** 2)
def noise(s, k, seed): r = np.random.default_rng(seed); return nd.zoom(r.standard_normal((k, k)).astype(np.float32), s / k, order=3)[:s, :s]
def env(nx, ny, nz, rough, warm=0.):
    """انعكاس استوديو: نافذتان طويلتان فوق، وأرض داكنة"""
    rx, ry, rz = 2 * nz * nx, 2 * nz * ny, 2 * nz * nz - 1; k = 1 / (.05 + rough)
    box = lambda cx, cy, wx, wy: 1 / (1 + np.exp(k * 2.2 * (np.abs(rx - cx) - wx))) / (1 + np.exp(k * 2.2 * (np.abs(ry - cy) - wy)))
    e = .05 + .30 * np.clip(-ry * .7 + .35, 0, 1) ** 1.3 + 2.5 * box(-.42, -.52, .26, .2) + 1.4 * box(.62, -.3, .1, .42) + .65 * box(0, .8, .7, .1); return e
def shade(H, mask, col, metal=0., rough=.35, scale=7., light=(-.45, -.62, .66), amb=.42, sss=0., ao=1.):
    """H بوحدات المئة من العرض"""
    s = S if H.shape[0] != H.shape[1] else H.shape[0]; gx = nd.gaussian_filter(nd.sobel(H, 1) / 8, .6) * s / 100 * scale / 7; gy = nd.gaussian_filter(nd.sobel(H, 0) / 8, .6) * s / 100 * scale / 7; l = np.sqrt(gx * gx + gy * gy + 1); nx, ny, nz = -gx / l, -gy / l, 1 / l; L = np.array(light) / np.linalg.norm(light); d = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1); hv = L + [0, 0, 1]; hv /= np.linalg.norm(hv); sp = np.clip(nx * hv[0] + ny * hv[1] + nz * hv[2], 0, 1) ** (2 / max(.02, rough ** 2.2))
    occ = np.clip(1 - ao * np.clip(nd.gaussian_filter(H, s * .018) - H, 0, 3) * .55, .25, 1); col = np.asarray(col, np.float32); col = col[None, None] if col.ndim == 1 else col; E = env(nx, ny, nz, rough); fr = .04 + .96 * (1 - nz) ** 5
    if metal: o = col * (E * 1.25 + .16 + d * .35)[..., None] * occ[..., None] + (sp * .8)[..., None] * (.4 + col * .6)
    else: w = (d + sss) / (1 + sss); o = col * (amb + w * 1.02)[..., None] * occ[..., None] + (E * fr * 1.6 + sp * (1 - rough) * .55)[..., None]
    return np.dstack([np.clip(o, 0, None), mask])
def tone(a): o = a.copy(); c = np.clip(a[..., :3], 0, 8); c = c * (1 + c * .18) / (1 + c * .62); o[..., :3] = np.clip(c, 0, 1) ** (1 / 2.2); return o
def over(dst, src, x, y):
    h, w = src.shape[:2]; X0, Y0 = max(0, x), max(0, y); X1, Y1 = min(dst.shape[1], x + w), min(dst.shape[0], y + h)
    if X1 <= X0 or Y1 <= Y0: return
    s = src[Y0 - y:Y1 - y, X0 - x:X1 - x]; d = dst[Y0:Y1, X0:X1]; a = s[..., 3:]; d[..., :3] = s[..., :3] * a + d[..., :3] * (1 - a); d[..., 3:] = a + d[..., 3:] * (1 - a) if d.shape[2] > 3 else d[..., 3:]
def fit(a, n): k = a.shape[0] // n; 
def small(a, n):
    from PIL import Image
    p = a.copy(); p[..., :3] *= p[..., 3:]; im = [np.asarray(Image.fromarray(p[..., i]).resize((n, n), Image.LANCZOS)) for i in range(4)]; o = np.dstack(im); o[..., :3] /= np.maximum(o[..., 3:], 1e-4); return np.clip(o, 0, 1)
def shadow(a, blur, dy, k=.6, pad=.3):
    """ظل ناعم تحته"""
    n = a.shape[0]; q = int(n * pad); m = np.pad(a[..., 3], q); s = nd.shift(nd.gaussian_filter(m, blur * n / 100), (dy * n / 100, 0), order=1); o = np.zeros((*m.shape, 4), np.float32); o[..., 3] = np.clip(s * k, 0, 1); b = np.zeros_like(o); b[q:q + n, q:q + n] = a; over(o, b, 0, 0); return o
