"""Re-UV the original four ceramic jar bodies without changing lid/mesh geometry.
Writes only new UV/texture buffer and updates the jar primitive and its material.
Use: python tools/art/guard_dressing_r14/jar_uv.py [input.glb] [output.glb]
"""
import json,struct,sys,math,os
from pathlib import Path
import numpy as np
root=Path.cwd()
path=root/'assets/jobs/guard/keeper-furnishings-r11.glb'
src=Path(sys.argv[1]) if len(sys.argv)>1 else path
dst=Path(sys.argv[2]) if len(sys.argv)>2 else path
data=src.read_bytes();n,chunk_type=struct.unpack_from('<II',data,12)
g=json.loads(data[20:20+n]);bin=bytearray(data[28+n:])
assert not any(x.get('name')=='hardware-labels-r14' for x in g['images']),'Run once against the original R11/R13 GLB'
a=next(x for x in g['nodes'] if x.get('name')=='keeper-furnishings-r11 · Ceramic cream')
assert 'translation' not in a and 'matrix' not in a
q=g['meshes'][a['mesh']]['primitives'][0];m=g['materials'][q['material']]
assert m['name']=='Ceramic cream'
def get(i,dims):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']]
 dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']]
 return np.frombuffer(bin,dtype=dtype,count=a['count']*dims,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,dims)
p=get(q['attributes']['POSITION'],3).copy()
uv=get(q['attributes']['TEXCOORD_0'],2)
idx=get(q['indices'],1).astype(int).reshape(-1,3)
z0=-2.50
jar=np.rint((p[:,2]-z0)/.125).astype(int)
assert set(jar)==set(range(4)) and all(np.sum(jar==i)==324 for i in range(4))
angles=np.arctan2(p[:,2]-(z0+jar*.125),p[:,0]+2.35)
u=.5-angles/(2*np.pi)
# Front label at +X. V spans the body height, with a 4-pixel tile gutter.
v=(jar*256+4+(1-np.clip((p[:,1]-.796)/.107,0,1))*248)/1024
# Construct seam-safe vertices using original exact positions and normals.
# New vertices are exact duplicates of the seam originals, not new geometry.
uv_data=np.stack((u,v),axis=-1).astype('<f4')
norm=get(q['attributes']['NORMAL'],3).copy()
out_p=list(p);out_n=list(norm);out_uv=list(uv_data)
out_idx=idx.copy();duplicates={}
for ti,tri in enumerate(idx):
 if np.ptp(u[tri])>.5:
  for j,i in enumerate(tri):
   if u[i]<.5:
    if int(i) not in duplicates:
     duplicates[int(i)]=len(out_p)
     out_p.append(p[i].copy());out_n.append(norm[i].copy())
     out_uv.append(np.array([1.+u[i],v[i]],dtype='<f4'))
    out_idx[ti,j]=duplicates[int(i)]
for ti,t in enumerate(out_idx):
 if np.ptp(np.array(out_uv)[t,0])>=.51:
  # Lathe caps use a triangle fan. Their constant Y lies entirely outside
  # the label and is sampled at a neutral ceramic point.
  assert np.ptp(p[idx[ti],1])<.00001
  for j,i in enumerate(idx[ti]):
   out_idx[ti,j]=len(out_p)
   out_p.append(p[i].copy());out_n.append(norm[i].copy())
   out_uv.append(np.array([.02,v[i]],dtype='<f4'))
assert all(np.ptp(np.array(out_uv)[t,0])<.51 for t in out_idx)
del uv
# Re-use exact original geometry, duplicate only the seam vertices.
def append_accessor(arr,ctype,kind,target,minmax=False):
 while len(bin)%4:bin.append(0)
 offset=len(bin);data=arr.tobytes();bin.extend(data)
 g['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(data),'target':target})
 a={'bufferView':len(g['bufferViews'])-1,'componentType':ctype,'count':len(arr),'type':kind}
 if minmax:a.update({'min':arr.min(0).tolist(),'max':arr.max(0).tolist()})
 g['accessors'].append(a)
 return len(g['accessors'])-1
q['attributes']['POSITION']=append_accessor(np.array(out_p,dtype='<f4'),5126,'VEC3',34962,True)
q['attributes']['NORMAL']=append_accessor(np.array(out_n,dtype='<f4'),5126,'VEC3',34962)
q['attributes']['TEXCOORD_0']=append_accessor(np.array(out_uv,dtype='<f4'),5126,'VEC2',34962)
q['indices']=append_accessor(out_idx.flatten().astype('<u2'),5123,'SCALAR',34963)
# Append the actual label image. Original buffers are otherwise byte identical.
png=(root/'.r14-interior-work/hardware-labels-r14.png').read_bytes()
while len(bin)%4:bin.append(0)
offset=len(bin);bin.extend(png)
g['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(png)})
g['images'].append({'bufferView':len(g['bufferViews'])-1,'mimeType':'image/png','name':'hardware-labels-r14'})
g['samplers'].append({'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':33071})
g['textures'].append({'sampler':len(g['samplers'])-1,'source':len(g['images'])-1})
m['pbrMetallicRoughness']['baseColorTexture']={'index':len(g['textures'])-1}
m['pbrMetallicRoughness']['baseColorFactor']=[1,1,1,1]
while len(bin)%4:bin.append(0)
g['buffers'][0]['byteLength']=len(bin)
j=json.dumps(g,separators=(',',':'),ensure_ascii=False).encode();j+=b' '*((-len(j))%4)
blob=data[:8]+struct.pack('<I',12+8+len(j)+8+len(bin))+struct.pack('<II',len(j),chunk_type)+j+struct.pack('<I4s',len(bin),b'BIN\0')+bin
temp=dst.with_suffix('.tmp');temp.write_bytes(blob);os.replace(temp,dst)
print('JAR UV OK',len(p),'original vertices',len(idx),'triangles',len(duplicates),'seam vertices;',len(png),'texture bytes')
