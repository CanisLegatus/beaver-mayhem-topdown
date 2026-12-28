"""Rebind exact R13 source geometry, with front door and casements separable.
All original static materials/geometry stay batched; only moving groups split.
Run from project root with Blender background. UVs, textures, and original
door joinery are retained. The casements are exported in their closed pose.
"""
import bpy,bmesh,json,struct,math
from pathlib import Path
from mathutils import Vector,Matrix
root=Path.cwd()
target=root/'assets/jobs/guard/keeper-shell-r11.glb'
original=target.read_bytes()
doc=json.loads(original[20:20+struct.unpack_from('<I',original,12)[0]])
previous={m['name']:m['pbrMetallicRoughness']['baseColorFactor'] for m in doc['materials'] if 'baseColorFactor' in m['pbrMetallicRoughness']}
bpy.ops.wm.open_mainfile(filepath=str(root/'assets/source/guard-r11/cabin_r11_source.blend'))
groups=set(('PorchLens ceiling_plate conduit_straps corners exterior_junction exterior_service_conduit floor front_door_hinges front_door_knob front_door_rails front_door_stiles front_door_weather_rails front_door_weather_stiles front_fixed_case front_fixed_door front_fixed_outercase front_flower_box plinth porch_cage porch_fixture rear_base rear_flower_box rear_head rear_jamb rear_toe shell_front shell_left shell_rear shell_right skirting wall_cap window_casement window_header window_hinge window_jamb window_muntin window_sill').split())
groups.update(['Front window rain cap','Front door rain cap','Service ventilation back','Vent mortised frame','Vent angled louvers','Vent countersunk screws','Front masonry drip trim','Front bottom drip moulding','Attic access ladder rails','Ladder iron shoe','Attic ladder top stay','Ladder individual mortised rungs','Ladder visible peg heads'])
door_groups={'front_fixed_door','front_door_stiles','front_door_rails','front_door_weather_stiles','front_door_weather_rails','front_door_knob'}
buckets={}
for o in list(bpy.context.scene.objects):
 if o.type!='MESH':continue
 group=o.name.split(' · ')[0]
 if group not in groups:continue
 key=o.data.materials[0].name if len(o.data.materials) else o.name
 if group in ('window_casement','window_muntin'):
  for side in (-1,1):
   cp=o.copy();cp.data=o.data.copy();bpy.context.collection.objects.link(cp)
   bm=bmesh.new();bm.from_mesh(cp.data)
   bmesh.ops.delete(bm,geom=[v for v in bm.verts if (cp.matrix_world@v.co).x*side<0],context='VERTS')
   bm.to_mesh(cp.data);bm.free()
   # Original casements are open outward at 78 degrees in the source.
   # Return them to the horizontal closed frame and stretch only along
   # the sash width so both leaves meet in the actual 1.65 m aperture.
   pivot=Vector((side*.825,4.435,1.52))
   r=Matrix.Rotation(math.radians(side*78),4,'Z')
   for v in cp.data.vertices:
    world=cp.matrix_world@v.co
    # Godot -Z translates to Blender +Y. Left opens +78 Blender rotation,
    # Right opens -78. Unrotate opposite and extend closed leaf by 8.8%.
    d=r@(world-pivot);d.x*=1.088
    v.co=cp.matrix_world.inverted()@(pivot+d)
   buckets.setdefault(('WindowLeft' if side<0 else 'WindowRight',key),[]).append(cp)
 else:
  cp=o.copy();cp.data=o.data.copy();bpy.context.collection.objects.link(cp)
  label='FrontDoorLeaf' if group in door_groups else ('PorchLens' if key=='Porch amber lens' else 'keeper-shell-r11')
  buckets.setdefault((label,key),[]).append(cp)
out=[]
for (label,key),objects in buckets.items():
 bpy.ops.object.select_all(action='DESELECT')
 for o in objects:o.select_set(True)
 bpy.context.view_layer.objects.active=objects[0]
 if len(objects)>1:bpy.ops.object.join()
 o=bpy.context.object;o.name=label if label=='PorchLens' else label+' · '+key
 out.append(o)
bpy.ops.object.select_all(action='DESELECT')
for o in out:o.select_set(True)
tmp=target.with_name('keeper-shell-r14.staged.glb')
bpy.ops.export_scene.gltf(filepath=str(tmp),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT',export_image_format='AUTO',export_apply=True)
b=tmp.read_bytes();l,typ=struct.unpack_from('<II',b,12);doc=json.loads(b[20:20+l]);tail=b[20+l:]
for m in doc['materials']:
 if m['name'] in previous:m['pbrMetallicRoughness']['baseColorFactor']=previous[m['name']]
j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4);blob=b[:8]+struct.pack('<I',12+8+len(j)+len(tail))+struct.pack('<II',len(j),typ)+j+tail
# Atomic update, avoid modifying any hardlinked staging file in place.
tmp.write_bytes(blob);tmp.replace(target)
print('R14_SHELL',len(blob),[(n['name'],n.get('mesh')) for n in doc['nodes']])
# The exterior handle is a reflected copy of the exact accepted brass mesh.
# Apply after batching/export so the rest of the shell stays unchanged.
import runpy
runpy.run_path(str(root/'tools/art/guard_portals_r14/add_exterior_handle.py'))['add_handle'](target)
