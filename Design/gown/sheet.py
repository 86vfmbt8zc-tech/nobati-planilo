"""كل الأيقونات في صورة واحدة للمراجعة: python3 sheet.py اسم"""
import sys, importlib, numpy as np
from PIL import Image
from relief import small, shadow, over
from glyph import ORDER
F = dict(wax=('wax', 'wax'), gold=('gold', 'gold'), dot=('dot', 'point'), paper=('paper', 'cut'), board=('board', 'board'), ice=('ice', 'ice'))
for n in sys.argv[1:]:
    m, f = F[n]; f = getattr(importlib.import_module(m), f); o = np.zeros((2 * 200, 8 * 200, 4), np.float32); o[..., :3] = (.10, .13, .18); o[..., 3] = 1
    for i, k in enumerate(ORDER): over(o, shadow(small(f(k), 176), 3, 4), (i % 8) * 200 - 41, (i // 8) * 200 - 41)
    Image.fromarray((np.clip(o[..., :3], 0, 1) * 255).astype(np.uint8)).save(f'/tmp/g-{n}.png')
