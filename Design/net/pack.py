"""المدينة من خريطة الشارع المفتوحة والارتفاعات المفتوحة:  python3 pack.py مجلد_الشوارع مجلد_الارتفاعات مجلد_الخروج ملف_الليزر.npz"""
import json, math, sys, glob, os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter, distance_transform_edt
from pyproj import Transformer
from scipy.spatial import cKDTree
from matplotlib.path import Path
SRC, DEM, OUT, LID = sys.argv[1:5]; LA0, LO0 = 46.6262, 10.6005; KX = 111320 * math.cos(math.radians(LA0)); KY = 111132; CELL = 400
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
far, R = grid(11, .8, -24000, 30000, -25000, 24000, 180)
# قياس الليزر الرسمي: شبكة ٢٫٥ م بإحداثيات الخريطة هنا
S = 2.5; GX0, GZ0, GX1, GZ1 = -7212., -9312., 16212., 4512.; gw, gh = int((GX1 - GX0) / S) + 1, int((GZ1 - GZ0) / S) + 1; Lz = np.load(LID); E0, N1 = float(Lz['e0']), float(Lz['n1']); P0 = Transformer.from_crs(4326, 25832, always_xy=True)
def lidar(a):
    o = np.empty((gh, gw), np.float32); x = GX0 + np.arange(gw) * S
    for j in range(0, gh, 400):
        z = GZ0 + np.arange(j, min(gh, j + 400)) * S; X, Z = np.meshgrid(x, z); e, n = P0.transform(X / KX + LO0, -Z / KY + LA0); o[j:j + 400] = map_coordinates(a, [(N1 - n) / 2.5 - .5, (e - E0) / 2.5 - .5], order=1, cval=np.nan)
    return o
soil_, top_ = lidar(Lz['t']), lidar(Lz['s']); up = np.nan_to_num(top_ - soil_, nan=0.); hole = ~np.isfinite(soil_); D13 = mosaic(13)
for j in range(0, gh, 400):
    m = hole[j:j + 400]
    if m.any(): X, Z = np.meshgrid(GX0 + np.arange(gw) * S, GZ0 + np.arange(j, min(gh, j + 400)) * S); soil_[j:j + 400][m] = height(D13, 13, X[m], Z[m])
if hole.any(): q = distance_transform_edt(~hole); b = gaussian_filter(soil_, 24); u = np.clip(1 - q / 60, 0, 1); soil_ = np.where(hole, soil_, soil_ * (1 - u) + b * u)
gi = lambda x, z: ((z - GZ0) / S, (x - GX0) / S); look = lambda a, x, z: float(a[min(gh - 1, max(0, round((z - GZ0) / S))), min(gw - 1, max(0, round((x - GX0) / S)))])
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
from PIL import ImageDraw
for e in E + json.load(open(SRC + '/m_rail.json'))['elements']:
    t = e.get('tags', {})
    if e['type'] != 'way' or t.get('bridge', 'no') == 'no' or not (t.get('highway') or t.get('railway') == 'rail'): continue
    P = np.array([xy(p) for p in e['geometry']]); a, b = P[0], P[-1]; l = math.hypot(*(b - a))
    if l < 4 or l > 260 or not (GX0 + 40 < a[0] < GX1 - 40 and GZ0 + 40 < a[1] < GZ1 - 40): continue
    d = (b - a) / l; a, b = a - d * 7, b + d * 7; l += 14; ha, hb = look(soil_, *a), look(soil_, *b); w = 11. if t.get('highway') not in ('footway', 'cycleway', 'path', 'track') else 4.
    i0, j0 = [int(v) for v in gi(min(a[0], b[0]) - w, min(a[1], b[1]) - w)]; i1, j1 = [int(v) + 2 for v in gi(max(a[0], b[0]) + w, max(a[1], b[1]) + w)]; X, Z = np.meshgrid(GX0 + np.arange(j0, j1) * S, GZ0 + np.arange(i0, i1) * S); u = ((X - a[0]) * d[0] + (Z - a[1]) * d[1]) / l; v = np.abs((X - a[0]) * d[1] - (Z - a[1]) * d[0]); q = soil_[i0:i1, j0:j1]; m = (u >= 0) & (u <= 1) & (v < w); q[m] = np.maximum(q[m], (ha + (hb - ha) * u)[m])
