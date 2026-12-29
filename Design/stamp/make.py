"""ختم الوثائق المسطّح: حلقتان رفيعتان، بينهما اسم الوزارة، وفي الوسط شعارها محفورًا: حافة وخطوط. كله خطوط بلا تعبئة، كختم الصفحة التونسية"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, binary_erosion, binary_dilation, zoom
n=1024; yy,xx=np.mgrid[0:n,0:n].astype(float); cx=cy=n/2-.5; r=np.hypot(xx-cx,yy-cy)/(n/2)
line=lambda d,w:np.clip(1-(np.abs(d)*n/2-w/2),0,1)
rings=np.maximum.reduce([line(r-.975,5.5),line(r-.945,2.2),line(r-.705,5.0),line(r-.675,2.2)])
th=np.arctan2(yy-cy,xx-cx); ticks=(np.abs(((th/(2*np.pi)*120)%1)-.5)*2*np.pi*r*n/2/120<1.3)*(r>.612)*(r<.648)*1.0      # حافة مسنّنة رفيعة داخل الحلقة
rings=np.maximum(rings,ticks*.8)
text=np.asarray(Image.open('t.png').convert('L'),float)/255
# الشعار: وسط الدرع، جناحان وقلم وكتاب
e=Image.open('/home/claude/kzset/ministry.png'); A=np.asarray(e,float)/255
al0=A[...,3]>.5; rows=al0[330:560,440:1096].sum(1); top=330+int(np.argmax(rows<150))+6      # تحت التاج: حيث يضيق الرسم إلى رأس القلم
box=(400,top,1136,965); a=A[box[1]:box[3],box[0]:box[2]]; al=a[...,3]; lum=a[...,:3]@np.array([.3,.59,.11])
k=1.02*n*.60/a.shape[1]; al=zoom(al,k,order=1); lum=zoom(lum,k,order=1); sil=al>.5
from scipy.ndimage import label
lb,cnt=label(sil); sil=lb==(1+np.argmax([(lb==i+1).sum() for i in range(cnt)]))     # الجناحان والقلم والكتاب وحدها، بلا أوراق الغار
rim=binary_dilation(sil,iterations=2)&~binary_erosion(sil,iterations=3)
dark=binary_dilation((lum<.30)&binary_erosion(sil,iterations=5),iterations=1)                       # خطوط الرسم الداخلية: الريش وصفحات الكتاب
h,w=sil.shape; Y,X=np.mgrid[0:h,0:w].astype(float); way=.5; over=Y*np.cos(way)-X*np.sin(way); along=X*np.cos(way)+Y*np.sin(way)
cut=(np.abs(((over+6*np.sin(along/30))/23)%1-.5)*23<1.3)&binary_erosion(sil,iterations=5)
em=np.zeros((n,n)); oy=int(cy-h/2-4); ox=int(cx-w/2)
em[oy:oy+h,ox:ox+w]=np.maximum.reduce([rim*1.0,dark*.9,cut*.8])*(np.hypot(X+ox-cx,Y+oy-cy)<n/2*.600)
m=np.clip(np.maximum.reduce([rings*.9,text*.92,G(em,.6)]),0,1)
out=np.dstack([np.ones((n,n,3)),m]); im=Image.fromarray((out*255).astype(np.uint8),'RGBA').resize((560,560),Image.LANCZOS); im.save('stamp.png',optimize=True)
# معاينة على ورقة بيضاء بثلاثة ميول، بنفس حساب التطبيق
def ink(t):
    t=(t%1)*4; a=np.array([.05,.46,.38]); b=.75*np.array([.80,.60,.16])+.25*np.array([.80,.60,.16])*.8; c=.12*np.array([.80,.24,.40])+.88*np.array([.62,.10,.14])*.92; d=np.array([.24,.36,.66]); k=t%1; k=(k*k*(3-2*k))[...,None]
    return np.where((t<1)[...,None],a+(b-a)*k,np.where((t<2)[...,None],b+(c-b)*k,np.where((t<3)[...,None],c+(d-c)*k,d+(a-d)*k)))
M=np.asarray(im,float)[...,3]/255; s=560; v,u=np.mgrid[0:s,0:s]/s; c0=(u-.5)*.43; c1=(v-.5)*.43; tiles=[]
for lean in (.06,.30,.62):
    hue=ink(c0*.9+c1*.5+lean*1.5); g=.46+.54*(.5+.5*np.cos(2*np.pi*(lean*1.55-.30)))**2; kk=(M*g)[...,None]
    tiles.append(np.ones((s,s,3))*.97*(1-kk)+hue*.88*kk)
big=np.hstack(tiles); small=np.hstack([zoom(t,(.34,.34,1),order=1) for t in tiles]); pad=np.ones((small.shape[0]+40,big.shape[1],3))*.97; pad[20:20+small.shape[0],:small.shape[1]]=small
Image.fromarray((np.clip(np.vstack([big,pad]),0,1)*255).astype(np.uint8)).save('preview.png')
