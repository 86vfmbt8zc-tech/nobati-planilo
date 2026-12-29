"""الأرض من صورتين: اليابسة من سنتينل ٢، والبحر من ناسا. يخرج مربعات ويب جاهزة"""
import json,math,os,sys,collections,shutil
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from shapely.geometry import shape, box as sbox
from shapely.strtree import STRtree
from shapely import make_valid
from concurrent.futures import ProcessPoolExecutor
from plan import tiles

HERE=os.path.dirname(os.path.abspath(__file__)); OUT=HERE+'/out4'; OLD=os.environ.get('OLD')
W=20037508.342789244
_geo=None
def geo():
    """المضلعات بإحداثيات من صفر إلى واحد على خريطة الإنترنت المعروفة"""
    global _geo
    if _geo: return _geo
    G=[]
    for f in ('ne_10m_land','ne_10m_minor_islands'):
        for ft in json.load(open(f'{HERE}/ne/{f}.geojson'))['features']:
            g=ft['geometry']
            P=g['coordinates'] if g['type']=='MultiPolygon' else [g['coordinates']]
            for p in P:
                rings=[]
                for r in p:
                    a=np.asarray(r,dtype=float)[:,:2]; la=np.clip(a[:,1],-85.05,85.05)*math.pi/180
                    rings.append(np.stack([(a[:,0]+180)/360,(1-np.arcsinh(np.tan(la))/math.pi)/2],1))
                G.append((rings,rings[0].min(0),rings[0].max(0)))
    _geo=G; return G
def land(x0,y0,x1,y1,w,h):
    """١ يابسة، ٠ ماء. x0.. من صفر إلى واحد"""
    im=Image.new('L',(w,h),0); d=ImageDraw.Draw(im); sx,sy=w/(x1-x0),h/(y1-y0)
    for rings,lo,hi in geo():
        if hi[0]<x0 or lo[0]>x1 or hi[1]<y0 or lo[1]>y1: continue
        for i,r in enumerate(rings):
            p=(r-[x0,y0])*[sx,sy]
            if i and (np.ptp(p[:,0])<1.5 or np.ptp(p[:,1])<1.5): continue
            d.polygon([tuple(q) for q in p],fill=0 if i else 255,outline=0 if i else 255)
    return np.asarray(im,dtype=np.float32)/255

def mosaic(src,z,x0,y0,nx,ny):
    """مربعات متجاورة، وما ينقص يؤخذ من الأب"""
    A=np.zeros((ny*256,nx*256,3),np.uint8); n=2**z
    for i in range(nx):
        for j in range(ny):
            x,y=(x0+i)%n,y0+j
            if y<0 or y>=n: continue
            im=None
            for up in range(0,z+1):
                p=f'{HERE}/{src}/{z-up}-{x>>up}-{y>>up}.jpg'
                if os.path.exists(p):
                    im=Image.open(p).convert('RGB')
                    if up:
                        s=256/2**up; ox,oy=(x&((1<<up)-1))*s,(y&((1<<up)-1))*s
                        im=im.resize((256,256),Image.BICUBIC,box=(ox,oy,ox+s,oy+s))
                    break
            if im is not None: A[j*256:j*256+256,i*256:i*256+256]=np.asarray(im)
    return A

def wide(z,y): return 40075*math.cos(math.atan(math.sinh(math.pi*(1-2*y/2**z))))/2**z/256
def raw(z,x0,y0,nx,ny):
    if z<=8: return mosaic('gibs',z,x0,y0,nx,ny).astype(np.float32)/255
    k=2**(z-8); i,j=x0//k-1,y0//k-1; I,J=math.ceil((x0+nx)/k)+1,math.ceil((y0+ny)/k)+1
    M=Image.fromarray(mosaic('gibs',8,i,j,I-i,J-j))
    return np.asarray(M.resize((nx*256,ny*256),Image.BICUBIC,box=((x0/k-i)*256,(y0/k-j)*256,((x0+nx)/k-i)*256,((y0+ny)/k-j)*256))).astype(np.float32)/255
def sea(z,x0,y0,nx,ny):
    """البحر من ناسا. فوق التكبير ٨ نكبّره بنعومة"""
    if z<=8: return tone_sea(mosaic('gibs',z,x0,y0,nx,ny).astype(np.float32)/255,wide(z,y0+ny/2))
    k=2**(z-8); a,b=x0/k,y0/k; c,d=(x0+nx)/k,(y0+ny)/k
    i,j=math.floor(a)-1,math.floor(b)-1; I,J=math.ceil(c)+1,math.ceil(d)+1
    M=Image.fromarray((tone_sea(mosaic('gibs',8,i,j,I-i,J-j).astype(np.float32)/255,wide(8,(j+J)/2))*255+.5).astype(np.uint8))
    return np.asarray(M.resize((nx*256,ny*256),Image.BICUBIC,box=((a-i)*256,(b-j)*256,(c-i)*256,(d-j)*256))).astype(np.float32)/255

