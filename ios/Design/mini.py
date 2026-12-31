"""البدلة على علّاقتها، بوحدات ١٥٠ في ٢٥٢. كل قطعة حجم له ضوؤه وظله على ما تحته"""
import sys, numpy as np, skia
sys.path.insert(0, '/home/claude/suit/art')
from scipy.ndimage import gaussian_filter as blur, distance_transform_edt as edt, zoom
from PIL import Image
from suit import rgb, sm, mix, CLOTHS
from curve import curve

S = 5.; W, H = 150, 252; w, h = int(W * S), int(H * S)
X, Y = np.meshgrid((np.arange(w) + .5) / S, (np.arange(h) + .5) / S)

def path(d):
    """أوامر الرسم: م ل ح ع ك ت بحرفيها المطلق والنسبي"""
    import re
    t = re.findall(r'[A-Za-z]|-?\d*\.?\d+', d); p = skia.PathBuilder() if hasattr(skia, 'PathBuilder') else skia.Path(); i = 0; x = y = 0.; cx = cy = 0.; cmd = ''
    def num():
        nonlocal i; i += 1; return float(t[i - 1])
    while i < len(t):
        if t[i].isalpha(): cmd = t[i]; i += 1
        r = cmd.islower(); C = cmd.upper(); ox, oy = (x, y) if r else (0, 0)
        if C == 'M': x, y = ox + num(), oy + num(); p.moveTo(x, y); cmd = 'l' if r else 'L'
        elif C == 'L': x, y = ox + num(), oy + num(); p.lineTo(x, y)
        elif C == 'H': x = ox + num(); p.lineTo(x, y)
        elif C == 'V': y = oy + num(); p.lineTo(x, y)
        elif C == 'Q': cx, cy = ox + num(), oy + num(); x, y = ox + num(), oy + num(); p.quadTo(cx, cy, x, y)
        elif C == 'T': cx, cy = 2 * x - cx, 2 * y - cy; x, y = ox + num(), oy + num(); p.quadTo(cx, cy, x, y)
        elif C == 'Z': p.close()
        if C not in 'QT': cx, cy = x, y
    return p.detach() if hasattr(p, 'detach') else p

def mask(d, stroke=None):
    sf = skia.Surface(w, h); c = sf.getCanvas(); c.clear(0); c.scale(S, S)
    p = skia.Paint(AntiAlias=True, Color=0xffffffff)
    if stroke: p.setStyle(skia.Paint.kStroke_Style); p.setStrokeWidth(stroke); p.setStrokeCap(skia.Paint.kRound_Cap); p.setStrokeJoin(skia.Paint.kRound_Join)
    c.drawPath(path(d), p)
    return sf.makeImageSnapshot().toarray()[..., 3].astype(float) / 255
def flip(m): return m[:, ::-1]
def noise(seed, sx, sy): 
    n = blur(np.random.default_rng(seed).standard_normal((h, w)), (sy * S, sx * S)); return n / n.std()
def volume(m, R, soft=1.2, extra=0):
    """ارتفاع منفوخ من الحافة إلى الداخل، ومنه اتجاه السطح"""
    d = edt(m > .5) / S; z = R * np.sqrt(np.clip(1 - (1 - np.clip(d / R, 0, 1)) ** 2, 0, 1)) + extra
    z = blur(z, soft * S); gy, gx = np.gradient(z, 1 / S); n = np.sqrt(1 + gx ** 2 + gy ** 2); return -gx / n, -gy / n, 1 / n
def light(N, l=(-.46, -.58, .67)): return np.clip(N[0] * l[0] + N[1] * l[1] + N[2] * l[2], 0, 1)
class Pic:
    def __init__(s): s.c = np.zeros((h, w, 3)); s.a = np.zeros((h, w))
    def over(s, col, m):
        a = m + s.a * (1 - m); s.c = (col * m[..., None] + s.c * (s.a * (1 - m))[..., None]) / np.maximum(a, 1e-5)[..., None]; s.a = a
    def shade(s, m, dx, dy, r, k):       # ظل قطعة على ما تحتها فقط
        q = blur(np.roll(m, (int(dy * S), int(dx * S)), (0, 1)), r * S) * k; s.c = s.c * (1 - q * (1 - m))[..., None]

