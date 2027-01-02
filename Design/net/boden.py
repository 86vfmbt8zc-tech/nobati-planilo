"""أرض كل خلية: إسفلت، بلاط، حصى، ماء، وعشب، بحدودها الرسمية.  python3 boden.py الخروج [x0 z0 x1 z1]"""
import json, glob, math, os, sys, pickle, numpy as np, shapely, multiprocessing as mp, rasterio.features as rf
from shapely.geometry import shape, Polygon, MultiPolygon, box
from shapely.strtree import STRtree
from shapely.ops import unary_union
from rasterio.transform import from_origin
from scipy import ndimage as nd
import haus
from grenz import hier, tmp
from haus import load, xz, colours, I, LA0, LO0, KX, KY
CELL = 400
def world(g): return shapely.transform(g, lambda c: xz(c[:, :2]))
def read():
    f = tmp('boden.pkl')
    if os.path.exists(f): return pickle.load(open(f, 'rb'))
    L = []
    def add(layer, kind):
        for q in load(layer).values():
            k = kind(q['properties'])
            if k is None: continue
            g = shape(q['geometry']); g = g if g.is_valid else g.buffer(0)
            for p in (g.geoms if hasattr(g, 'geoms') else [g]):
                if p.geom_type == 'Polygon' and p.area > .2: L.append((world(shapely.force_2d(p)), k))
    und = lambda p: (p.get('LOC_IT') or '').startswith(('in gal', 'in sotto', 'sotto', 'in tunnel'))
    br = lambda p: 'ponte' in (p.get('LOC_IT') or '')
    add('TrasRoadArea-Polygon', lambda p: None if und(p) else ('side' if 'pedonale' in (p['TYPE_IT'] or '') else 'road') + ('+' if br(p) else ''))
    add('TrasMinorPath-Polygon', lambda p: None if und(p) else ('track' if p['TYPE_IT'] in ('campestre', 'sentiero', 'mulattiera') else 'foot') + ('+' if br(p) else ''))
    add('TrasRailway-Polygon', lambda p: None if und(p) else 'rail' + ('+' if br(p) else ''))
    add('HydrWaterCourse-Polygon', lambda p: None if 'sotterranea' in str(p.get('LOC_IT')) or any('sotterranea' in str(v) for v in p.values()) else 'water'); add('HydrWaterBody-Polygon', lambda p: 'water')
    add('VegeUrbGreen-Polygon', lambda p: 'green'); add('VegeAgrFor-Polygon', lambda p: {'frutteto': 'apple', 'vigneto': 'vine', 'bosco': 'wood', 'bosco a prevalenza di latifoglie': 'wood', 'bosco a prevalenza di conifere': 'wood'}.get(p['TYPE_IT'], 'field'))
    add('BuilPart-Polygon', lambda p: 'house' if p['METI_GR_LV'] == 0 and p['TYPE_IT'] == 'al suolo' else None)
    add('BuilManufact-Polygon', lambda p: {'vasca, piscina scoperta': 'pool', 'vasca': 'pool', 'piscina ad uso residenziale': 'pool', 'fontana': 'pool', 'campi sportivi': 'pitch', 'campo calcio': 'pitch', 'campo tennis': 'clay', 'campo basket, volley': 'clay', 'pista per atletica': 'clay', 'scalinata/scala esterna di edificio': 'stair', 'gradinata': 'stair', 'rampa': 'stair', 'tettoia/pensilina': None, 'traliccio': None, 'campanile': None}.get(p['TYPE_IT'], 'house'))
    add('BuilWork-Polygon', lambda p: 'wall' if 'muro' in (p['TYPE_IT'] or '') else 'green')
    pickle.dump(L, open(f, 'wb')); return L
L = read(); P0 = haus.PARTS
# الجسر الذي له سطح مرسوم وحده لا يُفرش على الأرض تحته
BR = []
for f in glob.glob('/home/claude/bahn/z/c_*.json') + glob.glob('/home/claude/bahn/z/m_rail*.json') + glob.glob('/home/claude/bahn/z/w_lines*.json'):
    for e in json.load(open(f))['elements']:
        t = e.get('tags', {})
        if e['type'] == 'way' and (t.get('highway') or t.get('railway') == 'rail') and t.get('bridge', 'no') != 'no' and len(e['geometry']) > 1: BR.append(shapely.LineString([((p['lon'] - LO0) * KX, -(p['lat'] - LA0) * KY) for p in e['geometry']]))
TB = STRtree(BR); nb = 0
def over(g):
    l = math.sqrt(g.minimum_rotated_rectangle.area) if g.area > 1 else 1
    return any(BR[j].intersection(g).length > max(2., .35 * min(l, BR[j].length)) for j in TB.query(g, predicate='intersects'))
