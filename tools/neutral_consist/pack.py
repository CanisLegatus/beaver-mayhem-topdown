"""Pack only Sculta-produced triangles. GLB source paths/transforms remain authoritative.
Output JSON is temporary; the headless Godot step creates the 5 runtime .res files."""
import json,struct,sys,pathlib,math
import numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageFont
D=pathlib.Path(sys.argv[1]); palette=['577b74','cbb383','754c37','464943','425159','9d6a49','687476','854d42','aeb2a2','57594a','c8af84','86774d','ad923c','d4c199','986b58','393d3a']
R=np.random.default_rng(411)
def noise(n):
 b=Image.fromarray(R.integers(0,255,(n,n),dtype=np.uint8)).resize((256,256),Image.Resampling.BICUBIC)
 return (np.array(b,dtype=float)-127)/127
atlas=Image.new('RGB',(1024,1024))
for k,hexcol in enumerate(palette):
 col=np.array(list(bytes.fromhex(hexcol)),float)
 y,x=np.mgrid[0:256,0:256]; n1,n2,n3=noise(6),noise(24),noise(87)
 rng=np.random.default_rng(176+k)
 jitter=rng.normal(0,3.8,(256,256))
 weather=.46*n1+.35*n2+.19*n3
 if k in [0,1,2,4,5,6,8,15]:
  # oxidised enamel with discoloured salt margins, streaks and dark orange chipped cores.
  # Border rim appears less regularly through two independent noise fields.
  streak=np.array(Image.fromarray((rng.normal(115,30,(7,125)).clip(0,255)).astype('uint8')).resize((256,256),Image.Resampling.BICUBIC),float)
  weather+=(streak-115)/390
  rim=(np.exp(-np.minimum(x,255-x)/6)+np.exp(-np.minimum(y,255-y)/10))*.16
  weather+=rim; mask=((weather-.22)*4).clip(0,1) if k!=8 else ((weather-.42)*2).clip(0,.35)
  rust=np.array([129.,74.,44.])[None,None,:]+np.expand_dims(30*n2+14*n3,2)
  rgb=col[None,None,:]*(1+(.085*n1+.065*n2)[:,:,None])+jitter[:,:,None]
  rgb=rgb*(1-mask[:,:,None])+rust*mask[:,:,None]
 elif k==3:
  # Weathered rubber floor, paired shallow diamond plate grooves.
  ridge=(((x+2*y)%37<3)&((x-2*y)%31<17)) | (((x-2*y)%37<3)&((x+2*y)%31<17))
  rgb=col+(14*n1+10*n2+16*ridge+jitter)[:,:,None]
 elif k==7:
  seam=((x%64<2)|(y%87<2));rgb=col+(8*n1+12*n2-22*seam+4*((x+y)%3==0)+jitter)[:,:,None]
 else:rgb=col+(13*n1+10*n2+6*n3+jitter)[:,:,None]
 patch=Image.fromarray(np.uint8(rgb.clip(0,255)))
 draw=ImageDraw.Draw(patch)
 if k in [0,1,5,6]:
  for _ in range(22 if k!=6 else 10):
   xx=int(rng.integers(6,250));yy=int(rng.integers(6,240));h=int(rng.integers(2,20))
   draw.line((xx,yy,xx+int(rng.integers(-2,3)),yy+h),fill=tuple(int(c*.65)for c in col),width=1)
 if k in [12,14]:
  # Art-directed lettering with scratches, bolt holes and a route schematic.
  panel=Image.new('RGB',(480,128),(194,173,130) if k==12 else (43,73,71));dr=ImageDraw.Draw(panel)
  def font(n):return ImageFont.truetype("DejaVuSansCondensed-Bold.ttf",n)
  ink=(51,57,51) if k==12 else (224,199,147)
  dr.rounded_rectangle((5,5,474,122),radius=8,outline=ink,width=3)
  for a in [13,466]:
   for b in [14,113]:dr.ellipse((a-2,b-2,a+2,b+2),fill=(59,54,49))
  if k==14:
   dr.text((30,16),"ДЕПО  •  017",font=font(48),fill=ink)
   dr.text((31,77),"МУНИЦИПАЛЬНАЯ ЛИНИЯ",font=font(21),fill=ink)
   for a in range(359,447,17):dr.line((a,91,a+22,32),fill=(177,133,81),width=7)
  else:
   dr.text((30,13),"ОКРУЖНАЯ  /  СХЕМА ЛИНИИ",font=font(23),fill=ink)
   dr.line([(34,74),(148,74),(171,57),(213,57),(244,80),(424,80)],fill=(109,63,45),width=5)
   for a,b in [(46,74),(105,74),(193,57),(261,80),(333,80),(415,80)]:
    dr.ellipse((a-6,b-6,a+6,b+6),fill=(220,202,162),outline=ink,width=2)
   dr.text((33,91),"ДЕПО",font=font(15),fill=ink);dr.text((355,95),"ПУСТОШЬ",font=font(15),fill=ink)
  for _ in range(342):
   a=int(rng.integers(10,470));b=int(rng.integers(6,123));dr.line((a,b,a+int(rng.integers(1,6)),b+1),fill=(123,105,82),width=1)
  patch=panel.resize((248,248),Image.Resampling.LANCZOS)
  q=Image.new("RGB",(256,256));q.paste(patch,(4,4));patch=q
 # 4px padded borders for old shared finish shader.
 atlas.paste(patch,(256*(k%4),256*(k//4)))
atlas.save(D/'neutral_atlas.png')
def faces(path):
 data=path.read_bytes();dl=struct.unpack_from('<I',data,12)[0];g=json.loads(data[20:20+dl]);b=data[28+dl:]
 def acc(index):
  a=g['accessors'][index];v=g['bufferViews'][a['bufferView']];ty={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']];n={'SCALAR':1,'VEC3':3}[a['type']]
  return np.frombuffer(b,dtype=ty,count=a['count']*n,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
 groups=[dict(p=[],n=[],uv=[],uv2=[],c=[],i=[])for _ in range(3)]
 for node in g['nodes']:
  if 'mesh' not in node:continue
  assert 'matrix' not in node
  qx,qy,qz,qw=node.get('rotation',[0,0,0,1]);rot=np.array([[1-2*qy*qy-2*qz*qz,2*qx*qy-2*qz*qw,2*qx*qz+2*qy*qw],[2*qx*qy+2*qz*qw,1-2*qx*qx-2*qz*qz,2*qy*qz-2*qx*qw],[2*qx*qz-2*qy*qw,2*qy*qz+2*qx*qw,1-2*qx*qx-2*qy*qy]])
  scale=np.array(node.get('scale',[1,1,1]))
  for item in g['meshes'][node['mesh']]['primitives']:
   mat=g['materials'][item['material']]['name'];slot=1 if mat=='glass' else 2 if mat=='screen' else 0
   mid=int(mat[1:])if slot==0 else 0;G=groups[slot]
   a=item['attributes'];p=(acc(a['POSITION'])*scale)@rot.T+np.array(node.get('translation',[0,0,0]))
   n=(acc(a['NORMAL'])/scale)@rot.T;n/=np.linalg.norm(n,axis=1)[:,None];idx=acc(item['indices']).reshape(-1,3)[:,[0,2,1]]+len(G['p'])//3
   # Planar mapping is in consist-space, so oxide patches continue across plates without mirrored repetition.
   uv=np.empty((len(p),2));axis=abs(n).argmax(1)
   for i in range(len(p)):
    u,v=((p[i,2],p[i,1])if axis[i]==0 else (p[i,0],p[i,2])if axis[i]==1 else (p[i,0],p[i,1]))
    uv[i]=[u*.53+.36,-v*.53+.12]
   if mid in [12,14]:
    a0=p.min(0);span=np.maximum(p.max(0)-a0,1e-5);uv[:,0]=np.clip((p[:,0]-a0[0])/span[0],.001,.999);uv[:,1]=np.clip(1.-(p[:,1]-a0[1])/span[1],.001,.999);uv[n[:,2]<0,0]=1.-uv[n[:,2]<0,0]
   tint=(.88+.12*np.clip((p[:,1]+.3)/2.9,0,1))*(.97+.03*np.sin(p[:,0]*1.3))
   if slot: tint=tint*0+.59 if slot==1 else tint*0+.9
   color=np.column_stack([tint*(.81 if slot==1 else 1),tint,tint*(.93 if slot==1 else 1),np.full(len(p),.65 if slot==1 else .78)])
   for key,val,prec in [('p',p,5),('n',n,5),('uv',uv,4),('uv2',np.tile([mid,.23 if mid%16 in [0,1,2,6,8] else .06],(len(p),1)),3),('c',color,3)]:
    G[key]+=np.round(val.flatten(),prec).tolist()
   G['i']+=idx.flatten().tolist()
 return [g for g in groups if g['i']]
for part in ['Pioneer','Service','Door','Gangway']:
 groups=faces(D/(part+'.glb'))
 with (D/(part+'.json')).open('w')as f:json.dump(groups,f,separators=(',',':'))
 print(part,sum(len(g['i'])//3 for g in groups),'triangles',len(groups),'surfaces')