G3=np.array([.30,.59,.11],np.float32)
def tone_land(e):
    l=e@G3
    # الغابات داكنة جدًا والصحراء فاتحة جدًا: نقرّب بينهما
    y=np.power(np.clip(l,1e-4,1),0.70); y=y/(1+0.16*np.clip(y-.45,0,1))*.985
    c=e*(y/np.maximum(l,1e-3))[...,None]
    r,g=c[...,0],c[...,1]
    t=np.clip((g-r)*7,0,1)[...,None]                 # أخضر مزرقّ: نعيده إلى خضرة الأرض
    c=c*(1-t)+c*np.array([1.13,.975,.86],np.float32)*t
    l=c@G3
    warm=np.clip((r-g)*5,0,1)                         # رمل وتراب: أهدأ
    k=1.02-.24*warm-.30*np.clip((l-.62)/.38,0,1)
    return np.clip(l[...,None]+(c-l[...,None])*k[...,None],0,1)
def tone_sea(g,km):
    # تضاريس القاع تبقى خفيفة، فهذا بحر كما يُرى من فوق
    f=nd.gaussian_filter(g,(14/km,14/km,0),mode='nearest') if km>.2 else g
    g=f+(g-f)*.27
    l=g@G3
    c=l[...,None]+(g-l[...,None])*.80
    c=c*np.array([.72,.86,.88],np.float32)
    return np.clip(c+np.array([.004,.014,.026],np.float32),0,1)

def sand(z,X,Y,NX,NY):
    """لون الرمل من ناسا، ومتوسط سنتينل حوله، وأين نبدّله. يُحسب عند التكبير ٩ ثم يكبر، فلا يظهر حد بين درجتين"""
    n=2**z
    if math.degrees(math.atan(math.sinh(math.pi*(1-2*(Y+NY)/n))))>36.5: return None,None
    if z>9:
        q=2**(z-9); i,j=math.floor(X/q)-1,math.floor(Y/q)-1; I,J=math.ceil((X+NX)/q)+1,math.ceil((Y+NY)/q)+1
        f,k=sand(9,i,j,I-i,J-j)
        if k is None: return None,None
        A=np.concatenate([f,k[...,None]],-1); B=((X/q-i)*256,(Y/q-j)*256,((X+NX)/q-i)*256,((Y+NY)/q-j)*256)
        U=np.stack([np.asarray(Image.fromarray(A[...,c]).resize((NX*256,NY*256),Image.BICUBIC,box=B)) for c in range(5)],-1)
        return U[...,:4],np.clip(U[...,4],0,1)
    e=mosaic('eox',z,X,Y,NX,NY).astype(np.float32)/255; G=raw(z,X,Y,NX,NY); km=wide(z,Y+NY/2)
    L=(land(X/n,Y/n,(X+NX)/n,(Y+NY)/n,NX*256,NY*256)>.5).astype(np.float32)
    # نقاط الساحل في صورة ناسا مخلوطة بماء البحر: نأخذ لون ما وراءها من اليابسة
    dry=(nd.distance_transform_edt(L>.5)*km>max(1.1,km*1.4)).astype(np.float32)
    def soft(a,w,s):
        v=nd.gaussian_filter(w,s,mode='nearest'); return nd.gaussian_filter(a*w[...,None],(s,s,0),mode='nearest')/np.maximum(v,1e-4)[...,None],v
    g2=G@G3; G=np.clip((g2[...,None]+(G-g2[...,None])*.9)*1.06,0,1)
    s1=max(.8,.45/km); near,v1=soft(G,dry,s1); far,v2=soft(G,dry,max(2.,6/km)); t=np.clip((v1-.04)/.2,0,1)[...,None]
    C=G*0+near*t+far*(1-t)
    T=tone_land(e); l=T@G3; M=soft(l[...,None],L*np.clip((l-.30)/.12,0,1)+1e-3,max(1.3,.9/km))[0]
    B,_=soft(e,L+1e-4,max(1.2,3.5/km))
    k=np.clip(((B@G3)-.56)/.24,0,1)*np.clip((B[...,0]-B[...,2])*4,0,1)*np.clip(v2/.02,0,1)
    la=np.degrees(np.arctan(np.sinh(np.pi*(1-2*(Y+(np.arange(NY*256)+.5)/256)/n))))
    k=k*np.clip((36.3-la)/1.6,0,1)[:,None]
    return np.concatenate([C,M],-1).astype(np.float32),k.astype(np.float32)

