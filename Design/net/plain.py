"""أرض الخريطة العادية: ألوان هادئة من خريطة الشارع المفتوحة، مرسومة مربعًا مربعًا.  python3 plain.py مجلد_الشوارع ../../Resources/Net"""
import glob, io, json, math, os, struct, sys, concurrent.futures as C
import numpy as np, skia
from PIL import Image
SRC, OUT = sys.argv[1:3]; LA0, LO0 = 46.6262, 10.6005; KX = 111320 * math.cos(math.radians(LA0)); KY = 111132; PX = 512
INK = dict(ground='#E9EDDA', forest='#BAD3A5', wood='#BAD3A5', scrub='#CDDDB8', grassland='#DFE9C9', heath='#DCE3C2', meadow='#DEEAC8', grass='#D6E6BD', farmland='#ECE9D1', orchard='#D2E2B3', vineyard='#DBE1B1', plant_nursery='#D2E2B3', residential='#F0EBE1', commercial='#ECE6E0', retail='#F1E6DC', industrial='#E7E4E1', farmyard='#EBE3D3', construction='#E9E4DA', quarry='#DCD6CB', military='#E6E3D8', railway='#E0DDD7', cemetery='#CFDEBB', village_green='#CBE3B0', recreation_ground='#CBE3B0', allotments='#D5E3BC', park='#C5E1AB', garden='#CBE3B0', golf_course='#CBE3B0', playground='#D3E7BD', sports_centre='#DCEBC9', pitch='#A9D58F', swimming_pool='#8CC6EE', parking='#E3E2E0', school='#F2EBDC', hospital='#F6E6E3', bare_rock='#DAD6CD', scree='#DFDBD1', glacier='#F3F8FB', wetland='#CFE2CE', sand='#EFE6CB', shingle='#E2DED4', water='#9DCCF0', reservoir='#9DCCF0', basin='#9DCCF0', riverbank='#9DCCF0')
ORDER = ['residential', 'commercial', 'retail', 'industrial', 'construction', 'military', 'farmland', 'farmyard', 'meadow', 'grassland', 'heath', 'bare_rock', 'scree', 'glacier', 'quarry', 'forest', 'wood', 'scrub', 'grass', 'orchard', 'vineyard', 'plant_nursery', 'allotments', 'railway', 'cemetery', 'village_green', 'recreation_ground', 'sand', 'shingle', 'wetland', 'school', 'hospital', 'park', 'garden', 'golf_course', 'sports_centre', 'playground', 'parking', 'pitch', 'swimming_pool', 'basin', 'reservoir', 'riverbank', 'water']
merc = lambda lo, la: ((np.asarray(lo) + 180) / 360, (1 - np.arcsinh(np.tan(np.radians(la))) / math.pi) / 2)
E = {}
for f in sorted(glob.glob(SRC + '/c_*.json')) + sorted(glob.glob(SRC + '/w_*.json')) + [SRC + '/m_rail.json']:
    for e in json.load(open(f))['elements']: E[(e['type'], e['id'])] = e
def line(g): x, y = merc([p['lon'] for p in g], [p['lat'] for p in g]); return np.column_stack([x, y])
def rings(e, role):
    parts = [line(m['geometry']) for m in e.get('members', []) if m.get('geometry') and (m.get('role') or 'outer') == role]; out = []
    while parts:
        c = parts.pop(0); go = True
        while go and (c[0] != c[-1]).any():
            go = False
            for i, q in enumerate(parts):
                if (q[0] == c[-1]).all(): c = np.vstack([c, q[1:]]); parts.pop(i); go = True; break
                if (q[-1] == c[-1]).all(): c = np.vstack([c, q[::-1][1:]]); parts.pop(i); go = True; break
        if len(c) > 3: out.append(c)
    return out