SLEEVE = 'M28 53Q9 62 7 92L2 213Q2 220 8 220.500L20 221.500Q24 221.500 24.500 217L30 150Q36 100 35 72Q33 58 28 53Z'
BODY = 'M75 36Q46 42 29 53Q25 84 27 118Q30.500 150 29 184L27.500 244Q27.500 249.500 32 250H64Q72 248 74.200 233L75 226L75.800 233Q78 248 86 250H118Q122.500 249.500 122.500 244L121 184Q119.500 150 123 118Q125 84 121 53Q104 42 75 36Z'
INSIDE = 'M60 250Q73 246 75 222Q77 246 90 250L88 243H62Z'
NECK = 'M63.500 36.500Q75 30.500 86.500 36.500Q75 46.500 63.500 36.500Z'
SHIRT = 'M56.500 45Q58.500 37.500 63.500 35.500Q75 46 86.500 35.500Q91.500 37.500 93.500 45L75 158Z'
LAPEL = 'M57 41Q37 60 37 95Q53 137 75 160Q61 104 57 41Z'
HOOK = 'M75 37V25Q75 16 83 16T91 24Q91 30 84.500 31.500'
WOOD = 'M75 33Q30 44 12 64Q7 71 15 73Q49 51 75 49Q101 51 135 73Q143 71 138 64Q120 44 75 33Z'
BAR = 'M20 73H130'

def chrome(p, m, r):
    N = volume(m, r, .45); v = N[1] * .8 + N[0] * .55
    L = .55 + .45 * np.cos(v * 5.2 + .9); L = np.clip(L ** 1.3 * 1.05, .10, 1); m = blur(m, .35); p.over(np.stack([L * .97, L * .98, L * 1.0], -1), np.clip(m, 0, 1))
def wood(p, d, stroke=None):
    m = mask(d, stroke); N = volume(m, 6.5 if not stroke else 2.4, .5)
    g = noise(5, .5, .5); arc = (Y - 33 - np.abs(X - 75) ** 1.55 * .043)
    grain = np.sin(arc * 2.1 + noise(6, 9, 1.2) * 1.1) * .5 + .5
    base = mix(rgb(0x4d3323), rgb(0x7d5a40), np.clip(grain * .75 + .12 + g * .05, 0, 1))
    spec = np.clip(N[0] * -.30 + N[1] * -.52 + N[2] * .80, 0, 1) ** 26 * .42
    p.over(base * (.34 + .92 * light(N))[..., None] + spec[..., None], m); return m

def hanger():
    p = Pic(); wood(p, BAR, 4.6); m = mask(WOOD); p.shade(m, 0, 1.4, 1.6, .55); wood(p, WOOD); chrome(p, mask(HOOK, 3.1), 1.55); return p

