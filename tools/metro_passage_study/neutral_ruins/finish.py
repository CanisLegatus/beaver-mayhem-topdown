"""Paint original PBR finishes directly on the native solids; shared sources deduped per surface. No external bitmaps."""
from pathlib import Path
import numpy as np,math,random,io,os,json,struct,sys,hashlib
from PIL import Image,ImageDraw,ImageFilter,ImageFont
P=Path(__file__).parent; S=Path(os.environ['RUIN_STAGE']);OUT=Path(os.environ.get('RUIN_OUT',S/'models'));OUT.mkdir(parents=True,exist_ok=True)
sys.path.insert(0,str(P.parent));import hull
# Closed shell, critical outline, traffic plane and cash-desk remain unconditionally signed off as master.
hull.PROTECT+=('solid_stringer','concrete_stair_backing','vault_','upper_transom','platform_end','side_gallery','tunnel_','spandrel_fan','bore_segment','ballast_return','central_spine','track_soffit','concrete_substrate','municipal_dado','enameled_belt','concrete_haunch','pavement_bed','soffit','side_dado','side_plaster','door_lintel','ribbed_step','step_hem','escalator_sides','shaft_roof','coffered_ceiling','warning_nose','ballast','rolled_rail','kiosk_chest','kiosk_hood','lettering','fissured_pane','split_pressure_pipe')
C={'tile':(132,150,137),'concrete':(120,119,107),'floor':(113,108,90),'metal':(123,94,67),'iron':(58,62,55),'wet':(54,58,43),'sick':(121,107,61),'debris':(159,137,101),'paint':(68,107,100),'light':(199,226,194),'amber':(236,156,76),'glass':(50,96,79),'sign':(168,155,113),'booth':(163,176,154)}
C.update(sludge=(85,78,56),notice=(170,159,117),tag=(85,91,79))
def noise(r,sz,N):
 a=r.normal(125,40,(sz,sz)).clip(0,255).astype('uint8');return (np.array(Image.fromarray(a).resize((N,N),Image.Resampling.BICUBIC)).astype('f')-125)/40
