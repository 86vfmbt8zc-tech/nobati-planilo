"""صور تذكرة القطار: الجبال في أربعة أوقات، والسكة من فوق، والقطار نفسه. تخرج إلى مجلد صور التطبيق"""
import random,math,json,os,subprocess,sys,base64
HERE=os.path.dirname(os.path.abspath(__file__)); W=361
P={
'dawn':dict(sky=['#1c2550','#4c4a85','#c77f94','#f6b98d','#ffe0b0'],far=['#f0a59a','#a9799c'],dark=['#8a6596','#96709a'],crack='#7c5b90',mid=['#574a7c','#6d5a86'],near=['#26345a','#1b2746'],stone=['#c9a08f','#8f7384','#4b4566'],deck='#d9b19b',edge='#6a5570',tree=['#101a35','#14203f','#0e1730'],mist=['#f3c3a8','#e9b6a6'],wire='#2a2b4d',stars=34,top='#131a3a'),
'day':dict(sky=['#2a6cc0','#4f94db','#8fc1ec','#c8e2f5','#eaf4fb'],far=['#efe3d3','#c9bdb4'],dark=['#a79fa8','#b0aab4'],crack='#8f8790',mid=['#7fa0a0','#6f9488'],near=['#4a7a5a','#37624a'],stone=['#e2d6c4','#b6a998','#857a70'],deck='#efe6d8',edge='#8d8172',tree=['#1f4a36','#265540','#1a3f2f'],mist=['#ffffff','#e6f0f4'],wire='#46505e',stars=0,top='#0f3f80'),
'dusk':dict(sky=['#2b2350','#6b3b74','#c9596c','#f08a5c','#ffcb87'],far=['#ff9f78','#b7607a'],dark=['#7a4674','#8a4f7b'],crack='#6c3b69',mid=['#553763','#6a4170'],near=['#2f2447','#231b38'],stone=['#c98d78','#85596a','#46344f'],deck='#dca183',edge='#6b4a5e',tree=['#1a1530','#211a3a','#150f28'],mist=['#ffb48a','#f09a80'],wire='#2c2140',stars=16,top='#1b1438'),
'night':dict(sky=['#040717','#0b1330','#16214a','#22305f','#2f3f73'],far=['#6f7fb0','#46548a'],dark=['#36427a','#3c4980'],crack='#2c376a',mid=['#1c264e','#222e5a'],near=['#0f1733','#0b1128'],stone=['#5d6795','#3c466f','#1f2748'],deck='#7c86b4',edge='#2b3358',tree=['#060a1a','#090e22','#050817'],mist=['#4a5a92','#33427a'],wire='#0d1330',stars=80,top='#02040f'),
}
poly=lambda p:' '.join(f'{x:.1f},{y:.1f}' for x,y in p)
def ridge(x0,x1,base,amp,n,rough,seed):
    r=random.Random(seed); pts=[(x0,base-amp*.35),(x1,base-amp*.5)]
    for _ in range(n):
        q=[]
        for a,b in zip(pts,pts[1:]): q+=[a,((a[0]+b[0])/2,(a[1]+b[1])/2+(r.random()-.56)*amp)]
        pts=q+[pts[-1]]; amp*=rough
    return pts
