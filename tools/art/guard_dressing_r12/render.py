"""Asset-only contextual Blender frames. Import actual game GLBs; not Godot gameplay."""
import bpy,math
from pathlib import Path
from mathutils import Vector
G=Path.cwd()/'assets/jobs/guard';O=Path.cwd()/'.r11-work/dressing-r12'
def B(v):return (v[0],-v[2],v[1])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mount(p,at=(0,0,0),yaw=0):
 before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(p));new=set(bpy.data.objects)-before
 for o in new:
  if o.parent not in new:
   o.location+=Vector(B(at));o.rotation_euler.z+=yaw
 return new
mount(G/'keeper-shell-r11.glb');mount(G/'keeper-furnishings-r11.glb');mount(G/'keeper-dressing-r12.glb')
mount(G/'supply/phone-r11.glb',(-.72,.811,-3.90),.15);mount(G/'supply/radio-r11.glb',(.77,.809,-4.05),.26);mount(G/'keeper-anglepoise-r11.glb',(.66,.8,-4.20))
# Existing physical point source positions; studio renderer gives only a preview.
def area(loc,target,power,size,c):
 bpy.ops.object.light_add(type='AREA',location=B(loc));o=bpy.context.object;o.rotation_euler=(Vector(B(target))-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.shape='DISK';o.data.size=size;o.data.color=c
area((0,2.25,-2.62),(-1.3,1.0,-2.5),46,1.3,(1,.70,.42))
area((-1.37,1.82,-4.06),(-1.8,1.05,-3.8),25,.20,(1,.61,.29))
area((.67,1.1,-4.09),(.4,.8,-3.8),10,.12,(1,.66,.36))
area((.2,1.8,-1.30),(-2.2,1.0,-2.1),18,1.2,(.66,.77,1.))
def camera(loc,target,fov):
 bpy.ops.object.camera_add(location=B(loc));o=bpy.context.object;o.rotation_euler=(Vector(B(target))-o.location).to_track_quat('-Z','Y').to_euler();o.data.type='PERSP';o.data.lens=fov;bpy.context.scene.camera=o
def render(name,res):
 sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.samples=24;sc.cycles.use_denoising=False;sc.world.color=(.055,.055,.055);sc.render.resolution_x=res[0];sc.render.resolution_y=res[1];sc.render.resolution_percentage=100;sc.view_settings.view_transform='AgX';sc.render.image_settings.file_format='PNG';sc.render.filepath=str(O/name);bpy.ops.render.render(write_still=True)
camera((-.75,1.42,-2.00),(-2.45,1.1,-2.08),26);render('utility-asset-preview.png',(960,760))
camera((-.23,1.66,-2.40),(-.30,1.38,-4.19),27);render('desk-wall-asset-preview.png',(1200,780))
area((1.1,1.85,-1.7),(2.58,1.25,-1.38),22,1.0,(1,.70,.42))
camera((.85,1.42,-2.78),(2.47,1.25,-1.35),35);render('leash-asset-preview.png',(850,700))
