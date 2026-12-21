"""Approved G3 exact original body. No spatial modifications outside the face seam.
Blender only copies source bind vertices and creates technical QEM index assets."""
import bpy,sys,math,json
from mathutils import Vector
from pathlib import Path
w=Path(sys.argv[-1]);m=bpy.data.objects['QHead'];matrix=m.matrix_world.copy()
shape=m.data.shape_keys.key_blocks[0] if m.data.shape_keys else None
verts=[matrix@(shape.data[v.index].co if shape else v.co) for v in m.data.vertices]
faces=[tuple(f.vertices) for f in m.data.polygons]
# Original A15F head on this artifact not shipped. Crop only beneath the new
# accepted head's exact shoulder plane; no edits to vertices outside that overlap.
z0=.5223489999771118
def face_center(face):
 return sum((verts[i] for i in face),Vector())/len(face)
def body(f):
 center=face_center(f)
 return not (center.z>.443 and center.x+center.z-z0>-.071)
bf=[f for f in faces if body(f)]
active=sorted(set(i for f in bf for i in f));index={i:k for k,i in enumerate(active)}
v=[verts[i]+Vector((.25,.026,0)) for i in active]
active_shape_v=max((q.z for q in v if q.x<.067 and -.17<q.x),default=0)
print("approved master",len(verts),len(faces),"body",len(v),len(bf),"withers probe",active_shape_v)
print("mat names",[(s.material.name if s.material else "") for s in m.material_slots])
bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False)
def mk(name,coords,ff):
 geo=bpy.data.meshes.new(name);geo.from_pydata(coords,[],ff);geo.update()
 node=bpy.data.objects.new(name,geo);bpy.context.collection.objects.link(node)
 for p in geo.polygons:p.use_smooth=True
 return node
ob=mk("hounds_coat",v,[tuple(index[i] for i in f) for f in bf])
mat=bpy.data.materials.new("zhuchka_g3_coat");mat.diffuse_color=(.29,.115,.049,1.)
mat.use_nodes=True;mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=mat.diffuse_color
ob.data.materials.append(mat);ob.select_set(True);bpy.context.view_layer.objects.active=ob
# Read-only high mesh witness; no geometry imported to the game at this resolution.
def out(path):
 bpy.ops.export_scene.gltf(use_selection=True,filepath=str(w/'out'/path),export_format="GLB",export_apply=True,export_yup=True)
out("G3-exact-body-master.glb")
m=ob.data
for lod,n in [('detail',20800),('mobile',9900)]:
 clone=ob.copy();clone.data=m.copy();bpy.context.collection.objects.link(clone)
 clone.name="hounds_coat";clone.data.name="hounds_coat"
 ob.name="G3-High-Derived";ob.select_set(False)
 clone.select_set(True);bpy.context.view_layer.objects.active=clone
 p=clone.modifiers.new("Budget quadric error: original skeleton absent","DECIMATE")
 p.decimate_type='COLLAPSE';p.ratio=n/len(m.polygons);p.use_collapse_triangulate=True
 bpy.ops.object.modifier_apply(modifier=p.name)
 mesh=clone.data
 print(lod,len(mesh.vertices),len(mesh.polygons),min(p.co.z for p in mesh.vertices))
 out(lod+".glb")
 bpy.data.objects.remove(clone,do_unlink=True)
