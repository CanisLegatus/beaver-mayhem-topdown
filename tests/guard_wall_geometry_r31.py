import json,struct,numpy as np
from pathlib import Path
from collections import defaultdict
def read(path):
 raw=Path(path).read_bytes();n=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+n]);b=raw[28+n:];return g,b
def acc(g,b,i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']]; dt={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']];dim={'VEC3':3,'VEC2':2,'SCALAR':1,'VEC4':4}[a['type']]; stride=v.get('byteStride',np.dtype(dt).itemsize*dim)
 return np.ndarray((a['count'],dim),dtype=dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(stride,np.dtype(dt).itemsize)).copy()
def tris(g,b,m):
 p=m['primitives'][0];v=acc(g,b,p['attributes']['POSITION']);i=acc(g,b,p['indices']).reshape(-1,3)
 return v[i]
def components(t):
 unique,remap=np.unique(np.round(t.reshape(-1,3),6),axis=0,return_inverse=True)
 ids=remap.reshape(-1,3);parent=list(range(len(unique)))
 def root(a):
  while parent[a]!=a:a=parent[a]
  return a
 for r in ids:
  x=root(r[0]);y=root(r[1]);z=root(r[2]);parent[y]=x;parent[z]=x
 maps={}
 for i,v in enumerate(unique):maps.setdefault(root(i),[]).append(v)
 return list(map(np.array,maps.values()))
def hit(p,d,t):
 # Möller-Trumbore, actual triangles, two-sided real optical ray.
 eps=1e-8;e1=t[:,1]-t[:,0];e2=t[:,2]-t[:,0];h=np.cross(d,e2)
 a=np.einsum('ij,ij->i',e1,h);ok=abs(a)>eps
 a=np.where(ok,a,1.);s=p-t[:,0];u=np.einsum('ij,ij->i',s,h)/a
 q=np.cross(s,e1);v=q@d/a;r=np.einsum('ij,ij->i',e2,q)/a
 return bool(np.any(ok&(u>=-eps)&(v>=-eps)&(u+v<=1+eps)&(r>eps)&(r<.4)))
old,ob=read('shell.glb');new,nb=read('keeper-shell-r11.glb')
assert nb[:len(ob)]==ob
for k in ['nodes','meshes','accessors','bufferViews','materials','textures','images','samplers']:assert old[k]==new[k][:len(old[k])],k
core=tris(new,nb,new['meshes'][-1]);pine=[tris(old,ob,m) for m in old['meshes'][:6]]
pine=np.concatenate(pine)
components_=sum([components(tris(old,ob,m)) for m in old['meshes'][:6]],[])
walls=[(0,-2.74,-2.652),(0,2.652,2.74),(2,-4.49,-4.402),(2,-.938,-.85)]
rays=0;blocked=0;natural=0
for axis,lo,hi in walls:
 tangent=2 if axis==0 else 0
 c=[(x.min(axis=0),x.max(axis=0)) for x in components_ if abs(x.min(axis=0)[axis]-lo)<1e-5 and abs(x.max(axis=0)[axis]-hi)<1e-5 and x.min(axis=0)[1]>.01]
 wall_t=pine[(pine[:,:,axis].min(axis=1)>=lo-1e-5)&(pine[:,:,axis].max(axis=1)<=hi+1e-5)]
 # exact measured 3 mm butt seams between corresponding same-height courses
 for a,b in c:
  for e,f in c:
   if not (abs(a[1]-e[1])<1e-6 and abs(b[1]-f[1])<1e-6 and 0.0029<e[tangent]-b[tangent]<.0031):continue
   center=(e[tangent]+b[tangent])/2
   for y in np.linspace(a[1]+.002,b[1]-.002,7):
    for oblique in (0.,.04,-.04,.15,-.15):
     p=np.zeros(3);p[axis]=lo-.035;p[tangent]=center-oblique*.035;p[1]=y
     d=np.zeros(3);d[axis]=1;d[tangent]=oblique;d/=np.linalg.norm(d)
     pre=hit(p,d,wall_t);post=hit(p,d,np.concatenate([wall_t,core]))
     rays+=1
     if not pre:
      blocked+=int(post)
      assert post, ('leak',axis,p,d)
     else:natural+=1
 print('wall',axis,(lo,hi),'measured butt gap samples',rays,'newly closed',blocked)
# Genuine aperture center rays must remain optically clear (doors/leaf excluded).
for axis,z,x,y in [(2,-4.49,-2.,1.05),(2,-4.49,0.,1.52),(2,-.938,0.,1.)]:
 p=np.array([x,y,z-.035]);d=np.array([0.,0.,1.]);assert not hit(p,d,pine);assert not hit(p,d,core)
# Corner rays from near the original 2 mm wall corner join into room.
for sx in [-1,1]:
 for z,sz in [(-4.4,1),(-.94,-1)]:
  target=np.array([sx*2.651,1.07,z+(-.001 if sz==1 else .001)])
  d=np.array([-sx,0,sz],dtype=float);d/=np.linalg.norm(d)
  start=target-d*.13;assert hit(start,d,np.concatenate([pine,core]))
assert blocked>0
print(f'real triangle rays {rays}; previously open {blocked}, now all blocked; unchanged already solid {natural}; 3 clear apertures; 4 corners sealed; original binary/accessors unchanged')
