"""Authored wearable silhouettes and harmless fictional comic stage prop.
No moving parts, dimensions/specifications from any real weapon, or simulation.
Blender 4.x offline export; coordinates are art-space conventions only.
"""
import bpy, math, sys
from pathlib import Path
OUT=Path(sys.argv[-1]); OUT.mkdir(parents=True,exist_ok=True)
def reset():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c,rough=.65,metal=.0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 return m
def pos(x,y,z):return (x,-z,y)
def finish(o,name,m):
 o.name=name;o.data.materials.append(m)
 for p in o.data.polygons:p.use_smooth=True
 return o
def rounded(name,center,size,m,r=.012):
 bpy.ops.mesh.primitive_cube_add(size=1,location=pos(*center));o=bpy.context.object;o.scale=(size[0],size[2],size[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 b=o.modifiers.new('Shaped corners','BEVEL');b.width=r;b.segments=3
 n=o.modifiers.new('Weighted sculpt normals','WEIGHTED_NORMAL');n.keep_sharp=True
 return finish(o,name,m)
def curved_panel(name,center,size,m,r=.012):
 # rounded convex slab, broad visual costume shell only.
 return rounded(name,center,size,m,r)
def export(name):
 bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_apply=True,export_yup=True,export_materials='EXPORT')
# Costume surface colors are subdued and distinguishable from ordinary courier.
navy=mat('Response textile navy',(.055,.078,.099),.84)
web=mat('Graphite textile reinforcement',(.028,.044,.055),.79)
seam=mat('Muted edge trim',(.15,.16,.135),.87)
gold=mat('Hazard yellow flash stitching',(.72,.49,.065),.63)
shiny=mat('Dull grey face shield trim',(.105,.13,.145),.42,.25)
# Helmet is a shaped open-sided wearable shell around the courier hat shape.
reset()
vertices=[];faces=[];rings=11;around=28
for j in range(rings):
 a=(j/(rings-1))*math.pi*.54+.025
 for i in range(around):
  theta=2*math.pi*i/around
  vertices.append(pos(-.006+.195*math.sin(a)*math.cos(theta),.31+.22*math.cos(a)+.008*math.cos(theta),.187*math.sin(a)*math.sin(theta)))
for j in range(rings-1):
 for i in range(around):
  k=(i+1)%around;faces.append((j*around+i,j*around+k,(j+1)*around+k,(j+1)*around+i))
faces.append(tuple(reversed(range(around))))
mesh=bpy.data.meshes.new('Round sculpted response helmet shell');mesh.from_pydata(vertices,[],faces);mesh.update();o=bpy.data.objects.new('Helmet composite shell',mesh);bpy.context.collection.objects.link(o);finish(o,o.name,navy)
m=o.modifiers.new('Canvas shell thickness','SOLIDIFY');m.thickness=.009
for z in [-.18,.18]:
 rounded('Side ear protection',(-.02,.325,z),(.11,.10,.045),web,.018)
 rounded('Reflective helmet stripe',(-.03,.343,z*1.10),(.09,.013,.012),gold,.004)
rounded('Front padded edge',(.17,.323,0),(.09,.026,.29),web,.011)
export('response-helmet')
# Chest and back panels, straps, stitched edging and gear pouches (all costume).
reset()
for x in [.158,-.19]:
 sgn=1 if x>0 else -1
 curved_panel('Contoured textile body panel',(x,-.12,0),(.077,.34,.34),navy,.037)
 curved_panel('Raised cloth protective inset',(x+.035*sgn,-.125,0),(.04,.275,.267),web,.025)
 for z in [-.145,.145]:
  curved_panel('Shoulder strap',(x,-.015,z),(.112,.21,.057),navy,.023)
  rounded('Reflective strip',(x+.057*sgn,-.065,z),(.009,.027,.059),gold,.004)
for z in [-.095,0,.095]:
 rounded('Rounded utility pockets',(.225,-.205,z),(.09,.13,.086),navy,.019)
 rounded('Pocket flap',(.270,-.155,z),(.018,.035,.086),seam,.009)
rounded('Radio case',(.215,.025,.13),(.088,.09,.067),web,.014)
rounded('Chest patch panel',(.22,-.057,0),(.035,.07,.155),navy,.012)
export('response-vest')
# Stylized solid comedy-prop silhouette. No internals or functional details.
reset()
body=mat('Nonfunctional matte polymer stage prop',(.04,.048,.057),.62,.12)
accent=mat('Molded anthracite stage prop shell',(.075,.081,.09),.55,.1)
cap=mat('Bright gold comic prop safety mark',(.68,.27,.055),.58)
rounded('Main shaped prop',(.10,0,0),(.30,.105,.075),body,.02)
rounded('Upper contour',(.085,.043,0),(.22,.038,.070),accent,.012)
rounded('Angular rear support',(-.125,-.025,0),(.175,.105,.065),body,.023)
rounded('Forward shell',(.302,-.003,0),(.16,.073,.06),accent,.019)
rounded('Gold stage marking',(.397,.003,0),(.046,.070,.062),cap,.012)
rounded('Bottom silhouette',(.085,-.082,0),(.091,.126,.065),body,.019).rotation_euler[1]=.19
rounded('Top visual handle',(.09,.075,0),(.12,.031,.047),accent,.008)
export('response-comic-prop')