def tex(k):
 n=512 if k not in ('booth','sign') else 768
 seed=204+sum(ord(x) for x in k);r=np.random.default_rng(seed);rr=random.Random(seed)
 a=noise(r,8,n);b=noise(r,32,n);d=noise(r,105,n);dust=r.normal(0,1,(n,n))
 br=a*5.2+b*4+d*3.1+dust*2.7
 rgb=np.array(C[k])[None,None,:]+br[:,:,None]
 if k in ('floor','tile','concrete','paint','metal','iron','debris'):
  xx,yy=np.meshgrid(np.arange(n),np.arange(n));t=(np.abs(b*.38+a*.65+d*.18))
  rgb-=((.7+np.maximum(0,(a+.46))**2*11)+np.maximum(-b-.2,0)*5.5)[:,:,None]*np.array([.50,.80,1.00])
  if k in ('metal','iron','paint'):
   mask=np.clip((t-.96)*1.5,0,.92)[:,:,None];rgb=rgb*(1-mask)+(np.array([114,68,39])+br[:,:,None]*1.3)*mask
  if k=='floor':
   step=n//4;sep=np.minimum(xx%step,yy%step);rgb[sep<2]*=.48;rgb[(sep>=2)&(sep<4)]*=.78
   for i in range(50):
    cx,cy=rr.randrange(n),rr.randrange(n);rrr=rr.uniform(.7,3.8);rgb[(xx-cx)**2+(yy-cy)**2<rrr*rrr]*=rr.uniform(.42,.82)
  if k=='tile':
   cellw=n//8;cellh=n//12;ix=xx//cellw;iy=yy//cellh;sep=np.minimum(xx%cellw,yy%cellh);tilecolor=r.normal(1,.048,(14,9))
   rgb*=tilecolor[iy,ix,None];rgb[sep<2]*=.44;rgb[sep==2]*=1.12
 im=Image.fromarray(np.uint8(np.clip(rgb,0,255)),'RGB');dr=ImageDraw.Draw(im,'RGBA')
 if k in ('tile','concrete','paint'):
  for i in range(45):
   x=rr.randrange(n);y=rr.randrange(n);l=int(rr.paretovariate(1.7)*11)%120+5
   dr.line([(x,y),(x+rr.choice([-1,0,1]),y+l)],fill=(40,37,26,rr.randrange(14,48)),width=rr.choice([1,1,2]))
  for i in range(4):
   x=rr.randrange(n);y=rr.randrange(n);pts=[(x,y)]
   for _ in range(rr.randrange(4,9)):x+=rr.randint(-9,6);y+=rr.randint(1,10);pts.append((x,y))
   dr.line(pts,fill=(57,51,43,105),width=1)
 if k in ('notice','tag'):
  fontpath='/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf'
  if k=='notice':
   dr.rectangle((22,20,n-22,n-18),outline=(93,63,46),width=5)
   for yy,caption,sz in [(68,'АВАРИЙНАЯ',49),(133,'СЛУЖБА',61),(221,'ПРОХОД',65),(308,'ЗАКРЫТ',83),(416,'УЧАСТОК  07',38)]:
    dr.text((n//2,yy),caption,font=ImageFont.truetype(fontpath,sz),fill=(83,65,41),anchor='mm')
  else:
   # Three layered, original hand-drawn marks rather than repeated vector arrow icons.
   for ix in range(2):
    pts=[(21,341),(68,173),(139,119),(104,334),(87,397),(156,208),(220,164),(195,314),(235,357),(286,160),(335,201),(363,321),(401,194),(460,143),(412,340),(478,278)]
    pts=[(x+4*ix,y-5*ix) for x,y in pts];dr.line(pts,fill=(32,33,29) if ix==0 else (182,172,137),width=13 if ix==0 else 5,joint='curve')
   dr.arc((66,78,443,405),173,353,fill=(132,71,55),width=9)
   for i in range(12):
    xx=rr.randrange(52,452);yy=rr.randrange(222,340);dr.line((xx,yy,xx+1,yy+rr.randrange(9,65)),fill=(47,46,36),width=2)
  for _ in range(660):
   x=rr.randrange(n);y=rr.randrange(n);dr.line((x,y,x+rr.randrange(1,8),y+rr.randrange(0,3)),fill=(108,103,84,135),width=rr.choice([1,1,3]))
 if k in ('sign','booth'):
  # Sign is sampled once across physical board; load known Cyrillic typeface.
  im=im.resize((768,128));dr=ImageDraw.Draw(im,'RGBA')
  dr.rounded_rectangle((4,4,763,123),radius=10,outline=(40,69,60),width=4)
  font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf',61)
  dr.text((384,66),'БЮРО НАХОДОК' if k=='sign' else 'КАССА  № 2',fill=(30,54,49),font=font,anchor='mm')
  for i in range(310):
   x=rr.randrange(768);y=rr.randrange(128);dr.line((x,y,x+rr.randrange(1,8),y+rr.randrange(0,2)),fill=(109,91,67,180),width=rr.choice([1,1,2]))
 # JPEG for coarse opaque colour. Shared sources generated deterministically, no costs from scene lights.
 buf=io.BytesIO();im.save(buf,format='JPEG',quality=78,optimize=True);return buf.getvalue()
texcache={k:tex(k) for k in C}
def glbin(j,bb,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];return np.frombuffer(bb,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*{'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
def model(key,src,base=False,remap=None):
 old={};nparts=0
 for file in src:
  inp=[(*hull.unpack(Path(file).read_bytes()),None)] if base else hull.inputs(Path(file))
  for j,bb,authored in inp:
   for nd in j['nodes']:
    for p in j['meshes'][nd['mesh']]['primitives']:
     name=j['materials'][p['material']]['name']
     if remap:name=remap.get(name,name)
     if base:name={'neutral_body':'concrete','neutral_face':'tile','neutral_dark':'iron','neutral_accent':'paint','neutral_brass':'metal','neutral_glow':'light','neutral_iron':'iron'}[name]
     v=glbin(j,bb,p['attributes']['POSITION']);nv=glbin(j,bb,p['attributes']['NORMAL']);ix=glbin(j,bb,p['indices']).ravel()
     # Sculta reuses identical geometry instances, e.g. the two opposite shell panels.
     # Hullyeah bakes some transforms but not untouched master pieces. Apply GLTF node TRS exactly once.
     if 'matrix' in nd: mat=np.array(nd['matrix']).reshape(4,4).T
     else:
      qx,qy,qz,qw=nd.get('rotation',(0,0,0,1));rot=np.array([[1-2*qy*qy-2*qz*qz,2*qx*qy-2*qz*qw,2*qx*qz+2*qy*qw],[2*qx*qy+2*qz*qw,1-2*qx*qx-2*qz*qz,2*qy*qz-2*qx*qw],[2*qx*qz-2*qy*qw,2*qy*qz+2*qx*qw,1-2*qx*qx-2*qy*qy]])
      mat=np.eye(4);mat[:3,:3]=rot@np.diag(nd.get('scale',(1,1,1)));mat[:3,3]=nd.get('translation',(0,0,0))
     v=(v@mat[:3,:3].T+mat[:3,3]).astype('f');nv=(nv@np.linalg.inv(mat[:3,:3])).astype('f');nv/=np.maximum(1e-8,np.linalg.norm(nv,axis=1,keepdims=True))
     x,y,z=v.T
     ax=np.argmax(np.abs(nv),axis=1);uv=np.stack([np.where(ax==0,z,x),np.where(ax==1,z,-y)],axis=1).astype('f')/3.2
     if name in ('sign','booth','notice','tag'):
      iu=1-(x-x.min())/max(.001,np.ptp(x)); iv=1-(y-y.min())/max(.001,np.ptp(y));uv=np.stack((iu,iv),axis=1)
     old.setdefault(name,[]).append((v,nv,uv,ix));nparts+=1
 d={'asset':{'version':'2.0','generator':'Sculta / Abandoned Metro'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0,'name':key}],'meshes':[{'primitives':[]}],'buffers':[{}],'bufferViews':[],'accessors':[],'materials':[],'textures':[],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':10497}],'images':[]}
 data=bytearray()
 def view(x,target=None):
  data.extend(b'\0'*(-len(data)%4));o=len(data);data.extend(x);vv={'buffer':0,'byteOffset':o,'byteLength':len(x)}
  if target:vv['target']=target
  d['bufferViews'].append(vv);return len(d['bufferViews'])-1
 def acc(a,typ,component,target,bounds=False):
  out={'bufferView':view(a.tobytes(),target),'componentType':component,'count':len(a),'type':typ}
  if bounds:out.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
  d['accessors'].append(out);return len(d['accessors'])-1
 tris=0
 for name,allm in old.items():
  vm=[];indices=[];offset=0
  for v,n,uv,ix in allm:vm.append(np.column_stack((v,n,uv)));indices.append(ix.astype('uint32')+offset);offset+=len(v)
  verts,inv=np.unique(np.vstack(vm),axis=0,return_inverse=True);ix=inv[np.concatenate(indices)].astype('<u2' if len(verts)<65536 else '<u4')
  v,n,uv=np.split(verts,[3,6],axis=1);img=len(d['images']);d['images'].append({'bufferView':view(texcache[name]),'mimeType':'image/jpeg'});d['textures'].append({'source':img,'sampler':0})
  mat={'name':name,'pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'baseColorTexture':{'index':img},'metallicFactor':.40 if name in ('iron','metal') else .09,'roughnessFactor':.23 if name in ('wet','glass') else (.58 if name in ('sick','tile','metal') else .9)}}
  if name=='light':mat['emissiveFactor']=[.56,.60,.44]
  if remap is not None:
   if name=='glow':mat['emissiveTexture']={'index':img};mat['emissiveFactor']=[.72,.72,.72]
   if name in ('iron','brass'):mat['pbrMetallicRoughness'].update(metallicFactor=.58,roughnessFactor=.48)
   if name=='glass':mat['pbrMetallicRoughness'].update(metallicFactor=.21,roughnessFactor=.21)
  d['materials'].append(mat);att={'POSITION':acc(v.astype('<f4'),'VEC3',5126,34962,True),'NORMAL':acc(n.astype('<f4'),'VEC3',5126,34962),'TEXCOORD_0':acc(uv.astype('<f4'),'VEC2',5126,34962)};d['meshes'][0]['primitives'].append({'mode':4,'material':img,'attributes':att,'indices':acc(ix,'SCALAR',5123 if ix.itemsize==2 else 5125,34963)});tris+=len(ix)//3
 d['buffers'][0]['byteLength']=len(data);path=OUT/(key+'.glb');path.write_bytes(hull.encode(d,bytes(data)));print(key,nparts,tris,len(old),path.stat().st_size,flush=True)
if __name__=='__main__':
 for path in sorted(S.glob('*_batches.txt')):model(path.stem.removesuffix('_batches'),path.read_text().splitlines())
 base=Path(os.environ['V3_MODELS'])
 for route in ('bridge','interchange','city'):model(route,[base/f'neutral_{route}.glb'],True)
