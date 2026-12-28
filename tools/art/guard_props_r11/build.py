"""Original R11 workshop props. Blender GLBs, dimensions in metres."""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
ROOT=Path.cwd(); OUT=ROOT/'assets/jobs/guard/supply'; G=ROOT/'assets/jobs/guard'
def reset():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 for coll in (bpy.data.meshes,bpy.data.curves,bpy.data.materials):
  for item in list(coll):
   if item.users==0:coll.remove(item)
def mat(name,c,r=.64,m=0):
 a=bpy.data.materials.new(name);a.use_nodes=True;p=a.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r;p.inputs['Metallic'].default_value=m;a.diffuse_color=(*c,1);return a
def wood(name,tint,deep=False):
 a=mat(name,tint,.64);nt=a.node_tree; p=nt.nodes.get('Principled BSDF'); img=nt.nodes.new('ShaderNodeTexImage');img.image=bpy.data.images.load(str(OUT/('oak-r11-recess.png' if deep else 'oak-r11-color.png')),check_existing=True); nt.links.new(img.outputs['Color'],p.inputs['Base Color']); return a
def box(name,loc,dimensions,m,b=.004,parent=None):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=name;o.dimensions=dimensions;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
 if b:
  mod=o.modifiers.new('Soft worn edges','BEVEL');mod.width=b;mod.segments=2
  mod=o.modifiers.new('weighted normals','WEIGHTED_NORMAL')
 if parent:o.parent=parent;o.matrix_parent_inverse=parent.matrix_world.inverted()
 return o
def empty(name,loc=(0,0,0)):
 o=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(o);o.location=loc;bpy.context.view_layer.update();return o
def tube(name,points,r,m,parent=None):
 c=bpy.data.curves.new(name,'CURVE');c.dimensions='3D';c.resolution_u=8;c.bevel_depth=r;c.bevel_resolution=2;s=c.splines.new('POLY');s.points.add(len(points)-1)
 for q,p in zip(s.points,points):q.co=(*p,1)
 o=bpy.data.objects.new(name,c);bpy.context.collection.objects.link(o);o.data.materials.append(m)
 if parent:o.parent=parent;o.matrix_parent_inverse=parent.matrix_world.inverted()
 return o
def lathe(name,profile,m,segments=40):
 v=[(r*math.cos(math.tau*i/segments),r*math.sin(math.tau*i/segments),z) for r,z in profile for i in range(segments)]
 f=[(j*segments+i,j*segments+(i+1)%segments,(j+1)*segments+(i+1)%segments,(j+1)*segments+i) for j in range(len(profile)-1) for i in range(segments)]
 if profile[-1][1]<profile[0][1]:f=[tuple(reversed(face)) for face in f]
 me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update();o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o.data.materials.append(m)
 for p in me.polygons:p.use_smooth=True
 return o
def cylinder(name,loc,r,h,m,axis='z',parent=None):
 bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=r,depth=h,location=loc);o=bpy.context.object;o.name=name;o.data.materials.append(m)
 if axis=='y':o.rotation_euler.x=math.pi/2
 if axis=='x':o.rotation_euler.y=math.pi/2
 if parent:o.parent=parent;o.matrix_parent_inverse=parent.matrix_world.inverted()
 return o
def batch_materials(keep=()):
 groups={}
 for o in list(bpy.context.scene.objects):
  if o.name in keep or o.parent or o.type not in ('MESH','CURVE') or not o.data.materials:continue
  if len(o.data.materials)!=1:continue
  groups.setdefault(o.data.materials[0].name,[]).append(o)
 for key,objs in groups.items():
  if len(objs)<2:continue
  bpy.ops.object.select_all(action='DESELECT')
  for o in objs:
   o.select_set(True);bpy.context.view_layer.objects.active=o
  bpy.ops.object.convert(target='MESH')
  bpy.context.view_layer.objects.active=objs[0]
  bpy.ops.object.join();bpy.context.object.name=key+' assembly'
def save(p):
 bpy.ops.export_scene.gltf(filepath=str(p),export_format='GLB',export_apply=True)
def map_wood(name,deep=False):
 a=bpy.data.materials.get(name)
 if not a:return
 nt=a.node_tree;p=nt.nodes.get('Principled BSDF');img=nt.nodes.new('ShaderNodeTexImage');img.image=bpy.data.images.load(str(OUT/('oak-r11-recess.png' if deep else 'oak-r11-color.png')),check_existing=True);nt.links.new(img.outputs['Color'],p.inputs['Base Color']);p.inputs['Roughness'].default_value=.60
