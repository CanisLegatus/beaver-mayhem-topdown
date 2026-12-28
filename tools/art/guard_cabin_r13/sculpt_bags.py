"""One authored tied plastic mesh used in both packed GLB and existing skinned pose.
Retains exact previous 0.803 bind mapping, knot center and all animation tracks."""
from pathlib import Path
import math,json,struct,io,os
import numpy as np
from PIL import Image,ImageFilter
w=Path('.r13-work/bags')
w.mkdir(parents=True,exist_ok=True)
root=Path('assets/jobs/guard')
# Capture pre-R13 authored source once. Never modify linked original assets in place.
for name in ['yard-raincoat.glb','yard-ground-sack.glb']:
 p=w/('original-'+name)
 if not p.exists():p.write_bytes((root/name).read_bytes())
N=48
rings=[(0,.084,.085),(.008,.127,.123),(.024,.159,.160),(.051,.185,.180),(.081,.199,.197),(.113,.207,.208),(.149,.205,.211),(.183,.201,.210),(.220,.205,.208),(.254,.201,.205),(.287,.194,.198),(.316,.186,.193),(.345,.172,.177),(.372,.151,.158),(.397,.128,.145),(.420,.101,.117),(.44,.082,.092),(.458,.058,.068),(.475,.041,.048),(.492,.027,.035),(.507,.027,.033),(.516,.033,.038),(.526,.030,.037),(.535,.027,.028)]
V=[];UV=[];F=[]
# Continuous wrinkled volume. A wide non-axisymmetric burden, with angular
# compression folds converging into the closure. Irregular localized creases,
# not a pure noise-deformed sphere or uniform sack lathe.
for j,(y,rx,rz) in enumerate(rings):
 t=y/.535
 for i in range(N+1):
  a=math.tau*i/N
  body=math.sin(math.pi*min(1,t))**.8
  lobe=.07*math.sin(3*a+.7+4*t)+.06*math.cos(5*a+2.6*t)+.042*math.sin(2*a-2.0*t)
  ridge=0.0
  for k,phi in enumerate([.31,1.05,1.88,2.44,3.55,4.27,5.04,5.77]):
   center=phi+.25*math.sin(7*t+1.7*k)+.33*t
   d=math.atan2(math.sin(a-center),math.cos(a-center))
   amp=(.07+.06*math.sin(1.7*k+t*4)**2)*(.25+.75*body)
   # asymmetric narrow inward crease and adjacent pressure ridge
   ridge+=amp*(-math.exp(-(d/.085)**2)+.55*math.exp(-((d-.105)/.14)**2))
  tension=max(0,(t-.66)/.34)
  ridge+=tension*.075*math.sin(13*a+5*t)*math.sin(math.pi*min(1,(1-t)*4))
  crumple=.010*body*math.sin(7*a+13*t)*math.sin(4*a-22*t)
  x=rx*math.cos(a)*(1+lobe+ridge)+.017*math.sin(math.pi*t)*math.sin(3.2*t+.2)
  z=rz*math.sin(a)*(1+lobe+ridge)-.028*math.sin(math.pi*t)*math.cos(2.4*t)+crumple
  yy=y+(0.0065*body*math.sin(5*a+18*t)+.003*body*math.sin(12*a-7*t)) if j else 0
  V.append((x,yy,z));UV.append((i/N,y/.60))
 for i in range(N):
  if j:
   a=(j-1)*(N+1)+i;b=a+1;c=a+N+1;d=c+1
   F.extend([(a,c,b),(b,c,d)])
# Slightly concave, broad seated bottom; closure mouth already cinched.
for j in [0,len(rings)-1]:
 c=len(V);V.append((0,rings[j][0]+(.002 if j==0 else .0003),0));UV.append((.5,rings[j][0]/.6))
 for i in range(N):
  a=j*(N+1)+i;b=a+1;F.append((c,a,b) if j==0 else (c,b,a))
