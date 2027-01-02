"""سقف كل بناية كما قاسه الليزر (٠٫٥ م): سطوح مستوية تلتقي على خطوطها الحقيقية"""
import math, os, functools, numpy as np, rasterio, shapely
from shapely.geometry import Polygon, LineString, MultiPolygon, box, Point
from shapely.ops import polygonize, unary_union
from scipy import ndimage as nd
Z = '/home/claude/bahn/z/dsm05/'
@functools.lru_cache(220)
def tile(k, e, n):
    f = f'{Z}{k}_{e}_{n}.tif'
    if not os.path.exists(f): return None
    with rasterio.open(f) as r: a = r.read(1).astype(np.float32); return a, r.bounds.left, r.bounds.top
def grid(k, e0, n0, e1, n1):
    """شبكة نصف متر، مراكز الخلايا"""
    j0, j1, i0, i1 = math.floor(e0 * 2), math.ceil(e1 * 2), math.floor(n0 * 2), math.ceil(n1 * 2); O = np.full((i1 - i0, j1 - j0), np.nan, np.float32); E = (np.arange(j0, j1) + .5) / 2; N = (np.arange(i0, i1) + .5) / 2
    for te in range(int(e0 // 500) * 500, int(e1 // 500) * 500 + 1, 500):
        for tn in range(int(n0 // 500) * 500, int(n1 // 500) * 500 + 1, 500):
            t = tile(k, te, tn)
            if t is None: continue
            a, l, tp = t; c = np.floor((E - l) / .5).astype(int); r = np.floor((tp - N) / .5).astype(int); mc = (c >= 0) & (c < a.shape[1]) & (E >= te) & (E < te + 500); mr = (r >= 0) & (r < a.shape[0]) & (N >= tn) & (N < tn + 500)
            if mc.any() and mr.any(): O[np.ix_(mr, mc)] = a[np.ix_(r[mr], c[mc])]
    O[(O < 100) | (O > 4500)] = np.nan; return E, N, O
def axis(P):
    """اتجاه أطول الجدران"""
    c = np.asarray(P.exterior.coords); d = np.diff(c, axis=0); l = np.hypot(*d.T); a = np.arctan2(d[:, 1], d[:, 0]) * 4; return math.atan2((np.sin(a) * l).sum(), (np.cos(a) * l).sum()) / 4
def fit(E, N, H, w=None, az=None):
    """مستوى بالمربعات الصغرى مع إهمال الشاذ. az: اتجاه الميل مثبت"""
    w = np.ones(len(H)) if w is None else w; p = None
    for _ in range(6):
        if az is None: A = np.column_stack([E, N, np.ones_like(E)])
        else: A = np.column_stack([E * math.cos(az) + N * math.sin(az), np.ones_like(E)])
        q = np.linalg.lstsq(A * w[:, None], H * w, rcond=None)[0]; r = np.abs(A @ q - H); w = 1 / np.maximum(r, .06)
        p = q if az is None else np.array([q[0] * math.cos(az), q[0] * math.sin(az), q[1]])
    return p, r
def planes(E, N, H, M, ax):
    """ننمّي السطوح من أنعم الأماكن"""
    F = np.where(M, H, np.nan); k = np.ones((3, 3)); m = M & np.isfinite(F); G = np.where(m, F, 0); c = nd.convolve(m.astype(float), k, mode='constant'); mean = nd.convolve(G, k, mode='constant') / np.maximum(c, 1)
    # ميل كل خلية من نافذة ٥×٥ نصيبها من السطح نفسه
    gy, gx = np.full(F.shape, np.nan), np.full(F.shape, np.nan); S = np.where(m, nd.median_filter(np.where(m, F, mean), 3), np.nan)
    dx = (np.roll(S, -2, 1) - np.roll(S, 2, 1)) / 2; dy = (np.roll(S, -2, 0) - np.roll(S, 2, 0)) / 2; dx1 = S - np.roll(S, 1, 1); dx1 *= 2; gx = np.where(np.isfinite(dx), dx, dx1); dy1 = (S - np.roll(S, 1, 0)) * 2; gy = np.where(np.isfinite(dy), dy, dy1); gx = nd.median_filter(np.nan_to_num(gx, nan=9), 3); gy = nd.median_filter(np.nan_to_num(gy, nan=9), 3)
    rough = nd.generic_filter(np.where(gx < 8, gx, 9), np.ptp, 3) + nd.generic_filter(np.where(gy < 8, gy, 9), np.ptp, 3); rough[~m] = 99; L = np.zeros(F.shape, int); R = []; EE, NN = np.meshgrid(E, N); order = np.argsort(rough, axis=None); free = m.copy()
    for s in order[:int(m.sum())]:
        i, j = np.unravel_index(s, F.shape)
        if not free[i, j] or rough[i, j] > 1.2: continue
        p = np.array([gx[i, j], gy[i, j], F[i, j] - gx[i, j] * EE[i, j] - gy[i, j] * NN[i, j]]); g = None
        for it in range(7):
            e = np.abs(EE * p[0] + NN * p[1] + p[2] - F); ok = free & (e < (.34 if it < 2 else .24)); lb, n = nd.label(ok, np.ones((3, 3))); 
            if not lb[i, j]: break
            g2 = lb == lb[i, j]
            if g2.sum() < 8: g = None; break
            p, _ = fit(EE[g2], NN[g2], F[g2])
            if g is not None and (g2 == g).mean() > .998: g = g2; break
            g = g2
        if g is None or g.sum() < 14: free[i, j] = False; continue
        g = nd.binary_opening(g, np.ones((2, 2))) | (g & nd.binary_erosion(g)); 
        if g.sum() < 14: free[i, j] = False; continue
        free &= ~nd.binary_dilation(g); free &= ~g; R.append((g, p)); L[g] = len(R)
        if len(R) > 24: break
    return L, R, EE, NN
def snap(p, ax):
    """السقوف مبنية على اتجاه الجدران: نضبط اتجاه الميل عليه، والشبه المستوي مستوٍ"""
    s = math.hypot(p[0], p[1])
    if s < .07: return None, s
    a = math.atan2(p[1], p[0]); k = round((a - ax) / (math.pi / 2)) * math.pi / 2 + ax; d = math.atan2(math.sin(a - k), math.cos(a - k)); return (k if abs(d) < .24 else a), s
def roof(P, others=None, over=None):
    """P: حدود البناية بإحداثيات أوروبا. يرجع: وجوه [(مضلع، مستوى)]، وما يبرز فوق السقف"""
    e0, n0, e1, n1 = P.bounds; E, N, H = grid('s', e0 - 3, n0 - 3, e1 + 3, n1 + 3)
    if not np.isfinite(H).any() or H.size > 4e6: return None
    EE, NN = np.meshgrid(E, N); pt = shapely.points(EE.ravel(), NN.ravel()); I = shapely.contains(P.buffer(-.35) if P.area > 30 else P, pt).reshape(H.shape) & np.isfinite(H)
    if I.sum() < 10: return None
    _, _, T = grid('t', e0 - 3, n0 - 3, e1 + 3, n1 + 3); g = np.nanmedian(T[I]) if np.isfinite(T[I]).any() else np.nanmin(H); h = H[I]
    if np.median(h) - g < 1.6: return None
    ax = axis(P); med = np.median(h); use = I & (H > g + 1.6)
    if use.sum() < 10: return None
    # كم يبرز السقف عن الجدار
    if over is None:
        ring = lambda a, b: shapely.contains(P.buffer(b).difference(P.buffer(a)), pt).reshape(H.shape) & np.isfinite(H); low = np.percentile(H[use], 12); over = 0
        for a, b in ((.1, .6), (.6, 1.1), (1.1, 1.6)):
            r = ring(a, b); r &= ~shapely.contains(others, pt).reshape(H.shape) if others is not None and not others.is_empty else True
            if r.sum() < 6: break
            if (H[r] > low - 1.4).mean() > .55: over = b
            else: break
        over = min(1.3, over)
    Q = P.buffer(over, join_style=2, mitre_limit=2.5) if over else P
    if others is not None and not others.is_empty: Q = Q.difference(others.buffer(.02)); Q = max(Q.geoms, key=lambda q: q.area) if isinstance(Q, MultiPolygon) and len(Q.geoms) else Q
    if Q.is_empty or Q.geom_type != 'Polygon': Q = P
    L, R, EE, NN = planes(E, N, H, use, ax); tot = use.sum(); R = [(g, p) for g, p in R if g.sum() * .25 > max(3., .025 * tot * .25)]
    if not R: p = np.array([0, 0, np.median(H[use])]); return dict(faces=[(Q, p)], bumps=[], g=float(g), over=over, flat=True)
    Pn = []
    for gg, p in R:
        a, s = snap(p, ax); ee, nn, hh = EE[gg], NN[gg], H[gg]
        if a is None: p = np.array([0, 0, float(np.median(hh))]) if s < .045 else p
        else: p, _ = fit(ee - e0, nn - n0, hh, az=a); p = np.array([p[0], p[1], p[2] - p[0] * e0 - p[1] * n0])
        Pn.append(p)
    # سطحان على مستوى واحد سطح واحد
    k = 0
    while k < len(R):
        for j in range(k + 1, len(R)):
            gg = R[j][0]; d = np.abs(EE[gg] * Pn[k][0] + NN[gg] * Pn[k][1] + Pn[k][2] - H[gg]).mean()
            if d < .2 and math.hypot(Pn[k][0] - Pn[j][0], Pn[k][1] - Pn[j][1]) < .09: a = R[k][0] | gg; R[k] = (a, None); ee, nn, hh = EE[a], NN[a], H[a]; ang, s = snap(Pn[k], ax); p, _ = fit(ee - e0, nn - n0, hh, az=ang) if ang is not None else (np.array([0, 0, float(np.median(hh))]), 0); Pn[k] = np.array([p[0], p[1], p[2] - p[0] * e0 - p[1] * n0]) if ang is not None else p; R.pop(j); Pn.pop(j); break
        else: k += 1
    n = len(R); val = np.stack([EE * p[0] + NN * p[1] + p[2] for p in Pn]); err = np.abs(val - H); lab = np.full(H.shape, -1)
    for i, (gg, _) in enumerate(R): lab[gg] = i
    inside = shapely.contains(Q, pt).reshape(H.shape); d, ix = nd.distance_transform_edt(lab < 0, return_indices=True); near = lab[ix[0], ix[1]]; best = np.where(np.isfinite(H) & use, np.argmin(err + .0, 0), near); miss = lab < 0; lab2 = np.where(miss & use & (np.take_along_axis(err, best[None], 0)[0] < .5) & (d < 6), best, near)
    if n > 1: lab2 = nd.generic_filter(lab2, lambda v: np.bincount(v.astype(int)).argmax(), 3)
    # خطوط القطع: تقاطع كل سطحين متجاورين، أو الحدّ بينهما إن كان درجة
    cuts = []; big = max(e1 - e0, n1 - n0) + 12; cx, cy = (e0 + e1) / 2, (n0 + n1) / 2
    for i in range(n):
        di = nd.binary_dilation(lab2 == i, np.ones((3, 3)))
        for j in range(i + 1, n):
            t = di & (lab2 == j) & inside
            if t.sum() < 3: continue
            a, b, c = Pn[i] - Pn[j]; s = math.hypot(a, b); ee, nn = EE[t], NN[t]; line = None
            if s > .05:
                off = (a * ee + b * nn + c) / s
                if np.median(np.abs(off)) < 1.1: x = cx - a * (a * cx + b * cy + c) / s / s; y = cy - b * (a * cx + b * cy + c) / s / s; line = (x, y, -b / s, a / s)
            if line is None:  # درجة بين سطحين: خط يوازي الجدران يمر بالحد
                q = np.column_stack([ee, nn]); m0 = np.median(q, 0); bestd = None
                for kk in range(2): u = np.array([math.cos(ax + kk * math.pi / 2), math.sin(ax + kk * math.pi / 2)]); nrm = np.array([-u[1], u[0]]); o = (q - m0) @ nrm; dd = np.abs(o - np.median(o)).mean(); bestd = min(bestd or (9e9,), (dd, *(m0 + nrm * np.median(o)), *u))
                line = bestd[1:]
            x, y, ux, uy = line; cuts.append(LineString([(x - ux * big, y - uy * big), (x + ux * big, y + uy * big)]))
    if cuts:
        C = list(polygonize(unary_union([Q.exterior, *Q.interiors, *cuts]))); G = {}
        for c in C:
            if c.area < .02 or not Q.contains(c.representative_point()): continue
            a0, b0, a1, b1 = c.bounds; j0, j1 = np.searchsorted(E, [a0, a1]); i0, i1 = np.searchsorted(N, [b0, b1]); w = (slice(max(0, i0 - 1), i1 + 1), slice(max(0, j0 - 1), j1 + 1)); m = shapely.contains(c, shapely.points(EE[w].ravel(), NN[w].ravel())).reshape(EE[w].shape); 
            if m.sum() >= 2: k = int(np.bincount(lab2[w][m]).argmax())
            else: q = c.representative_point(); k = int(lab2[min(len(N) - 1, np.searchsorted(N, q.y)), min(len(E) - 1, np.searchsorted(E, q.x))])
            G.setdefault(k, []).append(c)
        faces = []
        for k, l in G.items():
            u = unary_union(l)
            for q in (u.geoms if isinstance(u, MultiPolygon) else [u]):
                q = q.simplify(.05)
                if q.area > .3: faces.append((q, Pn[k]))
    else: faces = [(Q, Pn[0])]
    # مداخن ونوافذ سقف: بروز صغير فوق سطحه
    top = np.take_along_axis(val, lab2[None], 0)[0]; res = np.where(use, H - top, 0); lb, m = nd.label(res > .45, np.ones((3, 3))); bumps = []
    for i, s in enumerate(nd.find_objects(lb), 1):
        g2 = lb[s] == i; a = g2.sum() * .25
        if a < .5 or a > 14: continue
        ee, nn = EE[s][g2], NN[s][g2]; u = (ee * math.cos(ax) + nn * math.sin(ax)); v = (-ee * math.sin(ax) + nn * math.cos(ax)); um, vm = (u.min() + u.max()) / 2, (v.min() + v.max()) / 2; bumps.append((um * math.cos(ax) - vm * math.sin(ax), um * math.sin(ax) + vm * math.cos(ax), np.ptp(u) + .4, np.ptp(v) + .4, float(np.percentile(H[s][g2], 70)), ax))
    return dict(faces=faces, bumps=bumps, g=float(g), over=over, flat=n == 1 and math.hypot(Pn[0][0], Pn[0][1]) < .07)
