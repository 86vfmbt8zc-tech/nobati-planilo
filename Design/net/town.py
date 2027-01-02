"""المدينة كلها في ملف واحد، خلية خلية:  python3 town.py الخروج البيوت.pkl الأرض.pkl [-q بلا أشجار]"""
import json, glob, math, os, sys, pickle, collections, numpy as np, shapely
from shapely.geometry import Polygon, Point, shape
from shapely.strtree import STRtree
from scipy import ndimage as nd
from scipy.spatial import cKDTree
import rasterio.features as rf
from rasterio.transform import from_origin
import haus
from grenz import hier, E0, N1, SUD
from haus import xz, plane, load, LA0, LO0, KX, KY, U, I
CELL = 400; OUT, HO, SO = sys.argv[1:4]; Q = 80; Y = 20; quick = '-q' in sys.argv; rng = np.random.default_rng(3)
H = pickle.load(open(HO, 'rb')); B = pickle.load(open(SO, 'rb')); cells = collections.defaultdict(lambda: dict(h=[], s=[], t=[], r=[], l=[], p=[]))
i16 = lambda v: int(max(-32768, min(32767, round(v)))); hy = lambda z: i16((z - 890) * Y); ck = lambda x, z: (math.floor(x / CELL), math.floor(z / CELL))
P = [haus.PARTS[r['i']][0] for r in H]; T = STRtree(P); FP = [[(Polygon(a, h), p) for a, h, p, _ in r['faces']] for r in H]
def top(j, e, n):
    pt = Point(e, n)
    for q, p in FP[j]:
        if q.distance(pt) < .25: return min(H[j]['hi'], plane(p, e, n))
    return H[j]['lo']
def other(i, e, n):
    """أعلى جار يقف هنا"""
    return max([top(int(j), e, n) for j in T.query(Point(e, n), predicate='within') if j != i and H[j]['kind'] not in (8,) and not H[j]['lifted']], default=-1e9)
