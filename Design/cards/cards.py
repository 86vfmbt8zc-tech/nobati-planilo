import math, base64, random
W,H=361,228
def b64(p,m): return f'data:{m};base64,'+base64.b64encode(open(p,'rb').read()).decode()
SCAN=''
T,S,N,NO='مثال','الجهة','الاسم','00000'
def txt(x,y,s,size,fill,font='Plex',w=500,a='start',extra=''):
    # في الكتابة العربية: البداية من اليمين
    return f'<text x="{x}" y="{y}" font-family="{font}" font-size="{size}" font-weight="{w}" fill="{fill}" direction="rtl" text-anchor="{a}" {extra}>{s}</text>'
def bars(x,y,w,h,fill,seed=4):
    r=random.Random(seed); o='';c=x
    while c<x+w:
        b=r.choice([1,1,1.8,2.6]); 
        if c+b>x+w: break
        o+=f'<rect x="{c:.1f}" y="{y}" width="{b}" height="{h}" fill="{fill}"/>'; c+=b+r.choice([1,1.4,2.2])
    return o
def atom(x,y,r,c,sw=1.6):
    return f'<g transform="translate({x} {y})" fill="none" stroke="{c}" stroke-width="{sw}">'+''.join(f'<ellipse rx="{r}" ry="{r*.38}" transform="rotate({a})"/>' for a in (0,60,120))+f'<circle r="{r*.13}" fill="{c}" stroke="none"/></g>'
def star(cx,cy,R,r,n,rot=0):
    return ' '.join(f'{cx+(R if i%2==0 else r)*math.sin(math.pi*i/n+rot):.2f},{cy-(R if i%2==0 else r)*math.cos(math.pi*i/n+rot):.2f}' for i in range(2*n))
FX='''<filter id="leather" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".55" numOctaves="3" seed="7" result="n"/><feDiffuseLighting in="n" lighting-color="#fff" surfaceScale="1.15" result="l"><feDistantLight azimuth="235" elevation="58"/></feDiffuseLighting></filter>
<filter id="paper" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".9 .7" numOctaves="4" seed="3" result="n"/><feDiffuseLighting in="n" lighting-color="#fff" surfaceScale=".55"><feDistantLight azimuth="225" elevation="62"/></feDiffuseLighting></filter>
<filter id="sh" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="2.2" stdDeviation="3" flood-opacity=".45"/></filter>
<filter id="sh1" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="1" stdDeviation="1.1" flood-opacity=".4"/></filter>
<filter id="emb" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur in="SourceAlpha" stdDeviation=".5" result="b"/><feOffset in="b" dx=".5" dy=".9" result="o"/><feFlood flood-color="#000" flood-opacity=".55"/><feComposite in2="o" operator="in" result="d"/><feMerge><feMergeNode in="d"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="worn" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".22" numOctaves="3" seed="12" result="n"/><feColorMatrix in="n" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -6 4.4" result="m"/><feComposite in="SourceGraphic" in2="m" operator="in"/></filter>
<linearGradient id="gold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f6e2ae"/><stop offset=".45" stop-color="#cfa254"/><stop offset=".62" stop-color="#f3dba0"/><stop offset="1" stop-color="#a97b34"/></linearGradient>'''
def tex(f,o,blend='multiply'): return f'<rect width="{W}" height="{H}" filter="url(#{f})" opacity="{o}" style="mix-blend-mode:{blend}"/>'

