"""Combine actual Sculta meshes into bounded material surfaces; add a 256px physically tiled color."""
import bpy,sys,numpy as np
from pathlib import Path
A,B=map(Path,sys.argv[-2:])
P={'paving':(.10,.11,.105),'earth':(.19,.168,.13),'faded':(.24,.279,.262),'pine':(.189,.103,.071),'trim':(.35,.207,.097),'stone':(.263,.242,.201),'asphalt':(.069,.083,.098),'leaf':(.085,.136,.065),'deep':(.04,.083,.06),'iron':(.073,.113,.083),'red':(.29,.107,.075)}
r=np.random.default_rng(8149);n=256
a=r.normal(size=(n,n));b=np.fft.fft2(a)
y,x=np.meshgrid(np.fft.fftfreq(n),np.fft.fftfreq(n));freq=(x*x+y*y)
z=np.fft.ifft2(b*np.exp(-freq*650.)).real
h=(a*.020+z*.37).astype(np.float32)
for g in A.glob('*.glb'):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(g))
 for m in bpy.data.materials:
  name=m.name.split('.')[0]
  if name not in P:continue
  arr=np.zeros((n,n,4),dtype=np.float32);arr[:,:,:3]=np.clip(np.asarray(P[name])+h[:,:,None],.003,1.);arr[:,:,3]=1
  frame=bpy.data.images.new(name,width=n,height=n,alpha=False);frame.pixels.foreach_set(arr.reshape(-1));frame.pack()
  m.use_nodes=True;nt=m.node_tree;t=nt.nodes.new('ShaderNodeTexImage');t.image=frame
  sh=next(o for o in nt.nodes if o.type=='BSDF_PRINCIPLED');nt.links.new(t.outputs['Color'],sh.inputs['Base Color'])
 objs=[o for o in bpy.context.scene.objects if o.type=='MESH'];bpy.ops.object.select_all(action='DESELECT')
 for o in objs:
  if o.data.users>1:o.data=o.data.copy()
  o.select_set(True);u=o.data.uv_layers.active or o.data.uv_layers.new();W=o.matrix_world
  for f in o.data.polygons:
   N=(W.to_3x3()@f.normal).normalized();i=max(range(3),key=lambda j:abs(N[j]));a1,a2=[j for j in range(3) if j!=i]
   for L in f.loop_indices:
    p=W@o.data.vertices[o.data.loops[L].vertex_index].co;u.data[L].uv=(p[a1]*.70,p[a2]*.70)
 bpy.context.view_layer.objects.active=objs[0]
 bpy.ops.object.join();bpy.context.object.name=g.stem
 bpy.ops.export_scene.gltf(filepath=str(B/g.name),export_format='GLB',export_apply=True,export_extras=False)
