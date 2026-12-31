# أصوات الأغلفة: كلها محسوبة هنا، لا تسجيل فيها لأحد
import numpy as np, wave, subprocess, os
from scipy.signal import butter, sosfilt
SR = 44100; rng = np.random.default_rng(7)
def T(s): return np.arange(int(SR * s)) / SR
def bp(x, a, b, n=2): return sosfilt(butter(n, [a, b], 'band', fs=SR, output='sos'), x)
def lp(x, a, n=2): return sosfilt(butter(n, a, 'low', fs=SR, output='sos'), x)
def noise(n): return rng.standard_normal(n)
def env(t, a, d, c=4.0): return np.clip(t / a, 0, 1) ** .7 * np.exp(-np.maximum(0, t - a) / d * c * .5)
def modal(s, fs, ds, gs): t = T(s); return sum(g * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / d) for f, d, g in zip(fs, ds, gs))
def put(o, x, at, g=1.0):
    i = int(at * SR); n = min(len(x), len(o) - i)
    if n > 0: o[i:i+n] += x[:n] * g
def paper():
    o = np.zeros(int(SR * .62)); t = T(.62)
    o += bp(noise(len(t)), 1300, 7800) * (np.exp(-((t - .17) / .085) ** 2) * .55)
    for at in np.sort(rng.beta(2.4, 3.2, 70)) * .46: put(o, bp(noise(260), 2200, 11000) * np.exp(-np.arange(260) / 38), at, rng.uniform(.15, .75))
    put(o, bp(noise(1500), 700, 5200) * np.exp(-np.arange(1500) / 210), .335, .95); put(o, modal(.05, [190, 330], [.012, .008], [1, .5]), .337, .30); return o
def tear():
    o = np.zeros(int(SR * .70)); t = T(.70); o += bp(noise(len(t)), 1800, 9000) * np.clip(t / .05, 0, 1) * np.clip((.52 - t) / .06, 0, 1) * .22; at = .03
    while at < .52: put(o, bp(noise(420), 1200, 8200) * np.exp(-np.arange(420) / 52), at, rng.uniform(.5, 1)); at += rng.uniform(.0105, .0175)
    put(o, bp(noise(1300), 800, 6500) * np.exp(-np.arange(1300) / 170), .525, 1.1); return o
def leather():
    o = np.zeros(int(SR * .72)); at = .04; f = 1.0
    while at < .40: put(o, bp(noise(700), 380, 1700) * np.exp(-np.arange(700) / 120), at, rng.uniform(.25, .6) * f); at += rng.uniform(.010, .024); f = .5 + .5 * np.sin(np.pi * (at - .04) / .36)
    t = T(.72); o += bp(noise(len(t)), 500, 2600) * np.exp(-((t - .2) / .11) ** 2) * .16
    put(o, modal(.20, [88, 142, 236], [.045, .030, .018], [1, .6, .35]), .43, .85); put(o, lp(noise(2600), 900) * np.exp(-np.arange(2600) / 360), .43, 1.6); return o
def metal():
    o = np.zeros(int(SR * .95)); F = [1960, 3140, 4510, 5870, 7930, 10350]
    for at, g, k in ((.02, .55, 1), (.095, 1, 1.013), (.215, .36, .992)):
        put(o, modal(.70, [f * k for f in F], [.20, .15, .11, .075, .05, .03], [.8, 1, .62, .5, .34, .2]), at, .22 * g); put(o, bp(noise(300), 3000, 13000) * np.exp(-np.arange(300) / 34), at, .5 * g)
    return o
def cloth():
    t = T(.66); a = np.exp(-((t - .24) / .13) ** 2); w = 1 + .35 * lp(noise(len(t)), 30) * 9
    return (bp(noise(len(t)), 420, 2700) * .9 + bp(noise(len(t)), 2700, 6200) * .22) * a * np.clip(w, .2, 2) * .8
def stone():
    t = T(.86); r = lp(np.abs(noise(len(t))), 60) * 1.3; a = np.clip(t / .06, 0, 1) * np.clip((.60 - t) / .10, 0, 1)
    o = (bp(noise(len(t)), 160, 950) * 1.1 + bp(noise(len(t)), 950, 3400) * .30) * a * np.clip(r, .3, 2) * .6
    put(o, modal(.22, [96, 171, 402, 760], [.05, .035, .018, .010], [1, .7, .35, .2]), .60, .95); put(o, bp(noise(700), 500, 3500) * np.exp(-np.arange(700) / 80), .60, .5); return o
