"""المدينة من خريطة الشارع المفتوحة والارتفاعات المفتوحة:  python3 pack.py مجلد_الشوارع مجلد_الارتفاعات مجلد_الخروج"""
import json, math, sys, glob, os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
from matplotlib.path import Path
SRC, DEM, OUT = sys.argv[1:4]; LA0, LO0 = 46.6262, 10.6005; KX = 111320 * math.cos(math.radians(LA0)); KY = 111132; CELL = 400
xy = lambda p: ((p['lon'] - LO0) * KX, -(p['lat'] - LA0) * KY)
def mosaic(z):
    f = [tuple(map(int, os.path.basename(p)[:-4].split('_'))) for p in glob.glob(f'{DEM}/{z}_*.png')]; x0 = min(a[1] for a in f); y0 = min(a[2] for a in f); M = np.zeros(((max(a[2] for a in f) - y0 + 1) * 256, (max(a[1] for a in f) - x0 + 1) * 256), np.float32)
    for _, x, y in f: a = np.asarray(Image.open(f'{DEM}/{z}_{x}_{y}.png').convert('RGB')).astype(np.float32); M[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
    return M, x0, y0
def height(D, z, X, Z):
    M, x0, y0 = D; lo = X / KX + LO0; la = -Z / KY + LA0; n = 2 ** z; tx = ((lo + 180) / 360 * n - x0) * 256 - .5; ty = ((1 - np.arcsinh(np.tan(np.radians(la))) / math.pi) / 2 * n - y0) * 256 - .5
    return map_coordinates(M, [ty, tx], order=1, mode='nearest')
def grid(z, sig, x0, x1, z0, z1, s):
    D = mosaic(z); D = (gaussian_filter(D[0], sig), *D[1:]); gx = np.arange(x0, x1 + 1, s); gz = np.arange(z0, z1 + 1, s); return dict(x=x0, z=z0, s=s, nx=len(gx), nz=len(gz)), np.round((height(D, z, *np.meshgrid(gx, gz)) - 890) * 8).clip(-32767, 32767).astype('<i2')
near, N = grid(13, 1.5, -7200, 16200, -9300, 4500, 24); far, R = grid(11, .8, -24000, 30000, -25000, 24000, 180)
open(OUT + '/relief.bin', 'wb').write(N.tobytes() + R.tobytes()); print('relief', near, far, (N.nbytes + R.nbytes) // 1024, 'KB')
cells = {}
def cell(x, z):
    k = (math.floor(x / CELL), math.floor(z / CELL)); return cells.setdefault(k, dict(b=[], r=[], t=[], o=[])), k[0] * CELL, k[1] * CELL
E = {}
for f in glob.glob(SRC + '/c_*.json'):
    for e in json.load(open(f))['elements']: E.setdefault((e['type'], e['id']), e)
E = list(E.values()); J = json.load(open(OUT + '/lines.json')); W = []
for w in J['ways']:
    la = lo = 0
    for i in range(0, len(w), 2): la += w[i]; lo += w[i + 1]; W.append(((lo * 1e-6 - LO0) * KX, -(la * 1e-6 - LA0) * KY))
# نقاط الخطوط متقاربة، فنعرف ما هو قريب منها
Q = []; 
for a, b in zip(W, W[1:]):
    d = math.hypot(b[0] - a[0], b[1] - a[1])
    if d < 3000: n = max(1, int(d // 25)); Q += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
T = cKDTree(np.array(Q)); dist = lambda p: T.query(p)[0]
area = lambda r: abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(r, r[1:] + r[:1]))) / 2
def rings(e):
    if e['type'] == 'way': return [[xy(p) for p in e['geometry']]] if len(e.get('geometry', [])) > 3 else []
    out, parts = [], [[xy(p) for p in m['geometry']] for m in e.get('members', []) if m.get('role') in ('outer', '') and m.get('geometry')]
    while parts:
        c = parts.pop(0); ok = True
        while ok and c[0] != c[-1]:
            ok = False
            for i, q in enumerate(parts):
                if q[0] == c[-1]: c = c + q[1:]; parts.pop(i); ok = True; break
                if q[-1] == c[-1]: c = c + q[::-1][1:]; parts.pop(i); ok = True; break
        if len(c) > 3: out.append(c)
    return out
inb = lambda x, z: -5400 < x < 14800 and -8000 < z < 2700
B = Rn = 0; X0, Z0, K = -5600, -8200, 2.; mask = np.zeros((int(11200 / K), int(20600 / K)), np.uint8)
from PIL import ImageDraw
im = Image.fromarray(mask); dr = ImageDraw.Draw(im); px = lambda r: [((x - X0) / K, (z - Z0) / K) for x, z in r]
CL = dict(primary=0, trunk=0, primary_link=1, secondary=1, secondary_link=2, tertiary=2, unclassified=3, residential=3, living_street=4, service=5, pedestrian=4, footway=6, cycleway=6)
for e in E:
    t = e.get('tags', {})
    if 'building' in t:
        for r in rings(e):
            r = r[:-1] if r[0] == r[-1] else r; A = area(r); cx = sum(p[0] for p in r) / len(r); cz = sum(p[1] for p in r) / len(r)
            if A < 14 or not inb(cx, cz): continue
            d = dist((cx, cz))
            if d > 1500 or (d > 700 and A < 40): continue
            k = t['building']; church = k in ('church', 'chapel') or (t.get('amenity') == 'place_of_worship' and A > 60)
            try: h = float(t['building:levels']) * 2.9 + .6
            except: h = 2.8 if A < 40 or k in ('garage', 'garages', 'shed', 'hut') else 6.4 if A < 700 else 7.5
            fl = k in ('industrial', 'warehouse', 'retail', 'greenhouse', 'commercial') or t.get('roof:shape') == 'flat'
            # نقاط على خط واحد لا تفيد
            q = [p for i, p in enumerate(r) if abs((p[0] - r[i - 1][0]) * (r[(i + 1) % len(r)][1] - p[1]) - (p[1] - r[i - 1][1]) * (r[(i + 1) % len(r)][0] - p[0])) > .25 * max(1, math.hypot(r[(i + 1) % len(r)][0] - r[i - 1][0], r[(i + 1) % len(r)][1] - r[i - 1][1]))]
            if len(q) < 3: q = r
            c, x, z = cell(cx, cz); c['b'].append([2 if church else 1 if fl else 0, round((9 if church else min(h, 30)) * 10)] + [round(v * 10) for p in q for v in (p[0] - x, p[1] - z)]); B += 1; dr.polygon(px(r), 1); dr.line(px(r + r[:1]), 1, width=3)
    h = t.get('highway')
    if h in CL and e['type'] == 'way' and t.get('area') != 'yes' and t.get('tunnel', 'no') == 'no':
        P = [xy(p) for p in e['geometry']]; w = [8.6, 7.4, 6.4, 5.2, 4.2, 3.4, 2][CL[h]]; dr.line(px(P), 1, width=max(1, round((w + 4) / K)))
        m = P[len(P) // 2]; lim = 1500 if CL[h] < 4 else 420 if CL[h] == 5 else 220
        if not inb(*m) or dist(m) > lim: continue
        # طريق طويل يُقسم بين الخلايا
        part = [P[0]]
        for a, b in zip(P, P[1:]):
            part.append(b); k0 = (part[0][0] // CELL, part[0][1] // CELL)
            if len(part) > 2 and (b[0] // CELL, b[1] // CELL) != k0 or len(part) > 60: c, x, z = cell(*part[len(part) // 2]); c['r'].append([CL[h]] + [round(v * 10) for p in part for v in (p[0] - x, p[1] - z)]); part = [b]
        if len(part) > 1: c, x, z = cell(*part[len(part) // 2]); c['r'].append([CL[h]] + [round(v * 10) for p in part for v in (p[0] - x, p[1] - z)])
        Rn += 1
    if t.get('railway') == 'rail': dr.line(px([xy(p) for p in e['geometry']]), 1, width=5)
    if t.get('natural') == 'water':
        for r in rings(e): dr.polygon(px(r), 1)
    if t.get('waterway') in ('river', 'stream') and e['type'] == 'way': dr.line(px([xy(p) for p in e['geometry']]), 1, width=6 if t['waterway'] == 'river' else 3)
# الخطوط نفسها خالية من الشجر
for i in range(0, len(Q) - 1): 
    if abs(Q[i][0] - Q[i + 1][0]) < 60 and abs(Q[i][1] - Q[i + 1][1]) < 60: dr.line(px([Q[i], Q[i + 1]]), 1, width=6)
mask = np.asarray(im); free = lambda x, z: inb(x, z) and mask[int((z - Z0) / K), int((x - X0) / K)] == 0
rng = np.random.default_rng(3); TN = ON = 0
def tree(x, z, kind, s):
    global TN
    if not free(x, z): return
    c, a, b = cell(x, z); c['t'] += [round((x - a) * 2), round((z - b) * 2), (20 if kind else 0) + max(4, min(19, round(s * 10)))]; TN += 1
for e in E:
    t = e.get('tags', {}); k = t.get('landuse') or t.get('natural')
    if e['type'] == 'node':
        if t.get('natural') == 'tree': x, z = xy(e); (dist((x, z)) < 900) and tree(x, z, 0, rng.uniform(.8, 1.15))
        continue
    if 'building' in t or k not in ('forest', 'wood', 'scrub', 'orchard', 'vineyard', 'meadow', 'grass', 'residential'): continue
    for r in rings(e):
        q = np.array(r); lo, hi = q.min(0), q.max(0); lo = np.maximum(lo, [-5400, -8000]); hi = np.minimum(hi, [14800, 2700])
        if (hi <= lo).any(): continue
        pa = Path(q)
        if k in ('orchard', 'vineyard'):
            from math import hypot
            i = max(range(len(r) - 1), key=lambda i: hypot(r[i + 1][0] - r[i][0], r[i + 1][1] - r[i][1])); d = np.array(r[i + 1]) - r[i]; d /= np.hypot(*d); n = np.array([-d[1], d[0]]); u, v = q @ d, q @ n; y = v.min() + 2.5
            while y < v.max():
                run = None; s = u.min(); S = np.arange(u.min(), u.max() + 5, 5.); pt = S[:, None] * d + y * n; ins = pa.contains_points(pt); near_ = T.query(pt)[0] < 190
                for s, p, a in zip(S, pt, ins & near_):
                    a = a and free(*p)
                    if a and run is None: run = s
                    if not a and run is not None:
                        if s - run > 9:
                            A_, B_ = run * d + y * n, (s - 5) * d + y * n; c, a0, b0 = cell(*((A_ + B_) / 2)); c['o'] += [round(float(w) * 2) for w in (A_[0] - a0, A_[1] - b0, B_[0] - a0, B_[1] - b0)]; ON += 1
                        run = None
                y += 5.5
            continue
        dn = dict(forest=1 / 75, wood=1 / 75, scrub=1 / 240, meadow=1 / 6000, grass=1 / 900, residential=1 / 700)[k]; m = int((hi - lo).prod() * dn)
        if not m: continue
        pt = lo + rng.random((m, 2)) * (hi - lo); pt = pt[pa.contains_points(pt)]
        if not len(pt): continue
        d = T.query(pt)[0]
        for (x, z), e_ in zip(pt, d):
            if e_ < 330 or (e_ < 800 and rng.random() < .35): tree(float(x), float(z), k in ('forest', 'wood') and rng.random() < .82, float(rng.uniform(.75, 1.3) * (.5 if k == 'scrub' else 1)))
o = dict(near=near, far=far, cell=CELL, cells={f'{k[0]},{k[1]}': {a: b for a, b in v.items() if b} for k, v in cells.items()})
# السكة والأرصفة
rl, pl = [], []
for e in E + json.load(open(SRC + '/m_rail.json'))['elements']:
    t = e.get('tags', {})
    if e['type'] != 'way' or e['id'] in {x[0] for x in rl}: continue
    if t.get('railway') == 'rail': P = [xy(p) for p in e['geometry']]; (any(inb(*p) for p in P)) and rl.append((e['id'], [round(v * 10) for p in P for v in p], t.get('electrified')))
    if t.get('railway') == 'platform' and e['id'] not in {x[0] for x in pl}: pl.append((e['id'], [round(v * 10) for p in e['geometry'] for v in xy(p)]))
print('rails', len(rl), {x[2] for x in rl}, 'platforms', len(pl)); o['rail'] = [x[1] for x in rl]; o['plat'] = [x[1] for x in pl]
json.dump(o, open(OUT + '/town.json', 'w'), separators=(',', ':')); print('buildings', B, 'roads', Rn, 'trees', TN, 'rows', ON, 'cells', len(cells), os.path.getsize(OUT + '/town.json') // 1024, 'KB')