def import_old(key):
 bpy.ops.import_scene.gltf(filepath=str(OUT/f'{key}.glb'))
def recolor(name,col):
 a=bpy.data.materials.get(name)
 if not a:return
 p=a.node_tree.nodes.get('Principled BSDF')
 for link in list(p.inputs['Base Color'].links):a.node_tree.links.remove(link)
 p.inputs['Base Color'].default_value=(*col,1)
# caged industrial pendant, opal frosted light with bronze wire cage
reset();copper=mat('AntiqueBronze patina',(.15,.077,.034),.49,.62);glass=mat('Milk opal ribbed glass',(.90,.72,.44),.36);wire=mat('Dark braided conduit',(.105,.068,.035),.86)
lathe('CeilingRosette',[(.0001,0),(.07,0),(.073,-.006),(.064,-.018),(.048,-.025),(.023,-.026),(.018,-.042)],copper)
lathe('Socket and guard hood',[(.021,-.035),(.021,-.085),(.034,-.09),(.05,-.103),(.092,-.132),(.103,-.147),(.1,-.160),(.087,-.161)],copper)
lathe('MilkGlassBulb',[(.073,-.148),(.079,-.163),(.082,-.195),(.075,-.226),(.061,-.249),(.04,-.265),(.0001,-.273)],glass,72)
for z,r in [(-.159,.088),(-.216,.082),(-.264,.048)]:
 tube('Cage hoop',[(r*math.cos(math.tau*i/64),r*math.sin(math.tau*i/64),z) for i in range(65)],.0038,copper)
for i in range(10):
 a=math.tau*i/10
 tube('Cage meridian',[(r*math.cos(a),r*math.sin(a),z) for r,z in [( .087,-.16),(.087,-.19),(.080,-.217),(.067,-.244),(.048,-.264),(.019,-.27)]],.0035,copper)
# shallow rib glass detail, silhouette not heavy grooves
for i in range(24):
 a=math.tau*i/24
 tube('Opal glass flute',[(r*math.cos(a),r*math.sin(a),z) for r,z in [(.079,-.163),(.083,-.195),(.076,-.226),(.062,-.249)]],.0012,glass)
tube('Exposed ceiling conduit',[(.04,0,-.015),(.22,0,-.015),(.7,.018,-.015),(1.36,.018,-.015)],.006,wire)
for x in [.24,.72,1.18]:cylinder('Conduit keeper',(x,.018,-.008),.012,.013,copper)
batch_materials(('MilkGlassBulb',));save(G/'keeper-caged-plafon-r11.glb')
# Tea countertop with service radiator, large board top; matches guard coordinates by mounting x1.765,z-4.04.
reset();oak=wood('Worn honey oak',(.51,.28,.12)); dark=mat('Oiled edge',(.19,.084,.028),.59);steel=mat('Old cast radiator iron',(.33,.31,.27),.53,.55);brass=mat('Bronze stop valve',(.31,.17,.055),.45,.64)
box('Tea counter worktop',(0,0,.766),(1.43,.56,.048),oak,.009)
box('Rounded front oak apron',(0,-.265,.705),(1.42,.042,.085),dark,.006)
for x in [-.67,.67]:
 box('Counter leg',(x,-.21,.36),(.055,.058,.72),oak,.005)
 box('Counter leg',(x,.21,.36),(.055,.058,.72),oak,.005)
box('Rear wall cleat',(0,.238,.681),(1.38,.048,.077),dark)
for x in [-.66,.66]:
 box('Diagonal support',(x,0,.32),(.045,.43,.045),dark)
# authentic sectional radiator with curved top/bottom connections
for i in range(11):
 x=-.45+i*.087
 for y in [.11,.18]:
  tube('Cast radiator channel',[(x,y,.11),(x,y,.16),(x,y,.53),(x,y,.58),(x,y,.605)],.025,steel)
 for h in [.135,.58]:tube('Cast top connector',[(x,.11,h),(x,.145,h+.013),(x,.18,h)],.024,steel)
