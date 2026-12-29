"""كل الصور في ملف واحد: علامة، عدد، مفاتيح مرتبة، بدايات، ثم الصور"""
import os,struct,sys
D='/home/claude/kzearth/out4'
L=[]
for f in os.listdir(D):
    z,x,y=map(int,f[:-5].split('-')); L.append((z*67108864+x*8192+y,f'{D}/{f}'))
L.sort(); at=[0]; blobs=[]
for k,p in L: b=open(p,'rb').read(); blobs.append(b); at.append(at[-1]+len(b))
with open(sys.argv[1],'wb') as o:
    o.write(b'KZE1'+struct.pack('<I',len(L))); o.write(struct.pack(f'<{len(L)}I',*[k for k,_ in L])); o.write(struct.pack(f'<{len(at)}I',*at)); [o.write(b) for b in blobs]
print(len(L),round(os.path.getsize(sys.argv[1])/1e6,2),'MB')
