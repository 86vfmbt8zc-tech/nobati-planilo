"""بيانات الخطوط من الجدول الرسمي المفتوح (STA، رخصة CC0):  python3 build.py مجلد_الجدول الملف.json مجلد_الشوارع"""
import json, math, sys
import pandas as pd, numpy as np
from names import ar
G, OUT = sys.argv[1].rstrip('/') + '/', sys.argv[2]
R = lambda n, **k: pd.read_csv(G + n, dtype=str, encoding='utf-8-sig', **k)
FIRST = ['271', '272', '286', '252', 'S1', 'N252', '251', '262', '263', 'B250', 'N251', 'REG']
p = R('stops.txt').set_index('stop_id'); t = R('trips.txt').merge(R('routes.txt')[['route_id', 'route_short_name', 'route_type']], on='route_id').set_index('trip_id')
st = R('stop_times.txt'); st['q'] = st.stop_sequence.astype(int)
# كل رحلة لها موقفان على الأقل داخل الخريطة
_x = (p.stop_lon.astype(float) - 10.6005) * 111320 * math.cos(math.radians(46.6262)); _z = -(p.stop_lat.astype(float) - 46.6262) * 111132; core = set(p[(_x > -7200) & (_x < 45200) & (_z > -9300) & (_z < 4500)].index); tr = st[st.stop_id.isin(core)].groupby('trip_id').stop_id.nunique(); tr = set(tr[tr > 1].index)
k = t[t.index.isin(tr)]; LINES = FIRST + sorted(set(k.route_short_name) - set(FIRST)); st = st[st.trip_id.isin(set(k.index))].sort_values(['trip_id', 'q'])
sec = lambda s: [int(a) * 3600 + int(b) * 60 + int(c) for a, b, c in (x.split(':') for x in s)]
st['a'] = sec(st.arrival_time); st['d'] = sec(st.departure_time)
# الطرق: نقطة كل بضعة أمتار تكفي
sh = R('shapes.txt'); sh = sh[sh.shape_id.isin(set(k.shape_id))]; sh['q'] = sh.shape_pt_sequence.astype(int); KX = 111320 * math.cos(math.radians(46.62)); KY = 111132
def simple(P, tol=2.5):
    keep = np.zeros(len(P), bool); keep[[0, -1]] = True; todo = [(0, len(P) - 1)]
    while todo:
        i, j = todo.pop()
        if j - i < 2: continue
        a, b = P[i], P[j]; d = b - a; n = math.hypot(*d); q = P[i + 1:j] - a
        e = np.abs(q[:, 0] * d[1] - q[:, 1] * d[0]) / n if n > .01 else np.hypot(q[:, 0], q[:, 1]); m = int(np.argmax(e))
        if e[m] > tol: keep[i + 1 + m] = True; todo += [(i, i + 1 + m), (i + 1 + m, j)]
    return P[keep]