def book():   # المجلّد: جلد وذهب
    o=f'<rect width="{W}" height="{H}" fill="#6d1119"/>'+tex('leather',.62)
    o+='<rect x="0" width="22" height="228" x2="0" fill="#000" opacity=".22"/><rect x="21" width="1" height="228" fill="#fff" opacity=".13"/><rect x="22.4" width="1.6" height="228" fill="#000" opacity=".35"/>'
    g='<g fill="none" stroke="url(#gold)" filter="url(#emb)">'
    g+=f'<rect x="34" y="66" width="{W-34-12}" height="{H-66-12}" rx="2" stroke-width="1.8"/><rect x="38.5" y="70.5" width="{W-38.5-16.5}" height="{H-70.5-16.5}" rx="1" stroke-width=".7"/>'
    cx,cy=(34+W-12)/2,(66+H-12)/2
    for sx,sy in ((1,1),(-1,1),(1,-1),(-1,-1)):
        x=cx-sx*(cx-39.5); y=cy-sy*(cy-71.5)
        g+=f'<g transform="translate({x} {y}) scale({sx} {sy})" stroke-width=".9"><path d="M0 34 Q3 27 10 26 Q12 18 19 17 Q19 11 27 10 Q28 3 36 0"/><path d="M0 28 Q4 22 9 21 Q11 13 16 13 Q17 8 22 8 Q23 3 29 0" stroke-width=".6"/><circle cx="7" cy="7" r="2.6"/><path d="M4 17 Q9 15 10 10 Q15 9 17 4" stroke-width=".6"/></g>'
    g+='</g>'
    m='<g filter="url(#emb)">'
    m+=f'<polygon points="{star(cx,cy,54,46,16)}" fill="none" stroke="url(#gold)" stroke-width="1"/>'
    m+=f'<circle cx="{cx}" cy="{cy}" r="43" fill="none" stroke="url(#gold)" stroke-width="1.7"/><circle cx="{cx}" cy="{cy}" r="40.5" fill="none" stroke="url(#gold)" stroke-width=".6"/>'
    for i in range(16):
        a=i*22.5; m+=f'<g transform="rotate({a} {cx} {cy})" fill="none" stroke="url(#gold)" stroke-width=".75"><path d="M{cx} {cy-24} C{cx+7} {cy-30} {cx+5} {cy-36} {cx} {cy-39.5} C{cx-5} {cy-36} {cx-7} {cy-30} {cx} {cy-24}Z"/><circle cx="{cx}" cy="{cy-32}" r="1.1" fill="url(#gold)" stroke="none"/></g>'
    m+=f'<circle cx="{cx}" cy="{cy}" r="23" fill="none" stroke="url(#gold)" stroke-width="1.2"/>'+atom(cx,cy,16,'url(#gold)',1.5)
    for s in (-1,1): m+=f'<path d="M{cx+s*58} {cy} l{s*9} -5 l{s*9} 5 l{-s*9} 5 Z M{cx+s*80} {cy} m-2 0 a2 2 0 1 0 4 0 a2 2 0 1 0 -4 0" fill="none" stroke="url(#gold)" stroke-width="1"/>'
    m+='</g>'
    return o+g+m+txt(W-16,42,T,26,'url(#gold)','Kufi',400,'start','filter="url(#emb)"')+txt(34,39,'2025',13,'url(#gold)','Plex',600,'end','filter="url(#emb)"')

def folder():   # الملف: ورق مقوّى ولسان عليه الاسم
    tab='M0 14 Q0 5 9 5 H0Z'
    o=f'<rect width="{W}" height="{H}" fill="#0b0b0c"/>'
    # أوراق تطل من خلف
    o+=f'<g filter="url(#sh1)"><rect x="14" y="26" width="320" height="200" fill="#d8d4ca" transform="rotate(-.7 180 120)"/><rect x="9" y="33" width="338" height="200" fill="#f3f0e8" transform="rotate(.5 180 120)"/></g>'
    o+=''.join(f'<rect x="20" y="{37+i*4}" width="{92-i*17}" height="1.3" fill="#8b867b"/>' for i in range(3))
    f=f'M0 58 Q0 50 8 50 H118 C132 50 132 8 148 8 H{W-10} Q{W} 8 {W} 18 V{H} H0Z'
    o+=f'<g filter="url(#sh)"><path d="{f}" fill="#d9641a"/></g><clipPath id="fc"><path d="{f}"/></clipPath><g clip-path="url(#fc)" style="isolation:isolate"><rect width="{W}" height="{H}" fill="#e07a2c"/>'+tex('paper',.6)+f'<path d="{f}" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="1.4"/><rect y="196" width="{W}" height="1" fill="#000" opacity=".12"/><rect y="197" width="{W}" height="1" fill="#fff" opacity=".14"/></g>'
    # بطاقة ملصقة مكتوبة بالآلة
    o+=f'<g filter="url(#sh1)"><rect x="{W-18-196}" y="78" width="196" height="92" rx="2" fill="#f6f1e4"/></g>'
    for i,(a,b) in enumerate((('الاسم',N),('الرقم',None),('القسم','القسم'))):
        y=101+i*27; o+=txt(W-28,y,a,10.5,'#8a6a4e')+(txt(W-66,y,b,13,'#241a12','Plex',600) if b else f'<text x="{W-66}" y="{y}" font-family="Plex" font-size="13" font-weight="600" fill="#241a12" text-anchor="end" style="direction:ltr">SP-000</text>')+f'<rect x="{W-18-186}" y="{y+6.5}" width="176" height=".8" fill="#c9b9a2"/>'
    # ختم مائل
    o+='<g transform="translate(74 128) rotate(-13)" filter="url(#worn)"><rect x="-46" y="-23" width="92" height="46" rx="5" fill="none" stroke="#5c1206" stroke-width="3"/><rect x="-41" y="-18" width="82" height="36" rx="2" fill="none" stroke="#5c1206" stroke-width="1"/>'+txt(0,9,'سرّي',24,'#5c1206','Plex',700,'middle')+'</g>'
    o+=txt(W-18,215,'فُتح يوم 1 يناير 2026',12,'#3c1604')
    return o+txt(W-17,40,T,25,'#25100a','Kufi',400)+atom(166,30,10.5,'#25100a',1.3)