AREA, WAY = [], []; RW = dict(motorway=(0, 11), trunk=(0, 9), primary=(0, 8.6), secondary=(1, 7.4), tertiary=(2, 6.4), unclassified=(3, 5.2), residential=(3, 5.2), living_street=(3, 4.6), pedestrian=(3, 4.2), service=(4, 3.4), track=(5, 2.4))
for (ty, _), e in E.items():
    t = e.get('tags', {})
    if 'building' in t: continue
    k = next((t[a] for a in ('landuse', 'natural', 'leisure', 'amenity', 'waterway') if t.get(a) in ORDER), None); hw = (t.get('highway') or '').replace('_link', '')
    if k and ty in ('way', 'relation'):
        R = [line(e['geometry'])] if ty == 'way' and len(e.get('geometry', [])) > 3 else rings(e, 'outer') if ty == 'relation' else []; I = rings(e, 'inner') if ty == 'relation' else []
        if R and (ty == 'relation' or (R[0][0] == R[0][-1]).all()): q = np.vstack(R); a = float(np.prod(np.ptp(q, axis=0))); AREA.append((ORDER.index(k), -a, k, R + I, q.min(0), q.max(0)))
    elif ty == 'way' and hw in RW and t.get('area') != 'yes' and t.get('tunnel', 'no') == 'no': q = line(e['geometry']); WAY.append((RW[hw][0], RW[hw][1], q, q.min(0), q.max(0)))
    elif ty == 'way' and t.get('railway') == 'rail': q = line(e['geometry']); WAY.append((9, 3.2, q, q.min(0), q.max(0)))
    elif ty == 'way' and t.get('waterway') in ('river', 'stream', 'canal'): q = line(e['geometry']); WAY.append((8 if t['waterway'] == 'river' else 7, 13. if t['waterway'] == 'river' else 2.2, q, q.min(0), q.max(0)))
AREA.sort(key=lambda a: a[:2]); WAY.sort(key=lambda w: (0 if w[0] in (7, 8) else 1 if w[0] == 9 else 2, -w[0]))
# صفوف البساتين خطوط خفيفة على الأرض
ROW = []; T = json.load(open(OUT + '/town.json'))
for k, c in T['cells'].items():
    i, j = [int(v) * T['cell'] for v in k.split(',')]; o = np.array(c.get('o', []), float).reshape(-1, 2, 2) / 2
    if len(o): x, y = merc((o[:, :, 0] + i) / KX + LO0, -(o[:, :, 1] + j) / KY + LA0); ROW.append((np.stack([x, y], 2), np.array([x.min(), y.min()]), np.array([x.max(), y.max()])))
bb = lambda L, a, b: (np.array([v[a] for v in L]), np.array([v[b] for v in L])); AB, WB, OB = bb(AREA, 4, 5), bb(WAY, 3, 4), bb(ROW, 1, 2); print('areas', len(AREA), 'ways', len(WAY), 'rows', len(ROW), flush=True)
col = lambda h: skia.Color(int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)); M0 = 40075016.7 * math.cos(math.radians(46.64))
def path(rs, z, x, y, closed):
    p = skia.Path(); n = 2 ** z * PX
    for r in rs: p.addPoly([skia.Point(float(a), float(b)) for a, b in r * n - np.array([x * PX, y * PX])], closed)
    return p
