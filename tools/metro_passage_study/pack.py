"""Lossless material-batch + UV mapping of native Sculta output. Seven physical surfaces, not 800 nodes.
Shared station wall texture embedded at review time; original author credited in repo. Embedded GLBs clone-safe."""
from pathlib import Path
import struct,json,os,io,sys
import numpy as np
from PIL import Image
BASE=Path(__file__).parent
WORK=Path(os.environ.get("METRO_STAGING","/tmp/bm-metro-render-2212/staging"))
OUT=Path(os.environ.get("METRO_MODELS", BASE/"preview"/"models"));OUT.mkdir(parents=True,exist_ok=True)
def pack(style,route):
 old={};mat_list={};parts=0
 for line in (WORK/f'{style}_{route}_batches.txt').read_text().splitlines():
  from hull import inputs
  for j,bb,authored in inputs(Path(line)):
   def arr(i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];return np.frombuffer(bb,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*{'VEC3':3,'SCALAR':1}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
   for node in j['nodes']:
    for p in j['meshes'][node['mesh']]['primitives']:
     m=j['materials'][p['material']]; name=m['name'];mat_list[name]=authored[name]
     v=arr(p['attributes']['POSITION']);nv=arr(p['attributes']['NORMAL']);ix=arr(p['indices']).ravel()
     # Longitudinal grain follows the face, do not project through an arch from its back.
     x,y,z=v.T;ax=np.argmax(np.abs(nv),axis=1)
     uv=np.stack([np.where(ax==0,z,x),np.where(ax==1,z,-y)],axis=1).astype('f')*.46
     old.setdefault(name,[]).append((v,nv,uv,ix));parts+=1
 d={'asset':{'version':'2.0','generator':'Sculta 0.4.7 / Beaver Mayhem transit studio'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0,'name':style+'_'+route}],'meshes':[{'primitives':[]}],'buffers':[{}],'bufferViews':[],'accessors':[],'materials':[],'textures':[{'sampler':0,'source':0}],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':10497}],'images':[]}
 data=bytearray()
 def view(x,target=None):
  data.extend(b'\0'*(-len(data)%4));o=len(data);data.extend(x);vv={'buffer':0,'byteOffset':o,'byteLength':len(x)}
  if target:vv['target']=target
  d['bufferViews'].append(vv);return len(d['bufferViews'])-1
 al=Image.open(BASE.parents[1]/'assets/metro/station_surfaces'/f'{style}.png').convert('RGB').crop((256,0,512,256))
 # Material tint carries base hue; the shared art supplies finish, grain, pitting, and glaze at a readable scale.
 l=np.array(al.convert('L')).astype(float);gray=np.uint8(np.clip(204+(l-np.median(l))*.70,95,250))
 im=Image.fromarray(gray,'L').convert('RGB');buff=io.BytesIO();im.save(buff,format='PNG');d['images'].append({'bufferView':view(buff.getvalue()),'mimeType':'image/png'})
 def acc(a,typ,component,target,bounds=False):
  out={'bufferView':view(a.tobytes(),target),'componentType':component,'count':len(a),'type':typ}
  if bounds:out.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
  d['accessors'].append(out);return len(d['accessors'])-1
 tris=0
 for name,allm in old.items():
  vm=[];indices=[];base=0
  for v,n,uv,ix in allm:
   vm.append(np.column_stack((v,n,uv)));indices.append(ix.astype('uint32')+base);base+=len(v)
  verts,inv=np.unique(np.vstack(vm),axis=0,return_inverse=True)
  ix=inv[np.concatenate(indices)].astype('<u2' if len(verts)<65536 else '<u4')
  v,n,uv=np.split(verts,[3,6],axis=1);m=mat_list[name]
  if name.rsplit('_',1)[1] in ('face','body','dark','accent'):m['pbrMetallicRoughness']['baseColorTexture']={'index':0}
  m['doubleSided']=False
  d['materials'].append(m)
  att={'POSITION':acc(v.astype('<f4'),'VEC3',5126,34962,True),'NORMAL':acc(n.astype('<f4'),'VEC3',5126,34962),'TEXCOORD_0':acc(uv.astype('<f4'),'VEC2',5126,34962)}
  d['meshes'][0]['primitives'].append({'mode':4,'material':len(d['materials'])-1,'attributes':att,'indices':acc(ix,'SCALAR',5123 if ix.itemsize==2 else 5125,34963)});tris+=len(ix)//3
 d['buffers'][0]['byteLength']=len(data);data.extend(b'\0'*(-len(data)%4));s=json.dumps(d,separators=(',',':')).encode();s+=b' '*(-len(s)%4)
 path=OUT/f'{style}_{route}.glb';path.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(s)+len(data),len(s),0x4e4f534a)+s+struct.pack('<II',len(data),0x004e4942)+data)
 print(style,route,parts,tris,len(old),path.stat().st_size)
if __name__=='__main__':
 for m in sorted(WORK.glob('*_batches.txt')):
  s,r,_=m.stem.split('_');pack(s,r)
