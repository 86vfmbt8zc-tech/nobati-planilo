"""صور الأرض التي تأتي مع التطبيق، فتظهر الخريطة فورًا وبلا إنترنت:  python3 photo.py مجلد_التخزين ../../Resources/Net"""
import io, json, math, os, struct, sys, time, urllib.request, concurrent.futures as C
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
CACHE, OUT = sys.argv[1:3]; LA0, LO0 = 46.6262, 10.6005; KX = 111320 * math.cos(math.radians(LA0)); KY = 111132; os.makedirs(CACHE, exist_ok=True)
U = 'https://geoservices.buergernetz.bz.it/mapproxy/root/wmts/p_bz-Orthoimagery:Aerial-2023-RGB/EPSG_3857/%d/%d/%d.png'
P = []
for w in json.load(open(OUT + '/lines.json'))['ways']:
    q = np.cumsum(np.array(w).reshape(-1, 2), 0) * 1e-6; q = np.column_stack([(q[:, 1] - LO0) * KX, -(q[:, 0] - LA0) * KY]); l = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; u = np.arange(0, l[-1], 60.); P.append(np.column_stack([np.interp(u, l, q[:, 0]), np.interp(u, l, q[:, 1])]))
P = np.vstack(P); P = P[(P[:, 0] > -6900) & (P[:, 0] < 15900) & (P[:, 1] > -9000) & (P[:, 1] < 4200)]; T = cKDTree(P)
def box(z, x, y):
    lo = lambda x: (x / 2 ** z * 360 - 180 - LO0) * KX; la = lambda y: -(math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * y / 2 ** z)))) - LA0) * KY; return lo(x), la(y), lo(x + 1), la(y + 1)
def near(b, r): nx, nz = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2; return T.query([nx, nz])[0] < r + (b[2] - b[0]) * .62
want = [(10, x, y) for x in range(540, 544) for y in range(360, 364)]; top = list(want)
for z, r in ((11, 9000), (12, 6000), (13, 3200), (14, 1500), (15, 620), (16, 190)):
    # الأربعة معًا أو لا شيء، فالمربع لا ينقسم إلا كاملًا
    top = [(z, x * 2 + i, y * 2 + j) for _, x, y in top if near(box(z - 1, x, y), r) for i in (0, 1) for j in (0, 1)]; want += top; print(z, len(top))
def get(k):
    p = f'{CACHE}/%d_%d_%d.jpg' % k
    for i in range(4):
        if os.path.exists(p): break
        try: d = urllib.request.urlopen(U % k, timeout=40).read(); Image.open(io.BytesIO(d)).verify(); open(p + '.part', 'wb').write(d); os.replace(p + '.part', p)
        except Exception as e: err = e; time.sleep(1 + i)
    else: return k, None
    b = io.BytesIO(); Image.open(p).convert('RGB').save(b, 'WEBP', quality=58 if k[0] > 14 else 66, method=6); return k, b.getvalue()
if '-n' in sys.argv: sys.exit()
with C.ThreadPoolExecutor(8) as X: R = [r for r in X.map(get, want) if r[1]]
idx, at = [], 0
for k, d in R: idx.append([*k, at, len(d)]); at += len(d)
h = json.dumps(idx, separators=(',', ':')).encode(); h += b' ' * (-len(h) % 4); open(OUT + '/photo.bin', 'wb').write(struct.pack('<I', len(h)) + h + b''.join(d for _, d in R)); print(len(R), '/', len(want), os.path.getsize(OUT + '/photo.bin') // 1024, 'KB')
