"""Original amphibious Tidefolk, three individually authored characters.
Lofted contours, patinated rigid jewellery and separated anatomical rig pivots.
Blender export 4.x; one standalone mesh suite per social role.
"""
from pathlib import Path
import math, sys, random, bpy
from mathutils import Vector
import numpy as np
out=Path(sys.argv[-1]);out.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False)
TAU=math.tau
def color(n,c,r=.64,m=0.):
 p=bpy.data.materials.new(n);p.diffuse_color=(*c,1.);p.use_nodes=True
 sh=p.node_tree.nodes.get('Principled BSDF');sh.inputs['Base Color'].default_value=(*c,1.);sh.inputs['Roughness'].default_value=r;sh.inputs['Metallic'].default_value=m
 return p
def skin_texture(n,c,r,fac,seed):
 q=color(n,c,r)
 gen=np.random.default_rng(seed);v,u=np.mgrid[0:128,0:128];gn=gen.random((128,128))
 grain=.11*np.sin(.18*u+.70*np.sin(v*.12))+.12*np.sin(.137*v+.28*np.sin(.172*u))+.18*(gn-.5)
 marks=np.maximum(0,(gn-.91)*.94)
 tile=np.ones((128,128,4),dtype='float32')
 tile[:,:,:3]=np.clip(np.asarray(c).reshape(1,1,3)*(1+grain[:,:,None]*fac)-marks[:,:,None]*.21,0,1)
 tex=bpy.data.images.new(n+' UV Pigment',128,128,alpha=False);tex.pixels.foreach_set(tile.ravel());tex.pack()
 image=q.node_tree.nodes.new('ShaderNodeTexImage');image.image=tex
 sh=q.node_tree.nodes.get('Principled BSDF');q.node_tree.links.new(image.outputs['Color'],sh.inputs['Base Color'])
 return q
def checkpoint(n,p=(0,0,0),parent=None):
 o=bpy.data.objects.new(n,None);bpy.context.collection.objects.link(o);o.location=p
 if parent:o.parent=parent
 return o
def mesh(n,verts,faces,ma,parent=None,uvs=None):
 a=bpy.data.meshes.new(n);a.from_pydata(verts,[],faces);a.update();a.materials.append(ma)
 o=bpy.data.objects.new(n,a);bpy.context.collection.objects.link(o)
 if parent:o.parent=parent
 if uvs:
  layer=a.uv_layers.new(name='SurfaceUV')
  for l in a.loops:layer.data[l.index].uv=uvs[l.vertex_index]
 for p in a.polygons:p.use_smooth=True
 return o
def loft(n,sections,segs,pat,parent,flute=0.):
 # z metre, lateral radius, front-back radius, y axis offset, x centre,
 # separate anatomical rings; local -Y (Godot +Z) points forward.
 vs=[];uv=[]
 for j,(z,xr,yr,y,x0) in enumerate(sections):
  for i in range(segs):
   a=TAU*i/segs;f=1.+flute*(.55*math.cos(9*a+j*.24)+.45*math.sin(11*a-j*.32))
   vs.append((x0+xr*math.cos(a)*f,y+yr*math.sin(a)*f,z));uv.append((i/segs,j/(len(sections)-1)))
 fs=[]
 for j in range(len(sections)-1):
  for i in range(segs):fs.append((j*segs+i,j*segs+(i+1)%segs,(j+1)*segs+(i+1)%segs,(j+1)*segs+i))
 fs.extend([tuple(reversed(range(segs))),tuple(range((len(sections)-1)*segs,len(sections)*segs))])
 return mesh(n,vs,fs,pat,parent,uv)
def tube(n,points,ma,parent,segs=11):
 verts=[];uv=[]
 for j,(p,r) in enumerate(points):
  p=Vector(p)
  a=Vector(points[min(len(points)-1,j+1)][0])-Vector(points[max(0,j-1)][0]);a.normalize()
  b=a.cross(Vector((0,0,1.)) if abs(a.z)<.94 else Vector((0,1.,0.))).normalized();d=a.cross(b).normalized()
  for i in range(segs):
   k=i*TAU/segs
   verts.append(tuple(p+r*(math.cos(k)*b+math.sin(k)*d)));uv.append((float(i)/segs,float(j)/len(points)))
 fs=[]
 for j in range(len(points)-1):
  for i in range(segs):fs.append((j*segs+i,j*segs+(i+1)%segs,(j+1)*segs+(i+1)%segs,(j+1)*segs+i))
 fs.append(tuple(range((len(points)-1)*segs,len(points)*segs)))
 return mesh(n,verts,fs,ma,parent,uv)