grad=lambda i,c,st=None:f'<linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1">'+''.join(f'<stop offset="{(st or [k/(len(c)-1) for k in range(len(c))])[k]}" stop-color="{v}"/>' for k,v in enumerate(c))+'</linearGradient>'
def scene(name,wide=False):
    c=P[name]; H=228 if wide else 352; deck=200 if wide else 286; s=[]; S=s.append
    S('<defs>'+grad('sky',c['sky'],[0,.34,.62,.84,1])+grad('far',c['far'])+grad('farS',c['dark'])+grad('mid',c['mid'])+grad('near',c['near'])+grad('stone',c['stone'])+f'<linearGradient id="mist" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c["mist"][0]}" stop-opacity="0"/><stop offset="1" stop-color="{c["mist"][1]}" stop-opacity=".55"/></linearGradient><linearGradient id="top" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c["top"]}" stop-opacity=".62"/><stop offset="1" stop-color="{c["top"]}" stop-opacity="0"/></linearGradient><filter id="b6"><feGaussianBlur stdDeviation="6"/></filter></defs>')
    S(f'<rect width="{W}" height="{deck+20}" fill="url(#sky)"/><rect y="{deck+19}" width="{W}" height="{H-deck}" fill="{c["sky"][-1]}"/>')
    r=random.Random(5)
    for _ in range(c['stars']): S(f'<circle cx="{r.random()*W:.1f}" cy="{r.random()*(70 if wide else 130):.1f}" r="{.4+r.random()*.75:.2f}" fill="#fff" opacity="{.25+r.random()*.65:.2f}"/>')
    if name=='night': S(f'<g transform="translate(70,{34 if wide else 92})"><circle r="26" fill="#dfe7ff" opacity=".10"/><circle r="12" fill="#f3f1df"/><circle cx="-4" cy="-3" r="2.4" fill="#d6d2bb"/><circle cx="4" cy="4" r="1.7" fill="#d9d5be"/><circle cx="3" cy="-5" r="1.2" fill="#dad6c0"/></g>')
    if name=='day':
        for x,y,k in ((54,64,1),(128,44,.6),(196,84,.75)) if not wide else ((40,60,.7),(150,70,.5)): S(f'<g transform="translate({x},{y}) scale({k})" fill="#fff"><ellipse rx="40" ry="8" opacity=".85"/><ellipse cx="-10" cy="-8" rx="18" ry="10" opacity=".9"/><ellipse cx="12" cy="-6" rx="15" ry="8" opacity=".9"/></g>')
    if name=='dusk': S(f'<circle cx="150" cy="{150 if wide else 214}" r="60" fill="#ffd9a0" opacity=".35" filter="url(#b6)"/>')
    if wide: S(f'<g transform="matrix(1 0 0 .6 0 {176-.6*262:.1f})">')
    def wall(pts,seed,base=268):
        q=random.Random(seed); A=[]
        for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
            n=max(2,int(abs(x1-x0)/4+abs(y1-y0)/9))
            for i in range(n): u=i/n; A.append((x0+(x1-x0)*u+q.uniform(-1.4,1.4),y0+(y1-y0)*u+q.uniform(-2.6,2.6)))
        A.append(pts[-1]); S(f'<polygon points="{poly(A+[(pts[-1][0],base),(pts[0][0],base)])}" fill="url(#far)"/>')
        for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
            if y1>y0+5:
                w=x1-x0; m=[(x0,y0),(x0+w*.3+q.uniform(1,4),y0+(base-y0)*.22),(x0-q.uniform(0,3),y0+(base-y0)*.42),(x0+w*.45+q.uniform(2,6),y0+(base-y0)*.68),(x0+q.uniform(0,5),base)]
                S(f'<polygon points="{poly(m+[(x1+7,base),(x1,y1)])}" fill="url(#farS)" opacity=".92"/>')
        for _ in range(int((pts[-1][0]-pts[0][0])/11)):
            x=q.uniform(pts[0][0]+6,pts[-1][0]-6); t=next((y0+(y1-y0)*(x-x0)/max(.1,x1-x0) for (x0,y0),(x1,y1) in zip(pts,pts[1:]) if x0<=x<=x1),200); h=q.uniform(12,34); y0=t+q.uniform(8,30)
            S(f'<path d="M{x:.1f},{y0:.1f} l{q.uniform(-1.5,1.5):.1f},{h*.5:.1f} l{q.uniform(-2.5,2.5):.1f},{h*.5:.1f}" stroke="{c["crack"]}" stroke-width="{q.uniform(.7,1.6):.1f}" fill="none" opacity=".5"/>')
    wall([(-8,214),(14,196),(22,170),(34,164),(40,140),(52,133),(58,120),(66,128),(72,150),(84,156),(90,176),(104,182),(118,206),(140,214)],2)
    wall([(118,216),(132,200),(140,172),(147,168),(151,150),(158,147),(163,158),(168,186),(176,190),(181,166),(188,160),(194,172),(199,196),(214,208)],8)
    wall([(196,214),(214,196),(224,160),(236,150),(243,122),(254,112),(262,96),(272,92),(280,104),(287,132),(299,138),(306,162),(320,170),(334,192),(369,206)],5)
    S(f'<polygon points="{poly(ridge(-6,W+6,226,46,6,.52,9)+[(W+6,300),(-6,300)])}" fill="url(#mid)"/><rect y="196" width="{W}" height="80" fill="url(#mist)"/>')
    if wide: S('</g>')
    S(f'<polygon points="{poly([(x,(y-262)*(.7 if wide else 1)+deck-24) for x,y in ridge(-6,W+6,262,30,6,.5,31)]+[(W+6,H),(-6,H)])}" fill="url(#near)"/>')
    y=deck; S(f'<path d="M-4,{y} H{W+4} V{y+66} H-4 Z '+' '.join(f'M{x},{y+66} V{y+34} a22,22 0 0 1 44,0 V{y+66} Z' for x in range(-30,380,56))+f'" fill="url(#stone)" fill-rule="evenodd"/><rect x="-4" y="{y-5}" width="{W+8}" height="7" fill="{c["deck"]}"/><rect x="-4" y="{y+2}" width="{W+8}" height="2" fill="{c["edge"]}"/>')
    S(f'<path d="M-4,{y-66} H{W+4} M-4,{y-60} H{W+4}" stroke="{c["wire"]}" stroke-width=".8"/>')
    for x in (30,150,270): S(f'<path d="M{x},{y-5} V{y-72} M{x},{y-68} h16 M{x+10},{y-68} v8" stroke="{c["wire"]}" stroke-width="1.8" fill="none"/>')
    if not wide:
        q=random.Random(3)
        for x in [q.uniform(-10,110) for _ in range(20)]+[q.uniform(262,370) for _ in range(18)]:
            h=q.uniform(24,52); b=360; k=q.choice(c['tree'])
            S(f'<path d="M{x:.1f},{b-h:.1f} l{h*.17:.1f},{h*.34:.1f} h-{h*.06:.1f} l{h*.16:.1f},{h*.34:.1f} h-{h*.06:.1f} l{h*.15:.1f},{h*.4:.1f} h-{h*.72:.1f} l{h*.15:.1f},-{h*.4:.1f} h-{h*.06:.1f} l{h*.16:.1f},-{h*.34:.1f} h-{h*.06:.1f} Z" fill="{k}"/>')
    S(f'<rect width="{W}" height="{76 if wide else 96}" fill="url(#top)"/>')
    return ''.join(s),W,H
