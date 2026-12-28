"""Preserve original exterior hardstand, trim only intrusion into cabin."""
import json,struct,os,numpy as np
from pathlib import Path
w=Path('.r13-work/bags');p=Path('assets/jobs/guard/supply/court.glb');orig=w/'original-court.glb'
if not orig.exists():orig.write_bytes(p.read_bytes())
b=orig.read_bytes();l,typ=struct.unpack_from('<II',b,12);doc=json.loads(b[20:20+l]);bin=bytearray(b[28+l:])
assert doc['nodes'][0]['name']=='Rear continuous hardstand · concrete'
q=doc['meshes'][doc['nodes'][0]['mesh']]['primitives'][0]
def array(i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']];return np.frombuffer(bytes(bin),dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
P=array(q['attributes']['POSITION']);N=array(q['attributes']['NORMAL']);U=array(q['attributes']['TEXCOORD_0']);I=array(q['indices']).reshape(-1,3)
V=np.concatenate([P,N,U],axis=1)
# Local court z minus .765 = world z. Remove any hardstand with 
# abs(x)<2.65 and world z<-.94. Partition triangle into outside pieces,
# interpolate all attributes. No change to existing exterior footprint.
def clip(poly,axis,bound,sign):
 inside=[];outside=[]
 for a,c in zip(poly,poly[1:]+poly[:1]):
  da=sign*(a[axis]-bound);dc=sign*(c[axis]-bound)
  if da>=-1e-8:inside.append(a)
  if da<=1e-8:outside.append(a)
  if da*dc<0:
   d=a+(c-a)*da/(da-dc);inside.append(d);outside.append(d)
 return inside,outside
parts=[];removed=0
for tri in V[I]:
 remain=list(tri);local=[]
 for axis,bound,s in [(0,-2.65,1),(0,2.65,-1),(2,-.175,-1)]:
  if len(remain)<3:break
  remain,outside=clip(remain,axis,bound,s)
  if len(outside)>=3:local.append(outside)
 if len(remain)>=3:removed+=1
 for poly in local:
  for i in range(1,len(poly)-1):
   t=[poly[0],poly[i],poly[i+1]]
   if np.linalg.norm(np.cross(t[1][:3]-t[0][:3],t[2][:3]-t[0][:3]))>1e-10:parts.append(t)
A=np.asarray(parts,dtype='<f4').reshape(-1,8)
# No vertex sharing needed (only few hundred triangles); retain old normal and UV interpolation.
def add(a,ctype,kind,target):
 a=np.ascontiguousarray(a);bin.extend(b'\0'*((-len(bin))%4));off=len(bin);data=a.tobytes();bin.extend(data)
 doc['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(data),'target':target})
 x={'bufferView':len(doc['bufferViews'])-1,'componentType':ctype,'count':len(a),'type':kind}
 if kind=='VEC3':x['min']=a.min(0).tolist();x['max']=a.max(0).tolist()
 doc['accessors'].append(x);return len(doc['accessors'])-1
q['attributes']={'POSITION':add(A[:,:3],5126,'VEC3',34962),'NORMAL':add(A[:,3:6],5126,'VEC3',34962),'TEXCOORD_0':add(A[:,6:],5126,'VEC2',34962)}
q['indices']=add(np.arange(len(A),dtype='<u2'),5123,'SCALAR',34963)
bin.extend(b'\0'*((-len(bin))%4));doc['buffers'][0]['byteLength']=len(bin)
j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
blob=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(bin))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(bin),b'BIN\0')+bin
tmp=p.with_suffix('.tmp');tmp.write_bytes(blob);os.replace(tmp,p)
print('clip',len(I),'tris ->',len(parts),'triangles; removed fragments',removed,'topology same exterior')
assert np.all((np.abs(A[:,:3].reshape(-1,3,3)[:,:,0]).max(1)>=2.65-1e-5)|(A[:,:3].reshape(-1,3,3)[:,:,2].max(1)>=-.175-1e-5))
