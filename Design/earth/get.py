import os,sys,time,urllib.request
from concurrent.futures import ThreadPoolExecutor
from plan import tiles
E='https://tiles.maps.eox.at/wmts/1.0.0/s2cloudless_3857/default/g/{z}/{y}/{x}.jpg'
G='https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/BlueMarble_ShadedRelief_Bathymetry/default/GoogleMapsCompatible_Level8/{z}/{y}/{x}.jpeg'
def one(a):
    src,z,x,y=a; p=f'{src}/{z}-{x}-{y}.jpg'
    if os.path.exists(p) and os.path.getsize(p)>100: return 0
    u=(E if src=='eox' else G).format(z=z,x=x,y=y)
    for k in range(4):
        try:
            r=urllib.request.Request(u,headers={'User-Agent':'khazna-offline-map/1.0'}); d=urllib.request.urlopen(r,timeout=30).read()
            open(p,'wb').write(d); return 1
        except Exception as e: err=e; time.sleep(1.5*(k+1))
    print('x',a,err); return 0
T=sorted(tiles()); J=[('eox',)+t for t in T]+[('gibs',)+t for t in T if t[0]<=8]
t0=time.time()
with ThreadPoolExecutor(6) as ex: n=sum(ex.map(one,J))
print('done',n,len(J),round(time.time()-t0))