def train(name):
    """من الجنب. اللوحة تبدأ قبل رأسه بمئة وعشرين، وفيها ضوء مصباحه"""
    lit=name!='day'; s=[]; S=s.append; D={'dawn':0,'day':0,'dusk':.10,'night':.34}[name]
    S('<defs>'+grad('body',['#ffffff','#e9e6ea','#c9c6d2','#8d8a9e'],[0,.42,.62,1])+grad('red',['#d92b34','#8c1522'])+'<linearGradient id="beam" x1="1" y1="0" x2="0" y2="0"><stop offset="0" stop-color="#fff6d8" stop-opacity=".85"/><stop offset="1" stop-color="#fff6d8" stop-opacity="0"/></linearGradient><radialGradient id="glow"><stop offset="0" stop-color="#fffbe9"/><stop offset=".3" stop-color="#ffedb0" stop-opacity=".8"/><stop offset="1" stop-color="#ffedb0" stop-opacity="0"/></radialGradient></defs><g transform="translate(120,64)">')
    if lit: S('<path d="M4,-16 L-120,-34 V10 L4,-6 Z" fill="url(#beam)" opacity=".55"/>')
    for x in (52,150,214,312):
        S(f'<rect x="{x}" y="-5" width="40" height="6" rx="2" fill="#23233c"/>')
        for d in (8,30): S(f'<circle cx="{x+d}" cy="0" r="4.6" fill="#1a1a2e"/><circle cx="{x+d}" cy="0" r="2" fill="#6d6c86"/>')
    B='M0,-8 C5,-18 30,-35 84,-43 C96,-45 106,-45 118,-45 L404,-45 L404,-3 L14,-3 C4,-3 -1,-4 0,-8 Z'
    S(f'<path d="{B}" fill="url(#body)"/><path d="M0,-8 C5,-17 24,-26 60,-24 C90,-22 110,-15 140,-15 L404,-15 L404,-3 L14,-3 C4,-3 -1,-4 0,-8 Z" fill="url(#red)"/>')
    if D: S(f'<path d="{B}" fill="#0a1030" opacity="{D}"/>')
    S('<path d="M42,-31 C52,-36 66,-40 82,-42 C88,-40 90,-34 86,-30 C70,-28 54,-28 42,-31 Z" fill="#171a33"/><path d="M50,-33 C60,-37 70,-39.500 80,-40.500" stroke="#8fa2d8" stroke-width="1.4" fill="none" opacity=".8"/><path d="M112,-37 H404 V-22 H116 C108,-22 106,-37 112,-37 Z" fill="#191c36"/>')
    for i,x in enumerate(range(120,404,17)):
        if x==171: continue
        S(f'<rect x="{x}" y="-34.500" width="12" height="10" rx="2" fill="{(["#ffd98c","#ffe7b3","#ffcf77","#f7c879"] if lit else ["#5d7ea8","#6b8db8","#54749c","#7496c0"])[i%4]}" opacity="{([.95,.75,.9,.55] if lit else [.8,.7,.75,.6])[i%4]}"/>')
    for x in (166,328): S(f'<path d="M{x},-45 V-3" stroke="#3b3a55" stroke-width="2.4"/>')
    S('<path d="M196,-45 l8,-13 h12 M204,-58 l-7,6" stroke="#2a2b4d" stroke-width="1.6" fill="none"/>'+f'<path d="M84,-43 C96,-45 106,-45 118,-45 L404,-45" stroke="#fff" stroke-width="1.3" opacity="{.9-D*1.6:.2f}"/>')
    S('<circle cx="9" cy="-12" r="13" fill="url(#glow)"/>' if lit else ''); S(f'<circle cx="9" cy="-12" r="2.6" fill="{"#fff" if lit else "#dfe3ea"}"/></g>')
    return ''.join(s),524,72
