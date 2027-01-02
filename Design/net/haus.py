"""كل بناية: وجوه سقفها وجدرانها ولونها.  python3 haus.py [مجلد_الخروج] [x0 z0 x1 z1]"""
import json, glob, math, os, sys, pickle, functools, numpy as np, shapely, multiprocessing as mp
from shapely.geometry import shape, Polygon, MultiPolygon, LineString, Point
from shapely.strtree import STRtree
from shapely.ops import unary_union
from pyproj import Transformer
from scipy.spatial import cKDTree
from PIL import Image
import dach
LA0, LO0 = 46.6262, 10.6005; KX = 111320 * math.cos(math.radians(LA0)); KY = 111132; I = Transformer.from_crs(4326, 25832, always_xy=True); U = Transformer.from_crs(25832, 4326, always_xy=True); RAW = '/home/claude/bahn/gv/raw/'
def xz(c): lo, la = U.transform(c[:, 0], c[:, 1]); return np.column_stack([(lo - LO0) * KX, -(la - LA0) * KY])
USE = {'residenziale': 0, 'servizi di trasporto': 1, 'pertinenziale': 1, 'agricolturale': 2, 'industriale': 3, 'impianto di produzione energia': 3, 'militare': 4, 'struttura ricettiva': 4, 'commerciale': 4, 'servizi': 4, 'istruzione/ricerca': 4, 'sanita’': 4, 'amministrativo': 4, 'sede di attivita’ culturali': 4, 'ferroviario': 4, 'sede di attivita’ sportive': 4, 'luogo di culto': 5}
MAN = {'tettoia/pensilina': 8, 'baracca': 9, 'serra': 10, 'silo': 11, 'serbatoio': 11, 'ciminiera': 11, 'mura di cinta di citta’': 7, 'bastione': 7, 'manufatto edilizio': 1, 'manufatto industriale': 3}
def load(layer):
    S = {}
    for f in glob.glob(RAW + layer + '_*.json'):
        for q in json.load(open(f))['features']: S.setdefault(q['properties']['ID'], q)
    return S
def polys(g):
    g = shape(g)
    if not g.is_valid: g = g.buffer(0)
    return [p for p in (g.geoms if hasattr(g, 'geoms') else [g]) if p.geom_type == 'Polygon' and p.area > 2]
def gather():
    f = '/tmp/teile.pkl'
    if os.path.exists(f): return pickle.load(open(f, 'rb'))
    B = {k: q['properties'] for k, q in load('BuilBuilding-Polygon').items()}; W = []; L = []
    for w in json.load(open('/tmp/out/lines.json'))['ways']: q = np.cumsum(np.array(w).reshape(-1, 2), 0) * 1e-6; e, n = I.transform(q[:, 1], q[:, 0]); W.append(np.column_stack([e, n]))
    W = np.vstack([np.column_stack([np.interp(u, l, q[:, 0]), np.interp(u, l, q[:, 1])]) for q in W for l in [np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]] for u in [np.arange(0, l[-1], 30.)]]); T = cKDTree(W)
    for q in load('BuilPart-Polygon').values():
        p = q['properties']; b = B.get(p['ID_BUILOFPART'], {})
        if p['TYPE_IT'] == 'ad aggetto' or p['METI_GR_LV'] == -1: continue
        k = USE.get(b.get('USE_IT'), 0 if b.get('USE_IT') == 'non conosciuto' else 4); a = b.get('ARCH_IT'); k = 6 if a == 'campanile' else 7 if a == 'castello' else 5 if a in ('chiesa', 'architettura religiosa', 'sinagoga') else k
        for g in polys(q['geometry']): L.append((g, k, int(p['TYPE_IT'] != 'al suolo'), p['ID_BUILOFPART']))
    for q in load('BuilManufact-Polygon').values():
        k = MAN.get(q['properties']['TYPE_IT'])
        if k: L += [(g, k, 0, -1) for g in polys(q['geometry']) if g.area > 4]
    c = np.array([[*g.representative_point().coords[0]] for g, *_ in L]); w = xz(c); d = T.query(c)[0]; ok = (d < 1400) & (w[:, 0] > -6900) & (w[:, 0] < 45500) & (w[:, 1] > -9000) & (w[:, 1] < 4250) & ((d < 460) | (np.array([g.area for g, *_ in L]) > 60)); R = [(*l, float(x), (float(a), float(b))) for l, x, (a, b), o in zip(L, d, w, ok) if o]; pickle.dump(R, open(f, 'wb')); return R
