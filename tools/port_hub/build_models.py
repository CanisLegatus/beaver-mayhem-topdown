"""Blender 4.x offline source; all meters. Y is negative Godot Z."""
import bpy, math, sys
from pathlib import Path
out=Path(sys.argv[-1]);out.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False)
def mat(n,c,r=.53,m=0,e=0):
 a=bpy.data.materials.new(n);a.use_nodes=True;a.diffuse_color=(*c,1)
 p=a.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r;p.inputs['Metallic'].default_value=m
 if e:p.inputs['Emission Color'].default_value=(*c,1);p.inputs['Emission Strength'].default_value=e
 return a
cream=mat("salt limestone",(.365,.39,.33),.78);iron=mat("deep harbor painted steel",(.038,.08,.096),.47,.35);rust=mat("oxide painted steel",(.28,.067,.041),.65,.3);brass=mat("brushed old brass",(.57,.31,.095),.29,.79);oak=mat("oiled walnut",(.25,.125,.075),.54);ash=mat("plaster",(.53,.57,.53),.8);slate=mat("wet schist",(.074,.10,.123),.57);teal=mat("deep water ceramic",(.035,.22,.21),.34);frost=mat("opalescent carved glass",(.78,.89,.92),.27,0,1.4);dull=mat("driftwood",(.22,.185,.134),.81);bronze=mat("patinated bronze",(.12,.26,.18),.35,.67);cyan=mat("cyan bioluminescence",(.011,.38,.35),.25,0,2.4);label=mat("paper goods",(.58,.42,.25),.79);gum=mat("navy upholstery",(.115,.17,.22),.93)
def box(n,x,y,z,w,d,h,ma,b=.02):
 bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-y,z));o=bpy.context.object;o.name=n;o.dimensions=(w,d,h);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(ma)
 if b:
  be=o.modifiers.new('machined edges','BEVEL');be.width=b;be.segments=2
  no=o.modifiers.new('weighted normals','WEIGHTED_NORMAL');no.keep_sharp=True
 return o
def cyl(n,x,y,z,r,h,ma,vertices=24):
 bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=r,depth=h,location=(x,-y,z));o=bpy.context.object;o.name=n;o.data.materials.append(ma);be=o.modifiers.new('rolled ends','BEVEL');be.width=min(.016,.09*r,.13*h);be.segments=2;o.modifiers.new('weighted normals','WEIGHTED_NORMAL');return o
def curve(n,xyz,r,ma):
 c=bpy.data.curves.new(n,'CURVE');c.dimensions='3D';c.resolution_u=8;c.bevel_depth=r;c.bevel_resolution=2
 s=c.splines.new('BEZIER');s.bezier_points.add(len(xyz)-1)
 for p,(x,y,z) in zip(s.bezier_points,xyz):p.co=(x,-y,z);p.handle_left_type='AUTO';p.handle_right_type='AUTO'
 o=bpy.data.objects.new(n,c);bpy.context.collection.objects.link(o);o.data.materials.append(ma);return o
def save(n):
 # The finished material groups are single glTF primitives even when every
 # shelf/hinge originates as an independently modelled Blender component.
 bpy.ops.object.select_all(action="SELECT")
 bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
 bpy.ops.object.convert(target='MESH')
 partitions={}
 for obj in bpy.context.selected_objects:
  material=obj.data.materials[0].name
  partitions.setdefault(material,[]).append(obj)
 for material,members in partitions.items():
  bpy.ops.object.select_all(action="DESELECT")
  for obj in members:obj.select_set(True)
  bpy.context.view_layer.objects.active=members[0]
  if len(members)>1:bpy.ops.object.join()
  bpy.context.object.name='Batched_'+material.replace(' ','_')
 bpy.ops.export_scene.gltf(filepath=str(out/(n+'.glb')),export_format='GLB',export_apply=True,export_yup=True)
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def entity(n,x,y,z,w,d,h,ma,b=.02):return box(n,x,y,z,w,d,h,ma,b)
# Structural geometry with gaps deliberately aligned with authored door frames.
box('foundation',0,0,-.165,17.92,20.8,.33,slate,.015)
box('ceiling',0,0,3.54,17.9,20.8,.2,ash)
for x in [-8.9,8.9]:
 box('stone exterior bearing wall',x,0,1.7,.22,20.8,3.4,cream)
 box('brass skirting',x-math.copysign(.13,x),0,.12,.04,20.8,.14,brass,.012)
for z in [-10.40,10.40]:
 for x in [-5.62,5.62]:
  box('rear front flank',x,z,1.67,6.52,.23,3.34,cream)
 box('main passage lintel',0,z,2.81,4.78,.23,1.4,ash)
