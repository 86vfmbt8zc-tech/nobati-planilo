"""ارتفاعات المقاطعة المقيسة بالليزر (٢٫٥ م): الأرض وحدها، وما فوقها من بنايات وأشجار.  python3 lidar.py مجلد_القطع الملف.npz"""
import glob, sys, numpy as np, rasterio
f = glob.glob(sys.argv[1] + '/[st]_*.tif'); K = sorted({tuple(map(int, p.split('/')[-1][2:-4].split('_'))) for p in f}); E0 = min(a for a, _ in K); N1 = max(b for _, b in K) + 2000; W = (max(a for a, _ in K) + 2000 - E0) * 2 // 5; H = (N1 - min(b for _, b in K)) * 2 // 5
O = {k: np.full((H, W), np.nan, np.float32) for k in 'st'}
for p in f:
    k = p.split('/')[-1][0]
    with rasterio.open(p) as r:
        a = r.read(1).astype(np.float32); a[(a < 300) | (a > 4200)] = np.nan; j = round((r.bounds.left - E0) / 2.5); i = round((N1 - r.bounds.top) / 2.5); i0, j0 = max(0, i), max(0, j); b = a[i0 - i:, j0 - j:][:H - i0, :W - j0]; q = O[k][i0:i0 + b.shape[0], j0:j0 + b.shape[1]]; np.copyto(q, b, where=np.isfinite(b))
print(W, H, {k: float(np.isnan(v).mean().round(4)) for k, v in O.items()}); np.savez(sys.argv[2], e0=E0, n1=N1, **O)