def track(x,y0,y1):
    s=[]; S=s.append; q=random.Random(7); S(f'<rect x="{x-27}" y="{y0}" width="54" height="{y1-y0}" fill="#8d8478"/>')
    for _ in range(int((y1-y0)*5.2)):
        a,b=x+q.uniform(-27,27),q.uniform(y0,y1); g=q.randint(95,190); S(f'<circle cx="{a:.1f}" cy="{b:.1f}" r="{q.uniform(.7,1.9):.1f}" fill="rgb({g},{g-6},{g-18})"/>')
    y=y0+4
    while y<y1: S(f'<rect x="{x-19}" y="{y+1.2}" width="38" height="6.500" rx="1" fill="#000" opacity=".3"/><rect x="{x-19}" y="{y}" width="38" height="6" rx="1" fill="#cfc9be"/><rect x="{x-19}" y="{y}" width="38" height="1.500" rx=".7" fill="#ebe7de"/>'); y+=12.5
    for d in (-11,11): S(f'<rect x="{x+d-2.2}" y="{y0}" width="5.400" height="{y1-y0}" fill="#000" opacity=".28"/><rect x="{x+d-2}" y="{y0}" width="4" height="{y1-y0}" fill="#6c4a35"/><rect x="{x+d-1.1}" y="{y0}" width="2.200" height="{y1-y0}" fill="#f1f3f7"/>')
    return ''.join(s)