L = [(g, k[:-1] + '#' if k.endswith('+') and over(g) else k) for g, k in L]; print('decks', sum(k.endswith('#') for _, k in L), 'left', sum(k.endswith('+') for _, k in L), flush=True); T = STRtree([g for g, _ in L])
def parts(g): return [p for p in (g.geoms if hasattr(g, 'geoms') else [g]) if p.geom_type == 'Polygon' and p.area > .25]
def yard(g, x0, z0):
    """الساحات: من أي شيء رُصفت؟ نسأل الصورة بعد إهمال الظل والسيارات"""
    S = .5; n = int(CELL / S) + 4; tr = from_origin(x0 - 1, z0 - 1, S, -S); m = rf.rasterize([(p, 1) for p in parts(g)], (n, n), transform=tr, all_touched=True, dtype=np.uint8) > 0
    if m.sum() < 30: return {}
    i, j = np.nonzero(m); x = x0 - 1 + (j + .5) * S; z = z0 - 1 + (i + .5) * S; e, k = I.transform(x / KX + LO0, -z / KY + LA0); c = colours(e, k); ok = np.isfinite(c[:, 0])
    if ok.sum() < 30: return {}
    A = np.zeros((n, n, 3), np.float32); A[i[ok], j[ok]] = c[ok]; l = A.sum(2); w = (m & (l > 255) & (l < 735)).astype(np.float32) * np.clip((l - 220) / 120, .05, 1)  # الظل الأزرق والسيارات البيضاء لا رأي لها
    bl = lambda a: nd.gaussian_filter(a, 3.2, mode='constant'); W = bl(w) + 1e-4; B = np.dstack([bl(A[..., q] * w) / W for q in range(3)]); r, gr, b = B[..., 0], B[..., 1], B[..., 2]; s = np.maximum(B.sum(2), 1); warm = (r - b) / s; gg = (2 * gr - r - b) / s; lum = s / 3
    k = np.where(gg > .045, 3, np.where((warm > .032) & (lum < 190), 2, np.where(lum > 188, 4, 1))).astype(np.uint8); k[(W < .05)] = 1; k = nd.median_filter(k, 9); k = rf.sieve(k, 140); k[~nd.binary_dilation(m, iterations=3)] = 0; O = {}
    for q, v in rf.shapes(k, mask=k > 0, transform=tr):
        q = shape(q)
        if q.area > 6: O.setdefault(int(v), []).append(q.buffer(.9, join_style=2).simplify(.7).buffer(-.9, join_style=2))
    done = None; R = {}
    for v in (2, 4, 3, 1):
        if v not in O: continue
        u = unary_union(O[v]).buffer(0).intersection(g); u = u.difference(done) if done is not None else u; R[v] = u; done = u if done is None else done.union(u)
    left = g.difference(done) if done is not None else g; R[1] = unary_union([R[1], left]) if 1 in R else left; return R
def one(c):
    x0, z0 = c[0] * CELL, c[1] * CELL; b = box(x0 - .4, z0 - .4, x0 + CELL + .4, z0 + CELL + .4); K = {}
    for j in T.query(b):
        g, k = L[j]; q = shapely.intersection(g, b) if not shapely.contains(b, g) else g
        if not q.is_empty and q.area > .05: K.setdefault(k, []).extend(parts(q))
    if not K: return c, None
    G = {k: unary_union(v) for k, v in K.items()}; hard = unary_union([v for k, v in G.items() if k not in ('wall',) and not k.endswith('#')]); free = b.difference(hard).buffer(-.3).buffer(.3); free = free.intersection(b)
    city = [p for p in parts(free) if p.area > 2.5]; Y = yard(unary_union(city), x0, z0) if city else {}
    u = lambda *k: unary_union([G[q] for q in k if q in G] or [Polygon()])
    road = u('road', 'road+'); side = u('side', 'side+').difference(road); O = dict(road=road, side=side, foot=u('foot', 'foot+').difference(road), track=u('track', 'track+').difference(road), water=u('water').difference(u('road+', 'foot+', 'track+', 'side+', 'rail+').union(road)), pool=u('pool'), clay=u('clay'), stair=u('stair').difference(road), yard=Y.get(1), sett=Y.get(2), lawn=Y.get(3), pale=Y.get(4), green=u('green'), rail=u('rail', 'rail+'), pitch=u('pitch'))
    R = {}
    for k, v in O.items():
        if v is None or v.is_empty: continue
        v = v.simplify(.22 if k in ('yard', 'sett', 'lawn', 'pale') else .07); l = [(np.asarray(p.exterior.coords)[:-1] - [x0, z0], [np.asarray(r.coords)[:-1] - [x0, z0] for r in p.interiors if Polygon(r).area > .5]) for p in parts(v)]
        if l: R[k] = l
    R['deck'] = [(np.asarray(g.exterior.coords), k) for j in T.query(box(x0, z0, x0 + CELL, z0 + CELL)) for g, k in [L[j]] if k[-1] in '+#' and x0 <= g.centroid.x < x0 + CELL and z0 <= g.centroid.y < z0 + CELL]
    return c, R
if __name__ == '__main__':
    C = {(math.floor(p[5][0] / CELL) + i, math.floor(p[5][1] / CELL) + j) for p in P0 if p[4] < 460 for i in (0,) for j in (0,)}
    for w in json.load(open('/tmp/out/lines.json'))['ways']:
        q = np.cumsum(np.array(w).reshape(-1, 2), 0) * 1e-6; x = (q[:, 1] - LO0) * KX; z = -(q[:, 0] - LA0) * KY; l = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(z)))]; s = np.arange(0, l[-1], 60.)
        C |= {(math.floor(a / CELL), math.floor(b / CELL)) for a, b in zip(np.interp(s, l, x), np.interp(s, l, z)) if hier(a, b)}
    if len(sys.argv) > 5: a, b, c, d = map(float, sys.argv[2:6]); C = {k for k in C if a <= k[0] * CELL < c and b <= k[1] * CELL < d}
    print('cells', len(C), flush=True); mp.set_start_method('fork')
    with mp.Pool(2) as X: R = {c: r for c, r in X.imap_unordered(one, sorted(C), chunksize=4) if r}
    pickle.dump(R, open(sys.argv[1], 'wb')); print({k: sum(len(a[0]) + sum(len(h) for h in a[1]) for r in R.values() for a in r.get(k, [])) for k in ('road', 'side', 'foot', 'track', 'water', 'pool', 'clay', 'stair', 'yard', 'sett', 'lawn', 'pale', 'green', 'rail', 'pitch')})