def draw(k):
    z, x, y = k; n = 2 ** z; lo, hi = np.array([x, y]) / n, np.array([x + 1, y + 1]) / n; pad = 14 / (n * PX) * 2; hit = lambda B: np.nonzero(((B[0] < hi + pad) & (B[1] > lo - pad)).all(1))[0]; mpp = M0 / (n * PX)
    s = skia.Surface(PX, PX); c = s.getCanvas(); c.clear(col(INK['ground'])); P = lambda h, **o: skia.Paint(Color=col(h), AntiAlias=True, **o); st = dict(Style=skia.Paint.kStroke_Style, StrokeCap=skia.Paint.kRound_Cap, StrokeJoin=skia.Paint.kRound_Join)
    tiny = (1.5 / (n * PX)) ** 2
    for i in hit(AB):
        a = AREA[i]
        if -a[1] < tiny: continue
        p = path(a[3], z, x, y, True); p.setFillType(skia.PathFillType.kEvenOdd); c.drawPath(p, P(INK[a[2]]))
        # حافة ناعمة بدرجة أغمق تفصل الحقل عن جاره
        if z > 13 and a[2] in ('orchard', 'vineyard', 'meadow', 'forest', 'wood', 'farmland', 'pitch'): h = INK[a[2]]; d = '#%02X%02X%02X' % tuple(int(int(h[q:q + 2], 16) * .945) for q in (1, 3, 5)); c.drawPath(p, P(d, StrokeWidth=max(1, 1.1 / mpp), **st))
    if z > 14:
        for i in hit(OB):
            g = ROW[i][0] * (n * PX) - np.array([x * PX, y * PX]); q = skia.Path()
            for a, b in g: q.moveTo(float(a[0]), float(a[1])); q.lineTo(float(b[0]), float(b[1]))
            c.drawPath(q, P('#C1D79E', StrokeWidth=1.9 / mpp, **st))
    W = [WAY[i] for i in hit(WB)]; least = {0: 3.4, 1: 2.9, 2: 2.5, 3: 1.7, 4: 1.3, 5: 1, 7: 1, 8: 2.2, 9: 1.5}; show = {0: 10, 1: 10, 2: 11, 3: 13, 4: 15, 5: 15, 7: 14, 8: 10, 9: 11}; L = [(w, path([w[2]], z, x, y, False), max(least[w[0]] * (.72 if z < 12 else 1), w[1] / mpp)) for w in W if z >= show[w[0]]]
    for w, p, t in L:
        if w[0] in (7, 8): c.drawPath(p, P(INK['water'], StrokeWidth=t, **st))
    for w, p, t in L:
        if w[0] == 9: c.drawPath(p, P('#B9B6B1', StrokeWidth=t, **st))
    for w, p, t in L:
        if w[0] < 5: c.drawPath(p, P('#CBC8C2', StrokeWidth=t + max(1, 1.3 / mpp) * (1.2 if w[0] < 3 else .9), **st))
        elif w[0] == 5: c.drawPath(p, P('#E6DFCF', StrokeWidth=t, **st))
    for w, p, t in L:
        if w[0] < 5: c.drawPath(p, P('#FBFAF8' if w[0] > 2 else '#FFFFFF', StrokeWidth=t, **st))
    a = s.toarray(colorType=skia.kRGBA_8888_ColorType)[:, :, :3]; b = io.BytesIO(); Image.fromarray(np.ascontiguousarray(a)).save(b, 'WEBP', quality=72 if z > 14 else 78, method=5); return k, b.getvalue()
if __name__ == '__main__':
    from scipy.spatial import cKDTree
    P = []
    for w in json.load(open(OUT + '/lines.json'))['ways']:
        q = np.cumsum(np.array(w).reshape(-1, 2), 0) * 1e-6; q = np.column_stack([(q[:, 1] - LO0) * KX, -(q[:, 0] - LA0) * KY]); l = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; u = np.arange(0, l[-1], 60.); P.append(np.column_stack([np.interp(u, l, q[:, 0]), np.interp(u, l, q[:, 1])]))
    P = np.vstack(P); P = P[(P[:, 0] > -7500) & (P[:, 0] < 16300) & (P[:, 1] > -9600) & (P[:, 1] < 4800)]; KD = cKDTree(P)
    def near(z, x, y, r): lo = ((x + .5) / 2 ** z * 360 - 180 - LO0) * KX; la = -(math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * (y + .5) / 2 ** z)))) - LA0) * KY; return KD.query([lo, la])[0] < r + M0 / 2 ** z * .62
    if '-t' in sys.argv:
        for k in ((16, 34696, 23152), (15, 17348, 11576), (14, 8674, 5788), (12, 2168, 1447)): open('/tmp/p%d.webp' % k[0], 'wb').write(draw(k)[1]); print(k, os.path.getsize('/tmp/p%d.webp' % k[0]))
        sys.exit()
    top = [(10, x, y) for x in range(540, 544) for y in range(360, 364)]; want = list(top)
    for z, r in ((11, 12000), (12, 9000), (13, 6500), (14, 3600), (15, 1300), (16, 330)): top = [(z, x * 2 + i, y * 2 + j) for _, x, y in top if near(z - 1, x, y, r) for i in (0, 1) for j in (0, 1)]; want += top; print(z, len(top), flush=True)
    if '-n' in sys.argv: sys.exit()
    with C.ProcessPoolExecutor(2) as X: R = list(X.map(draw, want, chunksize=12))
    idx, at = [], 0
    for k, d in R: idx.append([*k, at, len(d)]); at += len(d)
    h = json.dumps(idx, separators=(',', ':')).encode(); h += b' ' * (-len(h) % 4); open(OUT + '/plain.bin', 'wb').write(struct.pack('<I', len(h)) + h + b''.join(d for _, d in R)); print(len(R), os.path.getsize(OUT + '/plain.bin') // 1024, 'KB')
