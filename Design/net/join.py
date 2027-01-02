"""خلايا الجنوب تدخل ملف المدينة، وتحل محل ما عند الحد:  python3 join.py الوادي.bin الجنوب.bin الخروج.bin"""
import json, os, sys
import numpy as np
def rd(f): b = open(f, 'rb').read(); n = int(np.frombuffer(b, '<u4', 1)[0]); return json.loads(b[4:4 + n]), np.frombuffer(b, '<i2', offset=4 + n)
(h, a), (g, b) = rd(sys.argv[1]), rd(sys.argv[2]); C = {(i, j): a[p:p + n] for i, j, p, n in h['cells']}; was = len(C); C |= {(i, j): b[p:p + n] for i, j, p, n in g['cells']}
idx, out, at = [], [], 0
for (i, j), v in sorted(C.items()): idx.append([i, j, at, len(v)]); out.append(v.tobytes()); at += len(v)
new = {(i, j) for i, j, *_ in g['cells']}; home = lambda d: (int(min(d[1][::2]) // h['cell']), int(min(d[1][1::2]) // h['cell']))
h.update(cells=idx, rail=h['rail'] + g['rail'], plat=h['plat'] + g['plat'], deck=[d for d in h['deck'] if home(d) not in new] + g['deck'])
q = json.dumps(h, separators=(',', ':')).encode(); q += b' ' * (-(len(q) + 4) % 4); open(sys.argv[3], 'wb').write(np.uint32(len(q)).tobytes() + q + b''.join(out)); print(was, '->', len(C), os.path.getsize(sys.argv[3]) // 1024, 'KB')
