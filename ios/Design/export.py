"""يجمع كل الصور في مكانها من المشروع"""
import sys, os, json, glob, shutil, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
from post import post, shade
import suit
O = '/home/claude/suit/out/'; IOS = '/home/claude/nobati-planilo/ios/'
ART = IOS + 'App/Art/'; CAT = IOS + 'Shared/Cloth.xcassets/'
CL = list(suit.CLOTHS)
os.makedirs(ART, exist_ok=True)

def webp(im, name, q=90): im.save(ART + name + '.webp', quality=q, method=6, alpha_quality=100)
def asset(group, name, im):
    d = f'{CAT}{group}/{name}.imageset'; os.makedirs(d, exist_ok=True)
    im.save(f'{d}/{name}.png', optimize=True)
    json.dump({'images': [{'idiom': 'universal', 'filename': f'{name}.png'}], 'info': {'author': 'xcode', 'version': 1}}, open(d + '/Contents.json', 'w'))
def group(name):
    os.makedirs(CAT + name, exist_ok=True)
    json.dump({'info': {'author': 'xcode', 'version': 1}, 'properties': {'provides-namespace': True}}, open(f'{CAT}{name}/Contents.json', 'w'))

def big():
    suit.shirt(O + 'shirt-3.png', 3.36); webp(Image.open(O + 'shirt-3.png').convert('RGB'), 'shirt', 92)
    for c in CL: suit.jacket(O + f'j3-{c}.png', 3.36, c); webp(Image.open(O + f'j3-{c}.png'), 'jacket-' + c, 90)
    for n in ('lining', 'velvet'): webp(Image.open(O + n + '.png').convert('RGB'), n, 90)
    for n in ('sash', 'pocket'): webp(Image.open(O + n + '.png'), n, 92)
    for c in CL: webp(Image.open(O + f'mini-{c}.png'), 'mini-' + c, 92)
    webp(Image.open(O + 'hanger.png'), 'hanger', 92)

def tie():
    webp(post(O + 'tie3/t-1.000.png'), 'tied', 93); webp(post(O + 'tie3/t-0.000.png'), 'untied', 93)
    boxes = []
    for i, p in enumerate(sorted(glob.glob(O + 'frames/f-*.png'), key=lambda p: float(p.rsplit('-', 1)[1][:-4]))):
        im = post(p); a = np.asarray(im)[..., 3] > 2; ys, xs = np.where(a.any(1))[0], np.where(a.any(0))[0]
        x0, x1, y0, y1 = xs[0], xs[-1] + 1, ys[0], ys[-1] + 1; k = im.width / 400
        webp(im.crop((x0, y0, x1, y1)), f'knot-{i:02d}', 86); boxes.append([round(v / k, 3) for v in (x0, y0, x1 - x0, y1 - y0)])
    json.dump(boxes, open(ART + 'tie.json', 'w')); print('knots', len(boxes))

def rose():
    st = sorted(glob.glob(O + 'rose/red-*.png'), key=lambda p: float(p.rsplit('-', 1)[1][:-4]))
    for c in ('red', 'white'):
        for i, p in enumerate(sorted(glob.glob(O + f'rose/{c}-*.png'), key=lambda p: float(p.rsplit('-', 1)[1][:-4]))): webp(shade(Image.open(p), .8), f'rose-{c}-{i}', 92)
    for i, p in enumerate(sorted(glob.glob(O + 'rose/big-*.png'), key=lambda p: float(p.rsplit('-', 1)[1][:-4]))): webp(shade(Image.open(p), .8), f'bloom-{i}', 92)
    group('Rose')
    for i in range(5):
        im = shade(Image.open(st[i * 2]), .0)
        # في الجزيرة الوردة وحدها كبيرة، والورقتان تحتها
        b = im.crop((round(im.width * .06), round(im.height * .06), round(im.width * .94), round(im.height * .94))); asset('Rose', str(i), b.resize((162, 162), Image.LANCZOS))

def small():
    for g in ('Stud', 'Mini', 'Tiny', 'Widget'): group(g)
    bow = Image.open(O + 'bow.png').convert('RGBA')
    from curve import curve
    bow = curve(bow, .10, 1.4, 1.5)
    suit.shirt(O + 'shirt-w.png', 3.12, .70)
    for c in CL:
        asset('Stud', c, Image.open(O + f'stud-{c}.png').resize((168, 168), Image.LANCZOS))
        m = Image.open(O + f'mini-{c}.png'); asset('Mini', c, m.resize((372, 625), Image.LANCZOS)); asset('Tiny', c, m.resize((210, 353), Image.LANCZOS))
        s = Image.open(O + f'j3-{c}.png').resize((round(393 * 3.12), round(852 * 3.12)), Image.LANCZOS); b = Image.open(O + 'shirt-w.png').convert('RGBA').resize(s.size); b.alpha_composite(s)
        # القميص بعرضه، وطيتا الصدر وصوف السترة مضمومان في الحافتين
        y0 = round(226 * 3.12); n = np.asarray(b).astype(float); u = np.abs(np.linspace(-85, 85, 510)); d = np.where(u < 59, u / 59 * 114, 114 + (u - 59) / 26 * 81); X = np.clip((np.sign(np.linspace(-1, 1, 510)) * d + 196.5) * 3.12, 0, b.width - 1)
        Yv = y0 + np.linspace(0, 1, 510) * 330 * 3.12; yi = Yv.astype(int); f = X - X.astype(int); xi = X.astype(int); row = n[yi]; b = Image.fromarray((row[:, xi] * (1 - f)[None, :, None] + row[:, np.minimum(xi + 1, b.width - 1)] * f[None, :, None]).round().astype('uint8'), 'RGBA')
        t = bow.resize((round(400 * .40 * 3), round(160 * .40 * 3)), Image.LANCZOS); sh = Image.new('RGBA', t.size, (10, 12, 18, 0)); from PIL import ImageFilter
        sh.putalpha(t.getchannel('A').point(lambda v: int(v * .55))); pad = Image.new('RGBA', b.size); pad.alpha_composite(sh, ((510 - t.width) // 2, 2)); b.alpha_composite(pad.filter(ImageFilter.GaussianBlur(9)))
        l = Image.new('RGBA', b.size); l.paste(t, ((510 - t.width) // 2, -14)); b.alpha_composite(l); asset('Widget', c, b.convert('RGB'))
    h = Image.open(O + 'hanger.png'); asset('Mini', 'hanger', h.resize((372, 625), Image.LANCZOS)); asset('Tiny', 'hanger', h.resize((210, 353), Image.LANCZOS))
    for c in ('red', 'white'):
        ps = sorted(glob.glob(O + f'rose/{c}-*.png'), key=lambda p: float(p.rsplit('-', 1)[1][:-4]))
        if ps:
            im = shade(Image.open(ps[-1 if c == 'red' else -2]), .8); k = im.width / 76; asset('Mini', c, im.crop((round(12 * k), round(7 * k), round(64 * k), round(59 * k))).resize((84, 84), Image.LANCZOS))

if __name__ == '__main__':
    json.dump({'info': {'author': 'xcode', 'version': 1}}, open((os.makedirs(CAT, exist_ok=True) or CAT) + 'Contents.json', 'w'))
    for f in sys.argv[1:] or ['big', 'tie', 'rose', 'small']: globals()[f](); print(f)
