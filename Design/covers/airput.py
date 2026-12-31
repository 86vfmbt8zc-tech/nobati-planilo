import os, json, shutil
from PIL import Image
root='/home/claude/khazna/Resources/Assets.xcassets/Air'; os.makedirs(root,exist_ok=True)
shutil.copy(root+'/../Rail/Contents.json',root+'/Contents.json')
for n,w,h in json.load(open('air/list.json')):
    d=f'{root}/{n}.imageset'; os.makedirs(d,exist_ok=True); im=Image.open(f'air/{n}.png').convert('RGBA'); clear=im.getextrema()[3][0]<255
    if clear:
        if im.width*im.height>200000: im=im.quantize(256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.FLOYDSTEINBERG) if n in('tag','jet') else im
        f=n+'.png'; im.save(f'{d}/{f}',optimize=True)
    else: f=n+'.jpg'; im.convert('RGB').save(f'{d}/{f}',quality=90,subsampling=0)
    j={"images":[{"filename":f,"idiom":"universal","scale":"3x"}],"info":{"author":"xcode","version":1}}
    if n.startswith('city'): j["properties"]={"template-rendering-intent":"template"}
    json.dump(j,open(d+'/Contents.json','w')); print(f,os.path.getsize(f'{d}/{f}')//1024)