n18 = 2 ** 18
@functools.lru_cache(160)
def photo(i, j):
    f = f'/home/claude/bahn/tiles/s_18_{i}_{j}'
    try: return np.asarray(Image.open(f).convert('RGB')).astype(np.float32)
    except Exception: return None
def colours(e, n):
    lo, la = U.transform(e, n); x = (np.asarray(lo) + 180) / 360 * n18; y = (1 - np.arcsinh(np.tan(np.radians(la))) / math.pi) / 2 * n18; i, j = x.astype(int), y.astype(int); o = np.full((len(x), 3), np.nan, np.float32)
    for k in set(zip(i.tolist(), j.tolist())):
        t = photo(*k)
        if t is None: continue
        m = (i == k[0]) & (j == k[1]); o[m] = t[((y[m] - j[m]) * 256).astype(int), ((x[m] - i[m]) * 256).astype(int)]
    return o
def inside(p, step):
    if p.is_empty: return np.zeros(0), np.zeros(0)
    a, b, c, d = p.bounds; E, N = np.meshgrid(np.arange(a + step / 2, c, step), np.arange(b + step / 2, d, step)); m = shapely.contains_xy(p, E.ravel(), N.ravel()); return E.ravel()[m], N.ravel()[m]
def plane(p, e, n): return p[0] * e + p[1] * n + p[2]
def gable(P, h, g, ax):
    """بلا ليزر دقيق: سقف بجهتين على أطول جدار"""
    u = np.array([math.cos(ax), math.sin(ax)]); v = np.array([-u[1], u[0]]); c = np.asarray(P.exterior.coords); a, b = c @ u, c @ v
    if np.ptp(a) < np.ptp(b): u, v = v, -u; a, b = c @ u, c @ v
    m = (b.min() + b.max()) / 2; w = np.ptp(b) / 2
    if P.area > 900 or P.area / max(1, np.ptp(a) * np.ptp(b)) < .78: return [(P.buffer(.3, join_style=2), np.array([0, 0, h]))]
    Q = P.buffer(.7, join_style=2, mitre_limit=2.5); r = h + w * .16; F = []
    for s in (1, -1):
        H = Polygon([tuple(u * x + v * y) for x, y in ((a.min() - 9, m), (a.max() + 9, m), (a.max() + 9, m + s * (w + 9)), (a.min() - 9, m + s * (w + 9)))]); q = Q.intersection(H)
        for f in (q.geoms if hasattr(q, 'geoms') else [q]):
            if f.geom_type == 'Polygon' and f.area > .5: k = -s * .42; F.append((f, np.array([k * v[0], k * v[1], r - k * m])))
    return F or [(Q, np.array([0, 0, h]))]
