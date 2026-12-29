# يرسم خامات الأغلفة: الجلد والورق والنقش الذهبي والشمع والبهتان
import random,math
from cards import *
def page(name,w,h,body,defs=''): open(f'b-{name}.html','w').write(f'<meta charset=utf8><style>*{{margin:0}}body{{background:transparent}}</style><svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" style="display:block"><defs>{FX}{defs}</defs>{body}</svg>'); JOBS.append((name,w,h))
JOBS=[]
for t in ('leather','paper'): page(t,W,H,f'<rect width="{W}" height="{H}" filter="url(#{t})"/>')
s=book(); i=s.index('<g fill="none" stroke="url(#gold)" filter="url(#emb)">'); j=s.index('<text')
g=s[i:j].replace(atom((34+W-12)/2,(66+H-12)/2,16,'url(#gold)',1.5),'')
page('gilt',W,H,g)
s=envelope(); i=s.index('<radialGradient id="wax"'); j=s.index('<g transform="translate(181.1') if '<g transform="translate(181.1' in s else s.index('<g transform="translate(181')
page('wax',90,90,f'<g transform="translate({45-W/2} {45-142})">'+s[i:j]+'</g>')
page('worn',W,H,f'<rect width="{W}" height="{H}" fill="#000" filter="url(#worn)"/>')
import json; json.dump(JOBS,open('jobs.json','w'))
