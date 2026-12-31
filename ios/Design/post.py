import sys, numpy as np; sys.path.insert(0,'/home/claude/suit/art')
from curve import curve
from PIL import Image
def shade(im, keep=.62, edge=.16, floor=.03):
    """ظل القطعة على ما تحتها: أخف، ويذوب قبل حافة الصورة فلا يُرى لها إطار"""
    a=np.asarray(im.convert('RGBA')).astype(float); al=a[...,3]/255; h,w=al.shape
    y,x=np.mgrid[0:h,0:w]; r=np.minimum(np.minimum(x,w-1-x)/w,(h-1-y)/h)
    fade=np.clip(r/edge,0,1); fade=fade*fade*(3-2*fade)
    k=np.clip((al-.9)/.1,0,1); s=np.clip(al-floor,0,1)/(1-floor)*keep*fade
    a[...,3]=255*(s*(1-k)+al*k); return Image.fromarray(a.round().astype('uint8'),'RGBA')
def post(p):
    im=curve(Image.open(p),.10,1.4,1.5)
    return shade(im)
