"""حدود الخريطة: الوادي كله، ثم وادي ترافوي وسولدا جنوبه. البيئة KZ_TEIL=sud تبني الثاني وحده"""
import os
import numpy as np
TEIL = os.environ.get('KZ_TEIL', ''); SUD = TEIL == 'sud'; HAUPT = (-6900, -9000, 45500, 4250); UNTEN = (-9200, 4000, 3200, 15600); ALLE = (HAUPT, UNTEN)
def _in(R, x, z, p): x, z = np.asarray(x), np.asarray(z); a, b, c, d = R; return (x > a - p) & (x < c + p) & (z > b - p) & (z < d + p)
def hier(x, z, p=0): """في الجزء الذي نبنيه الآن؟"""; return _in(UNTEN if SUD else HAUPT, x, z, p)
def inn(x, z, p=0): """في الخريطة كلها؟"""; return _in(HAUPT, x, z, p) | _in(UNTEN, x, z, p)
# القياس: أول الشرق، آخر الشمال، آخر الشرق، أول الشمال. ثم شبكة الارتفاع بإحداثيات الخريطة
E0, N1, E1, N0 = (611000, 5165000, 627000, 5149000) if SUD else (613000, 5177000, 669000, 5161000)
GX0, GZ0, GX1, GZ1 = (-9400., 3000., 3400., 15800.) if SUD else (-7200., -9200., 45600., 4400.)
tmp = lambda n: '/tmp/' + n.replace('.', TEIL + '.', 1)
def meins(f): """ملف الخريطة البلدية لهذا الجزء؟"""; n = int(f.rsplit('_', 1)[1][:-5]); return n <= 5163000 if SUD else n >= 5161000
