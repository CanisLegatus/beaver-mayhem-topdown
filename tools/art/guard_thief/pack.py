"""Pack only the native Sculta output and add continuous weights to BoneDry bind data."""
from io import BytesIO
from math import *
import os,struct,json,sys
far=os.environ.get("RAINCOAT_MOBILE")=="far"
wet_mode=os.environ.get("RAINCOAT_WET_EDGES")
edge_light=far and wet_mode=="2"
wet=far and wet_mode in {"1","2"}
import numpy as np
from PIL import Image,ImageFilter
def load(path):
 b=open(path,'rb').read();l=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+l]),b[28+l:]
raw,rb=load(sys.argv[1]);rig,ab=load(sys.argv[2])
tags={5121:'B',5123:'H',5125:'I',5126:'f'};dims={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def get(doc,b,n):
 a=doc['accessors'][n];v=doc['bufferViews'][a['bufferView']];off=v.get('byteOffset',0)+a.get('byteOffset',0);fmt='<'+tags[a['componentType']]*dims[a['type']];stride=v.get('byteStride',struct.calcsize(fmt))
 return [struct.unpack_from(fmt,b,off+i*stride) for i in range(a['count'])]
out=bytearray();views=[];acc=[]
def blob(data):
 out.extend(b'\0'*(-len(out)%4))
 i=len(views);views.append(dict(buffer=0,byteOffset=len(out),byteLength=len(data)));out.extend(data);return i
def put(vals,fmt,typ,extreme=False):
 vals=list(vals);f='<'+tags[fmt]*dims[typ];i=blob(b''.join(struct.pack(f,*v) for v in vals))
 a=dict(bufferView=i,componentType=fmt,type=typ,count=len(vals))
 if extreme:a.update(min=list(map(min,zip(*vals))),max=list(map(max,zip(*vals))))
 acc.append(a);return len(acc)-1
def lerp(a,b,t):return a+(b-a)*t
def sm(t):
 t=max(0.,min(1.,t));return t*t*(3-2*t)
skin=rig['skins'][0];nodes=rig['nodes'];jn=skin['joints'];orig_mesh=len(nodes)-1
joints={nodes[n]['name']:i for i,n in enumerate(jn)}
def append_joint(name,p):
 i=len(nodes);nodes.append(dict(name=name,translation=list(p)));nodes[0]['children'].append(i)
 joints[name]=len(jn);jn.append(i)
append_joint("sack_cloth",(.069,.826,.478))
append_joint("bag_cloth",(-.077,.985,.243))
base_mat=get(rig,ab,skin['inverseBindMatrices'])
for name in ["sack_cloth","bag_cloth"]:
 x,y,z=nodes[jn[joints[name]]]['translation'];base_mat.append((1.,0.,0.,0., 0.,1.,0.,0., 0.,0.,1.,0., -x,-y,-z,1.))
skin['inverseBindMatrices']=put(base_mat,5126,'MAT4')
orig={nodes[n]['name']:np.array(nodes[n]['translation']) for n in jn}
quats={nodes[n]['name']:np.array(nodes[n].get("rotation",[0.,0.,0.,1.])) for n in jn}
def pair(a,b,t):return [(a,1-t),(b,t)]
def weight(part,p):
 x,y,z=p;s=part[-1]
 if part=="head":return [("head",1)]
 if part=="torso":
  if y<1.095:return pair("pelvis","spine",sm((y-.895)/.20))
  return pair("spine","chest",sm((y-1.08)/.25))
 if part=="skirt":
  # Panels shift softly with wearer hips and the contacting thigh, never break away.
  s="R" if z>0 else "L";a=sm((.983-y)/.42)*.43*sm(abs(z)/.17)
  # Bias the two forward panels to their respective thigh only below the
  # waist seam. The longer planted step otherwise pokes past a pelvis-only flap.
  front=sm((x+.060)/.185)
  near_each_thigh=sm((abs(z)-.012)/.105)
  skirt_from_seam=sm((.957-y)/.194)
  a+=(.88-a)*front*near_each_thigh*skirt_from_seam
  # The existing spare rig joints act only as two corrective coat followers.
  # At rest their original bind matrices and the authored surface never change.
  b=.89*max(front,.82*sm((abs(z)-.064)/.08))*near_each_thigh*skirt_from_seam
  a=max(a,b)
  panel="tail_1" if s=="L" else "tail_2"
  return [(joint,amount) for joint,amount in [("pelvis",1.-a),("thigh_"+s,a-b),(panel,b)] if amount>1.e-7]
 if part=="bag":return [("bag_cloth",1)]
 if part=="sack":return [("sack_cloth",1)]
 if part.startswith("arm"):
  return pair("forearm_"+s,"upper_arm_"+s,sm((y-1.055)/.135))
 if part.startswith("hand"):return [("forearm_"+s,1)]
 if part.startswith("foot"):return [("foot_"+s,1)]
 if part.startswith("leg"):
  if y<.21:return pair("foot_"+s,"shin_"+s,sm((y-.14)/.07))
  if y<.64:return pair("shin_"+s,"thigh_"+s,sm((y-.415)/.097))
  return pair("thigh_"+s,"pelvis",sm((y-.765)/.14))
 raise ValueError(part)
# Compact texture sheet with diffuse fabric weave, oil blotches, leather grain,
# hand-painted scuffed frays, warm mottling on face, and a per-material normal map.
palette=[m['name'] for m in raw['materials']]
mn=len(palette);res=56 if far else 112;cols=4;rows=ceil(mn/cols)
tex=np.zeros((rows*res,cols*res,3),np.uint8);norm=np.copy(tex);orm=np.zeros_like(tex)
rng=np.random.default_rng(99831);gx,gy=np.meshgrid(np.linspace(0,1,res),np.linspace(0,1,res))
def gamma(v):return np.where(v<.0031308,12.92*v,1.055*np.power(v.clip(0,1),1/2.4)-.055)
for k,m in enumerate(raw['materials']):
 name=m['name'];c=np.array(m['pbrMetallicRoughness']['baseColorFactor'][:3]);n=rng.normal(size=(res,res))
 coarse=np.array(Image.fromarray((rng.random((8,8))*255).astype('uint8')).resize((res,res),Image.Resampling.BICUBIC))/255-.5
 medium=np.array(Image.fromarray((rng.random((20,20))*255).astype('uint8')).resize((res,res),Image.Resampling.BILINEAR))/255-.5
 lines=np.sin(tau*gx*22+.36*np.sin(gy*74))+np.sin(tau*gy*18+.40*np.sin(gx*63))
 if name in {"wax","heavy","wet","cord","canvas","sack","shirt","cuff"}:
  h=.06*lines+.17*medium+.022*n
  variation=1.+.39*coarse+.26*medium+.052*lines+.045*n
  for cx,cy,r in rng.random((7,3)):
   variation-=.18*np.exp(-((gx-cx)**2+(gy-cy)**2)/(.009+.012*r))
 elif name in {"boot","strap","sole","edge","hair"}:
  h=.22*medium+.018*n;variation=1.+.32*coarse+.19*medium+.025*n
  if name=="hair":
   l=np.sin(gx*359+gy*111+.3*np.sin(gy*62));h+=.06*l;variation+=.07*l
 elif name=="face":
  # Facial paint is mapped in angular/height coordinates, not smeared via a generic projection.
  angle=abs((gx-.5)*tau); Z=1.681-gy*.253
  gaussian=lambda x,m,w:np.exp(-((x-m)/w)**2)
  medial=gaussian(angle,0,.86)
  shadow=.18*gaussian(Z,1.563,.017)*gaussian(angle,.58,.32)
  lip=.48*gaussian(Z,1.497+.002*np.cos(angle*5),.0041)*gaussian(angle,0,.262)
  stubble=(1./(1.+np.exp(125*(Z-(1.510-.017*angle+.003*sin(1.)*coarse)))))* (1./(1.+np.exp(11*(angle-1.42))))
  weather=1.+.14*coarse+.067*medium+.018*n-shadow-lip
  weather+=.05*gaussian(Z,1.531,.015)*gaussian(angle,.93,.29)
  weather-=.30*gaussian(Z,1.583+.005*np.cos(angle*6),.0036)*gaussian(angle,.62,.19)
  weather-=.23*gaussian(Z,1.526,.0049)*gaussian(angle,.16,.13)
  h=.03*medium+.008*n
  colors=(weather[:,:,None]*c[None,None,:])*(1.-stubble[:,:,None]*.64)
  colors+=stubble[:,:,None]*np.array([.032,.029,.026])[None,None,:]*(1.+.25*n[:,:,None])
  # A high hairline with short grey at the temples, age around nose/cheeks,
  # stubble follicles and no painted full beard silhouette.
  hair_line=1.626+.018*np.sin(1.35*angle)-.031*np.sin(.52*angle)**2+.006*np.sin(6*angle)
  scalp=(1./(1.+np.exp(-205*(Z-hair_line+.004*medium))))[:,:,None]
  grizzled=np.array([.076,.061,.049])[None,None,:]*(1.+.36*medium[:,:,None]+.17*n[:,:,None])
  colors=colors*(1.-scalp)+scalp*grizzled
  redness=gaussian(Z,1.534,.011)*(gaussian(angle,.84,.21)+.5*gaussian(angle,.11,.14))
  colors+=redness[:,:,None]*np.array([.030,-.003,-.006])[None,None,:]
  variation=weather
 elif name=="skin":
  h=.16*medium+.026*n;variation=1.+.22*coarse+.105*medium+.02*n
 else:
  h=.07*medium+.01*n;variation=1.+.22*coarse+.03*n
 if wet:
  if name=="edge":c*=np.array([1.54,1.51,1.42])
  if name=="wax":c*=np.array([1.20,1.19,1.14])
  if name=="heavy":c*=np.array([1.19,1.18,1.14])
  if name=="wet":c*=np.array([1.32,1.28,1.18])
 rgb=gamma((colors if name=="face" else variation[:,:,None]*c[None,None,:]).clip(.001,1))
 grad_y,grad_x=np.gradient(h)
 normal=np.stack([-grad_x*3.,-grad_y*3.,np.ones_like(h)],axis=-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
 u=(k%cols)*res;v=(k//cols)*res
 tex[v:v+res,u:u+res]=np.round(rgb*255).astype(np.uint8)
 norm[v:v+res,u:u+res]=np.round((normal*.5+.5)*255).astype(np.uint8)
 if wet:
  spread={"edge":.39,"wax":.52,"heavy":.48,"wet":.42,"canvas":.81,"strap":.59,"sack":.92,"boot":.70}.get(name,.84)
  orm[v:v+res,u:u+res,0]=255
  orm[v:v+res,u:u+res,1]=np.round(np.maximum(.2,np.minimum(.98,spread+coarse*.13+medium*.09))*255).astype(np.uint8)
# Higher effective texel density on the face without another draw call.
# Paint eyebrow hairs, pigmentation, pores, dry-lip marks, and aging skin here.
rface=112 if far else 384;wold=tex.shape[1];hold=tex.shape[0]
nx=max(rface,wold)
o_h=hold+rface+(res if edge_light else 0)
face_tex=np.zeros((o_h,nx,3),np.uint8);face_norm=np.copy(face_tex)
face_tex[:hold,:wold]=tex;face_norm[:hold,:wold]=norm
fx,fy=np.meshgrid(np.linspace(0,1,rface),np.linspace(0,1,rface))
theta=(fx-.5)*tau;aa=np.abs(theta);zz=1.681-.253*fy
def gg(x,mu,w):return np.exp(-((x-mu)/w)**2)
def rgb_noise(detail):
 return np.array(Image.fromarray((rng.random((detail,detail))*255).astype('uint8')).resize((rface,rface),Image.Resampling.BICUBIC))/255-.5
m1=rgb_noise(11);m2=rgb_noise(32);m3=rgb_noise(144)
nn=rng.standard_normal(zz.shape)
col=np.array(raw['materials'][palette.index("face")]['pbrMetallicRoughness']['baseColorFactor'][:3])
colors=col[None,None,:]*(1.+.22*m1+.12*m2+.026*m3+.012*nn)[:,:,None]
cheeks=(gg(zz,1.535,.012)*gg(aa,.90,.30)+.45*gg(zz,1.535,.011)*gg(aa,.16,.18))
colors+=cheeks[:,:,None]*np.array([.037,-.005,-.014])[None,None,:]
nostril=gg(zz,1.527+.003*aa,.0028)*gg(aa,.188,.080)
colors*=1.-(.49*nostril)[:,:,None]
crease1=gg(zz,1.552+.007*np.cos(aa*3),.007)*gg(aa,.623,.247)
crease2=gg(aa,.38+(1.530-zz)*5,.065)*gg(zz,1.510,.018)
crease3=gg(zz,1.600+.009*np.cos(theta*3.1),.002)*gg(aa,.42,.25)+.38*gg(zz,1.612+.006*np.cos(theta*2.7),.002)*gg(aa,.54,.32)
colors*=1.-(.20*crease1+.115*crease2+.08*crease3)[:,:,None]
edge=1.508-.019*aa+.005*m2
stubble=(1./(1.+np.exp(240*(zz-edge))))*(1./(1.+np.exp(13*(aa-1.42))))
follicle=np.maximum(0.,m3)*2.1
colors*=1.-stubble[:,:,None]*(.26+.21*follicle[:,:,None])
stache=gg(zz,1.514-.005*np.minimum(aa,.38),.0042)*gg(aa,.205,.182)
colors*=1.-(.16*stache)[:,:,None]
# Muted vermilion at the actual watertight lip volumes; no floating "emoticon".
u=theta/.39
shape=np.maximum(0.,1.-u*u)**.52
seal=1.4984+.0009*np.cos(theta*14)+.00060*np.sin(theta*10)
upper=gg(zz,seal+.0028,.0032)*shape
lower=gg(zz,seal-.0036,.0032)*shape
lip_weight=.64*upper+.60*lower
lip_tone=np.array([.121,.064,.053])[None,None,:]*(1+.055*m2[:,:,None])
colors=colors*(1.-lip_weight[:,:,None])+lip_weight[:,:,None]*lip_tone
if not far:
 # A narrow corner and sparse highlight over the real lower lip. Pigments
 # are linear RGB and subtle compared with the stubble elsewhere.
 corner=gg(zz,1.4970+.0011*np.sign(theta),.0025)*gg(aa,.361,.081)
 colors*=1.-(.20*corner)[:,:,None]
 lower_band=gg(zz,1.49355+.0007*np.sin(theta*9),.00195)*gg(aa,.114,.277)
 colors=colors*(1.-(.46*lower_band)[:,:,None])+(.46*lower_band)[:,:,None]*np.array([.162,.073,.064])[None,None,:]
 lower_cleft=gg(zz,1.49718+.00105*np.sin(theta*5.2),.00118)*gg(aa,.123,.285)
 colors*=1.-(.19*lower_cleft)[:,:,None]
 # Warm malar skin above the cooler compressed cheek plane; no stronger
 # light was introduced to create the more legible color transition.
 malar=gg(zz,1.538,.012)*gg(aa,.88,.22)
 masseter=gg(zz,1.496,.028)*gg(aa,1.13,.23)
 colors+=malar[:,:,None]*np.array([.018,.002,-.006])[None,None,:]
 colors+=masseter[:,:,None]*np.array([-.010,.000,.006])[None,None,:]
brow_shape=1.579+.0049*gg(aa,.46,.24)+.00085*np.sin(theta*5)
if not far:brow_shape+=.0022*np.sin(theta*1.6)+.0017*np.sin(theta*6.)
brow=gg(zz,brow_shape,.0049)*gg(aa,.52,.233 if far else .286)
hair=brow*(.60+.16*np.maximum(0,np.sin(173*theta+780*zz+.44*np.sin(130*zz)))+.09*m3)
hairline=1.626+.014*np.sin(1.34*aa)-.032*np.sin(.57*aa)**2+.006*np.sin(6*aa)+.003*m2
scalp=1./(1.+np.exp(-235*(zz-hairline)))
dark=np.array([.065,.047,.034])[None,None,:]*(1.+.38*m2+.15*m3)[:,:,None]
colors=colors*(1.-scalp[:,:,None])+scalp[:,:,None]*dark
colors=colors*(1.-hair[:,:,None])+hair[:,:,None]*dark*.68
freckles=(m3>.382)*(gg(zz,1.533,.017)*gg(aa,.64,.59))
colors*=1.-(.15*freckles)[:,:,None]
h=.045*m3+.008*nn-.025*crease2+.04*hair+.061*scalp*m3
dy,dx=np.gradient(h);nrm=np.stack([-dx*5.,-dy*5.,np.ones_like(h)],axis=-1);nrm/=np.linalg.norm(nrm,axis=-1,keepdims=True)
face_tex[hold:hold+rface,:rface]=np.round(gamma(colors.clip(.001,1))*255).astype('uint8')
face_norm[hold:hold+rface,:rface]=np.round((nrm*.5+.5)*255).astype('uint8')
tex,norm=face_tex,face_norm
if wet:
 f_orm=np.zeros((o_h,nx,3),np.uint8);f_orm[:hold,:wold]=orm
 f_orm[hold:hold+rface,:rface,0]=255;f_orm[hold:hold+rface,:rface,1]=218;orm=f_orm
if edge_light:
 # Separate weathered shoulder cloth patch. No additive or emitted light.
 # Upward-facing folds are less dirty, and the water film is narrower here.
 # Gradients fade into the original storm-cloak material before the lower edges.
 k=palette.index("heavy")
 uu=(k%cols)*res;vv=(k//cols)*res
 old=tex[vv:vv+res,uu:uu+res].astype(np.float32)/255
 old=np.where(old<.04045,old/12.92,((old+.055)/1.055)**2.4)
 top=np.clip((.79-gy)/.52,0,1)
 top=top*top*(3-2*top) * np.clip(.90+.10*np.cos(tau*(gx-.5)),0,1)
 tex[hold+rface:,:res]=np.round(255*gamma((old+top[:,:,None]*np.array([.118,.097,.065])[None,None,:]).clip(.001,1))).astype('uint8')
 orm[hold+rface:,:res,0]=255
 orm[hold+rface:,:res,1]=np.round(np.minimum(.98,.51-.22*top)*255).astype('uint8')
P=[];N=[];J=[];W=[];I=[];UV=[]; soles={"L":[],"R":[]}
for n in raw['nodes']:
 if 'mesh' not in n:continue
 assert not n.get('matrix'),n['name']
 x,y,z,w=n.get('rotation',(0,0,0,1))
 rm=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
 part=n['name'].split('__')[0]
 for p in raw['meshes'][n['mesh']]['primitives']:
  a=p['attributes'];off=len(P);k=p['material']
  tri=get(raw,rb,p["indices"]);I.extend((i+off,) for (i,) in tri)
  scale=n.get('scale',(1,1,1));at=n.get('translation',(0,0,0))
  coords=[tuple(rm @ (np.array(vv)*scale)+at) for vv in get(raw,rb,a['POSITION'])]
  if part=="sack":
   knot=np.array([.069,.826,.478]); stretch=np.array([1.73,1.46,1.75])
   coords=[tuple(knot+(np.array(q)-knot)*stretch) for q in coords]
  P.extend(coords)
  if part.startswith("foot"):soles[part[-1]].extend(q for q in coords if q[1]<.040)
  u0=np.array([v[0]+v[2]*.73 for v in coords]);v0=np.array([v[1]+.045*v[2] for v in coords]);dx=max(.043,u0.max()-u0.min());dy=max(.043,v0.max()-v0.min())
  normals=get(raw,rb,a['NORMAL'])
  if palette[k]=="face":
   # Merge coincident normal neighborhoods, not UVs: removing the false
   # hard seam through nose bridge, philtrum and scalp from the loft closure.
   normal_groups={}
   for point,no in zip(coords,normals):
    nk=tuple(round(x,4) for x in point)
    if nk not in normal_groups:normal_groups[nk]=np.zeros(3)
    normal_groups[nk]+=no
   normals=[normal_groups[tuple(round(x,4) for x in point)] for point in coords]
  for i,(p,no) in enumerate(zip(coords,normals)):
   nv=rm @ (np.array(no)/scale)
   if part=="sack":nv=nv/stretch
   l=sqrt(sum(x*x for x in nv)) or 1
   N.append(tuple(x/l for x in nv))
   uu=(u0[i]-u0.min())/dx;vv=1.-(v0[i]-v0.min())/dy
   if palette[k]=="face":
    x,y,z=p;uu=atan2(-z/.076,(x-.059)/.091)/tau+.5;vv=np.clip((1.681-y)/.253,0,1.)
   if palette[k]=="face":UV.append(((4.+uu*(rface-8.))/nx,(hold+4.+vv*(rface-8.))/o_h))
   elif edge_light and n["name"] in {"torso__floating_storm_cape","head__open_lined_wet_hood"}:
    ambient_cloth=0.34+0.66*max(0.,nv[1]/l)
    if part=="head":ambient_cloth*=0.80
    vv=1.-ambient_cloth*(1.-vv)
    UV.append(((4.+uu*(res-8.))/nx,(hold+rface+4.+vv*(res-8.))/o_h))
   else:UV.append((((k%cols)*res+4.+uu*(res-8.))/nx,((k//cols)*res+4.+vv*(res-8.))/o_h))
   we=weight(part,p)
   J.append(tuple([joints[n] for n,_ in we]+[0]*(4-len(we))));W.append(tuple([w for _,w in we]+[0.]*(4-len(we))))
attrs=dict(POSITION=put(P,5126,'VEC3',True),NORMAL=put(N,5126,'VEC3'),
 TEXCOORD_0=put(UV,5126,'VEC2'),JOINTS_0=put(J,5121,'VEC4'),WEIGHTS_0=put(W,5126,'VEC4'))
idx=put(I,5123 if len(P)<65536 else 5125,'SCALAR')
# Cyclic phase-space locomotion on the native BoneDry bind, with a planar
# two-link analytic pose and an explicit sole contact pivot. +X is forward.
def rot(a):return np.array([0.,0.,sin(a/2),cos(a/2)])
def yrot(a):return np.array([0.,sin(a/2),0.,cos(a/2)])
def mul(q,r):
 x,y,z,w=q; X,Y,Z,W=r;return np.array([w*X+x*W+y*Z-z*Y,w*Y-x*Z+y*W+z*X,w*Z+x*Y-y*X+z*W,w*W-x*X-y*Y-z*Z])
def rotate(a,v):
 x,y,z=v;return np.array([cos(a)*x-sin(a)*y,sin(a)*x+cos(a)*y,z])
def swing3(a,v):
 x,y,z=v;return np.array([cos(a)*x+sin(a)*z,y,-sin(a)*x+cos(a)*z])
def angle(v):return atan2(v[1],v[0])
foot_samples={side:np.array(samples)-orig["foot_"+side] for side,samples in soles.items()}
support_errors=[]
def pose(phase,mode):
 run=mode in {"scramble","escape_carry"};carry=mode in {"carry_walk","escape_carry"}
 stride=1.00 if run else .62;duty=.43 if run else .66
 p=tau*phase
 body=-.036+(.074 if run else .020)*sin(p)**2
 lean=-.14 if run else -.053
 twist=.070*sin(p) if run else .045*sin(p)
 trans={k:v.copy() for k,v in orig.items()};quat={k:v.copy() for k,v in quats.items()};scale={}
 for k in ["pelvis","spine","chest","head","bag_cloth"]:
  lift=body+(.009*sin(p*2-.38) if run else 0)
  rr=lean-(.042 if k=="head" else .019)*sin(p*2)
  sternum=np.array([0.,.877,0.])
  trans[k]=sternum+rotate(rr,orig[k]-sternum)+np.array([.032 if run else .014,lift,.015*sin(p)])
  quat[k]=mul(yrot(twist*(1.15 if k=="chest" else .7)),mul(rot(rr),quats[k]))
 for side in ["L","R"]:
  s=-1 if side=="L" else 1;u=(phase+(0.5 if side=="R" else 0.))%1.
  t,k,f="thigh_"+side,"shin_"+side,"foot_"+side
  hip=orig[t]+np.array([.021+.025*sin(p)*s,body,.010*sin(p)])
  # At heel strike angle is positive; at toe-off angle is negative.
  heel=.246 if run else .245;toe=-.72 if run else -.37
  if u<duty:
   a=u/duty;pitch=heel*(1-sm(a/.24))+toe*sm((a-.64)/.36)
   travel=stride*(duty/2-u)
   loft=0.
  else:
   a=(u-duty)/(1.-duty);e=sm(a)
   pitch=lerp(toe,heel,e)-.29*sin(pi*a)
   travel=lerp(-stride*duty/2,stride*duty/2,e)
   loft=sin(pi*a)*(.245 if run else .103)
  actual=foot_samples[side]
  height=actual[:,0]*sin(pitch)+actual[:,1]*cos(pitch)
  pivot=actual[height.argmin()]
  # Measured collision-free heel/toe pivot from the actual boot geometry.
  correction=pivot-rotate(pitch,pivot)
  at=orig[f]+np.array([travel,loft,.006*sin(tau*u)])+correction
  at[1]=loft-height.min()
  if u<duty:support_errors.append(abs(float(at[1]+height.min())))
  dx=at[0]-hip[0]
  hip[1]=min(hip[1],at[1]+sqrt(max(.0,.8285**2-dx**2)))
  dv=at-hip
  d=np.linalg.norm(dv[:2]);l1=.42;l2=.41
  dc=min(d,l1+l2-.001)
  v1=(l1*l1-l2*l2+dc*dc)/(2*dc)
  v2=sqrt(max(0,l1*l1-v1*v1));v=dv/d
  bend=np.array([-v[1],v[0],0.])
  knee=hip+v1*v+v2*bend
  if d>dc: at=hip+dv*(dc/d)
  trans.update({t:hip,k:knee,f:at})
  quat[t]=mul(rot(angle(knee-hip)+pi/2),quats[t])
  quat[k]=mul(rot(angle(at-knee)+pi/2),quats[k])
  quat[f]=mul(rot(pitch),quats[f])
  ua,fa="upper_arm_"+side,"forearm_"+side
  rr=rotate(lean,orig[ua]-orig["chest"])
  shoulder=trans["chest"]+swing3(twist,rr)
  # Left counter-swings with opposite heel. Right hand continues to carry
  # weight instead of snapping into the same default arm pose.
  if carry and side=="R":
   a=.30+.12*cos(tau*u) if run else .21+.05*sin(tau*u)
   b=.74+.25*cos(tau*u+.5) if run else .40+.10*sin(tau*u+.4)
  else:
   a=(-.54 if run else -.282)*sin(tau*u)+.05
   b=a+(.68 if run else .24)+.18*sin(tau*u-.5)
  elbow=shoulder+swing3(twist,rotate(a,orig[fa]-orig[ua]))
  trans[ua]=shoulder;trans[fa]=elbow
  quat[ua]=mul(yrot(twist),mul(rot(a),quats[ua]))
  quat[fa]=mul(yrot(twist*.75),mul(rot(b),quats[fa]))
  if side=="R":
   trans["sack_cloth"]=elbow+swing3(twist*.75,rotate(b,orig["sack_cloth"]-orig[fa]))+np.array([-.009,.008,0.])
   quat["sack_cloth"]=mul(yrot(twist+.12*sin(p-.73)),rot(.31*sin(p-.7)-.14 if carry else 0.))
   scale["sack_cloth"]=[1.,1.,1.] if carry else [.001,.001,.001]
 quat["bag_cloth"]=mul(yrot(twist+.045*cos(p-.6)),rot(lean-.08*sin(p-.7)))
 return trans,quat,scale
from pickup_motion import trunk_from_bonedry,author_pickup,GRIP,KNOT_BIND
from refined_gait import Gait,DURATION,GATE_PHASE,STRIDE
gait=Gait.from_mesh(orig,quats,np.asarray(P,np.float32),np.asarray(J),np.asarray(W))
from load_pose import clear_coat_while_carrying
def production_pose(p,mode):
 if mode=="carry_walk":
  return clear_coat_while_carrying(*gait.pose(p,mode),orig,quats,mul)
 return gait.pose(p,mode) if mode in DURATION else pose(p,mode)
sack_idx=joints["sack_cloth"]
sack_vertices=[i for i,j in enumerate(J) if j[0]==sack_idx]
sack_low=min(P[i][1] for i in sack_vertices)
sack_scale=float(GRIP[1])/(KNOT_BIND[1]-sack_low)
clips=[]
def append_clip(name,times,poses):
 # Preserve all original actor bones except the two previously unused panels.
 from pickup_motion import conjugate,qrot
 for at,qq,_ in poses:
  for side,pan,sign in [("L","tail_1",-1.),("R","tail_2",1.)]:
   th,sh,fo=("thigh_"+side,"shin_"+side,"foot_"+side)
   r=mul(qq[th],conjugate(quats[th]))
   up=at[sh]-at[th];down=at[fo]-at[sh]
   bend=1.-float(np.dot(up,down)/max(np.linalg.norm(up)*np.linalg.norm(down),1e-9))
   soft=sm((bend-.09)/.80)
   # A small hand-measured fabric thickness/clearance over the trouser silhouette;
   # the floor boots, face, gloves and carried knot never use these joints.
   offset=np.array([.017+.010*soft,0.,sign*(.056+.017*soft)])
   at[pan]=at[th]+qrot(r,orig[pan]-orig[th])+offset
   qq[pan]=mul(r,quats[pan])
 times=put([(t,) for t in times],5126,'SCALAR',True)
 channels=[];samplers=[]
 for node in jn:
  key=nodes[node]["name"]
  for i,(path,extent) in enumerate([("translation","VEC3"),("rotation","VEC4"),("scale","VEC3")]):
   if i==2 and key!="sack_cloth":continue
   data=[p[i][key] for p in poses]
   channels.append(dict(sampler=len(samplers),target=dict(node=node,path=path)))
   samplers.append(dict(input=times,output=put(data,5126,extent),interpolation="LINEAR"))
 clips.append(dict(name=name,samplers=samplers,channels=channels))
for name,duration in [("sneak_walk",1.14),("carry_walk",1.26),("scramble",.68),("escape_carry",.68)]:
 if name in DURATION:duration=DURATION[name]
 count=57 if name in DURATION else 37
 append_clip(name,[duration*f/(count-1) for f in range(count)],[production_pose(i/(count-1),name) for i in range(count)])
times,breath=trunk_from_bonedry(rig,ab,get)
seq=[author_pickup(orig,quats,production_pose,rot,mul,rotate,sack_scale,float(time),float(breath[i])) for i,time in enumerate(times)]
append_clip("pickup",times,seq)
print("pickup keys",len(times),"at 0.48s grip",GRIP,"matched authored prop scale",sack_scale)
nodes[orig_mesh].update(name="RaincoatMesh",skin=0,mesh=0)
rig.update(animations=clips,meshes=[dict(name='RaincoatII',primitives=[dict(attributes=attrs,indices=idx,material=0)])],
 materials=[dict(name='RaincoatIITextured',doubleSided=False,pbrMetallicRoughness=dict(baseColorTexture=dict(index=0),metallicFactor=.0,roughnessFactor=.88),normalTexture=dict(index=1,scale=.31))],
 bufferViews=views,accessors=acc,buffers=[dict(byteLength=0)])
def image(a,n):
 b=BytesIO();Image.fromarray(a).save(b,format='PNG',optimize=True);return dict(name=n,bufferView=blob(b.getvalue()),mimeType='image/png')
if far:rig["materials"][0].pop("normalTexture",None)
maps=[image(tex,"raincoat-atlas")]
if not far:maps.append(image(norm,"raincoat-normal"))
if wet:
 maps.append(image(orm,"raincoat-wet-roughness"))
 pbr=rig["materials"][0]["pbrMetallicRoughness"]
 pbr["metallicRoughnessTexture"]=dict(index=1)
 pbr["roughnessFactor"]=1.
rig.update(images=maps,textures=[dict(sampler=0,source=i) for i in range(len(maps))],
 samplers=[dict(magFilter=9729,minFilter=9987,wrapS=33071,wrapT=33071)])
out.extend(b'\0'*(-len(out)%4));rig['buffers'][0]['byteLength']=len(out)
j=json.dumps(rig,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
open(sys.argv[3],'wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(out))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(out),b'BIN\0')+out)
print("sampled heel/toe contact",len(support_errors),"max sole ground delta",max(support_errors), "m")
print(len(P),'vertices',len(I)//3,'triangles,',len(raw['nodes']),'Sculta components, 1 skinned draw')

# Static 1-draw source-sack from the same actor vertices, material and UVs.
if os.environ.get("RAINCOAT_GROUND_OUT"):
 from ground_sack import export_ground_sack
 export_ground_sack(os.environ["RAINCOAT_GROUND_OUT"],P,N,UV,I,sack_vertices,sack_scale,KNOT_BIND,GRIP,rig,out)