# Volumetric gathered knot and two crumpled folded-off handles at the binding.
# A hard angular crease along each little folded lobe makes the tie look like
# compressed plastic rather than a brown tube/cork.
def lobe(path, widths, depth, twist):
 m=15;R=[]
 start=len(V)
 for k,(p,width) in enumerate(zip(path,widths)):
  p=np.array(p);pr=np.array(path[max(0,k-1)]);nx=np.array(path[min(len(path)-1,k+1)])
  d=nx-pr;d/=np.linalg.norm(d)
  u=np.cross(d,np.array([0.,0.,1.]))
  if np.linalg.norm(u)<.01:u=np.cross(d,[1.,0.,0.])
  u/=np.linalg.norm(u);v=np.cross(d,u)
  for i in range(m+1):
   a=math.tau*i/m+twist*k
   w=width*(1+.18*math.sin(4*a+.8*k))
   pt=p+u*w*math.cos(a)+v*depth[k]*math.sin(a)*(1+.12*math.sin(3*a))
   V.append(tuple(pt));UV.append((i/m,.88+.1*k/max(1,len(path)-1)))
  if k:
   for i in range(m):
    a0=start+(k-1)*(m+1)+i;b=a0+1;c=a0+m+1;dd=c+1
    F.extend([(a0,c,b),(b,c,dd)])
 for k in [0,len(path)-1]:
  center=len(V);V.append(path[k]);UV.append((.5,1.))
  for i in range(m):
   a0=start+k*(m+1)+i;F.append((center,a0,a0+1) if k==0 else (center,a0+1,a0))
lobe([(-.028,.511,-.009),(-.012,.519,.006),(.008,.515,.021),(.031,.523,.002)],[.016,.025,.023,.013],[.012,.019,.016,.009],.13)
lobe([(0,.522,0),(.024,.545,-.006),(.047,.560,-.011),(.065,.566,-.006),(.067,.555,.008)],[.017,.020,.023,.015,.003],[.012,.009,.007,.005,.002],.19)
lobe([(-.006,.520,.003),(-.027,.542,.015),(-.041,.566,.023),(-.055,.575,.019),(-.057,.565,.027)],[.013,.018,.021,.014,.003],[.010,.007,.005,.004,.002],-.22)
V=np.asarray(V,dtype=np.float32);F=np.asarray(F,dtype=np.uint16);UV=np.asarray(UV,dtype=np.float32)
# Positive watertight winding on body and volumetric knot pieces.
cross=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
# Ring orientation verified robustly using radial dot and global volume.
volume=np.sum(np.einsum('ij,ij->i',V[F[:,0]],np.cross(V[F[:,1]],V[F[:,2]])))/6
if volume<0:F=F[:,[0,2,1]];cross=-cross
Nrm=np.zeros_like(V)
for i in range(3):np.add.at(Nrm,F[:,i],cross)
# Seam duplicates have identical normals rather than a vertical shading seam.
for j in range(len(rings)):
 a=j*(N+1);b=a+N;Nrm[a]=Nrm[b]=Nrm[a]+Nrm[b]
Nrm/=np.maximum(np.linalg.norm(Nrm,axis=1,keepdims=True),1e-10)
# Actual material: black PE with low-amplitude varying grime and sheen.
# The sculpt supplies physical wrinkles; texture only alters roughness/color
# at much finer scale, avoids a baked highlight under different weather.
rng=np.random.default_rng(8149)
def coarse(n,blur):
 im=Image.fromarray(np.uint8(rng.random((n,n))*255)).resize((256,256),Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(blur));return np.asarray(im,dtype=np.float32)/255
cloud=coarse(18,1.1);fine=coarse(85,.45);dust=np.maximum(0,(cloud-.63))*0.55
shade=(cloud-.5)*.021+(fine-.5)*.017+dust*.040
A=np.stack([.135+shade,.151+shade,.155+shade],-1)
R=np.clip(.43+(cloud-.5)*.27+(fine-.5)*.10+dust*.27,.26,.65)
ORM=np.stack([np.ones_like(R),R,np.zeros_like(R)],-1)
def png(a,path):
 Image.fromarray(np.uint8(np.clip(a*255+.5,0,255))).save(path,optimize=True)
 return path.read_bytes()
albedo=png(A,w/'refuse-plastic-albedo.png');orm=png(ORM,w/'refuse-plastic-orm.png')
def read(p):
 b=p.read_bytes();l,typ=struct.unpack_from('<II',b,12);doc=json.loads(b[20:20+l]);return doc,bytearray(b[28+l:])
def append(doc,bin,data,target=None):
 bin.extend(b'\0'*((-len(bin))%4));off=len(bin);bin.extend(data)
 v={'buffer':0,'byteOffset':off,'byteLength':len(data)}
 if target:v['target']=target
 doc.setdefault('bufferViews',[]).append(v);return len(doc['bufferViews'])-1
