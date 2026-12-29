import bpy, math, os, json
from mathutils import Vector, Matrix
from math import sin, cos, pi, atan2, acos, sqrt
OUT=os.path.dirname(os.path.abspath(__file__))
bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT,'raccoon-sculpt.blend'))
# Stage-free export. Original sculpture remains in its source file.
for o in list(bpy.data.objects):
 if o.type!='MESH' or o.name=='Studio floor':bpy.data.objects.remove(o,do_unlink=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
meshes=list(bpy.context.selected_objects)
# Mobile budget: retain high sculpture as source; simplify the exported skin.
for o in meshes:
 if o.name=='Raccoon_Sculpt_Continuous':
  bpy.context.view_layer.objects.active=o
  d=o.modifiers.new('Mobile decimation','DECIMATE');d.ratio=.40
  bpy.ops.object.modifier_apply(modifier=d.name)
def V(p):return Vector(p)
def smooth(t):return max(0.,min(1.,t))**2*(3-2*max(0.,min(1.,t)))
arm=bpy.data.armatures.new('Raccoon_Skeleton');rig=bpy.data.objects.new('Raccoon_Rig',arm);bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
defs={}
def bone(name,a,b,parent=None):
 e=arm.edit_bones.new(name);e.head=a;e.tail=b;e.roll=0
 if parent:e.parent=arm.edit_bones[parent]
 defs[name]=(V(a),V(b));return e
bone('root',(0,0,.005),(0,0,.105))
bone('spine',(0,.07,.250),(0,-.17,.239),'root')
bone('neck',(0,-.15,.244),(0,-.265,.279),'spine')
bone('head',(0,-.26,.28),(0,-.445,.267),'neck')
tailpoints=[(0,.245,.264),(.025,.363,.247),(.061,.477,.208),(.068,.565,.165),(.054,.615,.164)]
for i in range(4):bone('tail_%d'%i,tailpoints[i],tailpoints[i+1],'spine' if i==0 else 'tail_%d'%(i-1))
legs={}
for side,s in [('L',1),('R',-1)]:
 for kind,coords in [('front',[(s*.09,-.166,.216),(s*.10,-.18,.098),(s*.097,-.225,.041),(s*.097,-.272,.031)]),('hind',[(s*.10,.165,.247),(s*.117,.144,.105),(s*.109,.205,.076),(s*.108,.109,.032)])]:
  prefix=kind+'.'+side
  bones=[prefix+'.upper',prefix+'.lower',prefix+'.paw']
  for i,name in enumerate(bones):bone(name,coords[i],coords[i+1],'spine' if i==0 else bones[i-1])
  legs[prefix]=(bones,coords)
bpy.ops.object.mode_set(mode='OBJECT')
def segdist(p,a,b):
 d=b-a;t=max(0.,min(1.,(p-a).dot(d)/d.length_squared));return (p-(a+d*t)).length
def leg_weights(p,kind,side):
 names,co=legs[kind+'.'+side]
 ds=[segdist(p,V(co[i]),V(co[i+1])) for i in range(3)]
 w=[1./((d+.013)**3.8) for d in ds];tot=sum(w)
 return {k:x/tot for k,x in zip(names,w)}
for obj in meshes:
 for name in defs:
  if name!='root':obj.vertex_groups.new(name=name)
 is_body=obj.name=='Raccoon_Sculpt_Continuous';is_tail=obj.name=='Raccoon_Ringed_Tail'
 for v in obj.data.vertices:
  p=v.co;x,y,z=p
  if is_tail:
   distances=[segdist(p,*defs['tail_%d'%i]) for i in range(4)]
   weights=[1/(d+.024)**3.7 for d in distances];su=sum(weights)
   w={'tail_%d'%i:val/su for i,val in enumerate(weights)}
  elif is_body:
   head=smooth((-.17-y)/.10)*smooth((z-.13)/.10)
   neck=smooth((-.115-y)/.14)*(1-head)*smooth((z-.14)/.11)*.75
   limb=smooth((.245-z)/.105)*smooth((abs(x)-.025)/.065)
   if not (y<-.084 or y>.065):limb*=.25
   if y<-.30:limb=0
   w={'head':head*(1-limb),'neck':neck*(1-limb),'spine':max(0.,1-head-neck)*(1-limb)}
   if limb>0:
    for k,val in leg_weights(p,'front' if y<0 else 'hind','L' if x>0 else 'R').items():w[k]=val*limb
  elif obj.name.startswith('Digit nail'):
   w={('front' if y<0 else 'hind')+'.'+('L' if x>0 else 'R')+'.paw':1.}
  else:w={'head':1.}
  w=dict(sorted(w.items(),key=lambda kv:kv[1],reverse=True)[:4]);total=sum(w.values())
  for k,val in w.items():
   if val>0.00001:obj.vertex_groups[k].add([v.index],val/total,'REPLACE')
 obj.parent=rig
 mod=obj.modifiers.new('Raccoon_skin','ARMATURE');mod.object=rig;mod.use_deform_preserve_volume=True
# One skinned mesh and three material surfaces instead of dozens of draws.
# Blender's join preserves identically named weight groups and vertex colours.
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:o.select_set(True)
body=next(o for o in meshes if o.name=='Raccoon_Sculpt_Continuous')
bpy.context.view_layer.objects.active=body;bpy.ops.object.join()
body.name='Raccoon_Game_Skin';meshes=[body]
# Turn the exported armature/object world frame so glTF +Y up, -Z is snout.
rig.rotation_euler.z=pi
# Mesh assets share one skeleton; real bone animation, not body-only bob.
for p in rig.pose.bones:p.rotation_mode='XYZ'
scene=bpy.context.scene;scene.render.fps=30
def angle(dy,dz):return atan2(dy,-dz)
def step_leg(prefix,phase,amp,lift,climb=False):
 names,co=legs[prefix];a,b,c=[V(q) for q in co[:3]]
 a0=angle(b.y-a.y,b.z-a.z);b0=angle(c.y-b.y,c.z-b.z)
 L1=sqrt((b.y-a.y)**2+(b.z-a.z)**2);L2=sqrt((c.y-b.y)**2+(c.z-b.z)**2)
 # A stance moves back at nearly constant speed; a swing arcs back to front.
 q=phase%1.
 if q<.55:
  dy=-amp+2*amp*q/.55;dz=0.
 else:
  u=(q-.55)/.45;dy=amp-2*amp*smooth(u);dz=lift*sin(pi*u)
 dy+=c.y-a.y;dz+=c.z-a.z
 d=min(L1+L2-.0001,max(abs(L1-L2)+.0001,sqrt(dy*dy+dz*dz)))
 bend=acos(max(-1.,min(1.,(d*d-L1*L1-L2*L2)/(2*L1*L2))))
 bend*=1 if b0-a0>=0 else -1
 aa=angle(dy,dz)-atan2(L2*sin(bend),L1+L2*cos(bend));bb=aa+bend
 rig.pose.bones[names[0]].rotation_euler.x=aa-a0
 rig.pose.bones[names[1]].rotation_euler.x=(bb-b0)-(aa-a0)
 rig.pose.bones[names[2]].rotation_euler.x=-(bb-b0)+(.20*sin(pi*((q-.55)/.45)) if q>=.55 else 0)
def create_anim(name,frames):
 action=bpy.data.actions.new(name);rig.animation_data_create();rig.animation_data.action=action
 for f in range(0,frames+1,2):
  t=f/frames
  for p in rig.pose.bones:p.rotation_euler=(0,0,0);p.location=(0,0,0)
  if name in ['walk','flee','climb']:
   amp=.039 if name=='walk' else .065 if name=='flee' else .048
   lift=.037 if name=='walk' else .06 if name=='flee' else .065
   for prefix,offset in [('front.L',0.),('hind.R',.25),('front.R',.5),('hind.L',.75)]:step_leg(prefix,t+offset,amp,lift,name=='climb')
   rig.pose.bones['spine'].rotation_euler.x=.024*sin(4*pi*t)
   rig.pose.bones['head'].rotation_euler.x=-.028*sin(4*pi*t)
  elif name=='sniff':
   rig.pose.bones['head'].rotation_euler.x=.20+.105*sin(4*pi*t)
   rig.pose.bones['neck'].rotation_euler.x=.09*sin(2*pi*t)
  else:
   rig.pose.bones['head'].rotation_euler.x=.028*sin(2*pi*t)
   rig.pose.bones['head'].rotation_euler.z=.04*sin(2*pi*t)
  for i in range(4):
   rig.pose.bones['tail_%d'%i].rotation_euler.z=(.065 if name=='idle' else .12)*sin(2*pi*t-i*.52)
   rig.pose.bones['tail_%d'%i].rotation_euler.x=.035*sin(2*pi*t-i*.35)
  for p in rig.pose.bones:p.keyframe_insert(data_path='rotation_euler',frame=f,group=p.name);p.keyframe_insert(data_path='location',frame=f,group=p.name)
 # Use NLA tracks to provide stable names and separate exported clips.
 rig.animation_data.action=None
 tr=rig.animation_data.nla_tracks.new();tr.name=name;strip=tr.strips.new(name,0,action);tr.mute=True
 return action
for name,frames in [('idle',90),('walk',30),('flee',18),('climb',32),('sniff',60)]:create_anim(name,frames)
bpy.ops.object.select_all(action='DESELECT')
for o in meshes+[rig]:o.select_set(True)
bpy.context.view_layer.objects.active=rig
# NLA track export uses muted tracks individually with selected objects.
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,'raccoon-rigged.glb'),export_format='GLB',use_selection=True,export_vertex_color='ACTIVE',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_frame_range=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,'raccoon-rigged.blend'))
print('rigged',len(rig.pose.bones),'bones',len(meshes),'meshes',sum(len(o.data.polygons) for o in meshes),'faces')
