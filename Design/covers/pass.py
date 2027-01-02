"""أغلفة الجوازات كما رسمها صاحب التطبيق: تُقصّ على مقاس البطاقة، ويُقرأ لون القماش من كل غلاف.
الاستعمال: python3 pass.py مجلد_الصور   وفيه list.json: {"SA": "اسم الملف", …}
"""
import sys, json, os
import numpy as np, cv2

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '../../Resources/Assets.xcassets/Passports')
RATIO = 1.586

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def ground(im):
    """القماش وحده بلا ذهب، ناعمًا"""
    h, w = im.shape[:2]
    base = np.median(im[:60].reshape(-1, 3), 0)
    far = np.linalg.norm(im.astype(np.float32) - base, axis=2)
    gold = cv2.dilate((far > 26).astype(np.uint8), np.ones((15, 15), np.uint8))
    k = cv2.resize((1 - gold).astype(np.float32), (w // 16, h // 16), interpolation=cv2.INTER_AREA)
    s = cv2.resize(im.astype(np.float32) * (1 - gold)[..., None], (w // 16, h // 16), interpolation=cv2.INTER_AREA)
    a, b = cv2.GaussianBlur(s, (0, 0), 14), cv2.GaussianBlur(k, (0, 0), 14)
    return cv2.resize(a / np.maximum(b, 1e-3)[..., None], (w, h), interpolation=cv2.INTER_CUBIC), far

def lay(im, boxes, size):
    """يعيد توزيع أجزاء الغلاف على مقاس آخر: كل جزء ينتقل وحده فوق قماش واحد"""
    g, far = ground(im)
    w, h = size
    page = cv2.resize(g, size, interpolation=cv2.INTER_CUBIC)
    soft = smooth(.12, .7, cv2.GaussianBlur(cv2.dilate((far > 20).astype(np.float32), np.ones((9, 9), np.uint8)), (0, 0), 4))
    free = soft.copy()
    for x0, y0, x1, y1, dx, dy in boxes:
        part = np.zeros_like(soft)
        part[y0:y1, x0:x1] = free[y0:y1, x0:x1]
        free[y0:y1, x0:x1] = 0
        m = np.float32([[1, 0, dx], [0, 1, dy]])
        a = cv2.warpAffine(part, m, size)[..., None]
        c = cv2.warpAffine(im.astype(np.float32), m, size, borderMode=cv2.BORDER_REPLICATE)
        page = page * (1 - a) + c * a
    return np.clip(page, 0, 255).astype(np.uint8)

def wide(im):
    """الصور العريضة ١٦:٩: القصّ يأكل حروفها، فننقل زواياها إلى زوايا البطاقة"""
    h, w = im.shape[:2]
    H = round(w / RATIO)
    x = H - h
    b = lambda a, c, d, e: (int(a * w), int(c * h), int(d * w), int(e * h))
    return lay(im, [b(0, 0, .47, .213) + (0, round(.07 * x)), b(.83, 0, 1, .36) + (0, round(.07 * x)), b(0, .80, .16, 1) + (0, x), b(.80, .80, 1, 1) + (0, x), b(0, 0, 1, 1) + (0, x // 2)], (w, H))

def fix(code, im):
    h, w = im.shape[:2]
    if code == 'HR':        # خطوط حمراء شاردة في الماعز: ترجع ذهبًا كجيرانها
        f = im.astype(np.float32)
        red = (f[..., 2] > 120) & (f[..., 2] - f[..., 1] > 70)
        k = (f[..., 2] / 255)[..., None]
        f[red] = (np.float32([126, 200, 252]) * k)[red]
        im = f.astype(np.uint8)
    if code == 'KM':        # نقطتا الياء كانتا تلمسان حرف U تحتهما
        s = w / 2423
        im = lay(im, [(0, 0, int(1100 * s), int(203 * s), 0, int(-17 * s)), (0, 0, w, h, 0, 0)], (w, h))
    return im

def main(src):
    names = json.load(open(os.path.join(src, 'list.json')))
    os.makedirs(OUT, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": True}}, open(f'{OUT}/Contents.json', 'w'))
    skins, total = {}, 0
    for code, f in names.items():
        im = fix(code, cv2.imread(f if os.path.isabs(f) else os.path.join(src, f)))
        h, w = im.shape[:2]
        if w / h > 1.7: im = wide(im)
        h, w = im.shape[:2]
        cw = min(w, round(h * RATIO)); x = (w - cw) // 2
        im = im[:, x:x + cw]
        W = 1500 if w > 2000 else 1268
        im = cv2.resize(im, (W, round(W / RATIO)), interpolation=cv2.INTER_AREA if w > W else cv2.INTER_CUBIC)
        g, _ = ground(im)
        skins[code] = [round(float(v) / 255, 3) for v in g.reshape(-1, 3).mean(0)[::-1]]
        d = f'{OUT}/{code}.imageset'
        os.makedirs(d, exist_ok=True)
        cv2.imwrite(f'{d}/{code}.jpg', im, [cv2.IMWRITE_JPEG_QUALITY, 84, cv2.IMWRITE_JPEG_OPTIMIZE, 1])
        json.dump({"images": [{"filename": f'{code}.jpg', "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}, open(f'{d}/Contents.json', 'w'))
        total += os.path.getsize(f'{d}/{code}.jpg')
    json.dump(skins, open(os.path.join(src, 'skins.json'), 'w'))
    print(len(names), 'أغلفة', total // 1024, 'KB')

main(sys.argv[1])