def ellipse(n,p,xyz,ma,parent):
 # UV ring sculpture expressed in the same rig coordinates as the carved mask.
 x,y,z=p;rx,ry,rz=xyz
 return loft(n,[(z+rz*k,rx*math.sqrt(max(.0002,1-k*k)),ry*math.sqrt(max(.0002,1-k*k)),y,x) for k in np.linspace(-1.,1.,11)],18,ma,parent)
def tentacle(i,idx,skin,web,tint,head):
 side=-1. if i%2==0 else 1.
 layer=i//2
 offset=.024+.046*layer
 origin=(side*offset,-.175-.006*layer,-.015+.025*layer)
 branch=checkpoint("P_Tentacle%d"%i,origin,head)
 length=[.295,.234,.176,.144][layer]*(1.+.065*idx)
 nodes=[]
 for j in range(13):
  u=j/12.;stray=math.sin(u*math.pi*.82+layer*.34)-math.sin(layer*.34)
  x=side*(stray*(.07+.032*layer)+(u**2)*.034)
  y=-.013-u*.058-.034*math.sin(u*math.pi)
  z=-u*length+.030*(u**6)*layer
  r=.034*(1-u)**.69+.006
  nodes.append(((x,y,z),r))
 tube('ribbed mouth tentacle',nodes,skin,branch,13)
 for j in range(3,10):
  x,y,z=nodes[j][0];r=nodes[j][1]*.45
  ellipse('pigmented ventral sucker collar',(x,y+.012,z),(r,.009,r*.87),web,branch)
  ellipse('dark sucker center',(x,y+.019,z),(r*.55,.005,r*.56),tint,branch)
 return branch
