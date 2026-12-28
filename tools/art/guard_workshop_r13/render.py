"""Asset-only contextual Blender previews of actual workshop GLBs."""
import bpy,math
from pathlib import Path
from mathutils import Vector
G=Path.cwd()/'assets/jobs/guard/supply';O=Path.cwd()/'.r13-work/workshop'
def B(v):return (v[0],-v[2],v[1])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mount(p):
 before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(p));return set(bpy.data.objects)-before
mount(G/'court.glb');mount(G/'rear_yard_extensions.glb')
old=mount(G/'court_detail.glb')
for o in old:
 n=o.name.lower()
 if ('west tool and bicycle hardstanding' in n and 'concrete' not in n) or 'west sheltered maintenance rack' in n or 'west wall side workbench' in n:bpy.data.objects.remove(o,do_unlink=True)
mount(G/'workshop-r13.glb')
def area(loc,target,power,size,c):
 bpy.ops.object.light_add(type='AREA',location=B(loc));o=bpy.context.object;o.rotation_euler=(Vector(B(target))-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.shape='DISK';o.data.size=size;o.data.color=c
area((-2.5,4.5,2.4),(-5.65,.85,1.8),460,4,(1,.84,.64))
area((-5.1,2.7,.7),(-5.6,.6,1.5),95,1.2,(1,.72,.44))
def camera(loc,target,lens):
 bpy.ops.object.camera_add(location=B(loc));o=bpy.context.object;o.rotation_euler=(Vector(B(target))-o.location).to_track_quat('-Z','Y').to_euler();o.data.type='PERSP';o.data.lens=lens;bpy.context.scene.camera=o
def render(name,res):
 sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.samples=20;sc.cycles.use_denoising=False;sc.world.color=(.20,.20,.20);sc.render.resolution_x=res[0];sc.render.resolution_y=res[1];sc.render.resolution_percentage=100;sc.view_settings.view_transform='AgX';sc.render.image_settings.file_format='PNG';sc.render.filepath=str(O/name);bpy.ops.render.render(write_still=True)
camera((-1.85,1.56,1.305),(-5.65,.85,2.30),26);render('workshop-context.png',(1100,720))
camera((-3.25,1.12,1.9),(-5.70,.68,1.90),32);render('bike-closeup.png',(1000,700))
camera((-4.55,1.40,.56),(-6.02,1.00,-.05),37);render('vise-tools-closeup.png',(850,700))
