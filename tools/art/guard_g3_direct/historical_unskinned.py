import bpy,sys
from mathutils import Vector
from pathlib import Path
w=Path(sys.argv[-1]);m=bpy.data.objects['QHead'];matrix=m.matrix_world.copy()
shape=m.data.shape_keys.key_blocks[0]
v=[matrix@shape.data[p.index].co+Vector((.25,.026,0)) for p in m.data.vertices]
f=[tuple(p.vertices) for p in m.data.polygons]
bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False)
geo=bpy.data.meshes.new("G3 authorized original visible geometry");geo.from_pydata(v,[],f);geo.update()
m=bpy.data.objects.new("G3 approved historic source",geo);bpy.context.collection.objects.link(m)
for p in geo.polygons:p.use_smooth=True
m.select_set(True);bpy.context.view_layer.objects.active=m
bpy.ops.export_scene.gltf(use_selection=True,filepath=str(w/'out/historic-original.glb'),export_format='GLB',export_apply=True,export_yup=True)
