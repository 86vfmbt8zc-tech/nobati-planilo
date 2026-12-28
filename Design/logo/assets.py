"""يكتب كل صور الشعار في المشروع: الأيقونة وطبقاتها، وشعار الباب، وختم البصمة. python3 -B assets.py"""
import os,sys
sys.dont_write_bytecode=True
import numpy as np
from PIL import Image
R=sys.argv[1] if len(sys.argv)>1 else '../../Resources'
import antique as q
def cut(g,al,side,out,pad=40):
    im=Image.fromarray(np.dstack([g,np.clip(al,0,1)[...,None]*255]).astype(np.uint8),'RGBA'); b=im.getchannel('A').point(lambda v:255*(v>40)).getbbox(); s=max(b[2]-b[0],b[3]-b[1])+pad; x,y=(b[0]+b[2])//2,(b[1]+b[3])//2
    a=np.asarray(im.crop((x-s//2,y-s//2,x+s//2,y+s//2)).resize((side,side),Image.LANCZOS)).copy(); a[a[...,3]<4]=0; os.makedirs(os.path.dirname(out),exist_ok=True); Image.fromarray(a).save(out,optimize=True)
cut(*q.ink(),990,R+'/Assets.xcassets/Crest.imageset/crest.png')
import icon
im,g,al=q.make(); a=np.dstack([g,np.clip(al,0,1)[...,None]*255]).astype(np.uint8)
Image.fromarray(a,'RGBA').resize((1024,1024),Image.LANCZOS).save(R+'/AppIcon.icon/Assets/crest.png'); im.resize((1024,1024),Image.LANCZOS).save(R+'/Assets.xcassets/AppIcon.appiconset/icon.png')
cut(g,al,270,R+'/Assets.xcassets/Seal.imageset/seal.png',10)
c=Image.fromarray(q.cloth().astype(np.uint8)).resize((1024,1024),Image.LANCZOS); c.save(R+'/AppIcon.icon/Assets/cloth.png'); c.save(R+'/Assets.xcassets/Cloth.imageset/cloth.jpg',quality=86)
open(R+'/Assets.xcassets/Seal.imageset/Contents.json','w').write('{"images": [{"idiom": "universal", "filename": "seal.png", "scale": "3x"}], "info": {"author": "xcode", "version": 1}}')
