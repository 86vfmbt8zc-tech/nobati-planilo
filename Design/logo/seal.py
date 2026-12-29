import cairocffi as cairo, numpy as np, sys
from math import pi, cos, sin
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from crest import *
F='/home/claude/khazna/Resources/Fonts/KhaznaKufi.ttf'
def pil(p):
    a=np.frombuffer(p.s.get_data(),np.uint8).reshape(p.n,p.n,4)[...,[2,1,0,3]].astype(np.float32); al=a[...,3:]/255; a[...,:3]=np.where(al>0,a[...,:3]/np.maximum(al,1e-4),0); return Image.fromarray(np.clip(a,0,255).astype(np.uint8),'RGBA')
def word(t,h,track=0):
    f=ImageFont.truetype(F,h,layout_engine=ImageFont.Layout.RAQM); b=f.getbbox(t,direction='rtl'); im=Image.new('L',(b[2]-b[0]+20,b[3]-b[1]+20),0); ImageDraw.Draw(im).text((10-b[0],10-b[1]),t,font=f,fill=255,direction='rtl'); return im
def gold(mask,dark=False):
    w,h=mask.size; g=np.zeros((h,w,3),np.float32); t=np.linspace(0,1,h)[:,None]
    for i in range(3): g[...,i]=np.interp(t,[0,.5,1],[[255,250,232],[250,226,160],[214,168,84]][0][i:i+1]+[[250,226,160][i]]+[[214,168,84][i]])
    return Image.merge('RGBA',[*Image.fromarray(g.astype(np.uint8),'RGB').split(),mask])
def glow(N,mid,edge,y=.45):
    yy,xx=np.mgrid[0:N,0:N]/N; d=np.clip(np.hypot(xx-.5,yy-y)/.72,0,1)[...,None]; d=d*d*(3-2*d); return Image.fromarray((np.array(mid)*(1-d)+np.array(edge)*d).astype(np.uint8),'RGB').convert('RGBA')
def shadow(im,r,a=.5,dy=.012):
    N=im.width; s=Image.new('L',(N,N),0); s.paste(im.split()[3].point(lambda v:int(v*a)),(0,int(N*dy))); s=s.filter(ImageFilter.GaussianBlur(r)); o=Image.new('RGBA',(N,N),(0,0,0,0)); o.putalpha(s); return o