def one(i):
    P, kind, lifted, bid, d, c0 = PARTS[i]; P = shapely.Polygon(P.exterior, [r for r in P.interiors if Polygon(r).area > 3]).simplify(.1)
    if P.is_empty or P.geom_type != 'Polygon' or P.area < 3: return None
    near = [PARTS[j] for j in TREE.query(P.buffer(1.6)) if j != i and PARTS[j][1] not in (8,)]; o = unary_union([q[0] for q in near if q[0].distance(P) < 1.6]) if near and kind != 8 else None; R = None
    try: R = dach.roof(P, o, over=0. if kind in (3, 6, 10, 11) or P.area < 14 else None)
    except Exception as x: R = None
    ax = dach.axis(P); e, n = inside(P, .5 if P.area < 400 else 1.); 
    if not len(e): return None
    if R is None:
        # من ليزر ٢٫٥ م
        h = np.array([DSM(a, b) for a, b in zip(e[::3], n[::3])]); t = np.array([DTM(a, b) for a, b in zip(e[::3], n[::3])])
        if not np.isfinite(h).any(): return None
        g = float(np.nanmedian(t)); z = float(np.nanpercentile(h, 70)) - g
        if z < 1.7: return None
        R = dict(faces=gable(P, g + z, g, ax), bumps=[], g=g, over=.7)
    g = R['g']; F = R['faces']; zs = [plane(p, *q.representative_point().coords[0]) for q, p in F]; E, N, H = None, None, None
    # لا وجه يخرج عن الارتفاعات المقيسة
    hs = []; a0, b0, a1, b1 = P.bounds; E_, N_, H_ = dach.grid('s', a0, b0, a1, b1); EE, NN = np.meshgrid(E_, N_); m = shapely.contains_xy(P, EE.ravel(), NN.ravel()).reshape(H_.shape) & np.isfinite(H_); hi = float(np.percentile(H_[m], 99.5)) + .6 if m.sum() > 8 else g + 40; lo = float(np.percentile(H_[m], 3)) - 1. if m.sum() > 8 else g + 1.8; lo = max(lo, g + 1.7)
    bad = 9.
    if m.sum() > 20 and len(F) > 1:
        v = np.full(H_.shape, np.nan)
        for q, p in F: k = shapely.contains_xy(q, EE.ravel(), NN.ravel()).reshape(H_.shape); v[k] = plane(p, EE[k], NN[k])
        bad = float(np.nanmedian(np.abs(v - H_)[m])) if np.isfinite(v[m]).any() else 5.
    if kind not in (5, 6, 7) and (len(F) > 14 and bad > .3 or len(F) > 26) or bad > 1.2 and bad < 9: F = [(P.buffer(R['over'], join_style=2) if R['over'] else P, np.array([0, 0, float(np.median(H_[m]))]))]; R['bumps'] = []
    if kind == 6 or (kind == 5 and P.area < 60 and m.sum() > 20 and np.percentile(H_[m], 95) - g > 18):
        kind = 6; top = float(H_[m].max()); ring = m & ~shapely.contains_xy(P.buffer(-.9), EE.ravel(), NN.ravel()).reshape(H_.shape); ev = float(np.percentile(H_[ring], 55)) if ring.sum() > 4 else top - 8; c = P.centroid; ev = min(ev, top - 1.2)
        q = P.minimum_rotated_rectangle.buffer(.25, join_style=2); k = np.asarray(q.exterior.coords)[:-1]; F = []
        for a, b in zip(k, np.roll(k, -1, 0)):
            A = np.array([[a[0] - a0, a[1] - b0, 1], [b[0] - a0, b[1] - b0, 1], [c.x - a0, c.y - b0, 1]]); s = np.linalg.solve(A, [ev, ev, top + 1.5]); F.append((Polygon([a, b, (c.x, c.y)]), np.array([s[0], s[1], s[2] - s[0] * a0 - s[1] * b0])))
        R['bumps'] = []; hi = top + 2; lo = ev - 1
    # الجدران: أعلاها حيث يلمسها السقف
    W = []
    for ri, ring in enumerate([P.exterior, *P.interiors]):
        c = np.asarray(ring.coords)[:-1]; c = c if Polygon(c).exterior.is_ccw == (ri == 0) else c[::-1]; out = []
        for a, b in zip(c, np.roll(c, -1, 0)):
            l = math.hypot(*(b - a))
            if l < .12: continue
            s = LineString([a, b]); u = (b - a) / l; iv = []
            for q, p in F:
                if len(F) == 1: iv.append((0., l, p)); break
                x = s.intersection(q.buffer(.015))
                for y in (x.geoms if hasattr(x, 'geoms') else [x]):
                    if y.geom_type == 'LineString' and y.length > .06: t = (np.asarray(y.coords) - a) @ u; iv.append((max(0, t.min()), min(l, t.max()), p))
            iv.sort(key=lambda v: v[0]); seg = []
            for t0, t1, p in iv:
                if seg: t0 = max(t0, seg[-1][1]) if t0 - seg[-1][1] < .05 else t0
                if t1 - t0 < .05: continue
                seg.append((t0, t1, plane(p, *(a + u * t0)), plane(p, *(a + u * t1))))
            if not seg: seg = [(0, l, lo, lo)]
            seg[0] = (0, *seg[0][1:]); seg[-1] = (seg[-1][0], l, *seg[-1][2:])
            for j, (t0, t1, z0, z1) in enumerate(seg):
                if j + 1 < len(seg): t1 = seg[j + 1][0]
                W.append((*(a + u * t0), *(a + u * t1), min(hi, max(lo, z0)), min(hi, max(lo, z1))))
    # لون السقف من أضوأ وجوهه، وألواح الشمس
    fs = []; col = []
    for q, p in F:
        e, n = inside(q.buffer(-.4) if q.area > 12 else q, .45 if q.area < 250 else .9); pv = 0
        if len(e) > 3:
            k = colours(e, n); k = k[np.isfinite(k[:, 0])]
            if len(k) > 3:
                md = np.median(k, 0); col.append((float(md.sum()) * min(1, q.area / 25), md)); dark = (k.sum(1) < 330) & (k[:, 2] > k[:, 0] * 1.06) & (k[:, 2] > k[:, 1] * .99); sl = math.hypot(p[0], p[1]); pv = int(dark.mean() > .55 and q.area > 14 and (p[1] < .02 or sl < .12) and kind not in (5, 6, 7))
        fs.append((np.asarray(q.exterior.coords)[:-1], [np.asarray(r.coords)[:-1] for r in q.interiors], p, pv))
    c = max(col, key=lambda v: v[0])[1] if col else np.array([150, 130, 120])
    return dict(kind=kind, lifted=lifted, g=g, lo=lo, hi=hi, faces=fs, walls=W, bumps=R['bumps'], col=c, flat=len(F) == 1 and math.hypot(*F[0][1][:2]) < .07, ax=ax, area=P.area, d=d, c=c0, i=i, over=R['over'])
