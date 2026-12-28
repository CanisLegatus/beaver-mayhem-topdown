"""Original low-poly detailed enamel workshop plafon, Blender → glTF."""
import bpy, math, sys
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
def mat(name,color,rough=.6,metal=0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 return m
enamel=mat('AgedOliveEnamel',(.14,.20,.13),.44,.42)
cream=mat('WarmReflectorEnamel',(.68,.57,.40),.44,.18)
steel=mat('WornStampedSteel',(.32,.28,.20),.52,.62)
bakelite=mat('BrownBakelite',(.12,.068,.035),.74)
wire=mat('IvoryBraidedCable',(.32,.25,.16),.95)
glass=mat('CeilingBulb',(.87,.75,.49),.42)
def lathe(name, profile,mats,indices=None,segments=72,center=(0,0)):
 v=[];faces=[]
 for r,z in profile:
  for i in range(segments):
   a=math.tau*i/segments;v.append((center[0]+r*math.cos(a),center[1]+r*math.sin(a),z))
 for j in range(len(profile)-1):
  for i in range(segments):
   k=(i+1)%segments;faces.append((j*segments+i,j*segments+k,(j+1)*segments+k,(j+1)*segments+i))
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],faces);mesh.update()
 ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob)
 for m in mats:mesh.materials.append(m)
 for i,p in enumerate(mesh.polygons):p.use_smooth=True;p.material_index=indices[i//segments] if indices else 0
 return ob
lathe('CeilingRosette',[(.0001,0),(.066,0),(.07,-.005),(.067,-.017),(.054,-.026),(.024,-.027),(.022,-.033),(.0001,-.033)],[bakelite])
lathe('CeramicSocket',[(.020,-.022),(.028,-.030),(.032,-.041),(.032,-.086),(.035,-.09),(.035,-.107),(.021,-.11)],[bakelite])
lathe('StampedReflector',[(.032,-.055),(.045,-.061),(.07,-.068),(.11,-.083),(.143,-.105),(.167,-.134),(.187,-.157),(.193,-.162),(.193,-.168),(.188,-.171),(.179,-.166),(.158,-.145),(.137,-.111),(.105,-.088),(.063,-.074),(.035,-.068),(.032,-.055)],[enamel,cream,steel],[0,0,0,0,0,0,2,2,2,2,1,1,1,1,1,0])
lathe('MilkGlassBulb',[(.018,-.092),(.020,-.113),(.028,-.131),(.037,-.151),(.042,-.171),(.039,-.188),(.028,-.203),(.012,-.212),(.0002,-.214)],[glass])
for a in [0,math.pi]:
 x,y=.052*math.cos(a),.052*math.sin(a)
 lathe('RosetteFastener',[(.0001,-.012),(.007,-.012),(.007,-.02),(.004,-.023),(.0001,-.023)],[steel],segments=16,center=(x,y))
# Ceiling-surface routed fabric cable, two grommet clips.
curve=bpy.data.curves.new('ClippedFabricCable','CURVE');curve.dimensions='3D';curve.bevel_depth=.006;curve.bevel_resolution=3
sp=curve.splines.new('BEZIER');sp.bezier_points.add(4)
for b,p in zip(sp.bezier_points,[(.03,0,-.013),(.11,0,-.011),(.5,.015,-.012),(.94,.018,-.012),(1.36,.018,-.015)]):b.co=p;b.handle_left_type='AUTO';b.handle_right_type='AUTO'
ob=bpy.data.objects.new('ClippedFabricCable',curve);bpy.context.collection.objects.link(ob);ob.data.materials.append(wire)
for x in [.25,.72,1.18]:
 lathe('CableClip',[(.0001,-.003),(.012,-.003),(.012,-.014),(.009,-.018),(.0001,-.018)],[steel],segments=16,center=(x,.016))
bpy.ops.export_scene.gltf(filepath=sys.argv[-1],export_format='GLB',export_apply=True)