def wood():
    t = T(.74); o = bp(noise(len(t)), 320, 2300) * np.clip(t / .05, 0, 1) * np.clip((.42 - t) / .08, 0, 1) * (.8 + .5 * np.sin(2 * np.pi * 37 * t)) * .30
    for at, g in ((.43, 1), (.505, .34)): put(o, modal(.16, [214, 473, 905, 1580], [.040, .026, .016, .009], [1, .75, .5, .3]), at, .7 * g); put(o, bp(noise(260), 900, 6000) * np.exp(-np.arange(260) / 26), at, .6 * g)
    return o
def clack():
    o = np.zeros(int(SR * .80)); at, d = .02, .047
    for i in range(10): put(o, modal(.05, [1240 * rng.uniform(.95, 1.05), 2380, 3900], [.0075, .005, .0032], [1, .7, .5]), at, rng.uniform(.38, .6)); put(o, bp(noise(200), 1500, 9000) * np.exp(-np.arange(200) / 22), at, rng.uniform(.5, .9)); at += d; d *= 1.09
    return o
def keys():
    o = np.zeros(int(SR * .72))
    for at in (.02, .125, .205, .345, .43): g = rng.uniform(.7, 1); put(o, modal(.07, [178, 420, 1900, 3300], [.016, .010, .006, .004], [.9, .5, .35, .25]), at, .6 * g); put(o, bp(noise(240), 1800, 8500) * np.exp(-np.arange(240) / 24), at, .55 * g); put(o, bp(noise(160), 2500, 9000) * np.exp(-np.arange(160) / 18), at + .055, .22 * g)
    return o
def glass():
    o = np.zeros(int(SR * 1.15))
    for at, k, g in ((.02, 1, .8), (.085, 1.19, .55), (.16, .93, .62), (.27, 1.31, .36), (.41, 1.07, .22)): put(o, modal(.75, [2480 * k, 5260 * k, 8130 * k], [.26, .13, .06], [1, .42, .2]), at, .32 * g); put(o, bp(noise(120), 5000, 14000) * np.exp(-np.arange(120) / 14), at, .25 * g)
    return o
def doors():                      # نغمتان، ثم هواء، ثم بابان ينزلقان ويقفان
    o = np.zeros(int(SR * 1.25))
    for at, f in ((.02, 784), (.24, 622.25)): put(o, modal(.55, [f, f*2, f*3.01], [.22, .11, .05], [1, .28, .10]), at, .42)
    t = T(.16); put(o, bp(noise(len(t)), 1500, 7000) * np.exp(-t / .045), .42, .55)
    t = T(.46); put(o, (bp(noise(len(t)), 180, 1100) + bp(noise(len(t)), 1100, 3000) * .25) * np.clip(t / .07, 0, 1) * np.clip((.46 - t) / .12, 0, 1), .46, .50)
    put(o, modal(.18, [104, 188, 420], [.045, .028, .014], [1, .6, .3]), .92, .85); put(o, bp(noise(500), 500, 3200) * np.exp(-np.arange(500) / 70), .92, .40)
    return o
for f in (paper, tear, leather, metal, cloth, stone, wood, clack, keys, glass, doors):
    x = f(); x = np.concatenate([x, np.zeros(1200)]); n = 900; x[-n:] *= np.linspace(1, 0, n); x[:90] *= np.linspace(0, 1, 90); x = np.tanh(x / np.abs(x).max() * 1.15); rms = np.sqrt(np.mean(x[np.abs(x) > .02] ** 2)); x *= min(.55 / np.abs(x).max(), .13 / rms)
    p = f'/home/claude/foley/{f.__name__}'; w = wave.open(p + '.wav', 'wb'); w.setparams((1, 2, SR, 0, 'NONE', '')); w.writeframes((x * 32767).astype('<i2').tobytes()); w.close()
    out = f'/home/claude/khazna/Resources/Sounds/{f.__name__}.m4a'; subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', p + '.wav', '-c:a', 'aac', '-b:a', '96k', out], check=True); print(f.__name__, round(len(x) / SR, 2), round(np.abs(x).max(), 2), round(rms, 3), os.path.getsize(out) // 1024, 'KB')
