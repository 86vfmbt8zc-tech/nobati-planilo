"""يضع أشكال اللمعة في التطبيق، ويكتب لكل بلد أشكاله واسمه بلغته ولونيه في nations.json.
التشغيل: python3 make.py من هذا المجلد"""
import json, os, sys

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
import motifs

R = '../../Resources'; SHAPES = f'{R}/Assets.xcassets/Shapes'
SET = '''TN crescent jasmine star8 olive|DZ crescent palm star8 olive|IT star12 laurel star5 lily|FR oak laurel star5 olive|MA seal rose star8 olive|LY crescent palm star8 olive|EG lotus palm star8 wheat|MR crescent palm star8 star5|DE oak laurel star5 linden|AT edelweiss oak star12 wheat|CH edelweiss linden star12 star5|ES sun laurel star8 olive|PT laurel star12 star5 olive|BE oak laurel star5 rose|NL tulip laurel star5 wheat|LU rose oak star5 laurel|GB rose oak star12 laurel|IE shamrock laurel star5 wheat|TR crescent tulip star8 star5|SA palm star8 star12 jasmine|AE palm star8 star12 jasmine|QA palm star8 star12 jasmine|KW palm star8 star12 jasmine|BH palm star8 star12 jasmine|OM palm rose star8 star12|JO olive star8 wheat star12|LB cedar jasmine star8 olive|PS olive star8 wheat jasmine|SY jasmine star8 olive wheat|IQ palm star8 wheat star12|YE palm star8 star12 wheat|SD palm star8 wheat star12|RO wheat oak star12 rose|AL olive laurel star12 wheat|GR laurel sun star12 olive|MT star8 laurel olive sun|PL oak wheat star12 linden|CZ linden oak star12 wheat|SK linden wheat star12 oak|HU tulip wheat star12 oak|SI linden edelweiss star5 wheat|HR laurel star12 star5 olive|RS linden oak star12 wheat|BA linden wheat star5 star12|BG rose wheat star12 sun|MD wheat oak star12 sun|UA wheat sun star12 linden|RU linden wheat star12 sun|DK wheat oak star12 rose|SE linden wheat star12 star5|NO wheat rose star12 oak|FI rose oak star12 wheat|LT oak wheat star12 linden|LV sun oak star5 wheat|EE oak wheat star12 star5|CY olive laurel star12 wheat|US star5 oak laurel wheat|CA maple laurel star5 wheat|SN star5 palm star12 sun|CI palm sun star12 star5|NG palm wheat star12 star5|PK crescent jasmine star8 wheat|BD lotus jasmine star8 wheat|IN lotus sun star12 jasmine|PH sun jasmine star5 palm|CN lotus star5 wheat star12|PE sun laurel star12 star5|BR star5 laurel palm sun|AR sun laurel star12 wheat'''
SHORT = dict(IT='ITALIA', FR='FRANCE', DE='DEUTSCHLAND', AT='ÖSTERREICH', CH='HELVETIA', ES='ESPAÑA', PT='PORTUGAL', BE='BELGIQUE', NL='NEDERLAND', LU='LUXEMBOURG', GB='GREAT BRITAIN', IE='ÉIRE', TR='TÜRKİYE', RO='ROMÂNIA', AL='SHQIPËRIA', GR='ΕΛΛΑΔΑ', MT='MALTA', PL='POLSKA', CZ='ČESKO', SK='SLOVENSKO', HU='MAGYARORSZÁG', SI='SLOVENIJA', HR='HRVATSKA', RS='СРБИЈА', BA='BOSNA', BG='БЪЛГАРИЯ', MD='MOLDOVA', UA='УКРАЇНА', RU='РОССИЯ', DK='DANMARK', SE='SVERIGE', NO='NORGE', FI='SUOMI', LT='LIETUVA', LV='LATVIJA', EE='EESTI', CY='ΚΥΠΡΟΣ', US='UNITED STATES', CA='CANADA', SN='SÉNÉGAL', CI="CÔTE D'IVOIRE", NG='NIGERIA', BD='BANGLADESH', IN='INDIA', PH='PILIPINAS', CN='中国', PE='PERÚ', BR='BRASIL', AR='ARGENTINA')
TONE = dict(TN=[[.86, .10, .16], [1, .78, .38]], IT=[[.02, .55, .30], [.86, .14, .20]], DZ=[[.02, .52, .30], [.85, .12, .20]])
GOLD = [1, .78, .38]


def tones(code):
    """لونا العلم الأكثر حضورًا، بلا أبيض ولا أسود"""
    if code in TONE: return TONE[code]
    d = f'{R}/Assets.xcassets/Nations/flag-{code}.imageset/'
    im = Image.open(d + next(f for f in os.listdir(d) if f.endswith(('png', 'jpg')))).convert('RGB').resize((96, 72))
    a = np.asarray(im).reshape(-1, 3) / 255.; a = a[(a.max(1) - a.min(1) > .25) & (a.max(1) > .25)]
    got = []
    while len(a) > 96 * 72 * .03 and len(got) < 2:
        q = np.round(a * 5).astype(int); u, n = np.unique(q, axis=0, return_counts=True); c = a[(q == u[n.argmax()]).all(1)].mean(0)
        got.append([round(float(x), 2) for x in c]); a = a[np.abs(a - c).sum(1) > .45]
    return (got + [GOLD, GOLD])[:2]


if __name__ == '__main__':
    os.makedirs(SHAPES, exist_ok=True)
    info = {'info': {'author': 'xcode', 'version': 1}}
    json.dump({**info, 'properties': {'provides-namespace': True}}, open(f'{SHAPES}/Contents.json', 'w'))
    for n in motifs.ALL:
        d = f'{SHAPES}/{n}.imageset'; os.makedirs(d, exist_ok=True); motifs.png(n, f'{d}/{n}.png')
        json.dump({'images': [{'filename': f'{n}.png', 'idiom': 'universal', 'scale': '1x'}], **info}, open(f'{d}/Contents.json', 'w'))
    sets = {l.split()[0]: l.split()[1:] for l in SET.split('|')}
    p = f'{R}/nations.json'; N = json.load(open(p))
    assert set(sets) == {n['id'] for n in N} and all(s in motifs.ALL and len(v) == 4 for v in sets.values() for s in v)
    for n in N: n['shapes'] = sets[n['id']]; n['short'] = SHORT.get(n['id'], n['name']); n['tones'] = tones(n['id'])
    json.dump(N, open(p, 'w'), ensure_ascii=False, separators=(',', ':'))
    for n in N: print(n['id'], n['short'], n['tones'], *n['shapes'])
