"""Pack exact Sculta GLB geometry into one draw surface per material class.
Sculta instances become baked vertex/index buffers; Godot keeps each coach as a shared mesh.
No geometry is invented here. Requires Python 3, numpy, Pillow."""
from pathlib import Path
import struct,json,math,sys
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
W=Path(sys.argv[1])
def srgb(a):return np.where(a<.0031308,12.92*a,1.055*np.power(a,1/2.4)-.055)
tiles={'iron':0,'obsidian':1,'plum':2,'gilt':3,'patina':4,'bonefacade':15,'browbone':15,'pored_bone':13,'tarnished':3,'foundry':1,'lignite':13,'long_enamel':15,'pored_enamel':15,'flamesheet':13,'smouldering':11,'hot_lip':12,'red_lip':11,'smoke':13,'battleflag':9,'bone':5,'tooth':5,'charbone':15,'jawbone':15,'blacktooth':15,'sanguine':9,'stone':6,'slate':7,'tile':8,'wine':9,'wax':10,'ember':11,'core':12,'abyss':13,'screen':14,'glass':15}
# Fine external fittings are subpixel before the silhouette, doors, cab or aisle
# change. Keep casts, fangs, eyes, banners, grate bars and lantern cases at all LODs.
DISTANT_OMIT={
 'cut_fissures','cheek_link','arch_chain','forged_bolt','shoulder_plates_rivets',
 'buffer_rivets','heel_of_grate_bar','tube_forged_socket','standard_emblem_socket',
 'standard_emblem','vessel_standard_trim','orbital_cinders','lantern_lattice',
 'rubbed_grate_edges','grate_coke','keeper_eye','hourglass_frame','hooded_arms',
 'shoulder_plate_brass',
}
def build(name):
 b=(W/(name+'.glb')).read_bytes();jlen=struct.unpack_from('<I',b,12)[0];d=json.loads(b[20:20+jlen]);buf=b[28+jlen:]
 def acc(ii):
  a=d['accessors'][ii];v=d['bufferViews'][a['bufferView']];return np.frombuffer(buf,np.dtype({5121:'<u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]),count=a['count']*{'SCALAR':1,'VEC3':3,'VEC2':2}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
 surfaces=[[[],[],[],[],[],[]] for _ in range(4)]
 lod=[]
 for node in d['nodes']:
  assert not any(k in node for k in ('matrix','children')),node
  x,y,z,w=node.get('rotation',[0,0,0,1]);R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]);S=np.array(node.get('scale',[1,1,1]))
  for p in d['meshes'][node['mesh']]['primitives']:
   m=d['materials'][p['material']];mn=m['name'];chan=1 if mn=='glass' else 2 if mn=='screen' else 3 if mn in ('smoke','flamesheet') else 0
   A=surfaces[chan];V=(acc(p['attributes']['POSITION'])*S)@R.T+np.array(node.get('translation',[0,0,0]));N=(acc(p['attributes']['NORMAL'])/S)@R.T;N/=np.maximum(1e-8,np.linalg.norm(N,axis=1))[:,None];I=acc(p['indices']).reshape(-1,3)[:,::-1 if np.prod(S)>0 else 1] # Godot clockwise
   I=I.astype(np.int32)+len(A[0])//3
   tag=node['name'].rsplit('_',1)[0]
   if name=='Pioneer' and chan==0 and tag not in DISTANT_OMIT:
    # Preserve the left/right fire shape, reduce its densest hidden tongues.
    serial=int(node['name'].rsplit('_',1)[1])
    if tag not in {'furnace_glow','socket_fire'} or serial%3==0:lod.extend(I.reshape(-1).tolist())
   cn=np.abs(N).argmax(axis=1);uv=np.zeros((len(V),2))
   uv[cn==0]=V[cn==0][:,[2,1]];uv[cn==1]=V[cn==1][:,[0,2]];uv[cn==2]=V[cn==2][:,[0,1]]
   if mn=='screen':
    uv[:,0]=(V[:,2]+.75)/1.50;uv[:,1]=1-(V[:,1]-.905)/.39
   else:uv*=.92 if mn in ('wine','tile','stone') else .61
   pr=m['pbrMetallicRoughness'];color=np.clip(srgb(np.array(pr['baseColorFactor'][:3])),0,1)
   noise=1+np.sin(V[:,0]*3+V[:,2]*1.7+V[:,1]*4)*.009
   if node['name'].startswith(('bone_facade','heavy_frowning_brow','prominent_cheekbone')):
    ap=np.abs(V[:,2]);sockets=np.exp(-((ap-.76)*3.35)**2-((V[:,1]-2.08)*3.09)**2)
    nasal=np.exp(-(ap*5.2)**2-((V[:,1]-1.56)*3.15)**2)
    edge=np.clip((V[:,0]+10.41)*2.1,0,1)
    noise*=np.clip(1.0-.49*sockets-.42*nasal-.09*edge+.055*np.sin(V[:,1]*11.6+V[:,2]*9),.42,1.0)
   colors=np.clip(noise[:,None]*color,0,1)
   if chan==3:colors[:,1]=float(mn=='flamesheet')
   alpha=np.full((len(V),1),pr.get('roughnessFactor',.5) if chan==0 else .44)
   uv2=np.tile([tiles[mn]+(80 if mn=='smouldering' else 64 if mn in ('hot_lip','red_lip') else 16 if mn in ('ember','core') else 0),pr.get('metallicFactor',0)],(len(V),1))
   for arr,values in zip(A,[V,N,np.c_[colors,alpha],uv,uv2,I]):arr.extend(values.reshape(-1).tolist())
 with (W/(name+'.buf')).open('wb') as f:
  groups=[a for a in surfaces if a[0]]; f.write(struct.pack('<I',len(groups)))
  for group in groups:
   vlen=len(group[0])//3;ilen=len(group[-1]);lite=lod if group is surfaces[0] else [];f.write(struct.pack('<III',vlen,ilen,len(lite)))
   for i,arr in enumerate(group):f.write(np.array(arr,dtype='<u4' if i==5 else '<f4').tobytes())
   if lite:f.write(np.array(lite,dtype='<u4').tobytes())
 print(name,len(d['nodes']),'components;',sum(len(x[-1]) for x in surfaces)//3,'triangles;',sum(len(x[0])//3 for x in surfaces),'vertices')
 if lod:print(name,'native screen LOD',len(lod)//3+sum(len(x[-1]) for x in surfaces[1:])//3,'triangles')
for name in ['Pioneer','Service','Door','Gangway']:build(name)
g=np.random.default_rng(74403);atlas=Image.new('RGB',(1024,1024))
for t in range(16):
 n=256;Y,X=np.mgrid[:n,:n]
 def nfield(k):return np.asarray(Image.fromarray(g.integers(30,240,(k,k),dtype=np.uint8)).resize((n,n),Image.Resampling.BICUBIC),float)/255-.50
 noise=nfield(8)*18+nfield(32)*12+g.normal(0,2.4,(n,n))
 val=np.clip(241+noise,0,255)
 if t in [5,6,7]:val-=np.maximum(0,(np.cos(X*.032+np.sin(Y*.030)*1.5+nfield(8)*1.5+Y*.018)-.94)*530)
 if t in [0,1,3,4]:val-=np.maximum(0,np.cos(Y*.72+X*.025)-.78)*22
 if t==8:
  val-=np.minimum(1,abs((X+Y+(Y//128)*24)%128-64)<2)*62
  val-=np.minimum(1,abs((X-Y)%128-64)<2)*62
 if t==9:
  val-=((X%6==0)|(Y%6==0))*17
  val-=np.asarray((abs((X%64)-32)+abs((Y%64)-32)>56))*12
 if t==15:
  coarse=nfield(7);micro=nfield(48)
  val-=8+coarse*36+micro*20
  pit=np.asarray(Image.fromarray(g.integers(10,255,(100,100),dtype=np.uint8)).resize((n,n),Image.Resampling.BICUBIC),float)
  val-=np.maximum(0,48-pit)*2.1
  hair=np.cos(X*.056+Y*.018+nfield(12)*1.1);val-=np.maximum(0,hair-.975)*455
 if t in [11,12]: val[:]=251
 im=Image.fromarray(np.uint8(np.clip(val,0,255))).convert('RGB');atlas.paste(im,(t%4*256,t//4*256))
atlas.save(W/'atlas.png')