for h in [.135,.58]:tube('Horizontal manifold',[(-.5,.145,h),(.5,.145,h)],.025,steel)
tube('Heating pipe inlet',[(-.5,.145,.58),(-.56,.145,.58),(-.56,.24,.58),(-.56,.24,.02)],.014,steel)
tube('Heating pipe return',[(.5,.145,.135),(.59,.145,.135),(.59,.145,.026)],.014,steel)
cylinder('Brass shutoff',(-.56,.20,.58),.024,.047,brass,'y')
batch_materials();save(G/'keeper-tea-counter-r11.glb')
# Existing cabinet retains cabinet door pivot and both independent carton inspection animations
reset();import_old('cabinet');map_wood('Faded grey green lacquer',True);map_wood('Aged honey pine');recolor('Patinated brass',(.36,.21,.08))
root=bpy.data.objects.get('Cabinet');door=bpy.data.objects.get('CabinetDoor'); oak=wood('Cabinet warm oak',(.4,.2,.08)); dark=mat('Cabinet carved edge',(.19,.084,.03),.66)
for x in [-.23,.23]:box('Outer raised stile',(x,-.095,.235),(.020,.017,.475),oak,.002,root)
for z in [0,.475]:box('Outer cornice',(0,-.085,z),(.49,.033,.020),oak,.003,root)
# additional door mouldings sit on exterior but remain child of door
for x in [-.193,.193]:box('Inset door stile',(x,-.131,.235),(.016,.016,.395),oak,.003,door)
for z in [.047,.236,.423]:box('Raised cross moulding',(0,-.131,z),(.397,.018,.014),oak,.002,door)
brass=mat('Hand burnished cabinet hardware',(.39,.21,.064),.51,.64)
# handles on exterior side; explicit fasteners and latch scar plates
box('Latch backing plate',(.172,-.139,.237),(.034,.009,.071),brass,.004,door)
tube('Bent brass keeper pull',[(.172,-.143,.211),(.172,-.159,.214),(.172,-.163,.237),(.172,-.159,.260),(.172,-.143,.263)],.0046,brass,door)
for z in [.21,.264]:
 cylinder('Latch screw',(.172,-.145,z),.004,.003,brass,'y',door)
for z in [.066,.403]:
 box('Hinge strap',(-.216,-.141,z),(.065,.010,.030),brass,.002,door)
 for x in [-.238,-.192]:cylinder('Hinge screw',(x,-.147,z),.003,.003,brass,'y',door)
save(OUT/'cabinet-r11.glb')
# Refinish actual articulated rotary phone in warm vintage oxblood red. Keep dial/handset transforms.
reset();import_old('phone');recolor('Ebony Bakelite - satin',(.115,.006,.003));recolor('Yellowed Bakelite',(.77,.57,.30))
root=bpy.data.objects.get('Phone');rub=mat('Black cloth cable',(.046,.032,.02),.88);brass=mat('Brushed phone brass',(.4,.24,.085),.4,.62)
# fixed base lead exits back; handset remains independent
pts=[]
for i in range(150):
 t=i/149;pts.append((-.088-.065*t,.03+.065*t,.027+.007*math.sin(t*math.tau*9)))
tube('Braided desk telephone lead',pts,.0026,rub,root)
box('Raised maker plaque',(0,-.074,.039),(.047,.004,.013),brass,.001,root)
save(OUT/'phone-r11.glb')
# refinish actual radio with warm walnut casing and original working lamp.
reset();import_old('radio');recolor('Faded grey green lacquer',(.19,.095,.032));recolor('Yellowed Bakelite',(.73,.48,.22));root=bpy.data.objects.get('ThrashersRadio');metal=mat('Grille burnished bronze',(.20,.135,.075),.58,.44)
for z in [.021,.027,.033,.039,.045,.051,.057,.063,.069,.075,.081,.087]:
 box('Speaker relief horizontal slot',(-.069,-.091,z),(.083,.002,.0016),metal,.0006,root)
for x,z in [(-.111,.025),(.117,.025),(-.111,.135),(.117,.135)]:cylinder('Face fixing screw',(x,-.089,z),.004,.003,metal,'y',root)
save(OUT/'radio-r11.glb')
# desk drawer retains actual stock spatial positions and movement.
reset();import_old('drawer');map_wood('Faded grey green lacquer',True);map_wood('Aged honey pine');save(OUT/'drawer-r11.glb')

# Anglepoise task lamp, separate frosted globe so game controls its emission.
reset();bronze=mat('Hand polished old brass',(.24,.105,.032),.42,.65);shade=mat('Warm dark bronze shade',(.125,.051,.021),.43,.57);cream=mat('Reflective ivory lining',(.84,.72,.48),.43);glass=mat('Desk warm glass',(.90,.77,.48),.36)
lathe('Weighted desk base',[(.0001,0),(.066,0),(.072,.004),(.070,.012),(.053,.020),(.042,.025),(.021,.028),(.001,.036)],bronze)
for x in [-.010,.010]:
 tube('Lower arm forged rail',[(x,0,.032),(x,.016,.075),(x,.044,.204),(x,.052,.222)],.0055,bronze)
 tube('Upper arm forged rail',[(x,.052,.222),(x,-.018,.304),(x,-.102,.342)],.0055,bronze)
