"""Original cordless quarry auger, reference: Makita GGD01Z earth auger and Hilti core drill.
Blender coordinates +Y drilling axis; glTF exports +Y as game -Z.
No source photography or third-party meshes embedded.
"""
import bpy, math, sys
from mathutils import Vector
from math import sin,cos,pi
from pathlib import Path
out=Path(sys.argv[sys.argv.index("--")+1])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c,rough=.55,metal=0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 return m
yellow=mat('Industrial saffron enamel',(.75,.35,.035),.46,.13)
dark=mat('Glass-fiber nylon',(.043,.052,.054),.68)
rubber=mat('Soft ribbed grip',(.028,.029,.026),.84)
metal=mat('Machined oxide steel',(.19,.21,.23),.34,.83)
steel=mat('Hardened flight steel',(.30,.33,.32),.43,.79)
edge=mat('Grinding edge polished steel',(.52,.56,.58),.30,.9)
battery=mat('Slate battery housing',(.045,.07,.07),.51)
green=mat('Charge indicator green',(.13,.62,.20),.31)
red=mat('Trigger vermilion',(.58,.065,.028),.53)
paper=mat('Safety cream print',(.79,.76,.61),.65)
def finish(obj,name,m,parent=None,smooth=True,bevel=0):
 obj.name=name
 if m:obj.data.materials.append(m)
 if smooth and obj.type=='MESH':
  for p in obj.data.polygons:p.use_smooth=True
 if bevel:
  mod=obj.modifiers.new('Manufactured edge radius','BEVEL');mod.width=bevel;mod.segments=3
  n=obj.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
 if parent:obj.parent=parent
 return obj
def mesh(name,v,f,m,parent=None,smooth=True,bevel=0):
 me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update();o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o)
 return finish(o,name,m,parent,smooth,bevel)
def capsule_shell(name,rings,m,parent=None,n=36):
 # Varying elliptical shell cross sections plus bevelled molded caps.
 v=[]
 for y,rx,rz,cz in rings:
  for i in range(n):
   a=2*pi*i/n;v.append((rx*cos(a),y,cz+rz*sin(a)))
 f=[tuple(reversed(range(n))),tuple((len(rings)-1)*n+i for i in range(n))]
 for j in range(len(rings)-1):
  for i in range(n):
   k=(i+1)%n;f.append((j*n+i,j*n+k,(j+1)*n+k,(j+1)*n+i))
 return mesh(name,v,f,m,parent)
def block(name,at,dim,m,parent=None,r=.009):
 bpy.ops.mesh.primitive_cube_add(size=1,location=at);o=bpy.context.object;o.dimensions=dim;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 return finish(o,name,m,parent,False,r)
def tube(name,points,r,m,parent=None):
 cu=bpy.data.curves.new(name,'CURVE');cu.dimensions='3D';cu.resolution_u=16;cu.bevel_depth=r;cu.bevel_resolution=5;cu.use_fill_caps=True
 poly=cu.splines.new('POLY');poly.points.add(len(points)-1)
 for p,xyz in zip(poly.points,points):p.co=(*xyz,1)
 o=bpy.data.objects.new(name,cu);bpy.context.collection.objects.link(o);o.data.materials.append(m)
 bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o=bpy.context.object;o.select_set(False)
 return finish(o,name,None,parent)
def cyl(name,at,r,l,m,parent=None,n=32,axis=(0,1,0)):
 bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=r,depth=l,location=at)
 o=bpy.context.object;o.rotation_euler=Vector(axis).to_track_quat('Z','Y').to_euler()
 return finish(o,name,m,parent,True,.0015)
def empty(name,loc,parent=None):
 o=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(o);o.location=loc
 if parent:o.parent=parent
 return o