def far():
    f = '/tmp/dsm25.npz'
    if not os.path.exists(f):
        import rasterio
        E0, N1 = 613000, 5177000; w, h = int((669000 - E0) / 2.5), int((N1 - 5161000) / 2.5); O = {k: np.full((h, w), np.nan, np.float32) for k in 'st'}
        for p in glob.glob('/home/claude/bahn/z/dsm/[st]_*.tif'):
            with rasterio.open(p) as r:
                a = r.read(1).astype(np.float32); a[(a < 100) | (a > 4200)] = np.nan; j = round((r.bounds.left - E0) / 2.5); i = round((N1 - r.bounds.top) / 2.5); i0, j0 = max(0, i), max(0, j); b = a[i0 - i:, j0 - j:][:h - i0, :w - j0]
                if b.size: q = O[os.path.basename(p)[0]][i0:i0 + b.shape[0], j0:j0 + b.shape[1]]; np.copyto(q, b, where=np.isfinite(b))
        np.save('/tmp/d_s.npy', O['s']); np.save('/tmp/d_t.npy', O['t']); np.savez(f, e0=E0, n1=N1)
    return np.load('/tmp/d_s.npy', mmap_mode='r'), np.load('/tmp/d_t.npy', mmap_mode='r')
PARTS = gather(); TREE = STRtree([p[0] for p in PARTS]); S25, T25 = far()
def _r(a, e, n): i, j = int((5177000 - n) / 2.5), int((e - 613000) / 2.5); return float(a[i, j]) if 0 <= i < a.shape[0] and 0 <= j < a.shape[1] else float('nan')
DSM = lambda e, n: _r(S25, e, n); DTM = lambda e, n: _r(T25, e, n)
if __name__ == '__main__':
    out = sys.argv[1]; J = list(range(len(PARTS)))
    if len(sys.argv) > 5: a, b, c, d = map(float, sys.argv[2:6]); J = [i for i in J if a < PARTS[i][5][0] < c and b < PARTS[i][5][1] < d]
    J.sort(key=lambda i: (int(PARTS[i][5][0] // 500), int(PARTS[i][5][1] // 500))); print(len(PARTS), len(J), flush=True)
    with mp.Pool(2) as X: R = [r for r in X.imap(one, J, chunksize=60) if r]
    pickle.dump(R, open(out, 'wb')); print(len(R), 'faces', sum(len(r['faces']) for r in R), 'walls', sum(len(r['walls']) for r in R), 'bumps', sum(len(r['bumps']) for r in R))
