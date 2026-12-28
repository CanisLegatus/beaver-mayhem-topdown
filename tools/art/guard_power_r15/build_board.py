"""Authored old 2x5 DIN service switchboard, metric, Godot axes via Blender.
Run: blender -b --python tools/art/guard_power_r15/build_board.py -- <output.glb>
"""
import bpy, math, sys
from mathutils import Vector
from pathlib import Path
out=Path(sys.argv[sys.argv.index('--')+1])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def xyz(v):return (v[0],-v[2],v[1])
def mat(n,color,metal=0.,rough=.6):
 m=bpy.data.materials.new(n);m.diffuse_color=(*color,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough
 return m
steel=mat('Weathered enamel olive grey',(.16,.21,.18),.48,.65);edge=mat('Exposed galvanised edge',(.40,.44,.40),.78,.44)
back=mat('Dark recessed steel',(.04,.06,.05),.55,.72);porcelain=mat('Aged breaker phenolic ceramic',(.73,.71,.61),0,.54)
handle=mat('Black thermoset toggle',(.055,.058,.048),.04,.42);brown=mat('Old DIN rail',(.15,.11,.08),.72,.47)
white=mat('Printed faded laminated ivory',(.77,.74,.56),0,.68);ink=mat('Printed ink',(.035,.045,.037),0,.75)
red=mat('Red open stripe',(.52,.06,.038),0,.50);orange=mat('High voltage warning yellow',(.8,.57,.07),0,.57)
static=[]
def box(name,loc,dimensions,m,b=.003,moving=False):
 bpy.ops.mesh.primitive_cube_add(size=1,location=xyz(loc));o=bpy.context.object;o.name=name
 # Bake true metric dimensions directly in local mesh coordinates; Blender's
 # evaluated dimensions can remain stale after two consecutive assignments.
 metric=tuple(abs(v) for v in xyz(dimensions))
 for vertex in o.data.vertices:
  for axis in range(3):vertex.co[axis]*=metric[axis]
 o.data.update();bpy.context.view_layer.update()
 o.data.materials.append(m)
 if b:
  be=o.modifiers.new('Radii pressed sheet / formed mould','BEVEL');be.width=b;be.segments=2
  bpy.ops.object.modifier_apply(modifier=be.name)
  mod=o.modifiers.new('Weighted edge normals','WEIGHTED_NORMAL');bpy.ops.object.modifier_apply(modifier=mod.name)
 if not moving:static.append(o)
 return o
def cyl(name,loc,r,h,m,axis='z',verts=16):
 # Local blender cylinder z -> Godot y; desired panel-normal is Godot z.
 bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=h,location=xyz(loc),rotation=(math.pi/2,0,0) if axis=='z' else (0,0,0))
 o=bpy.context.object;o.name=name;o.data.materials.append(m);static.append(o);return o
def text(name,value,x,y,z,size,m=ink):
 bpy.ops.object.select_all(action='DESELECT')
 c=bpy.data.curves.new(name,'FONT');c.body=value;c.align_x='CENTER';c.align_y='CENTER';c.size=size;c.extrude=.00015;c.resolution_u=3
 font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
 if Path(font).exists():c.font=bpy.data.fonts.load(font)
 o=bpy.data.objects.new(name,c);bpy.context.collection.objects.link(o);o.location=xyz((x,y,z));o.rotation_euler=(math.pi/2,0,0);o.data.materials.append(m)
 bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o.select_set(False);static.append(o)
def strip(name,x,y,z,w,h,m):
 return box(name,(x,y,z),(w,h,.003),m,.0007)
# Cabinet hemmed sidewalls and separate beveled recessed liner. Front face is
# deliberately open and accessible without removing rainproof access cap.
box('Pressed enclosure back', (0,0,.014),(.70,.65,.028),steel,.012)
for x in [-.343,.343]:box('Folded side hem',(x,0,.079),(.023,.65,.132),steel,.009)
for y in [-.314,.314]:box('Folded horizontal hem',(0,y,.079),(.70,.023,.132),steel,.009)
box('Recessed mounting plate',(0,0,.046),(.655,.603,.014),back,.006)
box('Rain drip projecting lip',(0,.336,.085),(.752,.038,.19),edge,.007)
for x in [-.302,.302]:
 for y in [-.272,.272]:
  cyl('Cabinet countersunk screw',(x,y,.057),.008,.004,edge)
  strip('Screw screwdriver slot',x,y,.060,.013,.0017,back)