def badge():   # الشارة
    o=f'<rect width="{W}" height="{H}" fill="#f1efe9"/><rect width="{W}" height="62" fill="#111214"/><rect y="62" width="{W}" height="5" fill="#ff7a14"/>'
    o+='<rect x="151" y="13" width="59" height="13" rx="6.5" fill="#000"/><rect x="150.5" y="12.5" width="60" height="14" rx="7" fill="none" stroke="#55585c" stroke-width="1"/>'
    # خطوط أمنية خفيفة
    for i in range(22):
        o+=f'<path d="M0 {74+i*7.4} '+' '.join(f'Q{x+15} {74+i*7.4+(6 if (x//30)%2 else -6)} {x+30} {74+i*7.4}' for x in range(0,360,30))+'" fill="none" stroke="#ff7a14" stroke-opacity=".13" stroke-width=".8"/>'
    o+=f'<rect x="18" y="84" width="84" height="104" rx="6" fill="#ff7a14"/><rect x="18" y="84" width="84" height="104" rx="6" fill="none" stroke="#111214" stroke-width="1.5"/>'+atom(60,136,33,'#111214',3.4)
    o+=txt(W-18,101,'حامل الشارة',10.5,'#77736a')+txt(W-18,123,N,18,'#111214','Plex',700)
    o+=txt(W-18,148,'القسم',10.5,'#77736a')+txt(W-18,166,'القسم',14,'#111214','Plex',600)
    o+=txt(W-150,148,'الرقم',10.5,'#77736a')+txt(W-150,166,'00000',14,'#111214','Plex',600,'start')
    o+=bars(W-18-222,181,222,26,'#111214',9)+txt(60,205,'باحث مشارك',11.5,'#111214','Plex',600,'middle')
    return o+txt(W-17,43,T,24,'#fff','Kufi',400)+f'<circle cx="30" cy="32" r="13" fill="#ff7a14"/>'+atom(30,32,9.4,'#111214',1.3)

