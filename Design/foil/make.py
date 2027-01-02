"""يضع أشكال اللمعة في التطبيق، ويكتب لكل بلد أشكاله واسمه بلغته ولونيه في nations.json.
التشغيل: python3 make.py من هذا المجلد"""
import json, os, sys

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
import motifs, scenes

R = '../../Resources'; SHAPES = f'{R}/Assets.xcassets/Shapes'
SET = '''TN crescent jasmine palm olive|DZ crescent palm wheat olive|IT star12 laurel star5 lily|FR oak laurel star5 olive|MA seal rose palm olive|LY crescent palm wheat olive|EG lotus palm sun wheat|MR crescent palm wheat star5|DE oak laurel star5 linden|AT edelweiss oak star12 wheat|CH edelweiss linden star12 star5|ES sun laurel palm olive|PT laurel star12 star5 olive|BE oak laurel star5 rose|NL tulip laurel star5 wheat|LU rose oak star5 laurel|GB rose oak star12 laurel|IE shamrock laurel star5 wheat|TR crescent tulip palm star5|SA palm wheat star12 jasmine|AE palm wheat star12 jasmine|QA palm wheat star12 jasmine|KW palm wheat star12 jasmine|BH palm wheat star12 jasmine|OM palm rose wheat star12|JO olive palm wheat star12|LB cedar jasmine palm olive|PS olive palm wheat jasmine|SY jasmine palm olive wheat|IQ palm sun wheat star12|YE palm sun star12 wheat|SD palm sun wheat star12|RO wheat oak star12 rose|AL olive laurel star12 wheat|GR laurel sun star12 olive|MT palm laurel olive sun|PL oak wheat star12 linden|CZ linden oak star12 wheat|SK linden wheat star12 oak|HU tulip wheat star12 oak|SI linden edelweiss star5 wheat|HR laurel star12 star5 olive|RS linden oak star12 wheat|BA linden wheat star5 star12|BG rose wheat star12 sun|MD wheat oak star12 sun|UA wheat sun star12 linden|RU linden wheat star12 sun|DK wheat oak star12 rose|SE linden wheat star12 star5|NO wheat rose star12 oak|FI rose oak star12 wheat|LT oak wheat star12 linden|LV sun oak star5 wheat|EE oak wheat star12 star5|CY olive laurel star12 wheat|US star5 oak laurel wheat|CA maple laurel star5 wheat|SN star5 palm star12 sun|CI palm sun star12 star5|NG palm wheat star12 star5|PK crescent jasmine palm wheat|BD lotus jasmine palm wheat|IN lotus sun star12 jasmine|PH sun jasmine star5 palm|CN lotus star5 wheat star12|PE sun laurel star12 star5|BR star5 laurel palm sun|AR sun laurel star12 wheat|NZ star5 maple star12 laurel|MY crescent palm star12 rose|CL star5 laurel star12 wheat|SG crescent star5 palm lotus|TH lotus palm sun star12|ID star5 palm wheat lotus|DJ star5 laurel palm olive|KM crescent palm sun olive|SO star5 palm olive sun|KR rose sakura star12 wheat|MX sun oak laurel wheat|ZA sun wheat rose star12|JP sakura sun maple wheat|AU star5 wheat sun laurel'''
SHORT = dict(IT='ITALIA', FR='FRANCE', DE='DEUTSCHLAND', AT='ÖSTERREICH', CH='HELVETIA', ES='ESPAÑA', PT='PORTUGAL', BE='BELGIQUE', NL='NEDERLAND', LU='LUXEMBOURG', GB='GREAT BRITAIN', IE='ÉIRE', TR='TÜRKİYE', RO='ROMÂNIA', AL='SHQIPËRIA', GR='ΕΛΛΑΔΑ', MT='MALTA', PL='POLSKA', CZ='ČESKO', SK='SLOVENSKO', HU='MAGYARORSZÁG', SI='SLOVENIJA', HR='HRVATSKA', RS='СРБИЈА', BA='BOSNA', BG='БЪЛГАРИЯ', MD='MOLDOVA', UA='УКРАЇНА', RU='РОССИЯ', DK='DANMARK', SE='SVERIGE', NO='NORGE', FI='SUOMI', LT='LIETUVA', LV='LATVIJA', EE='EESTI', CY='ΚΥΠΡΟΣ', US='UNITED STATES', CA='CANADA', SN='SÉNÉGAL', CI="CÔTE D'IVOIRE", NG='NIGERIA', BD='BANGLADESH', IN='INDIA', PH='PILIPINAS', CN='中国', PE='PERÚ', BR='BRASIL', AR='ARGENTINA', NZ='NEW ZEALAND', MY='MALAYSIA', CL='CHILE', SG='SINGAPORE', TH='THAILAND', ID='INDONESIA', DJ='جيبوتي', KM='جزر القمر', SO='الصومال', KR='KOREA', MX='MÉXICO', ZA='SOUTH AFRICA', JP='日本国', AU='AUSTRALIA')
TONE = dict(TN=[[.86, .10, .16], [1, .78, .38]], IT=[[.02, .55, .30], [.86, .14, .20]], DZ=[[.02, .52, .30], [.85, .12, .20]])
GOLD = [1, .78, .38]
# منظر كل بلد ونقشة بلاطه
LAND = '''TN tunis zellij|DZ djazair girih|IT roma marble|FR forum rays|MA riad zellij|LY dunes girih|EG pyramids scale|MR dunes zellij|DE fields weave|AT alps weave|CH alps marble|ES riad scale|PT coast scale|BE fields scale|NL fields rays|LU fields marble|GB fields marble|IE fields weave|TR domes girih|SA dunes zellij|AE dunes girih|QA coast zellij|KW coast girih|BH coast zellij|OM dunes scale|JO forum girih|LB forum zellij|PS domes zellij|SY riad girih|IQ domes zellij|YE dunes rays|SD pyramids girih|RO alps scale|AL alps rays|GR forum marble|MT coast marble|PL fields weave|CZ fields marble|SK alps weave|HU fields rays|SI alps marble|HR coast rays|RS fields scale|BA domes weave|BG alps rays|MD fields weave|UA fields rays|RU fields scale|DK fields marble|SE alps weave|NO alps scale|FI fields weave|LT fields scale|LV fields marble|EE fields rays|CY coast marble|US forum rays|CA alps weave|SN coast girih|CI coast weave|NG fields girih|PK domes zellij|BD domes scale|IN domes marble|PH coast rays|CN alps scale|PE alps girih|BR coast weave|AR alps rays|NZ alps weave|MY coast girih|CL alps rays|SG coast scale|TH coast scale|ID coast girih|DJ dunes girih|KM coast zellij|SO dunes rays|KR fields weave|MX riad rays|ZA dunes weave|JP coast scale|AU coast rays'''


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
    # المناظر والنقشات: لون واحد، والشفافية وحدها ترسم. تخفت تحت اسم صاحب الوثيقة
    yy, xx = np.mgrid[0:scenes.H, 0:scenes.W].astype(np.float32); u, v = xx / scenes.W, yy / scenes.H
    ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    def sheet(folder, name, plate, k):
        d = f'{R}/Assets.xcassets/{folder}/{name}.imageset'; os.makedirs(d, exist_ok=True)
        json.dump({**info, 'properties': {'provides-namespace': True}}, open(f'{R}/Assets.xcassets/{folder}/Contents.json', 'w'))
        a = np.frombuffer(plate.s.get_data(), np.uint8).reshape(scenes.H, plate.s.get_stride())[:, :scenes.W].astype(np.float32) * k
        o = np.full((scenes.H, scenes.W, 2), 255, np.uint8); o[..., 1] = np.clip(a, 0, 255); Image.fromarray(o, 'LA').save(f'{d}/{name}.png')
        json.dump({'images': [{'filename': f'{name}.png', 'idiom': 'universal', 'scale': '3x'}], **info}, open(f'{d}/Contents.json', 'w'))
    for n in scenes.SCENES:
        sheet('Scenes', n, scenes.scene(n), 1 - .52 * ss(.60, .74, u) * ss(.66, .78, v))
        if n != 'firenze': sheet('Scenes', n + '-road', scenes.scene(n, True), 1 - .52 * ss(.60, .74, u) * ss(.66, .78, v))
    for n in ('zellij', 'marble', 'girih', 'scale', 'weave', 'rays'): sheet('Tiles', n, scenes.tile(n), 1 - .55 * ss(.35, .95, v))
    land = {l.split()[0]: l.split()[1:] for l in LAND.split('|')}
    sets = {l.split()[0]: l.split()[1:] for l in SET.split('|')}
    p = f'{R}/nations.json'; N = json.load(open(p))
    assert set(sets) == set(land) == {n['id'] for n in N} and all(s in motifs.ALL and len(v) == 4 for v in sets.values() for s in v)
    for n in N: n['shapes'] = sets[n['id']]; n['short'] = SHORT.get(n['id'], n['name']); n['tones'] = tones(n['id']); n['scene'], n['tile'] = land[n['id']]
    json.dump(N, open(p, 'w'), ensure_ascii=False, separators=(',', ':'))
    for n in N: print(n['id'], n['short'], n['tones'], *n['shapes'])
