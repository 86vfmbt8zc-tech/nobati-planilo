import os, sys, json, shutil
from PIL import Image
root = '/home/claude/khazna/Resources/Assets.xcassets/Covers'; os.makedirs(root, exist_ok=True)
shutil.copy(root + '/../Cards/Contents.json', root + '/Contents.json')
for n in sys.argv[1:]:
    d = f'{root}/{n}.imageset'; os.makedirs(d, exist_ok=True)
    Image.open(f'/home/claude/kznew/art-{n}.png').convert('RGB').save(f'{d}/{n}.jpg', quality=90, subsampling=0)
    json.dump({"images": [{"filename": f"{n}.jpg", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}, open(d + '/Contents.json', 'w')); print(n, os.path.getsize(f'{d}/{n}.jpg') // 1024, 'KB')