# elevator pit remains physically out of floor footprint
for x in [-2.46,2.46]:
 for z,length in [(-8.56,3.68),(-3.0,4.0),(3.0,4.0),(8.56,3.68)]:
  box('corridor pilaster wall',x,z,1.66,.25,length,3.32,ash)
  box('teal wall dado',x-.15*math.copysign(1,x),z,.54,.055,length,1.03,teal)
  box('dado handrail',x-.18*math.copysign(1,x),z,1.08,.08,length,.06,brass)
 for z in [-6.,0.,6.]:
  box('corridor infill above door',x,z,2.84,.24,2.0,1.01,ash)
  for j in [-1,1]:
   box('rebated door jamb',x,z+j*.977,1.15,.42,.12,2.3,iron)
  box('riveted door lintel',x,z,2.28,.42,2.09,.15,iron)
  box('brass kick threshold',x,z,.019,.56,1.84,.038,brass,.01)
for z in [-3.15,3.15]:
 for x in [-5.77,5.77]:box('transverse office divider',x,z,1.64,6.38,.22,3.27,ash)
for z in [-8.5,-4.25,0,4.25,8.5]:
 box('folded aluminium luminaire',0,z,3.22,.55,1.43,.17,iron)
 box('opal diffuser',0,z,3.105,.43,1.28,.066,frost)
for x in [-1.62,1.62]:
 box('companionway brass inlay',x,0,.005,.028,20.6,.01,brass,.003)
for z in range(-9,10):box('floored expansion joint',0,z,.002,3.15,.009,.005,iron,0)
for x in [-2.145,2.145]:
 box('carved brass vestibule jamb',x,10.43,1.30,.63,.40,2.60,bronze,.047)
 for j in [-1,0,1]:
  box('stepped sandstone pilaster groove',x+j*.15,10.20,1.32,.031,.072,2.50,brass,.012)
box('ribbed vestibule header',0,10.43,2.52,4.14,.50,.29,bronze,.035)
save('terminal-floor')
# Solid upper-floor wall behind the architectural main passage.
box('raised inset stone panel',0,0,1.45,4.65,.21,2.9,cream,.041)
for x in [-1.40,0.,1.40]:
 box('stone linings',x,-.148,1.46,1.25,.04,2.37,ash,.055)
 for j in [-1,1]:
  box('brass rail inlay',x+j*.42,-.180,1.44,.032,.022,2.17,brass,.005)
 for j in [-1,1]:
  box('thin plate wheat inlay',x,-.183,1.45+j*.89,.82,.018,.020,brass,.004)
save('wall-cap')
# Mesh ships as independent leaves. Local hinge at zero; +X door sweep.
box('ribbed fire door',.442,0,1.105,.88,.12,2.20,iron,.042)
box('reinforced kickplate',.442,-.069,.18,.76,.023,.24,brass)
box('inset panel',.435,-.07,1.5,.57,.028,.79,teal,.036)
for y in [-.11,.11]:
 a=cyl('latch collar',.73,y,1.075,.064,.04,brass);a.rotation_euler.x=math.pi/2
 curve('tubular handle',[(.72,y,1.075),(.72,y*1.6,1.075),(.59,y*1.7,1.075)],.023,brass)
for z in [.26,1.13,1.96]:cyl('security hinge',.01,0,z,.038,.15,brass)
save('terminal-door')
# Elevator room trim / lift cab. Shaft floor is included in cab mesh plus a runtime collision.
box('cab traction deck',0,0,-.09,3.63,3.6,.18,slate)
for x in [-1.82,1.82]:
 box('rolled steel cab side',x,0,1.45,.14,3.7,2.9,iron,.042)
 box('side oak veneer',x*.947,0,1.32,.06,3.48,1.67,oak,.025)
 curve('cab side grabrail',[(x*.88,-1.45,1.02),(x*.83,-1.2,1.02),(x*.83,1.2,1.02),(x*.88,1.45,1.02)],.038,brass)
box('cab aft bearing wall',0,1.81,1.45,3.65,.15,2.9,iron)
box('cab aft decorative panel',0,1.71,1.27,3.41,.03,1.72,oak)
box('cab roof',0,0,2.94,3.65,3.65,.12,iron)
box('opal numbers',0,-1.49,2.56,.90,.17,.25,frost)
save('elevator')
# Six modular offices, services and holds, authored furniture pieces.
def desk(x,z,market=False):
 box('profiler countertop',x,z,1.02,2.45,.96,.11,oak,.047)
 for j in [-.94,.94]:
  box('framed pedestal',x+j,z,.46,.39,.79,.92,iron)
  for h in [.32,.58,.81]:
   box('dovetail drawer front',x+j,z-.398,h,.36,.04,.21,oak)
   box('drawer pull',x+j,z-.435,h,.16,.03,.021,brass)
 if market:
  for i in range(3):
   x0=x+(i-1)*.52
   box('enameled scale weighing dish',x0,z,1.17,.43,.38,.13,teal,.043)
   box('scale inset display',x0,z-.16,1.13,.14,.10,.05,frost,.01)
 else:
  box('terminal pedestal',x+.27,z+.12,1.12,.29,.26,.16,iron)
  a=box('CRT cabinet',x+.27,z+.12,1.38,.51,.30,.40,iron,.066);a.rotation_euler.x=-.11
  box('CRT inset green glass',x+.27,z-.04,1.39,.43,.035,.28,teal,.035)
  box('compact keyboard',x+.22,z-.235,1.10,.47,.18,.055,ash)
  for j in range(4):box('file wallet',x-.62,z-.06,1.087+j*.028,.34,.23,.021,label,.009)
