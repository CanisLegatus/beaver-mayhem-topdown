"""Non-game image provenance: Blender Cycles evaluates the genuine MOBILE GLBs; no Blender modeled assets."""
import bpy,math,sys,os,json
from mathutils import Vector
from pathlib import Path
src=Path(os.environ['RUIN_SOURCES']);md=Path(os.environ['RUIN_MODELS']);out=Path(os.environ['CAPTURE_DIR']);out.mkdir(parents=True,exist_ok=True)
views=json.loads((src/'views.json').read_text());bpy.ops.wm.read_factory_settings(use_empty=True)
def v(p):x,y,z=p;return Vector((x,-z,y))
for file in sorted(md.glob('*.glb')):
 was=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(file))
 if file.stem in ('bridge','interchange'):
  for obj in set(bpy.data.objects)-was:
   if not obj.parent:obj.location.z-=6.4
scene=bpy.context.scene
for pt,energy,col,rad in views['lights']:
 l=bpy.data.lights.new('fixture','POINT');l.energy=energy;l.color=tuple(int(col[k:k+2],16)/255 for k in (0,2,4));l.shadow_soft_size=.26
 o=bpy.data.objects.new('lamp',l);scene.collection.objects.link(o);o.location=v(pt)
ca=bpy.data.cameras.new('player eye');o=bpy.data.objects.new('inspection',ca);scene.collection.objects.link(o);scene.camera=o
scene.world=bpy.data.worlds.new('ambient');scene.world.color=(.12,.13,.12);scene.view_settings.exposure=.35
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False;scene.cycles.max_bounces=3
scene.render.resolution_x=960;scene.render.resolution_y=588;scene.render.resolution_percentage=100
for name,(eye,aim,lens) in views['cameras'].items():
 if os.environ.get('SHOTS') and name not in os.environ['SHOTS'].split(','):continue
 o.location=v(eye);o.rotation_euler=(v(aim)-o.location).to_track_quat('-Z','Y').to_euler();ca.lens=lens
 scene.render.filepath=str(out/(name+'.png'));bpy.ops.render.render(write_still=True)