for y in [-.139,.091]:
 box('Rolled top hat DIN rail',(0,y,.061),(.613,.046,.017),brown,.002)
 box('DIN rail folded edge upper',(0,y+.021,.075),(.613,.006,.02),edge,.0017)
 box('DIN rail folded edge lower',(0,y-.021,.075),(.613,.006,.02),edge,.0017)
# Physical switches: each pivot origin in the real socket, so runtime
# rotation moves only lever. Molded housings, seam/recess and slotted screws.
labels=['ДВОР','ЛЕВ. УЛ.','ВОРОТА','ПР. УЛ.','ЛЕВ. ТЫЛ','ПР. ТЫЛ','ЗАД. ДВ.','СТОЛ','СТОРОЖКА']
for i in range(9):
 row=i//5;col=i%5;x=(col-2)*.123;y=.091-row*.230
 box('Breaker %02d housing'%(i+1),(x,y,.095),(.092,.149,.069),porcelain,.006)
 box('Breaker bezel',(x,y+.008,.132),(.059,.068,.018),handle,.004)
 box('Deep lever slot',(x,y+.006,.144),(.035,.045,.006),back,.002)
 # Modeled short handle with ridged lip, pivot center on breaker slot.
 o=box('Lever_%02d'%i,(x,y+.006,.148),(.032,.024,.031),handle,.003,True)
 # Specific shaped lip sticks out from socket and rotates with lever.
 lip=box('Handle ridged gripping lip',(x,y+.017,.167),(.034,.009,.010),red,.002,True)
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);lip.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.object.join();o.name='Lever_%02d'%i
 for sy in [-.057,.057]:
  cyl('Terminal slotted screw head',(x,y+sy,.133),.008,.006,edge)
  strip('Terminal screwdriver slot',x,y+sy,.137,.011,.002,back)
 strip('Circuit number plate',x,y-.087,.134,.109,.029,white)
 text('Circuit ID %02d'%(i+1),f'{i+1:02d} {labels[i]}',x,y-.087,.137,.012)
# Empty DIN reserve position, covered by a neutral blank, never interactive.
box('Reserve blank',(.246,-.139,.095),(.092,.149,.069),porcelain,.006)
strip('Reserve plate',.246,-.226,.134,.109,.029,white)
text('Reserve title','РЕЗЕРВ',.246,-.226,.137,.012)
# Engraved legend and real printed high voltage sign.
strip('Upper nameplate',0,.235,.061,.46,.085,white)
text('Panel title','ЩИТ ОСВЕЩЕНИЯ',0,.251,.064,.029)
text('Panel subtitle','220 В    •    ЩР-10',0,.217,.064,.017)
strip('Warning plate',0,-.254,.064,.414,.056,orange)
text('Warning text','!  ОПАСНО • 220 В',0,-.254,.068,.020)
# Lower compression glands and three solid conduit lengths route to casing.
for x in [-.17,0,.17]:
 cyl('Hexagonal cable gland',(x,-.326,.083),.021,.025,edge,axis='y',verts=6)
 cyl('Rubber gasket',(x,-.343,.083),.016,.025,back,axis='y')
 cyl('Vertical steel conduit',(x,-.414,.083),.012,.145,steel,axis='y')
# Export static joined per material via single object to keep draw surfaces
# small on mobile, while nine toggles remain independent nodes.
bpy.ops.object.select_all(action='DESELECT')
for o in static:o.select_set(True)
bpy.context.view_layer.objects.active=static[0];bpy.ops.object.join()
bpy.context.object.name='AuthoredOutdoorElectricalEnclosure'
out.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_apply=True,export_yup=True)
