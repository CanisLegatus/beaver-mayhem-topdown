"""Small real pivoted Bakelite toggle. Static body is in keeper-dressing-r12."""
import bpy,math,os
from pathlib import Path
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def B(p):return (p[0],-p[2],p[1])
def mat(n,c,r,m=0):
 a=bpy.data.materials.new(n);a.use_nodes=True;p=a.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r;p.inputs['Metallic'].default_value=m
 return a
nickel=mat('R14 switch toggle satin nickel',(.35,.34,.30),.33,.75)
bakelite=mat('R14 dark Bakelite thumb grip',(.16,.104,.064),.51)
amber=mat('R14 warm amber pilot insert',(.62,.27,.059),.30)
def box(n,c,d,m,r=.002):
 bpy.ops.mesh.primitive_cube_add(size=1,location=B(c));o=bpy.context.object;o.name=n;o.dimensions=(d[0],d[2],d[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
 b=o.modifiers.new('Round hand-contact edge','BEVEL');b.width=r;b.segments=3
 return o
def rod(n,a,b,r1,r2,m):
 aa=Vector(B(a));bb=Vector(B(b));d=bb-aa
 bpy.ops.mesh.primitive_cone_add(vertices=24,radius1=r1,radius2=r2,depth=d.length,location=(aa+bb)/2);o=bpy.context.object;o.name=n;o.rotation_mode='QUATERNION';o.rotation_quaternion=d.to_track_quat('Z','Y');o.data.materials.append(m)
 for p in o.data.polygons:p.use_smooth=True
 return o
rod('Switch toggle metal shaft',(0,0,-.008),(0,0,.022),.008,.005,nickel)
box('Switch rounded thumb grip',(0,0,.023),(.020,.016,.018),bakelite,.004)
box('keeper-switch-lever',(0,0,.032),(.010,.006,.003),amber,.0013)
target=Path.cwd()/'assets/jobs/guard/keeper-switch-lever.glb'
temp=target.with_name('keeper-switch-lever.r14-tmp.glb')
bpy.ops.export_scene.gltf(filepath=str(temp),export_format='GLB',export_apply=True)
os.replace(temp,target)
