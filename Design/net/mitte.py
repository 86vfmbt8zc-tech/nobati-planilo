"""كل خط إلى وسط إسفلته: حدود الشارع من خريطة البلديات، فلا تمشي حافلة في حقل.  python3 mitte.py lines.json [اكتب]"""
import json, sys, math, pickle, numpy as np, shapely
from shapely.strtree import STRtree
from shapely.ops import unary_union
from scipy.ndimage import gaussian_filter1d, median_filter
LA0, LO0 = 46.6262, 10.6005; KX = 111320 * math.cos(math.radians(LA0)); KY = 111132
F = sys.argv[1]; J = json.load(open(F)); L = []
for f in sys.argv[3:] or ['/tmp/boden.pkl', '/tmp/bodensud.pkl']: L += pickle.load(open(f, 'rb'))
def layer(ks):
    g = [a for a, k in L if k.rstrip('+#') in ks]; T = STRtree(g); return g, T
rail = {t[2] for t in J['trips'] if J['lines'][t[1]][1] == 1}
G = {0: layer({'road'}), 1: layer({'rail'})}; print({k: len(v[0]) for k, v in G.items()}, 'ways', len(J['ways']), 'rail', len(rail))
def read(a):
    q = np.cumsum(np.array(a, float).reshape(-1, 2), axis=0) * 1e-6; return np.column_stack([(q[:, 1] - LO0) * KX, -(q[:, 0] - LA0) * KY])
def even(P, d=3.):
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; u = np.linspace(0, s[-1], max(2, int(s[-1] / d) + 1)); return np.column_stack([np.interp(u, s, P[:, i]) for i in (0, 1)]), s[-1]
def norm(X):
    T = np.gradient(gaussian_filter1d(X, 1.5, axis=0, mode='nearest'), axis=0); T /= np.hypot(*T.T)[:, None] + 1e-9; return np.column_stack([-T[:, 1], T[:, 0]])
def cut(X, N, kind, R=13.):
    """أين يبدأ الإسفلت وأين ينتهي على يمين كل نقطة ويسارها"""
    g, T = G[kind]; S = shapely.linestrings(np.stack([X - N * R, X + N * R], axis=1)); i, j = T.query(S, predicate='intersects'); lo = np.full(len(X), np.nan); hi = lo.copy()
    if not len(i): return lo, hi
    C = shapely.intersection(S[i], np.array(g, object)[j]); by = {}
    for a, c in zip(i, C):
        for p in (c.geoms if hasattr(c, 'geoms') else [c]):
            if p.geom_type != 'LineString' or p.length < .05: continue
            q = shapely.get_coordinates(p); u = ((q - X[a]) * N[a]).sum(1); by.setdefault(a, []).append([u.min(), u.max()])
    for a, l in by.items():
        l.sort(); m = [l[0]]
        for b in l[1:]:
            if b[0] <= m[-1][1] + .35: m[-1][1] = max(m[-1][1], b[1])
            else: m.append(b)
        # الأقرب إلى الخط، لا الأوسع
        b = min(m, key=lambda q: 0 if q[0] <= 0 <= q[1] else min(abs(q[0]), abs(q[1])))
        if (0 if b[0] <= 0 <= b[1] else min(abs(b[0]), abs(b[1]))) < 7: lo[a], hi[a] = b
    return lo, hi
W_ = {}
def fix(a, kind):
    X, L_ = even(read(a)); N = norm(X); lo, hi = cut(X, N, kind); w = hi - lo; c = (hi + lo) / 2
    lim = (3., 12.5) if kind == 0 else (2., 6.2); ok = np.isfinite(w) & (w > lim[0]) & (w < lim[1]) & (np.abs(c) < 7.5)
    return X, N, w, c, ok
if __name__ == '__main__' and len(sys.argv) < 3:
    for n in ('286', '272', '271', 'REG'):
        t = next(t for t in J['trips'] if J['lines'][t[1]][0] == n); k = int(n == 'REG'); X, N, w, c, ok = fix(J['ways'][t[2]], k); print(n, len(X), 'ok %.2f' % ok.mean(), '|off| median %.2f 90%% %.2f 99%% %.2f' % tuple(np.percentile(abs(c[ok]), [50, 90, 99])), 'width', np.percentile(w[ok], [5, 25, 50, 75, 95]).round(1), 'outside %.3f' % np.mean((abs(c) > w / 2)[ok]))
def runs_(m):
    e = np.flatnonzero(np.diff(np.r_[0, m.astype(int), 0])); return list(zip(e[::2], e[1::2]))
def simple(P, tol):
    keep = np.zeros(len(P), bool); keep[[0, -1]] = True; todo = [(0, len(P) - 1)]
    while todo:
        i, j = todo.pop()
        if j - i < 2: continue
        a, b = P[i], P[j]; d = b - a; n = math.hypot(*d); q = P[i + 1:j] - a; e = np.abs(q[:, 0] * d[1] - q[:, 1] * d[0]) / n if n > .01 else np.hypot(q[:, 0], q[:, 1]); m = int(np.argmax(e))
        if e[m] > tol: keep[i + 1 + m] = True; todo += [(i, i + 1 + m), (i + 1 + m, j)]
    return np.flatnonzero(keep)
