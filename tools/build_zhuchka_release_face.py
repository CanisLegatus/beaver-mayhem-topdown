"""Rebuild the release GLB from the already-approved WorkingBlink and fitted lid patches."""
from pathlib import Path
import copy,sys,struct,json,numpy as np
root=Path(sys.argv[1]);out=Path(sys.argv[2]);mat=Path(sys.argv[3])
old=(root/'WorkingBlink.glb').read_bytes();j=struct.unpack_from('<I',old,12)[0]
g=json.loads((mat/'trim-json.json').read_text());buf=bytearray(old[28+j:]+(mat/'trim-tail.bin').read_bytes())
def read(k):
 a=g['accessors'][k];sz={'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']];dt={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}
 def get(z,num,typ):
  v=g['bufferViews'][z['bufferView']];return np.frombuffer(buf,dtype=dt[typ],count=num,offset=v.get('byteOffset',0)+z.get('byteOffset',0)).copy()
 x=get(a,a['count']*sz,a['componentType']).reshape(-1,sz) if 'bufferView' in a else np.zeros((a['count'],sz),dtype=dt[a['componentType']])
 if 'sparse' in a:
  sp=a['sparse'];inds=get(sp['indices'],sp['count'],sp['indices']['componentType']);x[inds]=get(sp['values'],sp['count']*sz,a['componentType']).reshape(-1,sz)
 return x
def add_indices(a):
 a=np.ascontiguousarray(a,dtype='<u2').reshape(-1)
 while len(buf)%4:buf.append(0)
 j=len(g['bufferViews']);g['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=a.nbytes,target=34963));buf.extend(a.tobytes());k=len(g['accessors']);g['accessors'].append(dict(bufferView=j,componentType=5123,count=len(a),type='SCALAR',min=[int(a.min())],max=[int(a.max())]));return k
def add_float4(v):
 a=np.ascontiguousarray(v,dtype='<f4').reshape(-1,4)
 while len(buf)%4:buf.append(0)
 j=len(g['bufferViews']);g['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=a.nbytes,target=34962));buf.extend(a.tobytes());k=len(g['accessors']);g['accessors'].append(dict(bufferView=j,componentType=5126,count=len(a),type='VEC4'));return k
def tangent_tree(prim):
 ab=prim['attributes'];p=read(ab['POSITION']);n=read(ab['NORMAL']);uv=read(ab['TEXCOORD_0']);f=read(prim['indices']).reshape(-1,3)
 e1=p[f[:,1]]-p[f[:,0]];e2=p[f[:,2]]-p[f[:,0]]
 u1=uv[f[:,1]]-uv[f[:,0]];u2=uv[f[:,2]]-uv[f[:,0]]
 det=u1[:,0]*u2[:,1]-u1[:,1]*u2[:,0]
 inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1.e-10)
 per_t=(e1*u2[:,1,None]-e2*u1[:,1,None])*inv[:,None]
 per_b=(e2*u1[:,0,None]-e1*u2[:,0,None])*inv[:,None]
 t=np.zeros_like(n);b=np.zeros_like(n)
 for i in range(3):np.add.at(t,f[:,i],per_t);np.add.at(b,f[:,i],per_b)
 t-=n*(t*n).sum(1)[:,None];ln=np.linalg.norm(t,axis=1)
 weak=ln<1.e-7;others=np.where((abs(n[:,1])<.9)[:,None],np.array([0,1,0]),np.array([1,0,0]))
 t[weak]=np.cross(n,others)[weak];t/=np.maximum(np.linalg.norm(t,axis=1)[:,None],1.e-10)
 sign=np.where((np.cross(n,t)*b).sum(1)<0.,-1.,1.)
 ab['TANGENT']=add_float4(np.c_[t,sign])
for i in [0,1,4]:tangent_tree(g['meshes'][0]['primitives'][i])
coat=g['meshes'][0]['primitives'][0];ps=read(coat['attributes']['POSITION']);px=read(coat['attributes']['TEXCOORD_0']);faces=read(coat['indices']).reshape(-1,3)
rest=ps+read(coat['targets'][2]['POSITION'])
# Remove only the bottom of the bust. The old rig retains its shoulders, legs, neck and collar;
# controlled overlap behind the collar, on the same anatomical plane as its original head cut.
x=rest[faces].mean(1);keep=(x[:,0]+x[:,1])>-.083
faces=faces[keep];coat['indices']=add_indices(faces)
low=copy.deepcopy(g['meshes'][0]);head=low['primitives'][0]
# The previous grid/UV vertex clustering tore the coat across discontinuous
# position/UV domains: 4062 welded boundary edges and 316 non-manifold edges.
# Retain the approved continuous coat until a topology- and morph-safe LOD is authored.
# High and low use the same index accessor, so the repair adds no duplicated buffer data.
lf=faces
head['indices']=coat['indices'];low['name']='Zhuchka approved head, lower quality accessories'
# Maintain surface ordinals so both tiers use the same material mapping. Tiny brow hair is
# explicitly skipped by the low-quality runtime shader override, no optical mesh is replaced.
g['meshes'].append(low);nl=len(g['nodes']);g['nodes'].append(dict(name='QHeadLow',mesh=len(g['meshes'])-1));g['scenes'][0]['nodes'].append(nl)
g['buffers'][0]['byteLength']=len(buf);js=json.dumps(g,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);bd=bytes(buf)+b'\0'*(-len(buf)%4)
out.write_bytes(struct.pack('<III',0x46546c67,2,28+len(js)+len(bd))+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(bd),0x004e4942)+bd)
print('face coat triangles',len(faces),len(lf),'bytes',out.stat().st_size)