def stop(x,y,h,roof,ridge_): return f'<g><rect x="{x+4}" y="{y+4}" width="34" height="{h}" fill="#000" opacity=".3"/><rect x="{x}" y="{y}" width="34" height="{h}" fill="url(#pv)"/><rect x="{x+4.5}" y="{y}" width="4" height="{h}" fill="#f7c600"/><rect x="{x+14}" y="{y+8}" width="20" height="{h-18}" rx="2" fill="{roof}"/><path d="M{x+24},{y+8} V{y+h-10}" stroke="{ridge_}" stroke-width="1.500"/></g>'
PV='<pattern id="pv" width="9" height="9" patternUnits="userSpaceOnUse"><rect width="9" height="9" fill="#b9b6ae"/><path d="M0,0H9M0,0V9" stroke="#a19d94" stroke-width=".8"/></pattern>'
def fields(wide):
    b=base64.b64encode(open(HERE+'/ground.jpg','rb').read()).decode()
    if wide:       # السكة أفقية: نرسمها عمودية ثم نديرها، والبداية على اليمين
        return f'<defs>{PV}<linearGradient id="dk" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#0d1a12" stop-opacity=".78"/><stop offset=".42" stop-color="#0d1a12" stop-opacity=".18"/><stop offset=".7" stop-color="#0d1a12" stop-opacity=".1"/><stop offset="1" stop-color="#0d1a12" stop-opacity=".72"/></linearGradient></defs><image href="data:image/jpeg;base64,{b}" y="-90" width="361" height="400" preserveAspectRatio="none"/><rect width="361" height="228" fill="url(#dk)"/><g transform="translate(361,0) rotate(90)">{track(122,0,361)}{stop(152,16,92,"#8c4a3a","#6f372a")}{stop(152,253,92,"#a39a86","#7f7763")}</g>',W,228
    return f'<defs>{PV}<linearGradient id="dk" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#0d1a12" stop-opacity="0"/><stop offset=".5" stop-color="#0d1a12" stop-opacity=".45"/><stop offset="1" stop-color="#0d1a12" stop-opacity=".78"/></linearGradient><linearGradient id="tp" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#0d1a12" stop-opacity=".5"/><stop offset="1" stop-color="#0d1a12" stop-opacity="0"/></linearGradient></defs><image href="data:image/jpeg;base64,{b}" width="361" height="400" preserveAspectRatio="none"/><rect width="361" height="400" fill="url(#dk)"/>{track(74,0,400)}{stop(104,46,84,"#8c4a3a","#6f372a")}{stop(104,300,100,"#a39a86","#7f7763")}<rect width="361" height="60" fill="url(#tp)"/>',W,400
def above():
    """القطار من فوق، رأسه إلى الأسفل، وطوله ٤٢٠"""
    l=420; B=f'M-15,{-l} H15 V-26 C15,-8 7,4 0,6 C-7,4 -15,-8 -15,-26 Z'
    return f'''<defs><linearGradient id="roof" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#a9adbc"/><stop offset=".3" stop-color="#f7f8fb"/><stop offset=".7" stop-color="#eef0f5"/><stop offset="1" stop-color="#9da1b1"/></linearGradient><filter id="s"><feGaussianBlur stdDeviation="2"/></filter></defs><g transform="translate(22,{l})"><path d="{B}" transform="translate(4,4)" fill="#000" opacity=".42" filter="url(#s)"/><path d="{B}" fill="url(#roof)"/>
<path d="M-15,{-l} H-10.500 V-24 C-10.500,-9 -5,2 0,6 C-7,4 -15,-8 -15,-26 Z M15,{-l} H10.500 V-24 C10.500,-9 5,2 0,6 C7,4 15,-8 15,-26 Z" fill="#c4232e"/><path d="M-9,-22 C-8,-15 -5,-10 0,-9 C5,-10 8,-15 9,-22 C5,-25 -5,-25 -9,-22 Z" fill="#161a30"/><path d="M-6,-20 C-3,-22 3,-22 6,-20" stroke="#8fa2d8" stroke-width="1.200" fill="none"/>'''+''.join(f'<rect x="-7" y="{-v}" width="14" height="22" rx="2.500" fill="#b9bcc8"/><path d="M-5,{-v+5} h10 M-5,{-v+9} h10 M-5,{-v+13} h10 M-5,{-v+17} h10" stroke="#868a9c" stroke-width="1"/>' for v in range(66,l,44))+''.join(f'<path d="M-15,{-v} H15" stroke="#2c2f45" stroke-width="3"/>' for v in (142,274,406))+'</g>',44,l+14
if __name__=='__main__':
    J={}
    for n in P: J[n]=(*scene(n),'jpg'); J['wide-'+n]=(*scene(n,True),'jpg'); J['train-'+n]=(*train(n),'png')
    J['track']=(*fields(False),'jpg'); J['wide-track']=(*fields(True),'jpg'); J['above']=(*above(),'png')
    os.makedirs(HERE+'/svg',exist_ok=True)
    for k,(b,w,h,t) in J.items(): open(f'{HERE}/svg/{k}.html','w').write(f'<!doctype html><style>*{{margin:0}}body{{background:transparent}}svg{{display:block}}</style><svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{b}</svg>')
    json.dump({k:[w,h,t] for k,(b,w,h,t) in J.items()},open(HERE+'/svg/list.json','w'))