# الطريق والسكة مستويان عرضًا: لا تعلو الأرض عليهما
hx = {}; lines_ = [[xy(p) for p in e['geometry']] for e in json.load(open(SRC + '/m_rail.json'))['elements'] if e['type'] == 'way' and e.get('tags', {}).get('railway') == 'rail']
for w in json.load(open(OUT + '/lines.json'))['ways']:
    q = np.cumsum(np.array(w).reshape(-1, 2), 0) * 1e-6; lines_.append(np.column_stack([(q[:, 1] - LO0) * KX, -(q[:, 0] - LA0) * KY]))
mk = np.ones((gh, gw), bool); hv = np.zeros((gh, gw), np.float32)
for P in lines_:
    P = np.array(P); l = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
    if l[-1] < 5: continue
    u = np.arange(0, l[-1], 2.); x, z = np.interp(u, l, P[:, 0]), np.interp(u, l, P[:, 1]); g = np.round((z - GZ0) / S).astype(int), np.round((x - GX0) / S).astype(int); ok = (g[0] > 2) & (g[0] < gh - 3) & (g[1] > 2) & (g[1] < gw - 3); h = gaussian_filter(map_coordinates(soil_, gi(x, z), order=1, mode='nearest'), min(6, len(x) / 6), mode='nearest'); mk[g[0][ok], g[1][ok]] = False; hv[g[0][ok], g[1][ok]] = h[ok]
