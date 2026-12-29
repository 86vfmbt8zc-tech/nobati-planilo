"""خريطة ختم الوثائق: ارتفاع القطعة، ومنه اتجاه سطحها. أحمر وأخضر: الاتجاه، أزرق: الذهب البارز من الأرضية، والشفافية: حدها المسنن"""
import numpy as np, sys
from PIL import Image
from scipy.ndimage import gaussian_filter as G
n=1024; yy,xx=np.mgrid[0:n,0:n]/(n/2)-1+1/n; r=np.hypot(xx,yy); th=np.arctan2(yy,xx)
S=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
edge=.968+.020*np.cos(th*56); alpha=np.clip((edge-r)*n/2/1.5,0,1)
t=np.asarray(Image.open('h.png').convert('L'),float)/255
e=Image.open('em.png').convert('RGBA'); k=int(n*.735); e=e.resize((k,k),Image.LANCZOS); a=np.asarray(e,float)/255; R_,G_,B_=a[...,0],a[...,1],a[...,2]
gold=S(.02,.16,R_-G_*.80); q=np.hypot(*np.meshgrid(np.linspace(-1,1,k),np.linspace(-1,1,k))); gold*=q<.835; lum=np.clip((R_*.5+G_*.4+B_*.1),0,1)
em=np.zeros((n,n)); lm=np.zeros((n,n)); o=(n-k)//2; em[o:o+k,o:o+k]=gold; lm[o:o+k,o:o+k]=lum*gold
rim=S(.905,.925,r)*(1-S(.955,.985,r)); bead=np.clip(1-np.hypot((r-.660)/.020,((th*66/(2*np.pi))%1-.5)*2*np.pi*.660/66/.020),0,1)**.5; line=np.clip(1-abs(r-.692)/.008,0,1); line2=np.clip(1-abs(r-.892)/.006,0,1)
h=1.00*G(rim,3)+.62*G(t,1.7)+.62*G(bead,1.2)+.40*G(line,1.5)+.30*G(line2,1.2)+.50*G(em,3.2)+.42*G(lm,1.2)+.18*(1-S(0,.64,r))
gy,gx=np.gradient(h); z=.026; N=np.dstack([-gx,-gy,np.full_like(h,z)]); N/=np.linalg.norm(N,axis=2,keepdims=True)
relief=np.clip(np.maximum.reduce([rim,t,bead*1.4,line,line2,em]),0,1)
out=np.dstack([N[...,0]*.5+.5,N[...,1]*.5+.5,G(relief,.8),alpha]); im=Image.fromarray((np.clip(out,0,1)*255+.5).astype(np.uint8),'RGBA')
c=np.asarray(im.convert('RGBA').resize((512,512),Image.LANCZOS)).copy(); Image.fromarray(c).save('coin.png'); Image.fromarray(c[...,:3]).save('coin-rgb.png'); Image.fromarray(c[...,3]).save('coin-a.png')