for y,z in [(0,.037),(.052,.222),(-.102,.342)]:
 cylinder('Tension hinge',(0,y,z),.013,.030,bronze,'x')
tube('Insulated lamp cable',[(.022,.026,.032),(.018,.056,.16),(.025,.069,.209),(.02,.015,.29),(.016,-.102,.337)],.0035,shade)
# Shade overhangs forward and slightly inward; rounded bowl with reflector lip
ob=lathe('Task light enamel shade',[(.014,0),(.026,-.008),(.049,-.019),(.074,-.039),(.086,-.066),(.084,-.070),(.078,-.069),(.066,-.042),(.038,-.023),(.013,-.009)],shade);ob.location=(0,-.102,.342);ob.rotation_euler.x=-.19;ob.data.materials.append(cream)
for p in ob.data.polygons:
 if p.index//40>=6:p.material_index=1
ob=lathe('DeskGlassBulb',[(.012,0),(.020,-.020),(.027,-.039),(.023,-.059),(.001,-.072)],glass);ob.location=(0,-.102,.325);ob.rotation_euler.x=-.19
batch_materials(('DeskGlassBulb','Task light enamel shade'));save(G/'keeper-anglepoise-r11.glb')

# Small fixed domestic utensils: distinguishable from inventory and do not
# enter the kettle/cup inspection paths. All models in counter-local space.
reset();olive=mat('Thermos green enamel',(.09,.135,.075),.42,.25);chrome=mat('Soft polished stainless',(.42,.43,.39),.32,.76);cream=mat('Ivory cooked glaze',(.67,.58,.43),.48);rattan=mat('Old cork mat',(.26,.13,.057),.92);oak=wood('Worn honey oak',(.3,.15,.06),True);black=mat('Dark screw top',(.045,.036,.027),.68);glass=mat('Coffee jar smoked brown glass',(.18,.075,.026),.27,.14);brass=mat('Warm old tin',(.28,.29,.21),.55,.47)
def shift(o,x,y,z):
 o.location=Vector((x,y,z));return o
# Counter-local x +.30 / back +.10; clear kettle on -.345 x.
shift(lathe('Vacuum flask body',[(.001,0),(.041,0),(.045,.007),(.045,.162),(.041,.185),(.026,.193)],olive),.28,.13,.79)
shift(lathe('Vacuum flask screw cup',[(.028,.187),(.037,.193),(.041,.201),(.041,.238),(.035,.245),(.001,.245)],chrome),.28,.13,.79)
shift(lathe('Crock spoon holder',[(.001,0),(.044,0),(.048,.008),(.050,.065),(.050,.09),(.046,.093),(.039,.091),(.039,.014),(.001,.014)],cream),.51,.12,.79)
for i in range(5):
 a=math.tau*i/5;x=.51+.023*math.cos(a);y=.12+.023*math.sin(a);top=(x+.025*math.cos(a),y+.025*math.sin(a),.95+(i%3)*.016)
 tube('Old wooden spoon handle',[(x,y,.825),top],.0042,rattan)
 bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,radius=1,location=top);ob=bpy.context.object;ob.name='Spoon scoop';ob.scale=(.012,.006,.020);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);ob.data.materials.append(rattan)
# Biscuit tin and spare tray, not edible stock units
box('Biscuit tin body',(.42,-.10,.817),(.18,.12,.054),brass,.012)
box('Embossed biscuit lid',(.42,-.10,.848),(.19,.13,.013),cream,.008)
box('Biscuit handle',(.42,-.10,.86),(.04,.018,.013),brass,.004)
box('Cork mat',(.20,-.13,.795),(.18,.16,.010),rattan,.013)
# Small independent wall shelf for crock/jar away from cabinet opening.
box('Utensil shelf',(-.35,.20,1.44),(.42,.17,.026),oak,.004)
for x in [-.51,-.19]:box('Shelf bracket',(x,.27,1.39),(.028,.03,.105),oak,.003)
shift(lathe('Smoked glass utility jar',[(.001,0),(.045,0),(.048,.013),(.048,.110),(.037,.132),(.032,.137)],glass),-.44,.17,1.453)
shift(lathe('Ridged jar cap',[(.036,.135),(.040,.138),(.040,.157),(.001,.157)],black),-.44,.17,1.453)
shift(lathe('Small ceramic crock',[(.001,0),(.036,0),(.039,.006),(.039,.065),(.043,.071),(.039,.077),(.032,.073),(.032,.014),(.001,.014)],cream),-.27,.17,1.453)
batch_materials();save(G/'keeper-tea-utensils-r11.glb')
