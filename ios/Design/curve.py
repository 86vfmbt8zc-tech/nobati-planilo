import numpy as np
from PIL import Image
def curve(im, lo, gain, gam, tint=(.97,.985,1.04)):
    """يعمّق السواد ويترك اللمعة: للبكسلات غير البيضاء وحدها"""
    a=np.asarray(im.convert('RGBA')).astype(float)/255; L=a[...,:3].mean(-1)
    out=np.clip((L-lo)*gain,0,1)**gam
    rgb=np.stack([out*t for t in tint],-1)
    # الياقة البيضاء تبقى كما هي
    w=np.clip((L-.55)/.15,0,1)[...,None]
    a[...,:3]=np.clip(rgb*(1-w)+a[...,:3]*w,0,1)
    return Image.fromarray((a*255).round().astype('uint8'),'RGBA')