def suit(name):
    wool, dark, hi, nap = CLOTHS[name]; pale = name == 'ivory'
    p = Pic(); chrome(p, mask(HOOK, 3.1), 1.55)
    weave = noise(11, .22, .22) * (.050 if not nap else .02) + noise(12, .7, .8) * (.022 if not nap else .055)
    if pale: weave *= .22
    lift = {'black': 1.80, 'navy': 1.36, 'grey': 1.06, 'wine': 1.18, 'green': 1.30, 'ivory': 1.}[name]
    def fabric(N, more=0):
        L = light(N); rim = np.clip(1 - N[2], 0, 1) ** 1.6
        v = (.30 + .92 * L ** 1.15 + more) * lift if not pale else (.60 + .44 * L + more * .5)
        v = v + (rim * .30 if nap else 0)
        return rgb(wool) * (v * (1 + weave))[..., None]
    # الكمّان
    for s in (0, 1):
        m = mask(SLEEVE); m = flip(m) if s else m; x = 150 - X if s else X
        fold = .55 * np.sin((Y - 128) / 5.5 + x * .22) * np.exp(-((Y - 134) / 17) ** 2) + .8 * np.sin(x * .34 + Y / 38)
        N = volume(m, 11, 1.1, fold); p.over(fabric(N, -.05), m)
        cuff = m * (Y > 214.5 - (x - 13) * -.02); 
        for i in range(3):
            q = np.hypot(X - (150 - 20.6 if s else 20.6), Y - (196 + i * 6.4)); p.over(np.stack([np.clip(.30 - q * .10, .03, 1)] * 3, -1), np.clip((1.55 - q) * S + .5, 0, 1))
    m = mask(NECK); p.over(mix(rgb(0x5d616c), rgb(0x25272d), sm(32, 41, Y)), m); m = mask(INSIDE); p.over(np.zeros((h, w, 3)) + rgb(0x050506), m)
    body = mask(BODY); p.shade(body, 0, 1.2, 2.6, .60)
    # جسم السترة: نصفان، الأيسر فوق الأيمن
    drape = 1.0 * np.sin(X * .16 + 1.1) * sm(150, 240, Y) + .7 * np.sin(X * .31 + Y / 46) * sm(80, 200, Y)
    N = volume(body, 13, 1.8, drape); p.over(fabric(N), body)
    seam = (Y > 156) * body; k = np.exp(-((X - 75.6 - .012 * (Y - 160)) / .55) ** 2) * .85 + np.exp(-np.clip(X - 75.6, 0, 99) / 2.6) * (X > 75.6) * .40
    p.c *= (1 - seam * k)[..., None]; p.c += (rgb(wool) * lift * .30)[None, None] * (seam * np.exp(-((X - 74.4) / .5) ** 2))[..., None]
    for s in (0, 1):     # درزة الإبط والخصر
        x = 150 - X if s else X; k = np.exp(-((x - 41 - 3.2 * np.sin((Y - 120) / 40)) / .5) ** 2) * sm(112, 126, Y) * (1 - sm(212, 226, Y)); p.c *= (1 - .22 * k * body)[..., None]
        # جيبان بحافة ساتان
        q = np.maximum(np.abs(x - 45) - 10.5, np.abs(Y - 180 - (x - 45) * -.06) - 1.35); m = np.clip(.5 - q * S, 0, 1); p.shade(m, 0, 1.2, .9, .6)
        g = np.clip(.5 + (Y - 180) / 2.7, 0, 1); p.over(mix(rgb(hi) * .62, rgb(dark), g), m); p.over(np.zeros((h, w, 3)), np.clip(.5 - (np.maximum(np.abs(x - 45) - 10.5, np.abs(Y - 180.1 - (x - 45) * -.06) - .22)) * S, 0, 1) * .8)
    # منديل الجيب
    PK = 'M105.500 112L107.500 103.500L110.500 108.500L113 101.500L115.500 107L118.500 104L119 110.500Z'; m = mask(PK); p.shade(m, .3, .6, .6, .5)
    p.over(np.stack([(.80 + .20 * np.sin(X * 1.7 + Y * .5)).clip(0, 1)] * 3, -1) * np.array([.99, .99, 1.]), m); q = np.maximum(np.abs(X - 112.3) - 7.6, np.abs(Y - 111.6 + (X - 112.3) * .06) - .75); p.over(rgb(hi)[None, None] * .30 * np.ones((h, w, 1)), np.clip(.5 - q * S, 0, 1))
    # القميص
    m = mask(SHIRT); a = np.abs(X - 75); half = 18 * (158 - Y) / 116
    c = mix(rgb(0xfdfdfc), rgb(0xb4b8c2), sm(.35, 1.05, a / np.maximum(half, .1)) * .85); f = (a - 3.4) / 2.5 % 1; c *= (1 - .15 * np.exp(-(f / .18)) * (a > 3.4))[..., None]
    c *= (1 - .10 * np.exp(-((a - 3.3) / .30) ** 2) - .30 * np.exp(-np.clip(Y - 50, 0, 99) / 9) * (Y > 50))[..., None]
    k = 1 - sm(46, 49, Y); c = mix(c, mix(rgb(0xffffff), rgb(0xc3c7cf), sm(3, 19, a)), k); p.over(c, m); m2 = mask(NECK); p.over(mix(rgb(0x565a65), rgb(0x202227), sm(33, 42, Y)), m2)
    st = Image.open(f'/home/claude/suit/out/stud-{name}.png').convert('RGBA')
    for y in (78, 96, 114):
        z = int(5.2 * S * 30 / 20.6); q = np.asarray(st.resize((z, z), Image.LANCZOS)).astype(float) / 255; x0, y0 = int(75 * S - z / 2), int(y * S - z / 2)
        t = np.zeros((h, w, 4)); t[y0:y0 + z, x0:x0 + z] = q; p.over(t[..., :3], t[..., 3])
    # طيتا الصدر
    base = mask(LAPEL); rows = np.arange(h); has = (base > .5).any(1); xi = np.where(has, w - 1 - np.argmax((base > .5)[:, ::-1], 1), 0) / S; xo = np.where(has, np.argmax(base > .5, 1), 0) / S
    for s in (0, 1):
        m = flip(base) if s else base; x = 150 - X if s else X
        p.shade(m, .3 if not s else -.3, 1.3, 1.9, .70 if not pale else .26)
        t = (xi[:, None] - x) / np.maximum((xi - xo)[:, None], .5); d = xi[:, None] - x; left = x - xo[:, None]
        L = (.80 if s else .58) * (np.exp(-np.abs((t - .58 - .03 * np.sin(Y / 13)) / .17) ** 2) * .85 + np.exp(-((t - .58) / .36) ** 2) * .26) * sm(40, 66, Y) * (1 - .55 * sm(118, 156, Y))
        L += .34 * np.exp(-((d - .9) / .55) ** 2) + .24 * np.exp(-((left - .5) / .34) ** 2); L *= 1 + .05 * noise(21 + s, .16, 5); L = np.clip(L + .035, 0, 1)
        p.over(mix(rgb(dark), rgb(hi), L if not pale else np.clip(.38 + .75 * L, 0, 1)), m)
    # الزر والبابيون
    q = np.hypot(X - 75, Y - 168); p.shade(np.clip((3.3 - q) * S, 0, 1), .3, .8, .8, .6); g = np.clip(.42 - np.hypot(X - 74, Y - 166.8) * .11, .02, 1)
    if pale: g = np.clip(1.0 - np.hypot(X - 74, Y - 166.8) * .09, .5, 1)
    p.over(np.stack([g, g, g * 1.03], -1), np.clip((3.2 - q) * S + .5, 0, 1))
    b = curve(Image.open('/home/claude/suit/out/bow.png'), .06, 1.7, 1.3); bw = int(37 * S); b = b.resize((bw, int(bw * b.height / b.width)), Image.LANCZOS); q = np.asarray(b).astype(float) / 255
    x0, y0 = int(75 * S - bw / 2), int(44.5 * S); t = np.zeros((h, w, 4)); t[y0:y0 + q.shape[0], x0:x0 + bw] = q; p.shade(t[..., 3], 0, 1.8, 1.8, .65); p.over(t[..., :3], t[..., 3])
    return p

def save(p, path, k):
    im = Image.fromarray((np.clip(np.dstack([p.c, p.a]), 0, 1) * 255).round().astype('uint8'), 'RGBA'); im.resize((round(W * k), round(H * k)), Image.LANCZOS).save(path)
if __name__ == '__main__':
    out = sys.argv[1]; p = hanger(); save(p, f'{out}/hanger.png', 5)
    for n in sys.argv[2:] or CLOTHS: save(suit(n), f'{out}/mini-{n}.png', 5)
