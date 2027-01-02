"""أصوات الأشكال، كلها محسوبة هنا: لمسة، واختيار، ولوح يفتح، ووصول. python3 laut.py"""
import numpy as np, subprocess, os
from scipy import signal as sg
R = 44100; OUT = '../../Resources/Sounds/'; rng = np.random.default_rng(12)
t = lambda s: np.arange(int(s * R)) / R
def env(n, a, d): x = np.arange(n) / R; return np.minimum(1, x / a) * np.exp(-np.maximum(0, x - a) / d)
def noise(s): return rng.standard_normal(int(s * R))
def band(x, lo, hi, o=2): return sg.sosfilt(sg.butter(o, [lo, min(hi, R * .49)], 'band', fs=R, output='sos'), x)
def mix(L, s): o = np.zeros(int(s * R)); [np.add.at(o, np.arange(int(a * R), min(len(o), int(a * R) + len(x))), x[:max(0, len(o) - int(a * R))]) for a, x in L]; return o
def modes(s, f, a, d): x = t(s); return sum(q * np.sin(2 * np.pi * w * x + rng.uniform(0, 6)) * np.exp(-x / e) for w, q, e in zip(f, a, d))
def room(x, s=.12, k=.16): h = noise(s) * np.exp(-t(s) / (s / 5)); h = band(h, 300, 7000); h /= np.sqrt((h ** 2).sum()); return x + k * sg.fftconvolve(x, h)[:len(x)]
def crack(f, d, g=1.): n = noise(d * 6); return g * band(n, f * .5, f * 2.2) * env(len(n), .0004, d)
# الشمع: كسرة جافة خفيفة وطقطقات صغيرة بعدها
def wax(k):
    c = [(0, crack(1500, .011, 1.)), (.004, crack(420, .024, .8))] + [(.018 + .012 * i + rng.uniform(0, .008), crack(rng.uniform(1800, 4200), .004, .34 / (1 + i * .35))) for i in range(7)]
    if k == 'tap': return mix(c, .34)
    if k == 'sel': return mix([(0, crack(900, .010, .8)), (.003, crack(260, .03, .9))], .2)
    if k == 'open': n = noise(.5); w = band(n, 700, 5200) * np.sin(np.pi * np.clip(t(.5) / .46, 0, 1)) ** 1.5 * (.6 + .4 * np.abs(band(noise(.5), 8, 40)) * 2.2); return mix([(0, w * .42), (.40, crack(300, .03, .9)), (.404, crack(1500, .008, .5))], .62)
    return mix([(0, crack(240, .05, 1.1)), (.01, crack(1100, .012, .5)), (.16, modes(.5, [523, 784], [.16, .10], [.16, .14]))], .7)
# الذهب: قطعة نقد على حجر
def coin(b, s=.7, g=1.): return g * modes(s, [b, b * 1.51, b * 2.31, b * 2.93, b * 4.1, b * 5.2], [1, .62, .5, .3, .2, .12], [.17, .13, .10, .07, .05, .03]) * np.minimum(1, t(s) / .0006)
def gold(k):
    if k == 'tap': return mix([(0, coin(2350, .6, .5)), (0, crack(5200, .002, .5)), (.085, coin(2790, .5, .3))], .7)
    if k == 'sel': return mix([(0, coin(3100, .35, .36))], .4)
    if k == 'open': return mix([(.055 * i, coin(f, .6, .27 - .02 * i)) for i, f in enumerate((1568, 1975, 2349, 3136))], .95)
    return mix([(.0, coin(1568, .9, .4)), (.13, coin(2093, .9, .4)), (.26, coin(3136, 1., .42))], 1.35)
# النقطة: قطرة ماء
def drop(f, s=.16, g=1., up=1.9): x = t(s); w = f * (1 + (up - 1) * np.clip(x / .055, 0, 1) ** 1.6); return g * np.sin(2 * np.pi * np.cumsum(w) / R) * np.exp(-x / .032) * np.minimum(1, x / .0012)
def dot(k):
    if k == 'tap': return mix([(0, drop(560, .2)), (.19, drop(760, .16, .36)), (.30, drop(880, .14, .15))], .5)
    if k == 'sel': return mix([(0, drop(900, .14, .7, 1.5))], .2)
    if k == 'open': return mix([(0, drop(300, .3, 1., 2.6)), (.05, modes(.4, [220, 330], [.3, .15], [.10, .09]))], .5)
    return mix([(0, drop(520)), (.12, drop(660)), (.24, drop(880, .3, 1., 1.4))], .6)