def make(role,idx):
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 names=['silt-keeper','pearl-scribe','brine-warden']
 green=[(.096,.30,.243),(.23,.36,.33),(.21,.178,.31)][idx]
 skin=skin_texture('mottled mantle skin '+role,green,.56,.95,53+idx)
 web=color('pale sucker marrow '+role,tuple(min(.8,x*1.56+.04) for x in green),.58)
 tint=color('gill shadow '+role,tuple(x*.29 for x in green),.72)
 robe=skin_texture('woven salt-stained wrap '+role,[(.168,.112,.087),(.29,.215,.154),(.114,.129,.19)][idx],.89,1.72,31+idx)
 sash=skin_texture('Dyed teal cord '+role,[(.092,.235,.215),(.11,.24,.34),(.31,.09,.13)][idx],.84,.85,42+idx)
 trim=color('beaten bronze garment hardware '+role,(.32,.22,.11),.49,.62)
 pearl=color('unlit shell inlay '+role,(.55,.47,.29),.39,.14)
 eye=color('molten amber iris '+role,[(.64,.35,.105),(.76,.52,.20),(.44,.30,.63)][idx],.24,.19)
 pupil=color('inky eye '+role,(.019,.026,.027),.16)
 glint=color('clear living corneal highlight '+role,(.72,.69,.52),.18)
 root=checkpoint("Tidefolk")
 torso=checkpoint("P_Torso",(0,0,0),root)
 build=1.+idx*.044
 yshift=.018*idx
 robe_rings=[(.165,.23,.157,.012,0),(.198,.264,.18,.013,0),(.30,.247,.172,.009,0),(.50,.225,.161,.014,0),(.68,.208,.147,.020,0),(.83,.208,.143,.013,0),(1.00,.257,.153,.008,0),(1.12,.286*build,.151,0.,0),(1.21,.246,.13,-.010,0),(1.255,.140,.106,.007,0)]
 loft('wrapped cloth body and pleated hem',robe_rings,42,robe,torso,.142)
 for d in [0,.054]:
  tube('woven bottom hem piping',[((.249*math.cos(i*TAU/60),.17*math.sin(i*TAU/60),.198+d+.013*math.cos(4*i*TAU/60)),.0095) for i in range(61)],sash,torso,7)
 tube('crossed chest salt-dyed stole',[( (-.18,-.126,1.205),.036),((-.09,-.145,1.075),.054),((.015,-.16,.981),.049),((.132,-.13,.909),.039),((.194,-.087,.792),.031)],sash,torso,16)
 tube('tailored waist wrap seal', [((.204*math.cos(i*TAU/64),.160*math.sin(i*TAU/64),.805+.018*math.sin(i*TAU/64)),.023) for i in range(65)],sash,torso,10)
 for j in range(3+idx):
  xx=(j-(2+idx)*.5)*.043
  ellipse('beaded shell rank inlay',(xx,-.180,1.081-abs(xx)*.35),(.015,.012,.021),pearl,torso)
 ellipse('stole clasp',(.034,-.173,.97),(.055,.016,.045),trim,torso)
 head=checkpoint("P_Head",(0,-.013,1.278),root)
 loft('amphibious cephalopod mantle cranium',[(.010,.084,.085,0.,0),(.035,.136,.129,-.006,0),(.11,.187,.153,-.016,0),(.20,.202*build,.165,-.006,0),(.285,.171,.158,.016,0),(.360,.128,.139,.040,0),(.402+.031*idx,.030,.055,.067,0)],40,skin,head,.070)
 for side in [-1,1]:
  x=side*.128*build;yy=-.156;z=.132+yshift
  ellipse('heavy orbital amphibian brow',(x,yy+.023,z+.026),(.070,.046,.039),skin,head)
  ellipse('bright protruding wet eye',(x,yy-.018,z),(.047,.031,.034),eye,head)
  ellipse('lateral vertical ink pupil',(x,yy-.044,z),(.015,.010,.030),pupil,head)
  ellipse('natural glazed reflection',(x-.008,yy-.054,z+.012),(.007,.005,.009),glint,head)
  for j in range(3):
   zz=.083-j*.024
   tube('rib showing layered gill groove',[((side*.127,-.137,zz),.007),((side*.167,-.109,zz+.010),.011),((side*.182,-.056,zz+.020),.005)],tint,head,9)
  c=math.copysign(.13,side)
  tube('soft mantle dorsal ridge collar',[((c,.083,.301),.024),((c*.96,.123,.233),.017),((c*.83,.132,.169),.017),((c*.64,.112,.119),.008)],web,head,9)
  for j in range(2+idx):
   ellipse('copper ear seal',(side*.179,-.024-j*.026,.126-j*.021),(.015,.014,.017),trim,head)
 for i in range(8):tentacle(i,idx,skin,web,tint,head)
 for side in [-1.,1.]:
  key="L" if side<0 else "R"
  arm=checkpoint("P_Arm"+key,(side*.247,.003,1.126),root)
  tube('long gathered cloak sleeve',[((.0,0.,.019),.101),((side*.064+.0,.014,-.070),.092),((side*.086,-.013,-.156),.066),((side*.085,-.037,-.246),.061),((side*.076,-.073,-.303),.052)],robe,arm,19)
  tube('long sleeve brass ribbing',[((side*.076,-.072,-.281),.056),((side*.073,-.078,-.303),.057)],trim,arm,19)
  ellipse('webbed hand carapace',(side*.072,-.103,-.336),(.053,.039,.043),skin,arm)
  for j in range(4):
   xx=side*(.04+j*.022);yy=-.106-j*.004
   tube('webbed finger with pointed nail',[((xx,yy,-.336),.014),((xx+side*.009,yy-.019,-.374),.010),((xx+side*.006,yy-.042,-.388+abs(1.5-j)*.016),.004)],web,arm,8)
  foot=checkpoint("P_Foot"+key,(side*.107,.0,.135),root)
  ellipse('wide toe membrane',(0,-.031,-.059),(.091,.141,.064),skin,foot)
  for j in range(3):
   xx=(j-1)*.056
   tube('moving webbed toe sculpt',[((xx,-.066,-.071),.029),((xx*1.21,-.135,-.074),.025),((xx*1.27,-.171,-.069),.010)],web,foot,10)
 if idx==0:
  for i in range(4):ellipse('keeper broken-shell necklet',((i-1.5)*.050,-.109,1.225+abs(i-1.5)*.025),(.027,.016,.028),pearl,torso)
 elif idx==1:
  for d in [-.11,.11]:
   tube('scribe rigid spectacles without glass',[((d+.046*math.cos(i*TAU/32),-.197,.130+.036*math.sin(i*TAU/32)),.007) for i in range(33)],trim,head,7)
 elif idx==2:
  tube('warden dorsal ceremonial crest',[((.0,.085,.38),.044),((0,.091,.426),.040),((.0,.085,.464),.032),((0,.113,.491),.007)],trim,head,12)
 groups={}
 for obj in bpy.context.scene.objects:
  if obj.type=='MESH' and obj.parent:
   groups.setdefault((obj.parent.name,obj.data.materials[0].name),[]).append(obj)
 for key,members in groups.items():
  if len(members)<2:continue
  bpy.ops.object.select_all(action='DESELECT')
  for obj in members:obj.select_set(True)
  bpy.context.view_layer.objects.active=members[0]
  bpy.ops.object.join()
 bpy.ops.export_scene.gltf(filepath=str(out/(names[idx]+'.glb')),export_format='GLB',export_apply=True,export_yup=True)
for i,n in enumerate(['keeper','scribe','warden']):make(n,i)