# الطريق كما في الجدول، مشدود إلى وسط الشارع أو السكة (خريطة الشارع المفتوحة)
import glob
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter1d
LO0 = 10.6005; LA0 = 46.6262; ROAD = {'primary', 'primary_link', 'secondary', 'secondary_link', 'tertiary', 'unclassified', 'residential', 'living_street', 'service', 'pedestrian', 'trunk'}
net = {0: [], 1: []}; seen = set()
K0 = k
for f in glob.glob(sys.argv[3] + '/c_*.json') + glob.glob(sys.argv[3] + '/m_rail*.json'):
    for e in json.load(open(f))['elements']:
        g = e.get('tags', {}); k = 1 if g.get('railway') == 'rail' else 0 if g.get('highway') in ROAD else None
        if k is None or e['type'] != 'way' or e['id'] in seen or g.get('service') == 'yard': continue
        seen.add(e['id']); q = np.array([(v['lon'] * KX, v['lat'] * KY) for v in e['geometry']])
        for a, b in zip(q, q[1:]):
            n = max(1, int(np.hypot(*(b - a)) // 3)); d = (b - a) / max(1e-6, np.hypot(*(b - a)))
            for i in range(n + 1): net[k].append((*(a + (b - a) * i / n), *d))
net = {k: np.array(v) for k, v in net.items()}; tree = {k: cKDTree(v[:, :2]) for k, v in net.items()}
def snap(P, k):
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; u = np.linspace(0, s[-1], max(2, int(s[-1] / 3))); X = np.column_stack([np.interp(u, s, P[:, 0]), np.interp(u, s, P[:, 1])]); T = np.gradient(X, axis=0); T /= np.hypot(*T.T)[:, None] + 1e-9
    d, j = tree[k].query(X, k=24, distance_upper_bound=22); off = np.zeros_like(X); w = np.zeros(len(X)); ok = np.isfinite(d); jj = np.where(ok, j, 0); al = np.abs((net[k][jj][:, :, 2:] * T[:, None, :]).sum(2)); c = np.where(ok, d + 16 * (1 - al), 1e9); b = c.argmin(1); good = c[np.arange(len(X)), b] < 16
    off[good] = net[k][jj[np.arange(len(X)), b]][good, :2] - X[good]; w[good] = 1; w2 = gaussian_filter1d(w, 2.5) + 1e-6; off = gaussian_filter1d(off * w[:, None], 2.5, axis=0) / w2[:, None]; off *= np.clip(gaussian_filter1d(w, 6) * 1.4, 0, 1)[:, None]; off[0] *= good[0]; X = X + off
    X = gaussian_filter1d(X, 1.6, axis=0, mode='nearest')
    # في المحطة مساران: كل اتجاه على يساره، فلا يمر قطار في قطار
    if k:
        T = np.gradient(X, axis=0); T /= np.hypot(*T.T)[:, None] + 1e-9; d, j = tree[1].query(X, k=40, distance_upper_bound=9); ok = np.isfinite(d); jj = np.where(ok, j, 0); v = net[1][jj][:, :, :2] - X[:, None]; side = v[:, :, 0] * -T[:, None, 1] + v[:, :, 1] * T[:, None, 0]; al = np.abs((net[1][jj][:, :, 2:] * T[:, None, :]).sum(2))
        side = np.where(ok & (al > .985) & (side > 2.8) & (side < 8.5) & (np.abs((v * T[:, None]).sum(2)) < 2.2), side, np.inf).min(1); go = np.isfinite(side); mv = np.where(go, side, 0); a = 0
        while a < len(go):
            b = a
            while b < len(go) and go[b] == go[a]: b += 1
            if go[a] and b - a < 20: mv[a:b] = 0
            a = b
        print('left track', int((mv > 0).sum() * 3), 'm'); mv = gaussian_filter1d(mv, 7); X = X + np.column_stack([-T[:, 1], T[:, 0]]) * mv[:, None]
    return X
k = K0; rail = set(k[k.route_short_name == 'REG'].shape_id)
ways, index = [], {}
for s, g in sh.sort_values(['shape_id', 'q']).groupby('shape_id'):
    P = np.column_stack([g.shape_pt_lon.astype(float) * KX, g.shape_pt_lat.astype(float) * KY]); P = P[np.r_[True, np.hypot(*np.diff(P, axis=0).T) > .5]]; P = snap(P, int(s in rail)); xx, zz = P[:, 0] - LO0 * KX, LA0 * KY - P[:, 1]; out = ((xx < -8200) | (xx > 46500) | (zz < -10300) | (zz > 5500)) & ((xx < -10200) | (xx > 4200) | (zz < 3500) | (zz > 16600)); P = simple(P, .35) if not out.any() else np.vstack([q for a, b in zip(np.r_[0, np.flatnonzero(np.diff(out.astype(int))) + 1], np.r_[np.flatnonzero(np.diff(out.astype(int))) + 1, len(out)]) for q in [simple(P[a:b], 9. if out[a] else .35)]]) # خارج الخريطة يكفي شكل الطريق
    key = tuple(np.round(P).astype(int).ravel())
    if key not in index: index[key] = len(ways); ways.append(P)
    index[s] = index[key]
def along(P, pts):
    """أين يقع كل موقف على الطريق، بالأمتار من أوله، متزايدًا"""
    seg = np.diff(P, axis=0); L = np.hypot(*seg.T); S = np.r_[0, np.cumsum(L)]; n = len(pts); C = []
    for q in pts:
        f = np.clip(((q - P[:-1]) * seg).sum(1) / np.maximum(L * L, 1e-9), 0, 1); e = np.hypot(*(P[:-1] + seg * f[:, None] - q).T); s = S[:-1] + L * f
        o = np.argsort(e)[:400]; o = o[e[o] < e[o[0]] + 45]; c = []
        for i in o:
            if all(abs(s[i] - x[0]) > 30 for x in c): c.append((s[i], e[i]))
        C.append(sorted(c))
    # أقل مجموع بُعد مع ترتيب لا يرجع
    best = [[(x[1], None) for x in C[0]]]
    for i in range(1, n):
        row = []
        for x in C[i]:
            m = min(((best[-1][j][0] + x[1] + (0 if x[0] >= y[0] - 1 else 1e6), j) for j, y in enumerate(C[i - 1])), key=lambda z: z[0]); row.append(m)
        best.append(row)
    j = min(range(len(best[-1])), key=lambda j: best[-1][j][0]); r = []
    for i in range(n - 1, -1, -1): r.append(C[i][j][0]); j = best[i][j][1]
    r = r[::-1]; return [int(round(x)) for x in np.maximum.accumulate(r)], max(min(x[1] for x in c) for c in C)
# الأيام
c = R('calendar.txt').set_index('service_id'); x = R('calendar_dates.txt'); D0, D1 = c.start_date.min(), c.end_date.max(); days = pd.date_range(D0, D1); names = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday']
add = {(a, b): e for a, b, e in zip(x.service_id, x.date, x.exception_type)}; runs, rid = [], {}
for s in sorted(set(k.service_id)):
    row = c.loc[s] if s in c.index else None; bits = ''
    for d in days:
        ds = d.strftime('%Y%m%d'); on = row is not None and row.start_date <= ds <= row.end_date and row[names[d.weekday()]] == '1'; e = add.get((s, ds)); bits += '1' if e == '1' or (on and e != '2') else '0'
    rid[s] = len(runs); runs.append(bits)
stops, sid = [], {}
for s in sorted(set(st.stop_id)):
    a = ar(p.at[s, 'stop_name']); sid[s] = len(stops); stops.append([round(float(p.at[s, 'stop_lat']), 5), round(float(p.at[s, 'stop_lon']), 5), a[0], a[1], s, p.at[s, 'stop_name'].replace('  ', ' ')])
lines = sorted(set(k.route_short_name), key=LINES.index); trips, far = [], []
for i, g in st.groupby('trip_id', sort=False):
    w = index[k.at[i, 'shape_id']]; q = np.column_stack([p.loc[g.stop_id].stop_lon.astype(float) * KX, p.loc[g.stop_id].stop_lat.astype(float) * KY]); a, e = along(ways[w], q); far.append((round(e), i))
    trips.append([i, lines.index(k.at[i, 'route_short_name']), w, rid[k.at[i, 'service_id']], [v for z in zip([sid[s] for s in g.stop_id], g.a, g.d, a) for v in map(int, z)]])
def pack(P):
    Q = np.column_stack([np.round(P[:, 1] / KY * 1e6), np.round(P[:, 0] / KX * 1e6)]).astype(int); return np.r_[Q[:1], np.diff(Q, axis=0)].ravel().tolist()
json.dump({'from': D0, 'to': D1, 'lines': [[n, 1 if n == 'REG' else 0] for n in lines], 'stops': stops, 'ways': [pack(P) for P in ways], 'runs': runs, 'trips': trips}, open(OUT, 'w'), ensure_ascii=False, separators=(',', ':'))
import os; print(len(trips), 'trips', len(ways), 'ways', sum(map(len, ways)), 'points', len(stops), 'stops', os.path.getsize(OUT) // 1024, 'KB', 'farthest stop', max(far))
