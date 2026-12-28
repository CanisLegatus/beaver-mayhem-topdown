"""Asset presentation only: actual GLB meshes, not a game screenshot."""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
ROOT=Path.cwd();G=ROOT/'assets/jobs/guard';S=G/'supply'; O=ROOT/'.r11-work/props'
def reset():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c,r=.75):
 a=bpy.data.materials.new(name);a.use_nodes=True;p=a.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r;return a
def mount(path,loc=(0,0,0),yaw=0):
 before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(path));new=set(bpy.data.objects)-before
 for o in new:
  if o.parent not in new:
   o.location+=Vector(loc);o.rotation_euler.z+=yaw
 return new
def box(name,loc,dimensions,m):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=name;o.dimensions=dimensions;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
 mod=o.modifiers.new('edge','BEVEL');mod.width=.006;mod.segments=2
def area(loc,target,power,size,color):
 bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.shape='DISK';o.data.size=size;o.data.color=color
def camera(loc,target,width):
 bpy.ops.object.camera_add(location=loc);o=bpy.context.object;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();o.data.type='ORTHO';o.data.ortho_scale=width;bpy.context.scene.camera=o
def render(name,res=(1000,800)):
 scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=False
 scene.world.color=(.13,.13,.13);scene.render.resolution_x=res[0];scene.render.resolution_y=res[1];scene.render.resolution_percentage=100
 scene.view_settings.view_transform='AgX';scene.render.image_settings.file_format='PNG';scene.render.filepath=str(O/name);bpy.ops.render.render(write_still=True)
reset()
floor=mat('Preview only dark cedar',(.125,.065,.028));wall=mat('Preview only plank finish',(.19,.097,.045))
mount(G/'keeper-tea-counter-r11.glb')
mount(G/'keeper-tea-utensils-r11.glb')
mount(S/'cabinet-r11.glb',(.24,.23,1.22))
mount(G/'keeper-enamel-kettle.glb',(-.34,.04,.79))
mount(G/'keeper-glazed-mug.glb',(-.34,-.21,.79))
mount(S/'jug.glb',(.65,-.43,.024))
box('Preview wooden room ground',(0,0,-.035),(3,3,.07),floor)
for i in range(10):box('Preview cedar boards',(0,.30,.1+i*.21),(2.6,.045,.205),wall)
camera((2.3,-4.5,2.4),(0,0,.81),2.5)
area((-.85,-1.7,2.8),(0,0,.85),100,1.5,(1,.66,.37));area((1,-.8,1.8),(0,0,1.0),24,1.0,(.63,.76,1))
render('tea-corner.png')
reset();floor=mat('Preview walnut base',(.18,.09,.04))
box('Preview desk',(.0,.0,-.032),(1.6,.80,.064),floor)
mount(S/'phone-r11.glb',(-.39,-.06,0),.15)
mount(G/'keeper-anglepoise-r11.glb',(0,.11,0))
mount(S/'radio-r11.glb',(.39,.03,0),.26)
camera((.85,-1.6,1.3),(0,0,.17),1.35)
area((-.55,-.7,1.1),(0,0,.1),42,.7,(1,.65,.36));area((.55,.2,1.2),(0,0,.1),25,.9,(.70,.83,1))
render('desk-props.png',(1200,650))
reset();mount(G/'keeper-caged-plafon-r11.glb')
wall=mat('Preview ceiling',(.19,.095,.044));box('Preview ceiling',(0,0,.04),(.70,.65,.065),wall)
camera((.6,-.6,-.55),(0,0,-.12),.59)
area((-.25,-.4,-.5),(0,0,-.17),28,.35,(1,.70,.39));area((.35,.2,-.25),(0,0,-.14),16,.28,(.65,.80,1))
render('pendant.png',(780,780))
