"""الأنهار والسواقي والبرك من خريطة الشارع المفتوحة إلى town.json: مضلعات للواسع، وخطوط بعرضها لما ضاق"""
import json, glob, math, os, sys
SRC = os.environ.get('SRC', '/home/claude/bahn/z'); OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../Resources/Net/town.json')
LA0, LO0 = 46.6262, 10.6005; KX, KY = 111320 * math.cos(math.radians(LA0)), 111132
xy = lambda q: ((q['lon'] - LO0) * KX, -(q['lat'] - LA0) * KY); inb = lambda p: -6900 < p[0] < 15900 and -9000 < p[1] < 4200
def thin(P, d):
    if len(P) < 3: return P
    a, b = P[0], P[-1]; L = math.hypot(b[0] - a[0], b[1] - a[1]) or 1e-9; w = [(abs((b[0] - a[0]) * (a[1] - p[1]) - (a[0] - p[0]) * (b[1] - a[1])) / L if L > 1e-6 else math.hypot(p[0] - a[0], p[1] - a[1]), i) for i, p in enumerate(P[1:-1], 1)]; m, i = max(w)
    return thin(P[:i + 1], d)[:-1] + thin(P[i:], d) if m > d else [a, b]
E = {}
for f in glob.glob(SRC + '/*.json'):
    try: D = json.load(open(f))
    except Exception: continue
    for e in D.get('elements', []) if isinstance(D, dict) else []:
        t = e.get('tags', {})
        if t.get('waterway') in ('river', 'stream', 'canal') or t.get('natural') == 'water': E[e['type'], e['id']] = e
polys, lines = [], []; WIDE = {'river': 11, 'canal': 3.4, 'stream': 2.6}
def poly(G, m):
    P = [xy(q) for q in G]
    if len(P) > 3 and any(map(inb, P)) and P[0] == P[-1]:
        h = len(P) // 2; P = thin(P[:h + 1], .6)[:-1] + thin(P[h:], .6)[:-1]; len(P) > 2 and polys.append([round(v * 10) for p in P for v in p])
for (k, _), e in E.items():
    t = e['tags']
    if t.get('tunnel') not in (None, 'no') or t.get('intermittent') == 'yes' or t.get('covered') == 'yes': continue
    if t.get('natural') == 'water':
        if k == 'way': poly(e['geometry'], e)
        else:
            for m in e.get('members', []):
                if m.get('role') == 'outer' and m.get('geometry'): poly(m['geometry'], e)
    elif k == 'way':
        run = []; w = WIDE[t['waterway']]
        try: w = min(40, max(1, float(t.get('width', w))))
        except ValueError: pass
        for p in [xy(q) for q in e['geometry']] + [(1e9, 1e9)]:
            if inb(p): run.append(p)
            else:
                if len(run) > 1: lines.append([round(w * 10)] + [round(v * 10) for q in thin(run, .8) for v in q])
                run = []
T = json.load(open(OUT)); T['water'] = {'p': polys, 'l': lines}; json.dump(T, open(OUT, 'w'), separators=(',', ':'), ensure_ascii=False); print(len(polys), 'polys', len(lines), 'lines', sum(len(l) // 2 for l in lines), 'points', os.path.getsize(OUT) // 1024, 'KB')