def put(bg,im,r=16,a=.55): bg.alpha_composite(shadow(im,r,a)); bg.alpha_composite(im); return bg
N=1024
def royal():
    bg=glow(N,(38,60,158),(9,14,56)); p=Pen(N); rays(p,a=.10); bg.alpha_composite(pil(p))
    p=Pen(N); c=p.c; c.translate(0,-.085); c.scale(.85,.85); eagle(p); put(bg,pil(p))
    p=Pen(N); c=p.c; c.save(); c.translate(0,.66); c.scale(1,1.30); c.translate(0,-.66); ribbon(p,'',y=.66,w=.60); c.restore(); put(bg,pil(p),10,.5); t=gold(word('خزنة',300)); k=.150*N/2/t.height; t=t.resize((int(t.width*k*1.0),int(t.height*k)),Image.LANCZOS); bg.alpha_composite(t,((N-t.width)//2,int(N*(.5+(.66+.066*1.30)/2)-t.height/2))); return bg
def noir():
    bg=glow(N,(34,34,40),(0,0,0)); p=Pen(N); rays(p,a=.05); bg.alpha_composite(pil(p)); p=Pen(N); c=p.c; c.translate(0,.045); c.scale(.88,.88); eagle(p); return put(bg,pil(p))
def ring(text,R,h,N=N,flip=False,span=None,at=-pi/2):
    """كلمات على قوس. flip: القوس السفلي، فتُقرأ الكلمات من الأسفل"""
    w=word(text,200); s=np.asarray(w).astype(np.float32)/255; H,W=s.shape; k=h/H; arc=W*k/R; yy,xx=np.mgrid[0:N,0:N].astype(np.float32); x=(xx-N/2)/(N/2); y=(yy-N/2)/(N/2); r=np.hypot(x,y); a=np.arctan2(y,x)-at; a=(a+pi)%(2*pi)-pi
    u=(a/arc+.5) if not flip else (.5-a/arc); v=((R+h/2-r)/h) if not flip else ((r-(R-h/2))/h); import cv2
    return Image.fromarray((cv2.remap(s,(u*W).astype(np.float32),(v*H).astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT,borderValue=0)*255).astype(np.uint8),'L'),arc
def disc():
    bg=glow(N,(20,86,66),(4,34,28)); p=Pen(N); rays(p,a=.06); bg.alpha_composite(pil(p)); p=Pen(N); c=p.c
    for r,w,st in ((.900,.030,PALE),(.665,.014,GOLD)): c.new_sub_path(); c.arc(0,0,r+w/2,0,A); c.new_sub_path(); c.arc_negative(0,0,r-w/2,A,0); g=cairo.LinearGradient(-r,-r,r,r); [g.add_color_stop_rgb(t,*q) for t,q in st]; c.set_source(g); c.fill()
    for i in range(96): t=i*A/96; c.new_sub_path(); c.arc(.862*cos(t),.862*sin(t),.0065,0,A); c.set_source_rgb(.95,.82,.5); c.fill()
    c.new_sub_path(); c.arc(0,0,.656,0,A); g=cairo.RadialGradient(0,-.1,0,0,0,.68); g.add_color_stop_rgb(0,.17,.27,.68); g.add_color_stop_rgb(1,.035,.06,.27); c.set_source(g); c.fill(); put(bg,pil(p),14,.5)
    for t,fl,at in (('أمين الظاهري',False,-pi/2),('خزنة الوثائق',True,pi/2)): m,_=ring(t,.768,.172,flip=fl,at=at); bg.alpha_composite(gold(m))
    p=Pen(N); c=p.c
    for t in (0,pi): x,y=.765*cos(t),.765*sin(t); [(c.line_to if i else c.move_to)(x+(.05 if i%2==0 else .038)*cos(i*pi/8),y+(.05 if i%2==0 else .038)*sin(i*pi/8)) for i in range(16)]; c.close_path(); p.paint(PALE,x,y-.05,x,y+.05,.004)
    c.save(); c.translate(0,.035); c.scale(.665,.665); eagle(p); c.restore(); return put(bg,pil(p),12,.55)
def annulus(p,r,w,stops=PALE,line=.004):
    c=p.c; c.new_sub_path(); c.arc(0,0,r+w/2,0,A); c.new_sub_path(); c.arc_negative(0,0,r-w/2,A,0); g=cairo.LinearGradient(-r*.7,-r*.7,r*.7,r*.7); [g.add_color_stop_rgb(t,*q) for t,q in stops]; c.set_source(g); c.fill_preserve(); c.set_source_rgb(*LINE); c.set_line_width(line); c.stroke()
def rope(p,r,w,n):
    """حبل مجدول حول الختم"""
    c=p.c; annulus(p,r,w,[(0,(.62,.42,.17)),(1,(.42,.27,.09))],.005)
    for i in range(n):
        t=i*A/n; c.save(); c.rotate(t); c.translate(r,0); c.rotate(.95); L=w*.74; q=r*A/n*.46; c.move_to(-L,-q*.2); c.curve_to(-L*.5,-q*1.2,L*.7,-q*1.1,L,q*.2); c.curve_to(L*.5,q*1.2,-L*.7,q*1.1,-L,-q*.2); c.close_path(); p.paint(PALE,-L,-q,L,q,.0032); c.restore()
def scallop(p,r,d,n,stops=PALE):
    """حافة مموّجة كختم الشمع والأوراق الرسمية"""
    c=p.c; [(c.line_to if i else c.move_to)((r+d*cos(n*i*A/1440))*cos(i*A/1440),(r+d*cos(n*i*A/1440))*sin(i*A/1440)) for i in range(1440)]; c.close_path(); p.paint(stops,-r*.7,-r*.7,r*.7,r*.7,.006)
def field(p,r0,r1,tone,a,petals=36,lines=10,w=.0022):
    """خطوط متداخلة رفيعة بين دائرتين"""
    c=p.c
    for k in range(lines):
        for m in (1,-1): [(c.line_to if i else c.move_to)((lerp(r0,r1,.5+.5*cos(petals*i*A/1600+m*k*A/lines)))*cos(i*A/1600),(lerp(r0,r1,.5+.5*cos(petals*i*A/1600+m*k*A/lines)))*sin(i*A/1600)) for i in range(1601)]; c.set_source_rgba(*tone,a); c.set_line_width(w); c.stroke()
def star(p,x,y,r,k=8,q=.765,o=-pi/2,stops=PALE): c=p.c; [(c.line_to if i else c.move_to)(x+(r if i%2==0 else r*q)*cos(o+i*pi/k),y+(r if i%2==0 else r*q)*sin(o+i*pi/k)) for i in range(2*k)]; c.close_path(); p.paint(stops,x-r,y-r,x+r,y+r,.0045)
def disc_solid(p,r,a,b): c=p.c; c.new_sub_path(); c.arc(0,0,r,0,A); g=cairo.RadialGradient(0,-r*.15,0,0,0,r*1.02); g.add_color_stop_rgb(0,*a); g.add_color_stop_rgb(1,*b); c.set_source(g); c.fill()
DY=-.045       # الختم أعلى قليلًا، والشريط تحته
def plate():
    """الختم وحده: الحافة والحبل والحزام والقرص والغصنان"""
    o=Image.new('RGBA',(N,N),(0,0,0,0)); p=Pen(N); c=p.c; c.translate(0,DY)
    scallop(p,.900,.010,80); disc_solid(p,.868,(.05,.31,.23),(.012,.13,.10)); field(p,.640,.860,(.93,.82,.52),.17,36,8); rope(p,.858,.034,112); annulus(p,.826,.007,GOLD,.003)
    for i in range(84): t=i*A/84; c.new_sub_path(); c.arc(.800*cos(t),.800*sin(t),.0062,0,A); c.set_source_rgb(.97,.85,.55); c.fill()
    annulus(p,.632,.022,PALE,.0045); disc_solid(p,.621,(.17,.27,.68),(.035,.06,.27)); field(p,.30,.612,(.93,.82,.52),.13,24,8,.0024)
    c.save(); c.new_sub_path(); c.arc(0,0,.618,0,A); c.clip(); rays(p,0,0,.1,90,.10); c.restore()
    for a in (-.10,.22,.54,pi+.10,pi-.22,pi-.54): star(p,.718*cos(a),.718*sin(a),.036 if abs(sin(a))>.15 and abs(sin(a))<.3 else .026)
    c.save(); c.scale(1,1); branch(p,1,.530,.30,2.10,11,.115); branch(p,-1,.530,.30,2.10,11,.115); c.restore()
    o.alpha_composite(pil(p)); m,_=ring('أمين الظاهري',.716,.150); t=gold(m); q=Image.new('RGBA',(N,N),(0,0,0,0)); q.paste(t,(0,int(DY*N/2)),t); o.alpha_composite(shadow(q,4,.8,.003)); o.alpha_composite(q); return o
def bird():
    p=Pen(N); c=p.c; c.translate(0,DY+.020); c.scale(.665,.665); eagle(p); return pil(p)
def scroll(text='خزنة'):
    o=Image.new('RGBA',(N,N),(0,0,0,0)); y=.735; p=Pen(N); c=p.c; c.save(); c.translate(0,y); c.scale(1,1.52); c.translate(0,-y); ribbon(p,'',y=y,w=.66,face=((.14,.23,.62),(.04,.08,.33))); c.restore()
    for x in (-.40,.40): star(p,x,y+.103,.036)
    o.alpha_composite(pil(p)); t=gold(word(text,400)); k=.195*N/2/t.height; t=t.resize((int(t.width*k),int(t.height*k)),Image.LANCZOS); yy=int(N*(.5+(y+.110)/2)-t.height/2); q=Image.new('RGBA',(N,N),(0,0,0,0)); q.paste(t,((N-t.width)//2,yy),t); o.alpha_composite(shadow(q,3,.9,.003)); o.alpha_composite(q); return o
def state(bg=None):
    bg=bg or glow(N,(24,46,140),(7,11,48)); p=Pen(N); rays(p,0,DY,.2,120,.055); bg.alpha_composite(pil(p)); put(bg,plate(),22,.6); put(bg,bird(),12,.6); return put(bg,scroll(),12,.6)
if __name__=='__main__':
    L=[state(),state(glow(N,(20,86,66),(4,34,28))),state(glow(N,(34,34,40),(0,0,0)))]
    for n,i in zip('abc',L): i.convert('RGB').save(f'state_{n}.png')
    im=L[0].convert('RGB'); W=900; S=Image.new('RGB',(W+100,W+330),(236,237,243))
    def rnd(im,w): im=im.convert('RGB').resize((w*2,w*2),Image.LANCZOS); m=Image.new('L',(w*2,w*2),0); ImageDraw.Draw(m).rounded_rectangle((0,0,w*2-1,w*2-1),radius=int(w*2*.225),fill=255); return im.resize((w,w),Image.LANCZOS),m.resize((w,w),Image.LANCZOS)
    a,m=rnd(im,W); S.paste(a,(50,50),m)
    for i,x in enumerate(L): a,m=rnd(x,180); S.paste(a,(130+i*280,W+100),m)
    S.save('Khazna-logo.jpg',quality=94)
