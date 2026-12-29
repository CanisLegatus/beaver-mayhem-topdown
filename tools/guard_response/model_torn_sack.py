"""Author a low-poly torn refuse pile from existing modeled props and folded surfaces.
Run in Blender: blender -b -t 2 -P tools/guard_response/model_torn_sack.py
"""
import bpy, math, random
from mathutils import Vector
from pathlib import Path
R=Path.cwd();OUT=R/'assets/jobs/guard/raccoon/response/torn-refuse.glb'
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
r=random.Random(8227)
def mat(name,c,rough=.7,metal=0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal;return m
plastic=mat('Torn polyethylene | worn charcoal',(.018,.021,.022),.42);edge=mat('Dull torn plastic edges',(.043,.047,.045),.68);paper=mat('Stained folded paper',(.39,.34,.25),.91);kraft=mat('Worn kraft packaging',(.27,.16,.069),.88);white=mat('Grey waste paper',(.50,.45,.37),.9);green=mat('Dull wrapper green',(.13,.21,.08),.56);orange=mat('Faded wrapper ochre',(.44,.18,.035),.5)
def mesh(name,v,f,m):
 data=bpy.data.meshes.new(name);data.from_pydata(v,[],f);data.update();o=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(o);o.data.materials.append(m);return o
# Thick, uneven torn plastic: annular, irregular outer folds and jagged inner opening.
verts=[];n=42;radii=[]
for j in range(n):
 a=j*2*math.pi/n;rr=.215+r.uniform(-.035,.035);radii.append(rr)
for ring in range(5):
 u=ring/4
 for j in range(n):
  a=j*2*math.pi/n;rr=radii[j]*(1-u*.58)+.018*math.sin(5*a+ring*.8)
  x=rr*math.cos(a);y=rr*math.sin(a)*.89
  z=.012+.067*math.sin(math.pi*u)+u*(.038+.026*math.sin(7*a+j*.17))+r.uniform(-.014,.014)
  if ring==4:z+=r.choice([.006,.045,.02])
  verts.append((x,y,max(.006,z)))
faces=[]
for j in range(4):
 for i in range(n):a=j*n+i;b=j*n+(i+1)%n;faces.append((a,b,b+n,a+n))
o=mesh('Ripped sack shell | irregular open edges',verts,faces,plastic)
solid=o.modifiers.new('Plastic thickness','SOLIDIFY');solid.thickness=.002
for f in o.data.polygons:f.use_smooth=True
# Individually creased, crumpled papers and food wrappers, no visible primitive boxes.
for k in range(23):
 a=r.random()*2*math.pi;rad=.17*math.sqrt(r.random());cx=rad*math.cos(a);cy=rad*math.sin(a);w=r.uniform(.045,.15);h=r.uniform(.038,.11);angle=r.random()*math.tau;z=.035+.076*(1-rad/.22)+r.uniform(0,.02)
 vs=[];fs=[];seg=5
 for i in range(seg):
  for j in range(seg):
   x=(i/(seg-1)-.5)*w;y=(j/(seg-1)-.5)*h
   x+=r.uniform(-.009,.009);y+=r.uniform(-.009,.009)
   zz=z+.012*math.sin(i*2.7+j*1.35+k)+r.uniform(-.013,.018)
   vs.append((cx+x*math.cos(angle)-y*math.sin(angle),cy+x*math.sin(angle)+y*math.cos(angle),max(.01,zz)))
 for i in range(seg-1):
  for j in range(seg-1):
   u=i*seg+j;fs.extend([(u,u+1,u+seg),(u+1,u+seg+1,u+seg)])
 oo=mesh('Crumpled wrapper %02d'%k,vs,fs,r.choice([paper,kraft,white,green,orange,plastic]));m=oo.modifiers.new('Paper thickness','SOLIDIFY');m.thickness=.0011
# Reuse actual authored can, carton and package geometry from guard supplies;
# transformed as litter (not new placeholder cylinders or cubes).
for name,center,rotation,scale in [
 ('can.glb',(.08,.02,.114),(.05,1.30,1.2),.9),('can.glb',(-.12,.025,.10),(.1,1.52,-.65),.74),('tea_packet.glb',(.11,-.10,.087),(.12,.28,.8),1.4),('tea_packet.glb',(-.065,-.095,.12),(.25,-.2,2.4),1.6),('coffee_carton.glb',(.00,.095,.073),(1.2,.3,-.6),.54)]:
 before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(R/'assets/jobs/guard/supply'/name));new=set(bpy.data.objects)-before
 roots=[o for o in new if o.parent not in new];parent=bpy.data.objects.new('Discarded '+name,None);bpy.context.collection.objects.link(parent);parent.location=center;parent.rotation_euler=rotation;parent.scale=(scale,)*3
 for o in roots:o.parent=parent
bpy.ops.object.select_all(action='SELECT');OUT.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(OUT),export_format='GLB',export_apply=True,export_yup=True,export_cameras=False,export_lights=False)
print('TORN REFUSE GLB',OUT.stat().st_size)