def envelope():   # الظرف
    o=f'<rect width="{W}" height="{H}" fill="#1d2b3a"/>'+tex('paper',.55)
    o+=f'<path d="M0 {H} L{W*.42} 118 Q{W/2} 98 {W*.58} 118 L{W} {H}Z" fill="#243548"/><path d="M0 {H} L{W*.42} 118 M{W} {H} L{W*.58} 118" stroke="#000" stroke-opacity=".35" stroke-width="1"/>'
    fl=f'M0 0 H{W} V60 L{W*.56} 140 Q{W/2} 156 {W*.44} 140 L0 60Z'
    o+=f'<g filter="url(#sh)"><path d="{fl}" fill="#2b4058"/></g><clipPath id="ec"><path d="{fl}"/></clipPath><g clip-path="url(#ec)" style="isolation:isolate"><rect width="{W}" height="{H}" fill="#35506d"/>'+tex('paper',.6)+f'<path d="M0 54 L{W*.44} 134 Q{W/2} 150 {W*.56} 134 L{W} 54" fill="none" stroke="#e9c987" stroke-width="1" stroke-opacity=".75"/></g>'
    # شمع أحمر
    r=random.Random(5); pts=[]
    for i in range(26):
        a=i/26*2*math.pi; q=33+r.uniform(-2.6,3.6); pts.append((W/2+q*math.cos(a),142+q*math.sin(a)))
    d='M'+' '.join(f'{(pts[i-1][0]+pts[i][0])/2:.1f} {(pts[i-1][1]+pts[i][1])/2:.1f} Q{pts[i][0]:.1f} {pts[i][1]:.1f}' for i in range(26))+f' {(pts[-1][0]+pts[0][0])/2:.1f} {(pts[-1][1]+pts[0][1])/2:.1f}Z'
    o+=f'<radialGradient id="wax" cx=".36" cy=".3"><stop offset="0" stop-color="#e2343a"/><stop offset=".55" stop-color="#b2141d"/><stop offset="1" stop-color="#6f080f"/></radialGradient><g filter="url(#sh)"><path d="{d}" fill="url(#wax)"/></g><circle cx="{W/2}" cy="142" r="23.5" fill="#9d101a"/><path d="M{W/2-23.5} 142 a23.5 23.5 0 0 1 47 0" fill="none" stroke="#5a050b" stroke-width="1.6"/><path d="M{W/2-23.5} 142 a23.5 23.5 0 0 0 47 0" fill="none" stroke="#f0696b" stroke-width="1.2" stroke-opacity=".8"/>'+atom(W/2+.6,143,15,'#5a050b',2)+atom(W/2,142.2,15,'#e5585c',1.6)
    o+=txt(W-18,212,N,13,'#f3e6cb','Plex',600)+txt(18,212,'1 يناير 2026',12,'#f3e6cb','Plex',500,'end','opacity=".8"')
    return o+txt(W-17,41,T,25,'#f3dba0','Kufi',400)+txt(18,38,S,11.5,'#f3e6cb','Plex',500,'end','opacity=".85"')

def lab():   # المختبر
    o=f'<rect width="{W}" height="{H}" fill="#16181a"/>'+tex('paper',.55)
    stripes=''.join(f'<polygon points="{x},0 {x+17},0 {x-3},20 {x-20},20" fill="#ff8a1c"/>' for x in range(0,420,34))
    o+=f'<clipPath id="st"><rect y="0" width="{W}" height="20"/></clipPath><g transform="translate(0 208)"><g clip-path="url(#st)"><rect width="{W}" height="20" fill="#0c0d0e"/>{stripes}</g></g><rect y="206" width="{W}" height="2" fill="#ff8a1c"/>'
    # قرص كبير يخرج من الحافة
    o+=f'<g filter="url(#worn)"><circle cx="86" cy="134" r="56" fill="none" stroke="#ff8a1c" stroke-width="8"/>'+atom(86,134,43,'#ff8a1c',5)+'</g>'
    o+=txt(W-18,84,'القطاع',11,'#9aa0a5')+f'<text x="{W-16}" y="141" font-family="Plex" font-weight="700" font-size="60" fill="#f4f2ec" text-anchor="end" style="direction:ltr" filter="url(#worn)">00000</text>'
    o+=txt(W-18,168,'القسم، ',14,'#f4f2ec','Plex',600)+txt(W-18,190,N,12.5,'#9aa0a5')
    return o+f'<rect y="58" width="{W}" height="1" fill="#fff" opacity=".14"/>'+txt(W-17,41,T,25,'#ff8a1c','Kufi',400)+txt(18,38,S,11.5,'#c9cdd0','Plex',500,'end')

def self():   # من الوثيقة نفسها
    o=f'<rect width="{W}" height="{H}" fill="#ff7a14"/><radialGradient id="sg" cx=".8" cy=".1" r="1.1"><stop offset="0" stop-color="#ffa14d"/><stop offset="1" stop-color="#ff7a14" stop-opacity="0"/></radialGradient><rect width="{W}" height="{H}" fill="url(#sg)"/>'
    o+=f'<g transform="translate(16 74) rotate(-5 100 100)"><g filter="url(#sh)"><rect width="196" height="277" fill="#fff"/></g><image href="{SCAN}" x="-4" y="-2" width="204" height="289" preserveAspectRatio="xMidYMin slice"/></g>'
    o+=txt(W-17,98,S.split('،')[0],14,'#1a0d04','Plex',700)+txt(W-17,118,'القسم',12.5,'#1a0d04')+txt(W-17,186,N,12.5,'#1a0d04','Plex',600)+txt(W-17,206,'1 يناير 2026',12.5,'#1a0d04')
    return o+txt(W-17,42,T,27,'#140a03','Kufi',400)+atom(33,33,13,'#140a03',1.7)