# الورق: احتكاك قصير وطيّة
def rub(s, lo, hi, p=1.6, g=1.): x = t(s); return g * band(noise(s), lo, hi) * np.sin(np.pi * np.clip(x / s, 0, 1)) ** p * (.55 + .9 * np.abs(band(noise(s), 15, 90)) * 2)
def paper(k):
    if k == 'tap': return mix([(0, rub(.085, 1800, 9000, 1.2, .9)), (.05, crack(2600, .006, .5)), (.10, rub(.07, 2500, 10000, 1.4, .45))], .26)
    if k == 'sel': return mix([(0, crack(3200, .004, .7)), (.0, rub(.05, 2500, 9000, 1, .4))], .12)
    if k == 'open': return mix([(0, rub(.30, 1200, 8000, 1.3, .9)), (.21, rub(.18, 2000, 9500, 1.2, .8)), (.36, crack(700, .014, .9))], .55)
    return mix([(0, rub(.16, 1500, 8000, 1.2, .8)), (.13, crack(600, .02, 1.)), (.24, crack(900, .016, .8))], .5)
# لوحة المحطة: صفائح تقع واحدة بعد واحدة
def clap(g=1.): return mix([(0, crack(rng.uniform(2100, 2700), .0045, g)), (.0006, modes(.05, [rng.uniform(880, 960), 1740, 2980], [.5, .3, .2], [.007, .005, .003]) * g)], .06)
def board(k):
    if k == 'tap': return mix([(.064 * i, clap(1 - .22 * (i % 2))) for i in range(4)], .34)
    if k == 'sel': return mix([(0, clap(.9))], .09)
    if k == 'open': a, L = 0, []; r = .030; 
    if k == 'open':
        for i in range(17): L.append((a, clap(rng.uniform(.5, 1)))); a += r * (1 + (i / 11) ** 2.2)
        return mix(L, a + .12)
    return mix([(.05 * i, clap(.8)) for i in range(5)] + [(.34, modes(.8, [659, 988], [.34, .2], [.22, .18])), (.34, clap(.5))], 1.2)
# الجليد: شقّ زجاجي عالٍ يتردد
def shard(f, g=1., s=.3): return g * modes(s, [f, f * 1.37, f * 1.93, f * 2.71], [1, .6, .5, .3], [.045, .03, .024, .014])
def ice(k):
    if k == 'tap': return mix([(0, crack(3600, .005, 1.1)), (.001, shard(2900, .34)), (.022, crack(5200, .003, .5)), (.034, shard(4100, .22)), (.06, shard(5300, .13)), (.088, crack(6200, .002, .24))], .42)
    if k == 'sel': return mix([(0, crack(4200, .003, .6)), (.0, shard(4600, .26, .2))], .24)
    if k == 'open': L = [(x, crack(rng.uniform(2500, 7000), rng.uniform(.0015, .004), rng.uniform(.15, .6))) for x in np.sort(rng.uniform(0, .42, 26) ** 1.1)]; return mix(L + [(.02, rub(.44, 5000, 14000, 1.2, .22)), (.40, shard(2400, .3, .4))], .8)
    return mix([(.0, shard(2093, .5, .6)), (.11, shard(2637, .5, .6)), (.22, shard(3520, .5, .7)), (.0, crack(4000, .004, .5))], .95)
for n, f in dict(wax=wax, gold=gold, dot=dot, paper=paper, board=board, ice=ice).items():
    for k in ('tap', 'sel', 'open', 'done'):
        x = room(f(k)); x = x / np.abs(x).max() * dict(tap=.72, sel=.42, open=.66, done=.7)[k]; e = min(len(x), 900); x[-e:] *= np.linspace(1, 0, e); w = f'/tmp/{n}-{k}.raw'; (x * 32767).astype('<i2').tofile(w); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 's16le', '-ar', str(R), '-ac', '1', '-i', w, '-c:a', 'aac', '-b:a', '72k', f'{OUT}gown-{n}-{k}.m4a'], check=True); os.remove(w)