inside = lambda X: ((X[:, 0] > -8200) & (X[:, 0] < 46500) & (X[:, 1] > -10300) & (X[:, 1] < 5500)) | ((X[:, 0] > -10200) & (X[:, 0] < 4200) & (X[:, 1] > 3500) & (X[:, 1] < 16600))
def mend(P, kind):
    """يعيد الطريق في وسط إسفلته، ونصف عرضه، ومن كل متر قديم إلى جديده"""
    X, L0 = even(P); s0 = np.linspace(0, L0, len(X)); In = inside(X); half = np.full(len(X), 3.)
    for turn in range(3 if kind == 0 else 1):
        N = norm(X); lo, hi = cut(X, N, kind); w = hi - lo; c = (hi + lo) / 2; ok = np.isfinite(w) & (w > (3. if kind == 0 else 2.5)) & (w < (11.5 if kind == 0 else 6.4)) & (np.abs(c) < (7.5 if kind == 0 else 2.)) & In
        # قطعة قصيرة وحدها عند تقاطع لا رأي لها
        for a, b in runs_(ok):
            if b - a < 4: ok[a:b] = False
        if ok.sum() < 6: break
        # يتسع الطريق فجأة عند موقف أو مدخل: نأخذ العرض المعتاد حوله ونبقى على حافته الأقرب
        v = np.interp(np.arange(len(X)), np.flatnonzero(ok), w[ok]); use = median_filter(v, 41, mode='nearest'); wide = ok & (w > use + 1.3); cc = np.where(wide, np.where(np.abs(lo + use / 2) < np.abs(hi - use / 2), lo + use / 2, hi - use / 2), c)
        idx = np.flatnonzero(ok); off = np.interp(np.arange(len(X)), idx, cc[idx]); gap = np.zeros(len(X)); last = -99
        d = np.abs(np.arange(len(X)) - idx[np.clip(np.searchsorted(idx, np.arange(len(X))), 0, len(idx) - 1)]); d2 = np.abs(np.arange(len(X)) - idx[np.clip(np.searchsorted(idx, np.arange(len(X))) - 1, 0, len(idx) - 1)]); d = np.minimum(d, d2); off *= np.clip(1 - (d - 12) / 20, 0, 1)
        off = gaussian_filter1d(median_filter(off, 7, mode='nearest'), 2.6 if kind == 0 else 5, mode='nearest'); X = X + N * np.where(In, off, 0)[:, None]; half = gaussian_filter1d(np.minimum(use, 9) / 2, 3, mode='nearest')
    s1 = np.r_[0, np.cumsum(np.hypot(*np.diff(X, axis=0).T))]; return X, s0, s1, half
if __name__ == '__main__' and len(sys.argv) > 2:
    OUT = sys.argv[2]; M = {}; ways = []; H = []; A = []; B = []
    for i, a in enumerate(J['ways']):
        k = int(i in rail); P = read(a); X, s0, s1, half = mend(P, k); In = inside(X); K = []
        e = np.r_[0, np.flatnonzero(np.diff(In.astype(int))) + 1, len(X)]
        for a_, b_ in zip(e, e[1:]): K += list(a_ + simple(X[a_:b_], .3 if In[a_] else 9.))
        K = np.array(sorted(set(K))); Y = X[K]; sk = np.r_[0, np.cumsum(np.hypot(*np.diff(Y, axis=0).T))]; M[i] = (s0, np.interp(s1, s1[K], sk))
        q = np.round(np.column_stack([LA0 - Y[:, 1] / KY, LO0 + Y[:, 0] / KX]) * 1e6).astype(int); ways.append(np.vstack([q[:1], np.diff(q, axis=0)]).ravel().tolist())
        # نصف العرض: حرف كل ١٦ مترًا، بأعشار المتر
        h = np.interp(np.arange(0, sk[-1] + 16, 16), M[i][1], half); H.append('' if k else ''.join(chr(40 + int(np.clip(round(v * 10), 10, 60))) for v in h))
        if k == 0:
            for X_, l in ((even(P)[0], A), (even(Y)[0], B)): N = norm(X_); lo, hi = cut(X_, N, 0); w = hi - lo; g = np.isfinite(w) & (w < 11.5) & inside(X_); l.append(np.abs((hi + lo) / 2)[g])
    for t in J['trips']:
        q = t[4]; s0, s1 = M[t[2]]
        for j in range(3, len(q), 4): q[j] = int(round(float(np.interp(q[j], s0, s1))))
    J['ways'] = ways; J['half'] = H; json.dump(J, open(OUT, 'w'), ensure_ascii=False, separators=(',', ':')); A, B = np.concatenate(A), np.concatenate(B)
    print('بُعد الخط عن وسط الشارع، قبل:', np.percentile(A, [50, 90, 99]).round(2), 'بعد:', np.percentile(B, [50, 90, 99]).round(2), 'نقاط', sum(len(w) // 2 for w in ways))