def region(z,x0,y0,nx,ny):
    n=2**z; pad=1 if z>=5 else 0
    X,Y,NX,NY=x0-pad,y0-pad,nx+2*pad,ny+2*pad
    e=mosaic('eox',z,X,Y,NX,NY).astype(np.float32)/255
    s=sea(z,X,Y,NX,NY)
    km=wide(z,y0+ny/2)        # كيلومتر في كل نقطة
    q=2 if z<=6 else 1
    L=land(X/n,Y/n,(X+NX)/n,(Y+NY)/n,NX*256*q,NY*256*q)
    r,g,b=e[...,0],e[...,1],e[...,2]
    if z<=6:
        L=L.reshape(NY*256,2,NX*256,2).mean((1,3))
    else:
        d=nd.distance_transform_edt(L>.5)*km-nd.distance_transform_edt(L<=.5)*km     # موجب: داخل اليابسة
        w=np.clip((b-np.maximum(r*1.10,g*.98))*16+.1,0,1)                              # يشبه الماء
        w=nd.gaussian_filter(w,.7)
        wet=np.clip((w-.32)/.36,0,1)
        if km>.05: wet=np.maximum(np.minimum(wet,nd.median_filter(wet,3)),0)
        reach=max(3.2,km*2.5)
        inside=np.clip((d-reach)/reach+.5,0,1); outside=np.clip((-d-reach)/reach+.5,0,1)
        # جزيرة صغيرة لا تعرفها الخطوط: لونها يدل عليها
        isle=np.clip((r-b*.98)*14,0,1)*np.clip((e.max(-1)-.16)*10,0,1); isle=nd.gaussian_filter(nd.grey_opening(isle,3),.6)
        near=1-wet
        L=inside+(1-inside)*(outside*np.clip(isle*1.3,0,1)+(1-outside)*near)
        L=nd.gaussian_filter(L,.45)
    # ماء ضحل أو عكر قرب الساحل: لونه الحقيقي فوق لون البحر
    navy=np.array([.045,.085,.18],np.float32)
    extra=np.clip(e-navy*1.12,0,1)*np.array([.9,1.25,.9],np.float32)
    if z>6:
        f=np.clip(1-(-d)/18,0,1)[...,None]*np.clip((g-r)*12,0,1)[...,None]
        extra=nd.gaussian_filter(extra*f,(1,1,0))
    else: extra=extra*0
    S=np.clip(s+extra*.95,0,1)
    T=tone_land(e)
    # الصحراء محترقة الضوء في الصورة الأولى: لونها من صورة ناسا، وتفاصيلها تبقى
    f,k=sand(z,X,Y,NX,NY)
    if k is not None:
        l=T@G3; q=l/np.maximum(f[...,3],.05)
        k=(k*np.clip((q-.50)/.22,0,1)*np.clip((l-.38)/.14,0,1))[...,None]                       # ظل أو ماء: يبقى بلونه
        c=T/np.maximum(l,1e-3)[...,None]; c=1+(c/np.maximum(nd.gaussian_filter(c,(6,6,0),mode='nearest'),.05)-1)*.6
        T=T*(1-k)+np.clip(f[...,:3]*np.power(np.clip(q,.4,1.8),1.2)[...,None]*c,0,1)*k
    o=T*L[...,None]+S*(1-L[...,None])
    o=o[pad*256:(pad+ny)*256,pad*256:(pad+nx)*256]
    return (np.clip(o,0,1)*255+.5).astype(np.uint8)

def job(a):
    z,x0,y0,nx,ny,want=a
    # شمال تونس لم يتغير فيه شيء: ننسخ ما خبزناه من قبل
    if OLD and math.degrees(math.atan(math.sinh(math.pi*(1-2*(y0+ny+1)/2**z))))>36.5 and all(os.path.exists(f'{OLD}/{z}-{x}-{y}.webp') for x,y in want):
        for x,y in want: shutil.copy(f'{OLD}/{z}-{x}-{y}.webp',f'{OUT}/{z}-{x}-{y}.webp')
        return 0
    o=region(z,x0,y0,nx,ny); t=0
    for (x,y) in want:
        im=Image.fromarray(o[(y-y0)*256:(y-y0)*256+256,(x-x0)*256:(x-x0)*256+256])
        p=f'{OUT}/{z}-{x}-{y}.webp'; im.save(p,'WEBP',quality=80 if z>=5 else 84,method=6); t+=os.path.getsize(p)
    return t
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True)
    M=collections.defaultdict(list); only=[int(v) for v in sys.argv[1:]]
    for z,x,y in sorted(tiles()):
        if only and z not in only: continue
        k=4 if z>=5 else 2**z if z<4 else 8
        M[(z,x//k*k,y//k*k,k)].append((x,y))
    J=[(z,x,y,min(k,2**z),min(k,2**z),w) for (z,x,y,k),w in M.items()]
    print(len(J),'regions'); geo()
    with ProcessPoolExecutor(2) as ex: s=sum(ex.map(job,J))
    print('MB',round(s/1e6,2),len(os.listdir(OUT)))
