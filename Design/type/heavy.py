"""خطّا خزنة: يُثخّن الخط الحر ويُقصّ على الحروف العربية ويُسمّى باسم آخر كما تطلب رخصته.
python3 -I heavy.py SRC.ttf OUT.ttf "Family" RADIUS_EM ASCENT_EM DESCENT_EM"""
import sys
import pathops
from fontTools import subset
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

src, out, family, radius, up, down = sys.argv[1:4] + [float(x) for x in sys.argv[4:7]]
keep = [0x20, 0xA0, 0x60C, 0x61B, 0x61F, 0x640, 0x200C, 0x200D] + list(range(0x621, 0x653)) + list(range(0x660, 0x66E)) + [0x670, 0x671]
f = TTFont(src)
o = subset.Options(); o.layout_features = ['*']; o.hinting = False; o.name_IDs = ['*']; o.notdef_outline = True
s = subset.Subsetter(o); s.populate(unicodes=keep); s.subset(f)

em = f['head'].unitsPerEm; wide = 2 * radius * em
gs = f.getGlyphSet(); glyf = f['glyf']; new = {}
for g in f.getGlyphOrder():
    p = pathops.Path(); gs[g].draw(p.getPen(glyphSet=gs))
    if not list(p.segments): continue
    p.simplify(fix_winding=True, keep_starting_points=False)
    edge = pathops.Path(p); edge.stroke(wide, pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN, 4)
    edge.convertConicsToQuads(1.0)
    r = pathops.op(p, edge, pathops.PathOp.UNION, fix_winding=True); r.convertConicsToQuads(1.0)
    pen = TTGlyphPen(None); r.draw(pen); new[g] = pen.glyph()
for g, x in new.items():
    glyf[g] = x; x.recalcBounds(glyf); a, _ = f['hmtx'][g]; f['hmtx'][g] = (a, x.xMin)
for t in ('fpgm', 'prep', 'cvt ', 'gasp', 'DSIG'):
    if t in f: del f[t]

h, w = f['hhea'], f['OS/2']
h.ascent = w.sTypoAscender = w.usWinAscent = round(up * em); h.descent = w.sTypoDescender = -round(down * em); w.usWinDescent = round(down * em)
h.lineGap = w.sTypoLineGap = 0; w.usWeightClass = 700
ps = family.replace(' ', '') + '-Bold'; n = f['name']
for i, v in ((1, family), (2, 'Bold'), (3, ps), (4, family + ' Bold'), (6, ps)): n.setName(v, i, 3, 1, 0x409); n.setName(v, i, 1, 0, 0)
for i in (16, 17, 21, 22, 25): n.removeNames(nameID=i)
f.save(out); print(ps, len(f.getGlyphOrder()), 'glyphs')
