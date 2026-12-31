"""بقية الأقمشة: بطانة السترة، جيبها الداخلي، مخمل العلبة، حزام الخصر"""
import sys, numpy as np; sys.path.insert(0, '/home/claude/suit/art')
from scipy.ndimage import gaussian_filter as blur
from suit import rgb, sm, mix, noise, save
O = '/home/claude/suit/out/'

def fld(w, h, k): return np.meshgrid((np.arange(int(w * k)) + .5) / k, (np.arange(int(h * k)) + .5) / k)
def satin(X, Y, seed=0, dark=0x08080a, hi=0x3a3c45, gain=1.):
    """طيات طويلة هادئة، كقماش مشدود من فوق"""
    q = X + 26 * np.sin(Y / 210 + seed) + 11 * np.sin(Y / 87 + 2 * seed + 1)
    a = np.sin(q / 34 + .8 * np.sin(q / 91 + seed)) * .5 + .5; b = np.sin(q / 15.5 + 1.7 + Y / 300) * .5 + .5
    L = (a ** 5 * .55 + b ** 7 * .16 + .16) * gain
    L *= 1 + .05 * noise(X.shape, 5 + seed, .5, 9)
    return mix(rgb(dark), rgb(hi), np.clip(L, 0, 1))

def lining():
    X, Y = fld(400, 868, 2); c = satin(X, Y); v = 1 - .30 * sm(.25, 1.0, np.hypot((X - 200) / 330, (Y - 300) / 760)); save(O + 'lining.png', c * v[..., None])

def pocket():
    """جيب داخلي: حافة ساتان مطوية، ولسان مثلث بزر"""
    w, h, k = 400, 330, 2.6; X, Y = fld(w, h, k)
    lip = 26 + 5.5 * np.cos((X - 200) / 200 * np.pi * .5) * 1.0                       # فتحة الجيب تهبط قليلًا في الوسط
    d = Y - lip; c = satin(X * 1.04 + 30, Y + 300, 2, 0x0b0b0e, 0x43454f)
    # الحافة: لفّة عرضها ١٣ نقطة
    e = np.clip(d / 13, 0, 1); roll = np.exp(-((e - .30) / .22) ** 2) * .62 + .10; roll *= 1 + .07 * noise(X.shape, 31, 9, .5)
    rim = mix(rgb(0x060607), rgb(0x9da0ab), np.clip(roll, 0, 1)); m = (d < 13)[..., None]; c = np.where(m, rim, c * (1 - .62 * np.exp(-np.clip(d - 13, 0, 99) / 5))[..., None])
    st = np.exp(-((d - 19) / .55) ** 2) * ((X % 7.2) < 4.4); c = c * (1 - .55 * np.exp(-((d - 19.9) / .8) ** 2) * ((X % 7.2) < 4.8))[..., None]; c = mix(c, rgb(0x6d717c), st * .8)
    a = np.clip(d * k + .5, 0, 1); 
    # لسان الجيب
    t = (Y - (lip + 1)); half = 27 * (1 - t / 40); q = np.minimum(half - np.abs(X - 200), t); tm = np.clip(q * k * .75 + .5, 0, 1) * (t > 0)
    sh = blur(np.roll(tm, int(3 * k), 0), 3.2 * k) * .75; c = c * (1 - sh * (1 - tm))[..., None]
    g = mix(rgb(0x101013), rgb(0x5b5e69), np.clip(.30 + .55 * np.exp(-((X - 190 + t * .25) / 11) ** 2) - t / 130, 0, 1)); g = g * (1 - .8 * np.exp(-np.clip(q, 0, 99) / 1.1))[..., None]; g = mix(g, rgb(0x8a8d98), np.exp(-((q - 3.4) / .42) ** 2) * (((X + Y) % 5.2) < 3.1) * .7)
    c = c * (1 - tm[..., None]) + g * tm[..., None]
    save(O + 'pocket.png', np.dstack([c, a]))

def velvet():
    """وسادة العلبة: مخمل رمادي لؤلؤي، منفوخة الحواف"""
    w, h, k = 370, 380, 2.4; X, Y = fld(w, h, k); r = np.minimum(np.minimum(X, w - X), np.minimum(Y, h - Y))
    n = noise(X.shape, 41, .55 * k); n2 = noise(X.shape, 42, 3.2 * k); n3 = noise(X.shape, 43, 26 * k)
    L = .86 + .020 * n + .022 * n2 + .040 * n3 - .16 * np.exp(-r / 9) + .10 * np.exp(-((np.minimum(X, Y) - 6) / 7) ** 2) * (Y < h * .9) - .10 * sm(.2 * h, h, Y)
    save(O + 'velvet.png', rgb(0xc9cbd2) * L[..., None])

def sash():
    """حزام الخصر: ثلاث ثنيات أفقية من الساتان"""
    w, h, k = 440, 112, 3; X, Y = fld(w, h, k); c = np.zeros((*X.shape, 3)); sag = 2.2 * np.cos((X - 220) / 220 * np.pi * .5)
    y0 = Y - 6 - (2.2 - sag); lum = np.zeros_like(X)
    for a, b in ((0, 19), (19, 79), (79, 112)):
        t = (y0 - a) / (b - a); on = (t >= 0) & (t < 1.05); u = (y0 - a)
        L = .62 * np.exp(-((u - 2.0) / 1.5) ** 2) + .30 * np.exp(-((u - 9) / (9 if b - a > 30 else 5)) ** 2) + .09 - .10 * sm(.55, 1, t); L *= 1 + .16 * np.sin(X / 61 + a) + .10 * np.sin(X / 23 + a * 2)
        L = np.where(t > 0, L, 0) * (1 - .7 * sm(.90, 1.0, t)); lum = np.where(on, L, lum)
    lum *= 1 + .06 * noise(X.shape, 51, 11 * k / 3, .4); c = mix(rgb(0x050506), rgb(0x9da0ab), np.clip(lum, 0, 1)); al = np.clip(y0 * k + .5, 0, 1)
    sh = np.exp(-np.clip(-y0, 0, 99) / 2.6) * .55 * (y0 < 0); A = al + sh * (1 - al); save(O + 'sash.png', np.dstack([c * (al / np.maximum(A, 1e-4))[..., None], A]))

lining(); pocket(); velvet(); sash()
