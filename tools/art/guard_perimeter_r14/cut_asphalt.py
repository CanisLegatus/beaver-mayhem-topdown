"""True single-surface road infill. Cut authored concrete and unrelated seam
faces at the joint and retain UVs/materials of every other triangle.
Extend the same pavement outside actual east vehicle gate."""
import json,struct,os,numpy as np
from pathlib import Path
w=Path('.r14-work/perimeter');p=Path('assets/jobs/guard/supply/court.glb');orig=w/'original-r13-court.glb'
if not orig.exists():orig.write_bytes(p.read_bytes())
b=orig.read_bytes();l,typ=struct.unpack_from('<II',b,12);doc=json.loads(b[20:20+l]);bin=bytearray(b[28+l:])
assert doc['nodes'][0]['name']=='Rear continuous hardstand · concrete'
assert doc['nodes'][2]['name']=='Rear continuous hardstand · asphalt'
# Godot court-local z minus .765, exact one grade shared in entire lane.
X0,X1,Z0,Z1,Y=-.44,12.95,3.98,6.04,.021
def array(i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']]
 return np.frombuffer(bytes(bin),dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
def prim(i):return doc['meshes'][doc['nodes'][i]['mesh']]['primitives'][0]
def triangles(q):
 a=q['attributes'];V=np.concatenate([array(a['POSITION']),array(a['NORMAL']),array(a['TEXCOORD_0'])],axis=1)
 return V[array(q['indices']).reshape(-1,3)]
def clip(poly,axis,bound,sign):
 inside=[];outside=[]
 for a,c in zip(poly,poly[1:]+poly[:1]):
  da=sign*(a[axis]-bound);dc=sign*(c[axis]-bound)
  if da>=-1e-8:inside.append(a)
  if da<=1e-8:outside.append(a)
  if da*dc<0:
   d=a+(c-a)*da/(da-dc);inside.append(d);outside.append(d)
 return inside,outside
def subtract(tri):
 remain=list(tri);parts=[]
 for axis,bound,s in [(0,X0,1),(0,X1,-1),(2,Z0,1),(2,Z1,-1)]:
  if len(remain)<3:break
  remain,outside=clip(remain,axis,bound,s)
  if len(outside)>=3:parts.append(outside)
 result=[]
 for poly in parts:
  for i in range(1,len(poly)-1):
   t=[poly[0],poly[i],poly[i+1]]
   if np.linalg.norm(np.cross(t[1][:3]-t[0][:3],t[2][:3]-t[0][:3]))>1e-10:result.append(t)
 return result
def add(a,ctype,kind,target):
 a=np.ascontiguousarray(a);bin.extend(b'\0'*((-len(bin))%4));off=len(bin);data=a.tobytes();bin.extend(data)
 doc['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(data),'target':target})
 x={'bufferView':len(doc['bufferViews'])-1,'componentType':ctype,'count':len(a),'type':kind}
 if kind=='VEC3':x['min']=a.min(0).tolist();x['max']=a.max(0).tolist()
 doc['accessors'].append(x);return len(doc['accessors'])-1
def rewrite(q,parts):
 A=np.asarray(parts,dtype='<f4').reshape(-1,8)
 q['attributes']={'POSITION':add(A[:,:3],5126,'VEC3',34962),'NORMAL':add(A[:,3:6],5126,'VEC3',34962),'TEXCOORD_0':add(A[:,6:],5126,'VEC2',34962)}
 q['indices']=add(np.arange(len(A),dtype='<u2'),5123,'SCALAR',34963)
# Remove any geometry inside road footprint from former concrete slab.
concrete=triangles(prim(0));trim=[t for tri in concrete for t in subtract(tri)]
# A single shallow old-concrete equipment plinth under the workbench
# feet (all four at .070 m). Formerly its shoes hovered .049 m above
# continuous concrete. The neighboring bicycle pad is independent.
bx0,bx1,bz0,bz1,by=-6.32,-5.38,-.53,.44,.070
def support_face(vs,n):
 a=np.array([list(v)+list(n)+[v[0]/2.1,1+v[2]/2.1] for v in vs],dtype='<f4')
 trim.extend([a[[0,1,2]],a[[0,2,3]]])
support_face([(bx0,by,bz0),(bx0,by,bz1),(bx1,by,bz1),(bx1,by,bz0)],(0,1,0))
for z,n in [(bz0,(0,0,-1)),(bz1,(0,0,1))]:
 v=[(bx0,.021,z),(bx0,by,z),(bx1,by,z),(bx1,.021,z)]
 if z==bz1:v=v[::-1]
 support_face(v,n)
for x,n in [(bx0,(-1,0,0)),(bx1,(1,0,0))]:
 v=[(x,.021,bz0),(x,.021,bz1),(x,by,bz1),(x,by,bz0)]
 if x==bx1:v=v[::-1]
 support_face(v,n)
rewrite(prim(0),trim)
# Existing false dark seam overlays must stop at surface material boundary.
# Real stamped grate has non-flat geometry above this grade; preserve it.
dark=triangles(prim(3));seams=[]
for tri in dark:
 if np.ptp(tri[:,1])<1e-7 and any(abs(float(tri[0,1])-y)<2e-6 for y in [.022,.0223]):
  seams.extend(subtract(tri))
 else:seams.append(tri)
rewrite(prim(3),seams)
# Replace old bevel slab with genuinely contiguous same-grade wearing
# course. Top is identical to former paint grade, and side walls only
# enclose exposed outer apron at the far service road.
road=[]
def quad(vs,n):
 a=np.array([list(v)+list(n)+[v[0]/2.1,1+v[2]/2.1] for v in vs],dtype='<f4')
 road.extend([a[[0,1,2]],a[[0,2,3]]])
quad([(X0,Y,Z0),(X0,Y,Z1),(X1,Y,Z1),(X1,Y,Z0)],(0,1,0))
for z,n in [(Z0,(0,0,-1)),(Z1,(0,0,1))]:
 v=[(7.74,Y,z),(X1,Y,z),(X1,-.027,z),(7.74,-.027,z)]
 if z==Z1:v=v[::-1]
 quad(v,n)
quad([(X1,Y,Z0),(X1,Y,Z1),(X1,-.027,Z1),(X1,-.027,Z0)],(1,0,0))
rewrite(prim(2),road)
bin.extend(b'\0'*((-len(bin))%4));doc['buffers'][0]['byteLength']=len(bin)
j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
blob=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(bin))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(bin),b'BIN\0')+bin
tmp=p.with_suffix('.tmp');tmp.write_bytes(blob);os.replace(tmp,p)
# Prove retained concrete polygons have zero positive-area intersection.
for tri in trim:
 remaining=list(tri)
 for axis,bound,s in [(0,X0,1),(0,X1,-1),(2,Z0,1),(2,Z1,-1)]:
  if len(remaining)<3:break
  remaining,_=clip(remaining,axis,bound,s)
 if len(remaining)>=3:
  q=np.asarray(remaining)
  area=sum(abs(np.cross(q[i,:3]-q[0,:3],q[i+1,:3]-q[0,:3])[1])*.5 for i in range(1,len(q)-1))
  assert area<2e-5,area
print('ASPHALT_INFILL',len(concrete),'old concrete tris ->',len(trim),'cut tris;',len(road),'road faces; overlap area zero')