for i, r in enumerate(H):
    w = xz(np.array([r['c']]) if False else np.array([P[i].representative_point().coords[0]]))[0]; c = ck(*w)
    if c not in B: continue
    X0, Z0 = c[0] * CELL, c[1] * CELL; loc = lambda a: (xz(np.asarray(a, float).reshape(-1, 2)) - [X0, Z0]) * Q; W = []; g = r['g']; k = r['kind']
    if r['area'] < 9 and k in (1, 9) and r['hi'] - g < 2.4: continue
    A = np.array([w_[:2] for w_ in r['walls']]); E_ = np.array([w_[2:4] for w_ in r['walls']]); a_, e_ = loc(A), loc(E_)
    for j, s in enumerate(r['walls']):
        d = E_[j] - A[j]; l = math.hypot(*d)
        if l < .05: continue
        m = (A[j] + E_[j]) / 2 + np.array([d[1], -d[0]]) / l * .4; o = other(i, *m) if k != 8 else -1e9; b = 1 if o >= max(s[4], s[5]) - .3 else hy(o - .5) if o > g + 1.2 else hy(g + 3) if r['lifted'] else 0; b = 2 if b in (1, 3) and o < max(s[4], s[5]) - .3 else b
        if W and abs(W[-1][0] - a_[j][0]) < 2 and abs(W[-1][1] - a_[j][1]) < 2 and abs(W[-1][2] - hy(s[4])) < 3 and W[-1][3] == 1 and W[-1][4]: W[-1] = [a_[j][0], a_[j][1], hy(s[4]), b, 0]
        else: W.append([a_[j][0], a_[j][1], hy(s[4]), b, 0])
        W.append([e_[j][0], e_[j][1], hy(s[5]), 1, 1])
    F = []
    for q, (a, holes, p, pv) in enumerate(r['faces']):
        n = len(a)
        if n > 250: continue
        f = [n | pv << 8 | min(len(holes), 3) << 9]; mask = 0; z = np.clip(a[:, 0] * p[0] + a[:, 1] * p[1] + p[2], r['lo'] - .8, r['hi']); L_ = loc(a); ccw = Polygon(a).exterior.is_ccw
        for m in range(n):
            u, v = a[m], a[(m + 1) % n]; d = v - u; l = math.hypot(*d)
            if l < .02: continue
            o = np.array([d[1], -d[0]]) / l * (.07 if ccw else -.07); pt = Point((u + v) / 2 + o); zz = plane(p, *((u + v) / 2))
            if any(x != q and FP[i][x][0].contains(pt) and plane(FP[i][x][1], pt.x, pt.y) > zz - .25 for x in range(len(FP[i]))) or abs(other(i, pt.x, pt.y) - zz) < .35: continue
            mask |= 1 << m
        f += [(mask >> 16 * b & 0xffff) - (0x10000 if mask >> 16 * b & 0x8000 else 0) for b in range((n + 15) // 16)]
        for m in range(n): f += [i16(L_[m][0]), i16(L_[m][1]), hy(z[m])]
        for h in holes[:3]: L2 = loc(h); f += [len(h)] + [v for m in range(len(h)) for v in (i16(L2[m][0]), i16(L2[m][1]), hy(float(plane(p, *h[m]))))]
        F.append(f)
    if not F: continue
    bm = [(i16(v[0]), i16(v[1]), hy(b[4]), i16(b[2] * 100), i16(b[3] * 100), i16(-b[5] * 1000)) for b in r['bumps'] for v in [loc(b[:2])[0]]] if k not in (8, 9, 10) else []
    col = r['col']; rgb = (int(col[0]) >> 3) << 10 | (int(col[1]) >> 3) << 5 | int(col[2]) >> 3
    cells[c]['h'] += [k | r['lifted'] << 4 | r['flat'] << 5, rgb, hy(g), len(W), len(F), len(bm)] + [i16(v) for p in W for v in p[:4]] + [v for f in F for v in f] + [v for b in bm for v in b]; cells[c].setdefault('nh', 0); cells[c]['nh'] += 1
CLS = dict(road=1, yard=2, side=3, sett=4, foot=5, track=6, pale=7, stair=8, water=9, pool=10, clay=11, pitch=12, green=13, lawn=13, rail=14)
for c, v in B.items():
    for k, n in CLS.items():
        for a, holes in v.get(k, []):
            if k in ('green', 'lawn') and abs(Polygon(a).area) < 4: continue
            s = [n, 1 + len(holes)]
            for q in (a, *holes): s += [len(q)] + [i16(x * Q) for p in q for x in p]
            cells[c]['s'] += s; cells[c]['ns'] = cells[c].get('ns', 0) + 1
# ————— دهان الشوارع: خط الوسط وخطا الحافة وممرات المشاة
from shapely.geometry import LineString, box
ways = {}; cross = []; at_ = {}; xy = lambda p: ((p['lon'] - LO0) * KX, -(p['lat'] - LA0) * KY)
for f in glob.glob('/home/claude/bahn/z/c_*.json'):
    for e in json.load(open(f))['elements']:
        t = e.get('tags', {})
        if e['type'] == 'way' and t.get('highway') and t.get('tunnel', 'no') == 'no' and t['highway'] not in ('footway', 'path', 'steps', 'track', 'cycleway'): ways[e['id']] = (t, [xy(p) for p in e['geometry']])
for t, p in ways.values():
    for i in range(len(p)): at_[round(p[i][0], 1), round(p[i][1], 1)] = (p[max(0, i - 1)], p[min(len(p) - 1, i + 1)], t)
for f in glob.glob('/home/claude/bahn/z/d_*.json'):
    for e in json.load(open(f))['elements']:
        t = e.get('tags', {})
        if e['type'] == 'node' and t.get('highway') == 'crossing' and t.get('crossing') not in ('unmarked', 'no') and t.get('crossing:markings') != 'no':
            p = xy(e); k = at_.get((round(p[0], 1), round(p[1], 1)))
            if k: cross.append((p, k[0], k[1]))
RP = {c: [Polygon(a, h).buffer(0) for a, h in v.get('road', [])] for c, v in B.items()}; paint = collections.Counter()
def put(c, g, kind):
    for q in (g.geoms if hasattr(g, 'geoms') else [g]):
        if q.geom_type != 'Polygon' or q.area < .03: continue
        q = q.simplify(.03); s = [15, 1 + len(q.interiors)]
        for r_ in (q.exterior, *q.interiors):
            a = np.asarray(r_.coords)[:-1]; s += [len(a)] + [i16(x * Q) for p in a for x in p]
        cells[c]['s'] += s; cells[c]['ns'] = cells[c].get('ns', 0) + 1; paint[kind] += 1
inroad = {c: STRtree(v) for c, v in RP.items() if v}
def on(c, x, z): return c in inroad and len(inroad[c].query(Point(x - c[0] * CELL, z - c[1] * CELL), predicate='within')) > 0
rect = lambda x, z, dx, dz, l, w: Polygon([(x + dx * a - dz * b, z + dz * a + dx * b) for a, b in ((-l / 2, -w / 2), (l / 2, -w / 2), (l / 2, w / 2), (-l / 2, w / 2))]); zebra = cKDTree(np.array([p for p, *_ in cross]))
for p, a, b in cross:
    d = np.array(b) - a; l = np.hypot(*d)
    if l < .1: continue
    d = d / l; c = ck(*p)
    for o in np.arange(-7.5, 7.6, 1.):
        x, z = p[0] - d[1] * o, p[1] + d[0] * o
        if on(c, x, z) and on(c, x - d[1] * .3, z + d[0] * .3) and on(c, x + d[1] * .3, z - d[0] * .3): put(c, rect(x - c[0] * CELL, z - c[1] * CELL, *d, 3., .5), 'zebra')
main = collections.defaultdict(list)
for t, p in ways.values():
    h = t['highway'].replace('_link', '')
    if h not in ('primary', 'secondary', 'tertiary', 'trunk') or t.get('oneway') == 'yes' or t.get('junction') or t.get('lanes') == '1': continue
    P_ = np.array(p); l = np.r_[0, np.cumsum(np.hypot(*np.diff(P_, axis=0).T))]
    for u in np.arange(3, l[-1] - 3, 9. if h != 'primary' else 7.5):
        x, z = np.interp(u, l, P_[:, 0]), np.interp(u, l, P_[:, 1]); x2, z2 = np.interp(u + .5, l, P_[:, 0]), np.interp(u + .5, l, P_[:, 1]); d = np.array([x2 - x, z2 - z]) / max(1e-6, math.hypot(x2 - x, z2 - z)); c = ck(x, z)
        if on(c, x, z) and zebra.query((x, z))[0] > 5.5 and all(on(c, x + s * d[1] * 2.1, z - s * d[0] * 2.1) for s in (-1, 1)): put(c, rect(x - c[0] * CELL, z - c[1] * CELL, *d, 3.2, .13), 'dash')
    if h in ('primary', 'trunk'):
        for i in range(len(p) - 1):
            for c in {ck(*p[i]), ck(*p[i + 1])}: main[c].append(LineString([p[i], p[i + 1]]))
for c, v in main.items():
    if c not in RP or not RP[c]: continue
    u = shapely.union_all(RP[c]); n = shapely.transform(shapely.union_all(v).buffer(6.2, cap_style=2), lambda q: q - [c[0] * CELL, c[1] * CELL]); z = [Point(p[0] - c[0] * CELL, p[1] - c[1] * CELL).buffer(4) for p, *_ in cross if ck(*p) == c]; e = u.buffer(-.26).difference(u.buffer(-.40)).intersection(n).intersection(box(.3, .3, CELL - .3, CELL - .3)); e = e.difference(shapely.union_all(z)) if z else e; put(c, e, 'edge')
print('paint', dict(paint), flush=True)
# ————— الأشجار من الليزر، والصفوف من البساتين، والأعمدة والأسوار من الخريطة البلدية
if not quick:
    S25, T25 = haus.S25, haus.T25; up = np.nan_to_num(np.asarray(S25) - np.asarray(T25)); shp = up.shape; tr = from_origin(E0, N1, 2.5, 2.5)
    bad = rf.rasterize([(q.buffer(1.6), 1) for q, *_ in haus.PARTS], shp, transform=tr, all_touched=True, dtype=np.uint8); road = []
    und = lambda p: str(p.get('LOC_IT') or '').startswith(('in gal', 'sotto'))
    for lay in ('TrasRoadArea-Polygon', 'TrasRailway-Polygon'): road += [(shape(q['geometry']).buffer(.4), 1) for q in load(lay).values() if not und(q['properties'])]
    for lay in ('HydrWaterCourse-Polygon', 'HydrWaterBody-Polygon'): road += [(g_, 1) for q in load(lay).values() if 'sotterranea' not in str(q['properties']) for g_ in [shape(q['geometry']).buffer(-1.5)] if not g_.is_empty]
    bad |= rf.rasterize(road, shp, transform=tr, dtype=np.uint8); wood = np.zeros(shp, np.uint8); wl = []
    for q in load('VegeAgrFor-Polygon').values():
        t = q['properties']['TYPE_IT']
        if t and t.startswith('bosco'): wl.append((shape(q['geometry']), 2 if 'latifoglie' in t else 1))
    wood = rf.rasterize(wl, shp, transform=tr, dtype=np.uint8); del wl, road
    sm = nd.gaussian_filter(up, .6); pk = (sm == nd.maximum_filter(sm, size=3)) & (up > 2.9) & (up < 42) & (bad == 0); i, j = np.nonzero(pk); e, n = E0 + (j + .5) * 2.5, N1 - (i + .5) * 2.5; w = xz(np.column_stack([e, n])); W = []
    for q in json.load(open('/tmp/out/lines.json'))['ways']: q = np.cumsum(np.array(q).reshape(-1, 2), 0) * 1e-6; W.append(np.column_stack([(q[:, 1] - LO0) * KX, -(q[:, 0] - LA0) * KY]))
    W = np.vstack([np.column_stack([np.interp(u, l, q[:, 0]), np.interp(u, l, q[:, 1])]) for q in W for l in [np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]] for u in [np.arange(0, l[-1], 25.)]]); KD = cKDTree(W); d = KD.query(w, distance_upper_bound=900)[0]; ok = (d < 780) & hier(w[:, 0], w[:, 1]); i, j, w, d, e, n = i[ok], j[ok], w[ok], d[ok], e[ok], n[ok]
    big = (sm == nd.maximum_filter(sm, size=5))[i, j]; big7 = (sm == nd.maximum_filter(sm, size=7))[i, j]; w5 = wood[i, j]; r = rng.random(len(i)); take = np.where(w5 > 0, np.where(d < 160, big, np.where(d < 400, big7 | (big & (r < .3)), big7)), np.where(d < 450, True, big)); i, j, w, d, e, n, w5, r = [v[take] for v in (i, j, w, d, e, n, w5, r)]
    lum = haus.colours(e, n); l = lum.sum(1) / 3; h = up[i, j]; known = np.isfinite(l); pine = np.where(known, (l < 78) & (h > 6) & (w5 != 2), np.where(w5 == 1, r < .72, (h > 17) & (r < .5))); pine &= w5 != 2
    # فوق ١١٥٠ مترًا غابة صنوبر وتنّوب
    alt = np.nan_to_num(np.asarray(T25[i, j])) if SUD else np.zeros(len(i)); pine |= (alt > 1150) & (r < .93)
    for (x, z), h_, p, r_ in zip(w, h, pine, r):
        x += (r_ - .5) * 1.1; z += (r_ * 7 % 1 - .5) * 1.1; c = ck(x, z); cells[c]['t'] += [i16((x - c[0] * CELL) * Q), i16((z - c[1] * CELL) * Q), int(p) << 12 | i16(h_ * 10)]
    tn = len(w); TK = cKDTree(w); add = 0
    for q in load('VegeTree-Point').values():
        g = q['geometry']['coordinates']; g = g[0] if isinstance(g[0], list) else g; x, z = xz(np.array([g[:2]]))[0]
        if TK.query((x, z))[0] > 3.2 and KD.query((x, z))[0] < 700: c = ck(x, z); cells[c]['t'] += [i16((x - c[0] * CELL) * Q), i16((z - c[1] * CELL) * Q), i16(rng.uniform(32, 56))]; add += 1
    print('trees', tn, '+', add, 'pines', int(pine.sum()), flush=True); rn = 0
    for q in load('VegeAgrFor-Polygon').values():
        k = {'frutteto': 1, 'vigneto': 2}.get(q['properties']['TYPE_IT'])
        if not k: continue
        for g in haus.polys(q['geometry']):
            g = shapely.transform(shapely.force_2d(g), lambda c_: xz(c_[:, :2])).buffer(-.8)
            for g in (g.geoms if hasattr(g, 'geoms') else [g]):
                if g.is_empty or g.area < 60 or KD.query(g.representative_point().coords[0])[0] > 700: continue
                m = np.asarray(g.minimum_rotated_rectangle.exterior.coords) if g.area < 400 else None; c_ = np.asarray(g.simplify(1.5).exterior.coords); dv = np.diff(c_, axis=0); u = dv[np.argmax(np.hypot(*dv.T))]; u = u / np.hypot(*u); v = np.array([-u[1], u[0]]); a, b = c_ @ u, c_ @ v; near = KD.query(g.centroid.coords[0])[0] < 110 + math.sqrt(g.area) / 2; st = (3.3 if k == 1 else 2.3) * (1 if near else 2); y = b.min() + st / 2
                while y < b.max():
                    s = g.intersection(shapely.LineString([u * (a.min() - 2) + v * y, u * (a.max() + 2) + v * y]))
                    for s in (s.geoms if hasattr(s, 'geoms') else [s]):
                        if s.geom_type != 'LineString' or s.length < 8: continue
                        p = np.asarray(s.coords); L_ = s.length; nn = max(1, math.ceil(L_ / 130)); 
                        for t in range(nn):
                            p0, p1 = p[0] + (p[1] - p[0]) * t / nn, p[0] + (p[1] - p[0]) * (t + 1) / nn
                            if KD.query((p0 + p1) / 2)[0] > 260: continue
                            c = ck(*((p0 + p1) / 2)); f = lambda p_: [i16((p_[0] - c[0] * CELL) * Q), i16((p_[1] - c[1] * CELL) * Q)]; cells[c]['r'] += [k, *f(p0), *f(p1)]; rn += 1
                    y += st
    print('rows', rn, flush=True)
    KIND = {'palo di illuminazione pubblica': 1, 'palo': 2, 'palo di linea elettrica': 2, 'palo di linea telefonica': 2, 'croce isolata': 3, 'capitello, edicola votiva': 4, 'fontana': 5, 'monumento': 6}; pts = []
    for q in load('BuilManufact-Point').values():
        k = KIND.get(q['properties']['TYPE_IT'])
        if k: g = q['geometry']['coordinates']; g = g[0] if isinstance(g[0], list) else g; pts.append((k, *xz(np.array([g[:2]]))[0]))
    for f in glob.glob('/home/claude/bahn/z/d_*.json'):
        for o in json.load(open(f))['elements']:
            t = o.get('tags', {})
            if o['type'] != 'node': continue
            k = 1 if t.get('highway') == 'street_lamp' else 7 if t.get('amenity') == 'bench' else 8 if t.get('amenity') in ('waste_basket',) else 9 if t.get('emergency') == 'fire_hydrant' and t.get('fire_hydrant:type') == 'pillar' else 0
            if k: pts.append((k, (o['lon'] - LO0) * KX, -(o['lat'] - LA0) * KY))
    pts.sort(key=lambda p: p[0]); seen = {}; roads = [shapely.transform(shapely.force_2d(shape(q['geometry'])), lambda c_: xz(c_[:, :2])) for q in load('TrasRoadArea-Polygon').values() if 'pedonale' not in (q['properties']['TYPE_IT'] or '') and not und(q['properties'])]; RT = STRtree(roads); pc = collections.Counter()
    for k, x, z in pts:
        if KD.query((x, z))[0] > 450 or any((k, round(x / 3) + a, round(z / 3) + b) in seen for a in (-1, 0, 1) for b in (-1, 0, 1)): continue
        seen[k, round(x / 3), round(z / 3)] = 1; p = Point(x, z); j = RT.nearest(p); q = shapely.ops.nearest_points(roads[j], p)[0]; a = math.atan2(-(q.y - z), q.x - x) if p.distance(roads[j]) > .01 else 0; c = ck(x, z); cells[c]['p'] += [k, i16((x - c[0] * CELL) * Q), i16((z - c[1] * CELL) * Q), i16(a * 1000)]; pc[k] += 1
    print('points', dict(pc), flush=True); lc = collections.Counter()
    for lay in ('BuilFence-LineString', 'BuilFence-Polygon'):
        for q in load(lay).values():
            k = {'siepe': 2, 'staccionata': 3}.get(q['properties']['TYPE_IT'], 1); g = shape(q['geometry']).simplify(.15)
            for g in (g.geoms if hasattr(g, 'geoms') else [g]):
                p = xz(np.asarray(g.exterior.coords if g.geom_type == 'Polygon' else g.coords)[:, :2]); m = p[len(p) // 2]
                if KD.query(m)[0] > 260: continue
                c = ck(*m); p = ((p - [c[0] * CELL, c[1] * CELL]) * Q)[:200]
                if np.abs(p).max() > 32700: continue
                cells[c]['l'] += [k, len(p)] + [i16(v) for a in p for v in a]; cells[c]['nl'] = cells[c].get('nl', 0) + 1; lc[k] += 1
    for q in load('BuilWork-Polygon').values():
        if 'muro' not in (q['properties']['TYPE_IT'] or ''): continue
        for g in haus.polys(q['geometry']):
            g = g.simplify(.08); p0 = np.asarray(g.exterior.coords)[:-1, :2]; p = xz(p0); m = p.mean(0)
            if KD.query(m)[0] > 320 or len(p) > 200: continue
            c = ck(*m); z = [max(haus.DTM(e_ + a, n_ + b) for a in (-2.2, 0, 2.2) for b in (-2.2, 0, 2.2)) + .25 for e_, n_ in p0]; p = (p - [c[0] * CELL, c[1] * CELL]) * Q
            if np.abs(p).max() > 32700 or not np.isfinite(z).all(): continue
            cells[c]['l'] += [5, len(p)] + [v for a, b in zip(p, z) for v in (i16(a[0]), i16(a[1]), hy(b))]; cells[c]['nl'] = cells[c].get('nl', 0) + 1; lc[5] += 1
    print('lines', dict(lc), flush=True)
# السكة والأرصفة والجسور
E = {}
for f in glob.glob('/home/claude/bahn/z/m_rail*.json') + glob.glob('/home/claude/bahn/z/c_*.json'):
    for e in json.load(open(f))['elements']:
        if e['type'] == 'way' and (e.get('tags', {}).get('railway') in ('rail', 'platform')): E[e['id']] = e
xy = lambda p: ((p['lon'] - LO0) * KX, -(p['lat'] - LA0) * KY); inb = lambda p: hier(*p); rail, plat = [], []
for e in E.values():
    t = e['tags']; p = [xy(q) for q in e['geometry']]
    if not any(map(inb, p)) or t.get('tunnel', 'no') != 'no': continue
    (rail if t['railway'] == 'rail' else plat).append([round(v * 10) for q in p for v in q])
deck = [(k, [round(float(v), 2) for q in a for v in q]) for c, v in B.items() for a, k in v.get('deck', [])]
blob = []; idx = []; at = 0
for c, v in sorted(cells.items()):
    if c not in B: continue
    d = [v.get('nh', 0), v.get('ns', 0), len(v['t']) // 3, len(v['r']) // 5, v.get('nl', 0), len(v['p']) // 4] + v['h'] + v['s'] + v['t'] + v['r'] + v['l'] + v['p']; a = np.array(d, np.int64); a = np.where(a > 32767, a - 65536, a).astype('<i2'); idx.append([*c, at, len(a)]); blob.append(a.tobytes()); at += len(a)
h = json.dumps(dict(cell=CELL, cells=idx, rail=rail, plat=plat, deck=deck), separators=(',', ':')).encode(); h += b' ' * (-(len(h) + 4) % 4); open(OUT, 'wb').write(np.uint32(len(h)).tobytes() + h + b''.join(blob)); print('cells', len(idx), 'header', len(h) // 1024, 'KB', {k: sum(len(v[k]) for v in cells.values()) * 2 // 1024 for k in 'hstrlp'}, os.path.getsize(OUT) // 1024, 'KB')
