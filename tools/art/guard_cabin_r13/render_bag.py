import bpy,math
from mathutils import Vector
from pathlib import Path
w=Path.cwd()/'.r13-work/bags'
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(Path.cwd()/'assets/jobs/guard/yard-ground-sack.glb'))
bpy.ops.mesh.primitive_plane_add(size=10,location=(0,0,-.002));o=bpy.context.object;m=bpy.data.materials.new('Studio');m.diffuse_color=(.17,.16,.15,1);o.data.materials.append(m)
scene=bpy.context.scene
scene.world.color=(.15,.15,.15)
def light(loc,power,color,size):
 d=bpy.data.lights.new('Softbox','AREA');d.energy=power;d.color=color;d.shape='DISK';d.size=size;o=bpy.data.objects.new('Softbox',d);scene.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector((0,0,.25))-o.location).to_track_quat('-Z','Y').to_euler()
light((-1.5,-1.3,1.9),130,(1,.89,.76),1.25);light((1.3,.3,1.25),110,(.76,.86,1),.8);light((-.6,1.5,1.1),80,(1,1,1),.8)
cam=bpy.data.objects.new('Camera',bpy.data.cameras.new('Camera'));scene.collection.objects.link(cam);scene.camera=cam;cam.location=(1.03,-1.5,.9);cam.rotation_euler=(Vector((0,0,.29))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.lens=64
scene.render.engine='CYCLES';scene.cycles.samples=12;scene.cycles.use_denoising=False;scene.render.resolution_x=720;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='JPEG';scene.render.filepath=str(w/'bag-authoring.jpg');bpy.ops.render.render(write_still=True)
