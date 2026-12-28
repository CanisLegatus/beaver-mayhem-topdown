"""Audit actual GLB building envelope projection against existing road rectangles."""
from pathlib import Path
import numpy as np,json,struct
p=Path('assets/jobs/guard/r13/keeper-neighborhood-r13.glb')
raw=p.read_bytes();n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);buf=raw[28+n:]
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dtype={5126:np.float32,5125:np.uint32,5123:np.uint16,5121:np.uint8}[a['componentType']]
 w={'SCALAR':1,'VEC3':3,'VEC2':2}[a['type']]
 return np.ndarray((a['count'],w),dtype,buffer=buf,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',np.dtype(dtype).itemsize*w),np.dtype(dtype).itemsize))
roads=[('north arterial',-59.94,59.94,-24.54,-18.76),('north second arterial',-59.94,59.94,-42.79,-36.81),
       ('west avenue',-29.04,-22.56,-33.94,29.94),('east avenue',22.56,29.04,-33.94,29.94),
       ('south arterial',-26.44,26.44,19.86,26.14)]
# All vertex positions are already actual metre-scale Y-up, identity transforms.
def inside_polygon_rect(tri,rect):
 x0,x1,z0,z1=rect
 pts=[np.array(p,dtype=float)for p in tri]
 for axis,limit,positive in [(0,x0,True),(0,x1,False),(1,z0,True),(1,z1,False)]:
  if not pts:return False
  nxt=[]
  for a,b in zip(pts,pts[1:]+pts[:1]):
   ia=(a[axis]>=limit)if positive else (a[axis]<=limit)
   ib=(b[axis]>=limit)if positive else (b[axis]<=limit)
   if ia:nxt.append(a)
   if ia!=ib:
    t=(limit-a[axis])/(b[axis]-a[axis]);nxt.append(a+t*(b-a))
  pts=nxt
 return bool(pts)
errors=[];count=0;walls={'brick','cream','slate','warm','concrete'}
for node in j['nodes']:
 if 'mesh'not in node:continue
 label=node['name'];key=label.split(' · ')[-1]
 if key not in walls:continue
 assert 'translation'not in node and 'rotation'not in node and 'scale'not in node
 for prim in j['meshes'][node['mesh']]['primitives']:
  pos=acc(prim['attributes']['POSITION']);inds=acc(prim['indices']).reshape(-1,3)
  for tri in pos[inds]:
   if tri[:,1].max()<.30:continue # sidewalks/slabs intentionally below curb
   count+=1
   xy=tri[:,[0,2]]
   for name,x0,x1,z0,z1 in roads:
    if xy[:,0].max()<x0 or xy[:,0].min()>x1 or xy[:,1].max()<z0 or xy[:,1].min()>z1:continue
    if inside_polygon_rect(xy,(x0,x1,z0,z1)):
     errors.append((name,label,tuple(map(float,tri.mean(axis=0)))))
print('MODEL ENVELOPES',count,'triangles, road incursions',len(errors))
for e in errors[:20]:print(e)
assert not errors
