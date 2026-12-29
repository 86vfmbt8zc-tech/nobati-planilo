import math
def xy(lat,lon,z):
    n=2**z; la=math.radians(max(-85,min(85,lat))); return int((lon+180)/360*n), int((1-math.asinh(math.tan(la))/math.pi)/2*n)
def box(la0,lo0,la1,lo1,z):
    x0,y1=xy(la0,lo0,z); x1,y0=xy(la1,lo1,z); return [(z,x,y) for x in range(x0,x1+1) for y in range(y0,y1+1)]
AIR={'BLQ':(44.5350,11.2890,2),'TUN':(36.8510,10.2270,2),'MIR':(35.758,10.755,2),'NBE':(36.075,10.438,2),'DJE':(33.875,10.775,2),'SFA':(34.718,10.691,2),'GAF':(34.422,8.822,1),'VRN':(45.396,10.888,1),'BGY':(45.669,9.700,1),'MXP':(45.630,8.723,1),'VCE':(45.505,12.352,1),'FCO':(41.800,12.250,1),'ALG':(36.691,3.215,1)}
def tiles():
    T=set()
    for z in range(0,5): T|={(z,x,y) for x in range(2**z) for y in range(2**z)}
    for z in (5,6,7): T|=set(box(10,-12,60,62,z))
    for z in (8,9): T|=set(box(31.5,5.0,47.5,16.5,z))
    # طريق بولونيا وتونس أدق
    a,b=AIR['BLQ'],AIR['TUN']
    for i in range(61):
        f=i/60; la=a[0]+(b[0]-a[0])*f; lo=a[1]+(b[1]-a[1])*f
        T|=set(box(la-.33,lo-1.45,la+.33,lo+1.45,10))
    for la,lo,lv in AIR.values():
        k=math.cos(math.radians(la))
        for z,r in ((10,42),(11,24),(12,12))+(((13,7),) if lv>1 else ()): T|=set(box(la-r/111,lo-r/111/k,la+r/111,lo+r/111/k,z))
    return T
if __name__=='__main__':
    import collections
    t=tiles(); print(len(t),sorted(collections.Counter(z for z,_,_ in t).items()))