def chairs(x,z,n):
 for i in range(n):
  x0=x+i*.73
  box('seat cushion',x0,z,.46,.60,.59,.14,gum,.07)
  box('seat back',x0,z+.25,.79,.60,.14,.67,gum,.072)
  for j in [-1,1]:
   curve('bent steel chair frame',[(x0+j*.22,z-.22,.06),(x0+j*.22,z-.19,.43),(x0+j*.22,z+.20,.43),(x0+j*.22,z+.22,.06)],.021,iron)
def files(x,z):
 for j in range(4):
  box('archive slatted shelf',x,z,.22+j*.48,2.92,.36,.05,oak,.014)
  for i in range(10):
   box('coded ledger spine',x-1.22+i*.27,z-.065,.39+j*.48,.18+.02*(i%3),.25,.28-.02*(i%2),[label,teal,rust,iron][(i+j)%4],.009)
 for j in [-1,1]:box('archive upright',x+j*1.48,z,.999,.073,.40,2.0,iron)
def crates(x,z):
 for i in range(3):
  a=x+(i-1)*.70
  box('fingerjoint packing case',a,z,.28,.59,.64,.56,dull,.017)
  for j in [-1,1]:
   box('packing straps',a+j*.202,z,.57,.051,.653,.03,iron,.008)
   box('corner battens',a+j*.248,z-.326,.28,.066,.028,.52,oak,.009)
for kind in ['market','counter','office','waiting','warehouse','cult']:
 if kind=='market':
  desk(0,.27,True);crates(.35,1.90);files(-.32,2.32);chairs(.28,-1.72,2)
 elif kind=='counter':
  desk(0,.25);files(.35,2.35);chairs(-.8,-1.71,3)
 elif kind=='office':
  desk(-.35,.45);files(.54,2.32);chairs(-.3,-1.65,2)
 elif kind=='waiting':
  chairs(-1.3,-1.16,4);chairs(-1.3,1.12,4);files(.42,2.45)
 elif kind=='warehouse':
  crates(-.88,-1.22);crates(.58,1.21);files(.2,2.43);desk(1.0,.22)
 else:
  cyl('hewn basalt altar',0,.38,.42,.68,.84,slate,12)
  cyl('engraved altar seal',0,.38,.88,.57,.09,bronze,24)
  for i in range(8):
   a=i*math.tau/8
   curve('forged bronze tendril',[(math.cos(a)*.31,.38+math.sin(a)*.31,.92),(math.cos(a)*.58,.38+math.sin(a)*.58,1.08),(math.cos(a)*.79,.38+math.sin(a)*.79,1.42),(math.cos(a+.48)*.55,.38+math.sin(a+.48)*.55,1.58)],.053,bronze)
   cyl('glowing enamel sigil',math.cos(a)*.43,.38+math.sin(a)*.43,.936,.034,.024,cyan,12)
  for i in [-1,1]:
   cyl('ritual pedestal',i*1.29,1.56,.52,.30,1.05,slate,9)
   cyl('luminous shallow ritual bowl',i*1.29,1.56,1.08,.32,.115,cyan,20)
  chairs(-1.3,-1.68,4)
 save(kind)
for i in range(32):
 z=-10.55-i*.39
 box('weathered deck plank',0,z,-.08,5.75,.385,.17,dull,.012)
 for x in [-2.65,2.65]:
  a=cyl('iron decking pin',x,z,.011,.029,.016,iron,10)
for x in [-2.79,2.79]:
 for i in range(5):cyl('frapped mooring bollard',x,-11.6-i*2.22,.49,.107,1.02,iron)
 curve('weathered gantry rail',[(x,-11.00,.84),(x,-15.0,.84),(x,-21.5,.84)],.045,brass)
for x in [-2.7,2.7]:
 for z in [-13.03,-19.77]:
  cyl('marine light pole',x,z,1.15,.08,2.3,iron)
  cyl('glazed harbor light',x,z,2.30,.135,.29,frost)
save('pier')
