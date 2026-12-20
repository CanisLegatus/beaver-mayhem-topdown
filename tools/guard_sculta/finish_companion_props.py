"""Pack only accessory meshes already modeled in Sculta and their canvas texture."""
from pathlib import Path
import math
import sys
import bpy
import numpy as np

source, dest = map(Path, sys.argv[-2:])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))
mat=bpy.data.materials.get("canvas")
n=128
rng=np.random.default_rng(8156)
y,x=np.indices((n,n))
weave=np.sin(x*math.tau/4)*np.sin(y*math.tau/4)*.36
wear=(np.cos(x*math.tau/31)*np.cos(y*math.tau/49))*.22
grit=rng.uniform(-1,1,(n,n))*.24
tint=np.array([.50,.39,.27])
rgb=(tint[None,None,:]+(weave+wear+grit)[:,:,None]*.16).clip(.09,.99)
arr=np.ones((n,n,4),dtype=np.float32);arr[:,:,:3]=rgb
img=bpy.data.images.new("Worn canvas",width=n,height=n,alpha=False)
img.pixels.foreach_set(arr.reshape(-1));img.pack()
mat.use_nodes=True;nt=mat.node_tree
tex=nt.nodes.new("ShaderNodeTexImage");tex.image=img
sh=next(ntd for ntd in nt.nodes if ntd.type=="BSDF_PRINCIPLED")
nt.links.new(tex.outputs["Color"],sh.inputs["Base Color"])
objects=[o for o in bpy.context.scene.objects if o.type=="MESH"]
bpy.ops.object.select_all(action="DESELECT")
for ob in objects:
    ob.select_set(True)
    uv=ob.data.uv_layers.active or ob.data.uv_layers.new()
    uv.name="CanvasUV"
    if "worn_mattress" not in ob.name:continue
    for f in ob.data.polygons:
        mw=ob.matrix_world;normal=(mw.to_3x3()@f.normal).normalized()
        dom=max(range(3),key=lambda j:abs(normal[j]))
        ix,iy=[j for j in range(3) if j!=dom]
        for j in f.loop_indices:
            p=mw@ob.data.vertices[ob.data.loops[j].vertex_index].co
            uv.data[j].uv=(p[ix]*3.1,p[iy]*3.1)
bpy.context.view_layer.objects.active=objects[0]
bpy.ops.object.join()
bpy.context.object.name="ZhuchkaBedAndBowl"
bpy.ops.export_scene.gltf(filepath=str(dest),export_format="GLB",export_apply=True)
