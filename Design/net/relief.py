"""ارتفاع الأرض: شبكة واسعة للجبال، وأخرى للوادي كله، ودقيقة (٥ م) حيث الناس والطرق.  python3 relief.py الخروج الأرض.pkl"""
import json, glob, math, os, sys, pickle, numpy as np
from PIL import Image
from scipy import ndimage as nd
from pyproj import Transformer
from grenz import SUD, E0, N1, GX0, GZ0, GX1, GZ1, tmp
LA0, LO0 = 46.6262, 10.6005; KX = 111320 * math.cos(math.radians(LA0)); KY = 111132; CELL = 400; OUT, SOIL = sys.argv[1:3]; DEM = '/home/claude/bahn/dem'; P0 = Transformer.from_crs(4326, 25832, always_xy=True)
def mosaic(z):
    f = [tuple(map(int, os.path.basename(p)[:-4].split('_'))) for p in glob.glob(f'{DEM}/{z}_*.png')]; x0 = min(a[1] for a in f); y0 = min(a[2] for a in f); M = np.zeros(((max(a[2] for a in f) - y0 + 1) * 256, (max(a[1] for a in f) - x0 + 1) * 256), np.float32)
    for _, x, y in f: a = np.asarray(Image.open(f'{DEM}/{z}_{x}_{y}.png').convert('RGB')).astype(np.float32); M[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
    return M, x0, y0
def height(D, z, X, Z):
    M, x0, y0 = D; lo = X / KX + LO0; la = -Z / KY + LA0; n = 2 ** z; tx = ((lo + 180) / 360 * n - x0) * 256 - .5; ty = ((1 - np.arcsinh(np.tan(np.radians(la))) / math.pi) / 2 * n - y0) * 256 - .5
    return nd.map_coordinates(M, [ty, tx], order=1, mode='nearest')
D11 = mosaic(11); D11 = (nd.gaussian_filter(D11[0], .8), *D11[1:]); fx = np.arange(-24000, 62001, 180.); fz = np.arange(-25000, 24001, 180.); far = dict(x=-24000, z=-25000, s=180, nx=len(fx), nz=len(fz)); R = np.round((height(D11, 11, *np.meshgrid(fx, fz)) - 890) * 8).clip(-32767, 32767).astype('<i2')
# القياس الرسمي على شبكة ٢٫٥ م بإحداثيات الخريطة
S = 2.5; gw, gh = int((GX1 - GX0) / S) + 1, int((GZ1 - GZ0) / S) + 1; T25 = np.load(tmp('d_t.npy'), mmap_mode='r'); soil = np.empty((gh, gw), np.float32); x = GX0 + np.arange(gw) * S
for j in range(0, gh, 400):
    z = GZ0 + np.arange(j, min(gh, j + 400)) * S; X, Z = np.meshgrid(x, z); e, n = P0.transform(X / KX + LO0, -Z / KY + LA0); r, c = (N1 - n) / 2.5 - .5, (e - E0) / 2.5 - .5; r0, r1 = max(0, int(r.min()) - 2), int(r.max()) + 3; v = nd.map_coordinates(np.asarray(T25[r0:r1]), [r - r0, c], order=1, cval=np.nan); b = ~np.isfinite(v); v[b] = height(D11, 11, X[b], Z[b]) if b.any() else 0; soil[j:j + 400] = v
if '-w' in sys.argv: np.save('/tmp/soil0.npy', soil)
gi = lambda x, z: ((z - GZ0) / S, (x - GX0) / S); B = pickle.load(open(SOIL, 'rb')); raw = soil.copy() if False else None
# الجسور والأنفاق: الأرض تبقى كما هي، والطريق له ارتفاعه
spans = []; W_ = dict(motorway=10, trunk=9.5, primary=9, secondary=8, tertiary=7.5, unclassified=6, residential=6, living_street=5, service=4.6, track=3.6, pedestrian=4, footway=2.6, cycleway=3.2, path=2.4, steps=2.4); EL = {}
for f in glob.glob('/home/claude/bahn/z/c_*.json') + glob.glob('/home/claude/bahn/z/m_rail*.json') + glob.glob('/home/claude/bahn/z/w_lines*.json'):
    for e in json.load(open(f))['elements']:
        t = e.get('tags', {})
        if e['type'] == 'way' and (t.get('highway') or t.get('railway') == 'rail') and (t.get('bridge', 'no') not in ('no',) or t.get('tunnel', 'no') not in ('no', 'building_passage')): EL[e['id']] = e
kind = lambda t: (3 if t.get('tunnel', 'no') != 'no' and t.get('bridge', 'no') == 'no' else 1 if t.get('railway') == 'rail' else 2 if t['highway'] in ('footway', 'cycleway', 'path', 'steps', 'pedestrian') else 0); wide = lambda t: 5.2 if t.get('railway') else W_.get(t['highway'].replace('_link', ''), 5); chains = []
for e in EL.values(): P = np.array([((p['lon'] - LO0) * KX, -(p['lat'] - LA0) * KY) for p in e['geometry']]); t = e['tags']; chains.append([P, kind(t), wide(t), bool(t.get('railway')), e.get('nodes', [0, 0])])
go = True
while go:  # الجسر المقسوم في الخريطة جسر واحد
    go = False; ends = {}
    for i, c in enumerate(chains):
        for q in (0, -1): ends.setdefault((tuple(np.round(c[0][q], 1)), c[1], c[3]), []).append((i, q))
    used = set(); new = []
    for k, v in ends.items():
        if len(v) == 2 and v[0][0] != v[1][0] and not {v[0][0], v[1][0]} & used: (i, a), (j, b) = v; A = chains[i][0] if a == -1 else chains[i][0][::-1]; B_ = chains[j][0] if b == 0 else chains[j][0][::-1]; used |= {i, j}; new.append([np.vstack([A, B_[1:]]), chains[i][1], max(chains[i][2], chains[j][2]), chains[i][3], None]); go = True
    chains = [c for i, c in enumerate(chains) if i not in used] + new
S25 = np.load(tmp('d_s.npy'), mmap_mode='r')
# أنفاق تتفرّع تحت الجبل: ارتفاع المفرق من أبوابها، لا من الجبل فوقه
TN = [c for c in chains if c[1] == 3]; key = lambda p: (round(float(p[0]), 0), round(float(p[1]), 0)); ALL = [(key(q), i) for i, c in enumerate(TN) for q in c[0]]; cnt = {}
for k, i in ALL: cnt.setdefault(k, set()).add(i)
# نقسم النفق عند كل مفرق
cut = []
for i, c in enumerate(TN):
    a = 0
    for j in range(1, len(c[0])):
        if j == len(c[0]) - 1 or len(cnt[key(c[0][j])]) > 1: cut.append([c[0][a:j + 1], *c[1:]]); a = j
deg = {}
for c in cut:
    for q in (0, -1): deg.setdefault(key(c[0][q]), []).append(c)
hn = {}; free = []
for k, v in deg.items():
    p = next(c[0][q] for c in v for q in (0, -1) if key(c[0][q]) == k); hn[k] = float(nd.map_coordinates(soil, [[(p[1] - GZ0) / S], [(p[0] - GX0) / S]], order=1, mode='nearest')[0])
    if len(v) > 1: free.append(k)
for _ in range(400):
    for k in free:
        a = b = 0.
        for c in deg[k]:
            o = key(c[0][-1]) if key(c[0][0]) == k else key(c[0][0]); w = 1 / max(1., float(np.hypot(*np.diff(c[0], axis=0).T).sum())); a += w * hn[o]; b += w
        hn[k] = a / b
chains = [c for c in chains if c[1] != 3] + cut; inner = set(free); print('tunnel joints', len(free), flush=True)
def dsm(x, z): e, n = P0.transform(x / KX + LO0, -z / KY + LA0); r, c = np.clip(((N1 - n) / 2.5).astype(int), 0, S25.shape[0] - 1), np.clip(((e - E0) / 2.5).astype(int), 0, S25.shape[1] - 1); return np.array([S25[i, j] for i, j in zip(r, c)])
for P, k, w, rl, _ in chains:
    l = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
    if l[-1] < 3 or not ((P[:, 0] > GX0 + 60) & (P[:, 0] < GX1 - 60) & (P[:, 1] > GZ0 + 60) & (P[:, 1] < GZ1 - 60)).all() or (SUD and P[:, 1].max() < 4340): continue
    if k == 2 and l[-1] < 6: continue
    d0, d1 = P[0] - P[min(1, len(P) - 1)], P[-1] - P[-2]; d0 /= np.hypot(*d0); d1 /= np.hypot(*d1); ex = 5. if k != 3 else 0.; A = P[0] + d0 * ex, P[-1] + d1 * ex; PP = np.vstack([A[0], P, A[1]]) if ex else P; l = np.r_[0, np.cumsum(np.hypot(*np.diff(PP, axis=0).T))]; n = max(2, int(math.ceil(l[-1] / 9)) + 1); u = np.linspace(0, l[-1], n); x, z = np.interp(u, l, PP[:, 0]), np.interp(u, l, PP[:, 1]); g = nd.map_coordinates(soil, gi(x, z), order=1, mode='nearest'); ga, gb = (hn.get(key(P[0]), g[0]), hn.get(key(P[-1]), g[-1])) if k == 3 else (g[0], g[-1]); h = ga + (gb - ga) * u / l[-1]
    if k != 3 and n > 3:
        s = dsm(x, z); s = nd.median_filter(s, 3); ok = np.isfinite(s) & (np.abs(s - h) < 1.5 + l[-1] * .035); h2 = np.where(ok, s, h); h2[0], h2[-1] = g[0], g[-1]; h = nd.gaussian_filter1d(h2, 1.) if n > 5 else h2; h[0], h[-1] = g[0], g[-1]
    spans.append((k, w, rl, np.column_stack([x, z, h]), (int(key(P[0]) in inner) + 2 * int(key(P[-1]) in inner)) if k == 3 else 0))
print('spans', len(spans), {k: sum(s[0] == k for s in spans) for k in range(4)}, 'longest', max(round(float(np.hypot(*np.diff(s[3][:, :2], axis=0).T).sum())) for s in spans), flush=True)
from scipy.spatial import cKDTree
SP = cKDTree(np.vstack([np.column_stack([np.interp(v, l, s[3][:, 0]), np.interp(v, l, s[3][:, 1])]) for s in spans for l in [np.r_[0, np.cumsum(np.hypot(*np.diff(s[3][:, :2], axis=0).T))]] for v in [np.arange(0, l[-1] + .1, 2.)]]))
# ما يسير عليه الناس مستوٍ عرضًا: الخطوط والسكة
lines = []; rail = []
for f in glob.glob('/home/claude/bahn/z/m_rail*.json'):
    for e in json.load(open(f))['elements']:
        if e['type'] == 'way' and e.get('tags', {}).get('railway') == 'rail' and e['tags'].get('tunnel', 'no') == 'no': rail.append(np.array([((p['lon'] - LO0) * KX, -(p['lat'] - LA0) * KY) for p in e['geometry']]))
for w in json.load(open('/tmp/out/lines.json'))['ways']: q = np.cumsum(np.array(w).reshape(-1, 2), 0) * 1e-6; lines.append(np.column_stack([(q[:, 1] - LO0) * KX, -(q[:, 0] - LA0) * KY]))
mk = np.ones((gh, gw), bool); hv = np.zeros((gh, gw), np.float32)
for P in lines + rail:
    l = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
    if l[-1] < 5 or not ((P[:, 0] > GX0) & (P[:, 0] < GX1) & (P[:, 1] > GZ0) & (P[:, 1] < GZ1)).any(): continue
    u = np.arange(0, l[-1], 2.); x, z = np.interp(u, l, P[:, 0]), np.interp(u, l, P[:, 1]); g = np.round((z - GZ0) / S).astype(int), np.round((x - GX0) / S).astype(int); ok = (g[0] > 2) & (g[0] < gh - 3) & (g[1] > 2) & (g[1] < gw - 3) & (SP.query(np.column_stack([x, z]), distance_upper_bound=4)[0] > 3.6)
    if not ok.any(): continue
    h = nd.gaussian_filter(nd.map_coordinates(soil, gi(x, z), order=1, mode='nearest'), min(4, len(x) / 6), mode='nearest'); mk[g[0][ok], g[1][ok]] = False; hv[g[0][ok], g[1][ok]] = h[ok]
for a in range(0, gw, 4000):  # على أجزاء: الذاكرة
    s0, s1 = max(0, a - 40), min(gw, a + 4040); d, ii = nd.distance_transform_edt(mk[:, s0:s1], return_indices=True); d = d.astype(np.float32) * S; m = (d < 11) & (np.arange(s0, s1) >= a) & (np.arange(s0, s1) < a + 4000); u = np.clip((11 - d[m]) / 7, 0, 1); u = u * u * (3 - 2 * u); q = soil[:, s0:s1]; q[m] = q[m] * (1 - u) + hv[:, s0:s1][ii[0][m], ii[1][m]] * u
del mk, hv
STEP = 24.; sm = nd.gaussian_filter(soil, 4.); nx, nz = int((GX1 - GX0) / STEP) + 1, int((GZ1 - GZ0) / STEP) + 1; X, Z = np.meshgrid(GX0 + np.arange(nx) * STEP, GZ0 + np.arange(nz) * STEP); near = dict(x=GX0, z=GZ0, s=STEP, nx=nx, nz=nz); N = np.round((nd.map_coordinates(sm, gi(X, Z), order=1) - 890) * 8).clip(-32767, 32767).astype('<i2')
def base(X, Z): return nd.map_coordinates(N.astype(np.float32) / 8, [(Z - GZ0) / STEP, (X - GX0) / STEP], order=1, mode='nearest') + 890
s5 = nd.gaussian_filter(soil, .7); K = 81; on = set(B); idx = []; fine = []; u = np.arange(K) * 5.
inb = lambda c: GX0 <= c[0] * CELL and (c[0] + 1) * CELL <= GX1 and GZ0 <= c[1] * CELL and (c[1] + 1) * CELL <= GZ1
on = {c for c in on if inb(c)}
for c in sorted(on):
    X, Z = np.meshgrid(c[0] * CELL + u, c[1] * CELL + u); d = nd.map_coordinates(s5, gi(X, Z), order=1) - base(X, Z); w = np.ones((K, K))
    # تتلاشى عند جار لا دقة فيه
    for i, j, v in ((-1, 0, u), (1, 0, 400 - u), (0, -1, u), (0, 1, 400 - u)):
        if (c[0] + i, c[1] + j) not in on: q = np.clip(v / 30, 0, 1); w *= q[None, :] if i else q[:, None]
    for i in (-1, 1):
        for j in (-1, 1):
            if (c[0] + i, c[1] + j) not in on: a = u if i < 0 else 400 - u; b = u if j < 0 else 400 - u; w *= np.clip(np.hypot(*np.meshgrid(a, b)) / 30, 0, 1)
    d *= w; k = max(.02, float(np.abs(d).max()) / 127); idx.append([c[0], c[1], round(k, 5)]); fine.append(np.round(d / round(k, 5)).clip(-127, 127).astype(np.int8))
h = json.dumps(dict(near=near, far=far, cell=CELL, k=K, fine=idx, span=[[k, w, int(rl) + 2 * in_] + [round(float(v), 1) for p in Q_ for v in (p[0], p[1], p[2] - 890)] for k, w, rl, Q_, in_ in spans]), separators=(',', ':')).encode(); h += b' ' * (-(len(h) + 4) % 4); open(OUT, 'wb').write(np.uint32(len(h)).tobytes() + h + N.tobytes() + R.tobytes() + b''.join(f.tobytes() for f in fine)); print('relief', nx, nz, len(fine), 'fine cells', os.path.getsize(OUT) // 1024, 'KB, scale max', max(i[2] for i in idx))
np.save(tmp('soil.npy'), soil)
