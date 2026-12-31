"""البابيون: من شريط مفكوك حول الياقة إلى عقدة على الجزيرة. كل لقطة سطح حقيقي مضاء"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from lib import *

NU, NV = 150, 72
u = np.linspace(0, 1, NU); v = np.linspace(-1, 1, NV)
X0, Y0, W, H = -200, -4, 400, 424

def hang():
    """طرف مفكوك على اليمين: عنق رفيع، ثم انتفاخ، ثم خصر، ثم طرف عريض"""
    c = through([(116, -30), (127, 34), (116, 130), (106, 236), (103, 330), (97, 402)], u)
    from scipy.interpolate import PchipInterpolator
    w = PchipInterpolator([0, .22, .40, .58, .74, .90, 1], [13, 13.4, 15.5, 24, 17, 25, 25.5])(u)
    d = np.gradient(c, axis=0); d /= np.hypot(*d.T)[:, None]
    n = np.stack([d[:, 1], -d[:, 0]], -1)
    return c, n * w[:, None]

def wing():
    """الجناح الأيمن معقودًا"""
    T = through([(48, 7), (74, -3), (108, -13), (148, -20), (191, -21)], u)
    B = through([(48, 49), (74, 56), (104, 71), (146, 93), (187, 101)], u)
    return (T + B) / 2, (T - B) / 2

def mid(pts, wid, tilt=0):
    c = through(pts, u); w = np.interp(u, np.linspace(0, 1, len(wid)), wid)
    d = np.gradient(c, axis=0); d /= np.hypot(*d.T)[:, None]
    n = np.stack([d[:, 1], -d[:, 0]], -1)
    a = np.radians(tilt); R = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]])
    return c, (n @ R.T) * w[:, None]

def flip(p): return p[0] * [-1, 1], p[1] * [-1, 1]

def polar(Hv):
    return np.hypot(*Hv.T), np.unwrap(np.arctan2(Hv[:, 1], Hv[:, 0]))

def ribbon(t):
    """الطرف الذي يبدأ يمينًا ويصير الجناح الأيسر. يعيد المركز ونصف العرض"""
    f = wing(); f = (f[0] * [-1, 1], f[1] * [-1, 1])
    keys = [hang(),
            mid([(112, -28), (104, 40), (62, 118), (-6, 196), (-66, 262)], [13, 14, 21, 17, 23, 22]),
            mid([(66, -16), (44, 34), (-24, 76), (-96, 122), (-150, 190)], [14, 15, 22, 24, 30, 30]),
            mid([(4, 14), (-28, 30), (-86, 56), (-146, 84), (-194, 112)], [16, 18, 27, 38, 46, 48]),
            f]
    ts = [0, .30, .55, .78, 1]
    C = spline(ts, [k[0] for k in keys], t)
    r, a = zip(*[polar(k[1]) for k in keys])
    a = list(a)
    for i in range(1, len(a)):      # أقرب دوران دائمًا
        a[i] = a[i] - np.pi * np.round((a[i].mean() - a[i - 1].mean()) / np.pi)      # وجها الشريط سواء
    r = spline(ts, r, t); a = spline(ts, a, t)
    return C, np.stack([np.cos(a), np.sin(a)], -1) * r[:, None]

def surface(C, Hv, t, lift, seed, back=False):
    U, V = np.meshgrid(u, v, indexing='ij')
    X = C[:, 0:1] + Hv[:, 0:1] * V; Y = C[:, 1:2] + Hv[:, 1:2] * V
    k = smooth(.55, 1, t)                                   # كم صار فراشة
    edge = np.sqrt(np.clip(1 - np.abs(V) ** 9, 0, 1))
    flat = (5 + 3 * np.sin(U * 7 + seed)) * (1 - .35 * V ** 2) * edge
    puff = 30 * np.sin(np.pi * (.03 + .80 * U)) ** .85 * (1 - .45 * V ** 2) * edge
    fold = (np.cos(np.pi * (2.35 * V + .30 + .25 * np.sin(seed))) * .62 + np.cos(np.pi * (4.4 * V - .55 + seed * .2)) * .38)
    pleat = 11.5 * (1 - U) ** 1.35 * fold * edge * smooth(0, .06, U)
    wave = 3.4 * np.sin(U * 4.4 + V * 1.9 + seed) * U * (1 - .5 * U) * edge
    Z = lift + flat * (1 - k) + (puff + pleat + wave) * k
    Z -= 7 * smooth(.93, 1, U) ** 2 * (k + .3)
    if back: Z -= 17
    return X, Y, Z

def knot(t):
    """شريط يلفّ الوسط: برميل عريض بثنيات طولية"""
    k = smooth(.60, .97, t)
    if k <= 0: return None
    over = 1 + .05 * np.sin(np.pi * np.clip((t - .88) / .12, 0, 1))
    A, B = np.meshgrid(np.linspace(-1, 1, 120), np.linspace(-1, 1, 90), indexing='xy')
    wide = 71 * (1 - .05 * (1 - B ** 2)) * (1 - .17 * np.abs(B) ** 7)
    X = A * wide * (.35 + .65 * k) * over
    Y = 20.5 + B * 44.5 * (.72 + .28 * k) * (1 - .06 * np.abs(A) ** 5)
    round_x = np.sqrt(np.clip(1 - np.abs(A) ** 3.4, 0, 1)); round_y = np.sqrt(np.clip(1 - np.abs(B) ** 9, 0, 1))
    Z = 14 + 40 * k * round_x * (.35 + .65 * round_y)
    Z += (1.5 * np.cos(A * 7.5 + .5) + .9 * np.cos(A * 14 - 1 + B * .5)) * (1 - A ** 4) * round_y
    return X, Y, Z

def collar(t):
    """ياقة القميص: مفتوحة والبابيون مفكوك، وتنضم تحت العقدة حين يُعقد"""
    k = smooth(.10, .66, t)
    deep = 172 - 158 * k; spread = 1 - .62 * k
    s = np.linspace(0, 1, 60); w = np.linspace(0, 1, 40)
    S, T = np.meshgrid(s, w, indexing='ij')
    # حافة الفتحة من الرقبة إلى أسفلها، والحافة الخارجية حتى طرف الياقة
    ax = through([(82 * spread, -30), (64 * spread, 30), (37 * spread, deep * .55 + 6), (5, deep)], s)
    bx = through([(113 * spread, -30), (111 * spread, 30), (103 * spread, deep * .62 + 18), (58 - 30 * k, deep + 27 - 8 * k)], s)
    X = ax[:, 0:1] * (1 - T) + bx[:, 0:1] * T; Y = ax[:, 1:2] * (1 - T) + bx[:, 1:2] * T
    e = np.minimum(np.minimum(T, 1 - T) * 9, 1)
    Z = 5 + 9 * np.sqrt(np.clip(e, 0, 1)) * (1 - .25 * T) * np.clip((1 - S) * 14, 0, 1) ** .5
    return X, Y, Z, (ax, deep, spread)

def build(t, ink=0x070708):
    reset(); world(.06, (.86, .92, 1))
    satin = cloth('satin', ink, rough=.40, aniso=.6, spec=1., weave=.05, pitch=.9)
    dark = cloth('dark', ink, rough=.44, aniso=.5, spec=.9, weave=.05, pitch=.9)
    band = cloth('band', 0x131317, rough=.42, aniso=.3, spec=1., weave=.05, pitch=.9)
    white = cloth('white', 0xffffff, rough=.9, spec=.1, weave=.10, pitch=1.4)
    e = white.node_tree.nodes['Principled BSDF']; e.inputs['Emission Color'].default_value = (1, 1, 1, 1); e.inputs['Emission Strength'].default_value = .20
    inner = cloth('inner', 0x9aa0ad, rough=.9, spec=.05)
    n, L = inner.node_tree.nodes, inner.node_tree.links; uv = n.new('ShaderNodeUVMap'); sep = n.new('ShaderNodeSeparateXYZ'); rp = n.new('ShaderNodeValToRGB')
    L.new(uv.outputs['UV'], sep.inputs[0]); L.new(sep.outputs['Y'], rp.inputs['Fac']); L.new(rp.outputs['Color'], n['Principled BSDF'].inputs['Base Color'])
    rp.color_ramp.elements[0].color = (*lin(0x2a2d35), 1); rp.color_ramp.elements[1].color = (*lin(0xb9bec9), 1)
    catcher(X0 - 60, Y0 - 60, W + 120, H + 120)
    X, Y, Z, (ax, deep, spread) = collar(t)
    if t < .985:
        for s in (1, -1): grid('leaf', X * s, Y, Z, white)
        yy = ax[:, 1]; xx = np.maximum(ax[:, 0], 0) + 3
        w = np.linspace(-1, 1, 30); IX = xx[:, None] * w[None]; IY = np.repeat(yy[:, None], 30, 1)
        grid('inside', IX, IY, np.full_like(IX, 1.), inner)
    cross = smooth(.08, .30, t) * (1 - smooth(.62, .9, t))
    R = ribbon(t); L = ribbon(min(1, t * 1.0 + .035 * np.sin(np.pi * t)))
    for (C, Hv), s, lift, seed in ((L, -1, 11 + 2 * cross, 1.7), (R, 1, 12 + 26 * cross, .4)):
        C = C * [s, 1]; Hv = Hv * [s, 1]
        grid('rib', *surface(C, Hv, t, lift, seed), satin)
        q = smooth(.62, 1, t)
        if q > 0:
            C2 = C + np.stack([np.sign(C[:, 0]) * 3 * q, 14 * q * np.ones(NU)], -1)
            grid('under', *surface(C2, Hv * (1 - .02 * q), t, lift - 1, seed + 1.1, back=True), dark)
    k = knot(t)
    if k: grid('knot', *k, band)
    area(-330, -60, 300, 90, 620, 150, at=(-110, 60, 0))           # شريط طويل من اليسار
    area(380, -40, 280, 70, 620, 110, at=(110, 60, 0))             # وآخر أضعف من اليمين
    area(0, -330, 300, 520, 80, 95, at=(0, 30, 0))                 # من فوق، يلمع على ظهر الثنيات
    area(0, 420, 240, 420, 90, 30, at=(0, 60, 0))                  # ارتداد القميص الأبيض

if __name__ == '__main__':
    a = sys.argv[1:]
    out, scale, samples = a[0], float(a[1]), int(a[2])
    for t in map(float, a[3:]):
        build(t); camera(X0, Y0, W, H, scale); render(f'{out}-{t:.3f}.png', samples)
