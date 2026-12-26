"""Rebind the authored four-tool courier for the distance-constrained Godot delivery rig.
blender -b -t 2 -P 05_runtime_skin.py -- four-stage-source.blend output-directory
No sculpt or shader regeneration; preserve the Hullyeah core and original textures.
"""
import bpy,json,math,os,sys
from mathutils import Vector,Matrix
from collections import Counter
src,output=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.open_mainfile(filepath=os.path.abspath(src))
os.makedirs(output,exist_ok=True)
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
rig.animation_data_clear()
rig.data.pose_position='REST'
bpy.context.view_layer.update()
actor=[o for o in bpy.data.objects if o.type=='MESH' and not o.hide_render and o.vertex_groups]
drop=('Batched ','Soft quilted flap','Gray liner exposed','Delivery depot fabric','Flat reinforced','Curled carrying','Render groom','Furred eyelid edge fibres')
retain=[o for o in actor if not o.name.startswith(drop)]
assert len(retain)>150
for o in actor:
 if o not in retain:o.hide_set(True);o.hide_render=True
bpy.ops.object.select_all(action='DESELECT')
T=Matrix.Rotation(math.pi/2,4,'Z')
DZ=.013
N=Matrix.Translation(Vector((0,0,-DZ)))@T
# Calibrate the actual flat BoneDry bones to anatomical joints of the finished sculpt.
# Positions expressed in the sculpt's own coordinates (Y negative is forward).
rest={'pelvis':(0,.00,.83),'spine':(0,.01,1.015),'chest':(0,.015,1.245),'head':(0,.02,1.342),
      'tail_1':(0,.138,.755),'tail_2':(0,.340,.400)}
for side,sign in [('L',1),('R',-1)]:
 for k,p in {'thigh':(.123,.020,.835),'shin':(.135,-.005,.490),'foot':(.129,.009,.063),
             'upper_arm':(.214,.043,1.286),'forearm':(.328,.020,1.048)}.items():
  rest[k+'_'+side]=(p[0]*sign,p[1],p[2])
bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
inv=rig.matrix_world.inverted()
for b in rig.data.edit_bones:
 if b.name in rest:
  d=inv@Vector(rest[b.name])-b.head;b.head+=d;b.tail+=d
bpy.ops.object.mode_set(mode='OBJECT')
# The finished anatomical UV is used for runtime PBR; Hullyeah atlas stays in the source.
def s(a,b,x):
 q=max(0,min(1,(x-a)/(b-a)))
 return q*q*(3-2*q)
def jacket(p,attachments=False):
 x,y,z=p
 side='L' if x>=0 else 'R'
 lower=1-s(.993,1.068,z)
 spine=s(.83,1.04,z)
 chest=s(1.04,1.235,z)
 arm=s(.184,.315,abs(x))*(.31+.69*(1-s(1.09,1.225,z))) if not attachments else 0
 return {'pelvis':(1-arm)*(1-spine),'spine':(1-arm)*spine*(1-chest),'chest':(1-arm)*spine*chest,
 'upper_arm_'+side:arm*(1-lower),'forearm_'+side:arm*lower}
def limb(p,side):
 _,_,z=p
 ankle=1-s(.223,.279,z);knee=s(.415,.565,z);hip=s(.738,.87,z)
 return {'foot_'+side:ankle,'shin_'+side:(1-ankle)*(1-knee),'thigh_'+side:(1-ankle)*knee*(1-hip),'pelvis':(1-ankle)*knee*hip}