d_, ii = distance_transform_edt(mk, return_indices=True); d_ = d_.astype(np.float32) * S; m = d_ < 26; u = np.clip((26 - d_[m]) / 17, 0, 1); u = u * u * (3 - 2 * u); soil_[m] = soil_[m] * (1 - u) + hv[ii[0][m], ii[1][m]] * u; del d_, ii, m, u
STEP = 12.; sm = gaussian_filter(soil_, 2.); nx, nz = int((GX1 - GX0) / STEP) + 1, int((GZ1 - GZ0) / STEP) + 1; X, Z = np.meshgrid(GX0 + np.arange(nx) * STEP, GZ0 + np.arange(nz) * STEP); near = dict(x=GX0, z=GZ0, s=STEP, nx=nx, nz=nz); N = np.round((map_coordinates(sm, [(Z - GZ0) / S, (X - GX0) / S], order=1) - 890) * 8).clip(-32767, 32767).astype('<i2')
open(OUT + '/relief.bin', 'wb').write(N.tobytes() + R.tobytes()); print('relief', near, far, (N.nbytes + R.nbytes) // 1024, 'KB')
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
B = Rn = REAL = 0; X0, Z0, K = -5600, -8200, 2.; mask = np.zeros((int(11200 / K), int(20600 / K)), np.uint8)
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
            h = 9 if church else h; fl = k in ('industrial', 'warehouse', 'retail', 'greenhouse', 'commercial') or t.get('roof:shape') == 'flat'
            # نقاط على خط واحد لا تفيد
            q = [p for i, p in enumerate(r) if abs((p[0] - r[i - 1][0]) * (r[(i + 1) % len(r)][1] - p[1]) - (p[1] - r[i - 1][1]) * (r[(i + 1) % len(r)][0] - p[0])) > .25 * max(1, math.hypot(r[(i + 1) % len(r)][0] - r[i - 1][0], r[(i + 1) % len(r)][1] - r[i - 1][1]))]
            if len(q) < 3: q = r
            q_ = np.array(r); i0, j0 = [int(v) for v in gi(*q_.min(0))]; i1, j1 = [int(v) + 2 for v in gi(*q_.max(0))]; X, Z = np.meshgrid(GX0 + np.arange(j0, j1) * S, GZ0 + np.arange(i0, i1) * S); v = up[i0:i1, j0:j1][Path(q_).contains_points(np.column_stack([X.ravel(), Z.ravel()]), radius=.6).reshape(X.shape)] if i0 >= 0 and j0 >= 0 else np.zeros(0)
            if len(v) and np.percentile(v, 80) > 1.9:
                e_ = np.array(r); g_ = min((np.ptp(e_ @ [math.cos(a), math.sin(a)]) for a in np.arange(0, math.pi, .09)), default=8); top = float(np.percentile(v, 92)); h = float(np.median(v)) if fl or A > 1300 else max(2.1, top - .38 * g_ / 2); REAL += 1
                if church: h = max(6, min(13, float(np.percentile(v, 55))))
            c, x, z = cell(cx, cz); c['b'].append([2 if church else 1 if fl else 0, round(min(h, 30) * 10)] + [round(v * 10) for p in q for v in (p[0] - x, p[1] - z)]); B += 1; dr.polygon(px(r), 1); dr.line(px(r + r[:1]), 1, width=3)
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
rng = np.random.default_rng(3); TN = ON = 0; WOOD = []; wi = Image.new('L', (gw, gh)); wd = ImageDraw.Draw(wi)
def tree(x, z, kind, s):
    global TN
    if not free(x, z): return
    c, a, b = cell(x, z); c['t'] += [round((x - a) * 2), round((z - b) * 2), (20 if kind else 0) + max(4, min(19, round(s * 10)))]; TN += 1
for e in E:
    t = e.get('tags', {}); k = t.get('landuse') or t.get('natural')
    if e['type'] == 'node':
        if t.get('natural') == 'tree': x, z = xy(e); (dist((x, z)) < 900 and look(up, x, z) < 2.8) and tree(x, z, 0, rng.uniform(.7, 1.))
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
                run = None; s = u.min(); S_ = np.arange(u.min(), u.max() + 5, 5.); pt = S_[:, None] * d + y * n; ins = pa.contains_points(pt); near_ = T.query(pt)[0] < 190
                for s, p, a in zip(S_, pt, ins & near_):
                    a = a and free(*p)
                    if a and run is None: run = s
                    if not a and run is not None:
                        if s - run > 9:
                            A_, B_ = run * d + y * n, (s - 5) * d + y * n; c, a0, b0 = cell(*((A_ + B_) / 2)); c['o'] += [round(float(w) * 2) for w in (A_[0] - a0, A_[1] - b0, B_[0] - a0, B_[1] - b0)]; ON += 1
                        run = None
                y += 5.5
            continue
        if k in ('forest', 'wood'): WOOD.append(pa); wd.polygon([gi(*p)[::-1] for p in r], 1)
        continue
        m = 0
        if not m: continue
        pt = lo + rng.random((m, 2)) * (hi - lo); pt = pt[pa.contains_points(pt)]
        if not len(pt): continue
        d = T.query(pt)[0]
        for (x, z), e_ in zip(pt, d):
            if e_ < 330 or (e_ < 800 and rng.random() < .35): tree(float(x), float(z), k in ('forest', 'wood') and rng.random() < .82, float(rng.uniform(.75, 1.3) * (.5 if k == 'scrub' else 1)))
# كل شجرة قاسها الليزر: قمتها مكانها، وارتفاعها ارتفاعها
wood = np.asarray(wi); sm2 = gaussian_filter(up, .6); pk = (sm2 == maximum_filter(sm2, size=3)) & (up > 2.9) & (up < 38); i, j = np.nonzero(pk); X, Z = GX0 + j * S, GZ0 + i * S; d = T.query(np.column_stack([X, Z]))[0]; ok = d < 800; i, j, X, Z, d = i[ok], j[ok], X[ok], Z[ok], d[ok]; big5 = (sm2 == maximum_filter(sm2, size=5))[i, j]; w5 = wood[i, j] > 0; r01 = rng.random(len(i)); take = np.where(w5, np.where(d < 200, big5 | (r01 < .25), big5 & ((d < 420) | (r01 < .4))), (d < 600) | big5)
for x, z, h, w_, r_ in zip(X[take], Z[take], up[i, j][take], w5[take], rng.random(take.sum())): pine = (w_ and r_ < .8) or (not w_ and h > 17 and r_ < .6); tree(float(x + (r_ - .5) * 1.2), float(z + (r_ * 7 % 1 - .5) * 1.2), pine, float(h) / (11.4 if pine else 7.4))
o = dict(near=near, far=far, cell=CELL, cells={f'{k[0]},{k[1]}': {a: b for a, b in v.items() if b} for k, v in cells.items()})
# السكة والأرصفة
rl, pl = [], []
for e in E + json.load(open(SRC + '/m_rail.json'))['elements']:
    t = e.get('tags', {})
    if e['type'] != 'way' or e['id'] in {x[0] for x in rl}: continue
    if t.get('railway') == 'rail' and t.get('electrified') != 'no': P = [xy(p) for p in e['geometry']]; (any(inb(*p) for p in P)) and rl.append((e['id'], [round(v * 10) for p in P for v in p], t.get('electrified')))
    if t.get('railway') == 'platform' and e['id'] not in {x[0] for x in pl}: pl.append((e['id'], [round(v * 10) for p in e['geometry'] for v in xy(p)]))
print('rails', len(rl), {x[2] for x in rl}, 'platforms', len(pl)); o['rail'] = [x[1] for x in rl]; o['plat'] = [x[1] for x in pl]
json.dump(o, open(OUT + '/town.json', 'w'), separators=(',', ':')); print('measured', REAL, 'buildings', B, 'roads', Rn, 'trees', TN, 'rows', ON, 'cells', len(cells), os.path.getsize(OUT + '/town.json') // 1024, 'KB')