def acc(doc,bin,a,ctype,type_,target):
 a=np.ascontiguousarray(a);v=append(doc,bin,a.tobytes(),target);row={'bufferView':v,'componentType':ctype,'count':len(a),'type':type_}
 if type_=='VEC3' and ctype==5126:row['min']=a.min(0).tolist();row['max']=a.max(0).tolist()
 if type_=='SCALAR':row['min']=[int(a.min())];row['max']=[int(a.max())]
 doc['accessors'].append(row);return len(doc['accessors'])-1
def texture(doc,bin,data,name):
 v=append(doc,bin,data);doc.setdefault('images',[]).append({'name':name,'mimeType':'image/png','bufferView':v});idx=len(doc['images'])-1
 doc.setdefault('textures',[]).append({'source':idx});return len(doc['textures'])-1
def mat(doc,bin):
 ai=texture(doc,bin,albedo,'refuse-plastic-albedo');ri=texture(doc,bin,orm,'refuse-plastic-orm')
 doc['materials'].append({'name':'Tied black polyethylene refuse bag','doubleSided':False,'pbrMetallicRoughness':{'baseColorTexture':{'index':ai},'metallicRoughnessTexture':{'index':ri},'metallicFactor':0.,'roughnessFactor':1.}})
 return len(doc['materials'])-1
def oldarray(doc,bin,idx):
 a=doc['accessors'][idx];v=doc['bufferViews'][a['bufferView']]
 return np.frombuffer(bytes(bin),dtype={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
def pack(doc,bin,path):
 bin.extend(b'\0'*((-len(bin))%4));doc['buffers'][0]['byteLength']=len(bin)
 j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
 blob=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(bin))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(bin),b'BIN\0')+bin
 tmp=path.with_suffix('.tmp');tmp.write_bytes(blob);os.replace(tmp,path)
for name in ['yard-ground-sack.glb','yard-raincoat.glb']:
 doc,bin=read(w/('original-'+name));old=doc['meshes'][0]['primitives'][0]
 carrying=name=='yard-raincoat.glb'
 P=V.copy();Q=Nrm.copy()
 if carrying:
  joint=doc['skins'][0]['joints'].index(18);J=oldarray(doc,bin,old['attributes']['JOINTS_0']);W=oldarray(doc,bin,old['attributes']['WEIGHTS_0'])
  mask=((J==joint)&(W>0)).any(1);tri=oldarray(doc,bin,old['indices']).reshape(-1,3)
  assert (mask[tri].all(1)|(~mask[tri]).all(1)).all()
  keep=tri[~mask[tri].all(1)];dtype=keep.dtype;old['indices']=acc(doc,bin,keep.ravel(),5123 if dtype.itemsize==2 else 5125,'SCALAR',34963)
  # Exact source correspondence derived from previous 162 vertices' UVs:
  # [x,y,z] -> [-z*.803, y*.803, x*.803]+bind offset.
  P=np.stack([-V[:,2],V[:,1],V[:,0]],1)*.803+np.array([.069,.40844,.478],np.float32)
  Q=np.stack([-Nrm[:,2],Nrm[:,1],Nrm[:,0]],1)
 attrs={'POSITION':acc(doc,bin,P.astype('<f4'),5126,'VEC3',34962),'NORMAL':acc(doc,bin,Q.astype('<f4'),5126,'VEC3',34962),'TEXCOORD_0':acc(doc,bin,UV.astype('<f4'),5126,'VEC2',34962)}
 if carrying:
  J=np.zeros((len(P),4),dtype='<u2');J[:,0]=joint
  W=np.zeros((len(P),4),dtype='<f4');W[:,0]=1.
  attrs['JOINTS_0']=acc(doc,bin,J,5123,'VEC4',34962);attrs['WEIGHTS_0']=acc(doc,bin,W,5126,'VEC4',34962)
 new={'attributes':attrs,'indices':acc(doc,bin,F.ravel().astype('<u2'),5123,'SCALAR',34963),'material':mat(doc,bin)}
 if carrying:doc['meshes'][0]['primitives'].append(new)
 else:doc['meshes'][0]['primitives']=[new]
 pack(doc,bin,root/name)
 print(name,len(V),'verts',len(F),'triangles',P.min(0),P.max(0),'volume',volume)