root=empty('QuarryAuger',(0,0,0))
capsule_shell('Molded motor shell',[(-.245,.082,.084,.013),(-.222,.122,.11,.015),(-.15,.137,.126,.016),(-.02,.133,.122,.008),(.09,.110,.106,.0),(.137,.088,.082,0)],yellow,root)
capsule_shell('Gearbox reinforced collar',[(.08,.098,.094,0),(.116,.108,.103,0),(.172,.099,.098,0),(.205,.071,.071,0)],dark,root)
capsule_shell('Cast drive housing',[(.165,.069,.069,0),(.183,.092,.084,0),(.245,.082,.077,0),(.269,.057,.057,0)],metal,root)
block('Battery pack dovetail', (0,-.183,-.132),(.206,.195,.093),battery,root,.018)
block('Battery latch',(0,-.272,-.128),(.094,.026,.057),red,root,.009)
for i in range(4):block('Battery cell vent %02d'%i,(-.072+i*.047,-.183,-.181),(.027,.109,.006),dark,root,.003)
for i in range(3):block('Charge LED %d'%i,(-.027+i*.027,-.085,-.137),(.016,.006,.014),green,root,.002)
# Closed offset D-handles, each with a braced grip and actual molded ribs.
for side in [-1,1]:
 points=[(side*.078,-.219,.035),(side*.154,-.245,.034),(side*.231,-.224,.033),(side*.252,-.186,.030),(side*.252,-.081,.029),(side*.223,-.045,.028),(side*.143,-.052,.038),(side*.109,-.081,.042)]
 tube('Handle structural loop '+str(side),points,.026,dark,root)
 tube('Overmolded hand grip '+str(side),[(side*.252,-.195,.03),(side*.255,-.17,.03),(side*.255,-.088,.03)],.038,rubber,root)
 for i in range(7):
  y=-.188+i*.015
  cyl('Grip molded rib',(side*.255,y,.03),.039,.004,rubber,root,24)
 block('Stiffening brace '+str(side),(side*.138,-.144,.034),(.105,.029,.039),metal,root,.005)
 for i in range(7):
  # Recessed grille slats in a black surround on the shell.
  block('Cooling inset '+str(side)+' '+str(i),(side*.127,-.157+i*.026,.035),(.009,.014,.077),dark,root,.003)
 for y in [-.177,.073]:
  for z in [-.045,.070]:cyl('Service cap bolt',(side*.118,y,z),.010,.010,metal,root,12,(1,0,0))
block('Trigger paddle',(.214,-.075,.001),(.055,.041,.016),red,root,.006)
block('Forward reverse selector',(.065,-.013,.115),(.053,.042,.024),dark,root,.006)
block('Warning label',(-.061,-.12,.117),(.094,.082,.004),paper,root,.003)
for i in range(4):block('Label text line',(-.061,-.146+i*.014,.120),(.072,.004,.002),dark,root,.001)
cyl('Spindle ring',(0,.273,0),.059,.028,edge,root,40)
cyl('Drive collar',(0,.298,0),.069,.035,metal,root,32)
bit=empty('DrillBit',(0,.30,0),root)
cyl('Bit shaft',(0,.301,0),.036,.602,metal,bit,32)
# Double helical continuous flight, beveled and thickness modeled, not a texture.
for spiral in [0,pi]:
 n=180;v=[];f=[]
 for i in range(n+1):
  t=i/n;angle=spiral+t*2*pi*2.7;y=.045+t*.535
  outer=.212*(.68+.32*min(1,t*5.))*(1.-.33*max(0.,(t-.91)/.09))
  inner=.037
  for dy,rad in [(-.008,inner),(-.008,outer),(.008,outer),(.008,inner)]:
   v.append((rad*cos(angle),y+dy,rad*sin(angle)))
 for i in range(n):
  a=i*4;b=(i+1)*4
  for k in range(4):f.append((a+k,a+(k+1)%4,b+(k+1)%4,b+k))
 f.append((0,3,2,1));f.append(tuple(n*4+k for k in range(4)))
 mesh('Double helical auger flight '+str(spiral),v,f,steel,bit,True,.0018)
for side in [-1,1]:
 v=[(side*x,y,z) for x,y,z in [(0.035,.565,-.015),(.15,.55,-.015),(.166,.587,.014),(.05,.621,.018),(.035,.565,.018),(.15,.55,.018),(.166,.587,.044),(.05,.621,.048)]]
 mesh('Replaceable carbide shoe '+str(side),v,[(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],edge,bit,False,.002)
capsule_shell('Pilot taper',[(.58,.04,.04,0),(.614,.032,.032,0),(.668,.001,.001,0)],edge,bit,24)
empty('DrillTip',(0,.668,0),bit)
# Bake modeled finish and combine static groups; retain the independently
# rotating bit and pivot marker. Mobile draw calls are per surface, not per screw.
def merge_group(parent,name):
 parts=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.parent==parent]
 if not parts:return
 bpy.ops.object.select_all(action='DESELECT')
 for o in parts:
  bpy.context.view_layer.objects.active=o;o.select_set(True)
  for mod in list(o.modifiers):bpy.ops.object.modifier_apply(modifier=mod.name)
  o.select_set(False)
 for o in parts:o.select_set(True)
 bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join();parts[0].name=name
merge_group(root,'Auger powerhead and handles')
merge_group(bit,'Auger shaft and helical cutters')
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:o.select_set(True)
bpy.context.view_layer.objects.active=root
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_apply=True,export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=str(out.with_suffix('.blend')))
