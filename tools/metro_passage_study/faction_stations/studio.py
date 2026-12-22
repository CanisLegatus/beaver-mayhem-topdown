"""Optical proof of actual authored GLBs rendered in Blender Cycles outside the game."""
import bpy,math,sys,os,json
from mathutils import Vector,Matrix
from pathlib import Path
md=Path(os.environ['RUIN_MODELS']);out=Path(os.environ['CAPTURE_DIR']);out.mkdir(parents=True,exist_ok=True)
views=json.loads(Path(os.environ['RUIN_VIEWS']).read_text());bpy.ops.wm.read_factory_settings(use_empty=True)
def v(p):x,y,z=p;return Vector((x,-z,y))
def add(file,pt=(0,0,0),yaw=0):
 was=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(md/(file+'.glb')))
 roots=[obj for obj in set(bpy.data.objects)-was if not obj.parent]
 for obj in roots:obj.matrix_world=Matrix.Translation(v(pt)) @ Matrix.Rotation(math.radians(yaw),4,"Z") @ obj.matrix_world
 return roots
for k in ('entry','shaft','platform','facilities','city','bridge','interchange'):
 add(k,(0,-6.4,0) if k in ('bridge','interchange') else (0,0,0))
for optional in ('passagedress','galleryjoint'):
 if (md/(optional+'.glb')).exists():add(optional)
wc_roots=[]
for key,x,z,w in [('public',5.05,-4.35,1.18),('public',5.05,.95,1.18),('cubicle',8.03,-6.15,.85),('cubicle',8.03,-4.20,.85),('janitor',8.75,2.35,.86)]:
 roots=add('leaf'+key,(x,0,z-w/2),88 if key!='cubicle' or z<-5 else 0)
 if key=='public' and z<0:wc_roots=[(q,q.matrix_world.copy()) for q in roots]
scene=bpy.context.scene
for pt,energy,col,rad in views['lights']:
 l=bpy.data.lights.new('fixture','POINT');l.energy=energy;l.color=tuple(int(col[k:k+2],16)/255 for k in (0,2,4));l.shadow_soft_size=.38
 o=bpy.data.objects.new('lamp',l);scene.collection.objects.link(o);o.location=v(pt)
ca=bpy.data.cameras.new('eye-level');o=bpy.data.objects.new('review camera',ca);scene.collection.objects.link(o);scene.camera=o
scene.world=bpy.data.worlds.new('ambient');scene.world.color=(.14,.135,.12);scene.view_settings.exposure=.42
scene.render.engine='CYCLES';scene.cycles.samples=int(os.getenv('SAMPLES',20));scene.cycles.use_denoising=os.getenv('DENOISE','0')=='1';scene.cycles.max_bounces=3;scene.cycles.sample_clamp_indirect=1.5
scene.render.resolution_x=960;scene.render.resolution_y=588;scene.render.resolution_percentage=int(os.getenv('SIZE',100))
for name,(eye,aim,lens) in views['cameras'].items():
 if os.environ.get('SHOTS') and name not in os.environ['SHOTS'].split(','):continue
 angle={'wc_closed':0,'wc_ajar':42.7,'wc_open':88}.get(name,88)
 ht=Matrix.Translation(v((5.05,0,-4.35-1.18/2)))
 for d,baseline in wc_roots:d.matrix_world=ht @ Matrix.Rotation(math.radians(angle-88),4,'Z') @ ht.inverted() @ baseline
 o.location=v(eye);o.rotation_euler=(v(aim)-o.location).to_track_quat('-Z','Y').to_euler();ca.lens=lens
 scene.render.filepath=str(out/(name+'.png'));bpy.ops.render.render(write_still=True)