head=('Sculta/Hullyeah cap','Sculta/Hullyeah ear','Sculta/Hullyeah visor','Sculta sculpt / Hullyeah conditioned head','Pinna','Folded helix','Natural recessed','Anatomical furred','Furred eyelid','Sculpted flattened triangular nasal','Natural nare','Embedded natural mouth','Anatomical curved incisor','Tapered vibrissa','Visor edge','Cap panel','Covered cap','Depot cap','Original cap')
boot=('Sculta/Hullyeah boot','Sculta/Hullyeah sole','Crossed boot','Toe cap stitched','Sole tread lug')
jcoat=('Sculta/Hullyeah coat','Conformal reflective','Contoured shoulder','Sculta/Hullyeah cuff')
jattachments=('Sculta/Hullyeah collar','Sculta/Hullyeah flap','Sculta/Hullyeah pocket','Pocket double','Rain flap','Recessed pocket','Centre zipper','Interlocked zipper','Zipper pull','Jacket label','Name patch')
counts=Counter();counts['objects']=len(retain)
for o in retain:
 world=o.matrix_world.copy()
 o.parent=None;o.matrix_world=Matrix.Identity(4)
 for modifier in list(o.modifiers):o.modifiers.remove(modifier)
 for g in list(o.vertex_groups):o.vertex_groups.remove(g)
 n=o.name
 new={}
 vcoords=[world@v.co for v in o.data.vertices]
 # Keep production source originals untouched; output source contains both the underlying rigid
 # material objects and the exported batched skin.
 only=o.data.uv_layers.active_render if hasattr(o.data.uv_layers,'active_render') else None
 if only is None:
  only=next((x for x in o.data.uv_layers if x.active_render),None)
 uv=[tuple(d.uv) for d in only.data] if only else None
 while o.data.uv_layers:o.data.uv_layers.remove(o.data.uv_layers[0])
 if uv:
  u=o.data.uv_layers.new(name='Courier Authored UV')
  for l,v in zip(u.data,uv):l.uv=v
 else:
  o.data.uv_layers.new(name='Courier Authored UV')
 for v,p in zip(o.data.vertices,vcoords):
  x,y,z=p;side='L' if x>=0 else 'R'
  if n.startswith(head):w={'head':1}
  elif n.startswith(boot):w={'foot_'+side:1};counts['rigid_boot_vertices']+=1
  elif n.startswith(('Sculta/Hullyeah pants','Trouser outside seam')):
   # 28 mm internal overlap keeps hard boots and flexible trousers connected in flexion.
   p.z-=.028*(1-s(.242,.331,p.z));w=limb(p,side)
  elif n.startswith(('Sculta/Hullyeah paw','Paw flexion crease')):
   w={'forearm_'+side:1}
  elif n.startswith('Sculta sculpt / Hullyeah conditioned paddle'):
   q=s(.19,.35,y);w={'tail_1':1-q,'tail_2':q}
  elif n.startswith(jcoat):
   w=jacket(p)
   if n.startswith('Sculta/Hullyeah cuff'):w={'forearm_'+side:1}
  elif n.startswith(jattachments):w=jacket(p,True)
  else:raise RuntimeError('No anatomy region for '+n)
  pairs=sorted(((name,x) for name,x in w.items() if x>.001),key=lambda a:-a[1])[:4]
  total=sum(x for _,x in pairs);assert total>.99
  for name,x in pairs:
   if name not in new:new[name]=o.vertex_groups.new(name=name)
   new[name].add([v.index],x/total,'REPLACE')
  v.co=N@p
  counts['vertices']+=1
  counts['max_weights']=max(counts['max_weights'],len(pairs))
 o.data.update()
 o.select_set(True)
# Move armature into the same +X-forward game local space, with the original 18 BoneDry joint names.
rig.matrix_world=N@rig.matrix_world
# Treat fine ornaments as material surfaces of the same single skinned model, not hundreds of draw calls.
bpy.context.view_layer.objects.active=next(o for o in retain if o.name=='Sculta/Hullyeah coat')
bpy.ops.object.join()
mesh=bpy.context.object;mesh.name='Courier / Rebound authored surfaces'
mod=mesh.modifiers.new('Courier BoneDry runtime binding','ARMATURE');mod.object=rig;mod.use_deform_preserve_volume=False
mesh.data.calc_loop_triangles();counts['triangles']=len(mesh.data.loop_triangles);counts['materials']=len(mesh.data.materials)
rig.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(output,'courier_rebound.glb'),export_format='GLB',use_selection=True,export_yup=True,export_apply=True,export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(output,'courier_runtime_source.blend'))
open(os.path.join(output,'binding.json'),'w').write(json.dumps(counts,indent=2))
print('RUNTIME_SKIN',dict(counts))
