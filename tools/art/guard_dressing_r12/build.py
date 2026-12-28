"""Cozy keeper's real 3D incident log, utility equipment and wall fixture.
Game metres in Godot (x,y,z), converted to Blender Z-up (x,-z,y).
All static geometry batched by material. No new interaction or stock items."""
import bpy,math,random
from pathlib import Path
from mathutils import Vector
from collections import defaultdict
root=Path.cwd();out=root/'assets/jobs/guard/keeper-dressing-r12.glb';work=root/'.r11-work/dressing-r12'
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def B(p):return (p[0],-p[2],p[1])
def mat(n,c,r=.68,m=0,tex=None):
 a=bpy.data.materials.new(n);a.use_nodes=True;p=a.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r;p.inputs['Metallic'].default_value=m
 if tex:
  t=a.node_tree.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(tex),check_existing=True);a.node_tree.links.new(t.outputs['Color'],p.inputs['Base Color'])
 return a
wood=mat('R12 oiled tool rack',(.21,.105,.044),.69,tex=root/'assets/jobs/guard/supply/oak-r11-recess.png')
bronze=mat('R12 aged brass',(.29,.145,.045),.46,.57)
steel=mat('R12 satin tool steel',(.27,.29,.26),.45,.57)
dark=mat('R12 old iron',(.07,.08,.066),.54,.48)
olive=mat('R12 olive service enamel',(.14,.20,.095),.61,.12)
leather=mat('R12 used leather',(.34,.10,.045),.82)
canvas=mat('R12 work apron',(.29,.18,.092),.94)
linen=mat('R12 folded linen',(.64,.53,.35),.94,tex=root/'assets/jobs/guard/keeper-furnishings-r11_linen.png')
paper=mat('R12 newspaper page edges',(.58,.47,.29),.9)
blue=mat('R12 slate canvas',(.045,.07,.07),.90)
ink=mat('R12 print atlas',(1,1,1),.89,tex=work/'keeper-paper-atlas.png')
globe=mat('R12 warm opal glass',(.90,.73,.40),.29)
rubber=mat('R12 braided black rope',(.055,.042,.032),.93)
def box(n,at,dim,m,b=.004):
 bpy.ops.mesh.primitive_cube_add(size=1,location=B(at));o=bpy.context.object;o.name=n;o.dimensions=(dim[0],dim[2],dim[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
 if b:
  be=o.modifiers.new('Worn edges','BEVEL');be.width=b;be.segments=2
  o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
 return o
def tube(n,pts,r,m):
 c=bpy.data.curves.new(n,'CURVE');c.dimensions='3D';c.resolution_u=6;c.bevel_depth=r;c.bevel_resolution=2;sp=c.splines.new('POLY');sp.points.add(len(pts)-1)
 for q,p in zip(sp.points,pts):q.co=(*B(p),1)
 o=bpy.data.objects.new(n,c);bpy.context.collection.objects.link(o);o.data.materials.append(m);return o
def cyl(n,at,r,h,m,axis='y',N=24):
 bpy.ops.mesh.primitive_cylinder_add(vertices=N,radius=r,depth=h,location=B(at));o=bpy.context.object;o.name=n;o.data.materials.append(m)
 if axis=='x':o.rotation_euler.y=math.pi/2
 if axis=='z':o.rotation_euler.x=math.pi/2
 return o
def lathe(n,at,profile,m,N=32):
 # profile pairs (radius,vertical offset), bottom to top or reversed.
 v=[B((at[0]+r*math.cos(math.tau*i/N),at[1]+y,at[2]+r*math.sin(math.tau*i/N))) for r,y in profile for i in range(N)]
 f=[(j*N+i,(j+1)*N+i,(j+1)*N+(i+1)%N,j*N+(i+1)%N) for j in range(len(profile)-1) for i in range(N)]
 if profile[-1][1]<profile[0][1]:f=[tuple(reversed(a)) for a in f]
 me=bpy.data.meshes.new(n);me.from_pydata(v,[],f);me.update();o=bpy.data.objects.new(n,me);bpy.context.collection.objects.link(o);o.data.materials.append(m)
 for p in me.polygons:p.use_smooth=True
 return o
def quad(n,verts,uvbox):
 # Vertices bottom-left, bottom-right, top-right, top-left as player sees.
 x,y,w,h=uvbox;u0=(x+.5)/2048;u1=(x+w-.5)/2048;v0=1-(y+h-.5)/1024;v1=1-(y+.5)/1024
 me=bpy.data.meshes.new(n);me.from_pydata([B(p) for p in verts],[],[(0,1,2,3)]);me.update();uv=me.uv_layers.new()
 for li,t in zip(me.polygons[0].loop_indices,[(u0,v0),(u1,v0),(u1,v1),(u0,v1)]):uv.data[li].uv=t
 o=bpy.data.objects.new(n,me);bpy.context.collection.objects.link(o);o.data.materials.append(ink);return o
def wall_print(n,x,y,z,w,h,uv):
 # +X facing wall; on left wall horizontal screen-right is -Z.
 return quad(n,[(x,y-h/2,z+w/2),(x,y-h/2,z-w/2),(x,y+h/2,z-w/2),(x,y+h/2,z+w/2)],uv)
# Existing three pinned sheets receive real print on top, not duplicate geometry.
wall_print('Pinned site map',-2.5675,1.45,-3.92,.241,.391,(0,0,512,640))
wall_print('Pinned duty roster',-2.5675,1.50,-3.64,.191,.281,(512,0,384,640))
wall_print('Pinned incident memo',-2.5675,1.20,-3.64,.171,.131,(896,0,320,320))
# R14: genuine hardware labels are now directly UV-mapped onto the actual
# original jar bodies in keeper-furnishings-r11.glb; no floating overlays.
# Top shelf service cases, paint tins and actual fasteners.
box('Old narrow tool case',(-2.342,.861,-1.92),(.21,.13,.245),olive,.014)
box('Toolcase lid seam',(-2.342,.919,-1.92),(.218,.025,.253),dark,.008)
for z in [-2.006,-1.834]:
 box('Toolcase latch',(-2.228,.874,z),(.019,.046,.023),steel,.003)
tube('Folded toolbox carry handle',[(-2.378,.934,-1.968),(-2.378,.962,-1.968),(-2.378,.962,-1.872),(-2.378,.934,-1.872)],.009,steel)
wall_print('Toolbox transfer',-2.231,.851,-1.92,.109,.041,(976,672,360,140))
box('Embossed spare parts tin',(-2.35,.829,-1.56),(.195,.072,.237),steel,.011)
box('Pressed tin lid',(-2.35,.873,-1.56),(.205,.021,.245),dark,.006)
for z in [-1.635,-1.485]:box('Tin clips',(-2.24,.848,z),(.012,.036,.023),bronze,.002)
# Spanners placed in shallow open tool tray.
box('Spanner tray',(-2.34,.817,-1.345),(.18,.030,.139),wood,.005)
for i in range(2):
 z=-1.38+i*.067
 tube('Steel spanner shaft',[(-2.40,.844,z),(-2.29,.844,z)],.006,steel)
 tube('Open wrench jaws',[(-2.28,.844,z-.02),(-2.30,.844,z-.013),(-2.30,.844,z+.013),(-2.28,.844,z+.02)],.005,steel)
# Middle shelf: rolled/doubled folded cloth, actual fingers and palm of gloves.
for i in range(3):
 box('Folded work towel',(-2.36,.511+i*.035,-1.75),(.205,.034,.195),linen,.012)
 # expose a folded selvedge rather than plain block
 tube('Towel rolled hem',[(-2.251,.53+i*.035,-1.83),(-2.251,.53+i*.035,-1.67)],.004,canvas)
for i in range(2):
 y=.511+i*.022;z=-1.43+i*.045
 box('Leather glove palm',(-2.39,y,z),(.10,.024,.10),leather,.015)
 for j in range(4):
  zz=z-.039+j*.025
  tube('Glove articulated finger',[(-2.35,y,zz),(-2.31,y-.003,zz),(-2.28+(j%3)*.008,y-.009,zz)],.010,leather)
 tube('Glove thumb',[(-2.40,y,z+.035),(-2.36,y-.002,z+.067),(-2.33,y-.006,z+.071)],.012,leather)
 box('Leather cuff',(-2.455,y,z),(.065,.025,.112),canvas,.006)
# Lower shelf: a second larger closed service box, can and coiled rope.
box('Lockable maintenance case',(-2.35,.294,-2.42),(.25,.195,.34),olive,.014)
box('Maintenance case lid',(-2.35,.392,-2.42),(.264,.037,.348),dark,.009)
for z in [-2.54,-2.31]:box('Maintenance case fastening',(-2.216,.36,z),(.012,.055,.022),steel,.003)
tube('Maintenance case handle',[(-2.39,.42,-2.48),(-2.39,.446,-2.48),(-2.39,.446,-2.36),(-2.39,.42,-2.36)],.009,steel)
cyl('Oil tin body',(-2.35,.284,-1.99),.080,.166,olive)
cyl('Oil tin lip',(-2.35,.367,-1.99),.082,.012,steel)
cyl('Oil tin cap',(-2.35,.391,-1.99),.025,.039,dark)
tube('Oil tin carry loop',[(-2.395,.377,-2.02),(-2.395,.43,-2.02),(-2.31,.43,-2.02),(-2.31,.377,-2.02)],.006,steel)
wall_print('Service oil label',-2.268,.294,-1.99,.100,.062,(1352,672,360,140))
pts=[]
for i in range(230):
 a=i/229*math.tau*5;r=.08+i/229*.045;pts.append((-2.34+r*math.cos(a),.21+i/229*.025,-1.54+r*math.sin(a)))
tube('Coiled old utility rope',pts,.0085,rubber)
# Guard desk written record and folded newspaper: outside actual felt area.
box('Bound ledger paper block',(-.837,.818,-3.645),(.191,.030,.196),paper,.006)
box('Ledger navy cloth bottom',(-.837,.8015,-3.645),(.202,.008,.204),blue,.005)
box('Ledger navy cloth front',(-.837,.837,-3.645),(.202,.008,.204),blue,.005)
quad('Ledger cover stamp',[(-.934,.8415,-3.549),(-.74,.8415,-3.549),(-.74,.8415,-3.741),(-.934,.8415,-3.741)],(1216,0,384,512))
tube('Wooden pencil',[(-.971,.817,-3.716),(-.971,.817,-3.586)],.0045,canvas)
tube('Graphite pencil tip',[(-.971,.817,-3.586),(-.971,.817,-3.573)],.0025,dark)
for i in range(4):box('Folded newsprint layers',(.87,.804+i*.0035,-3.65),(.210-i*.005,.004,.184-i*.002),paper,.002)
quad('Folded local newspaper',[(.77,.819,-3.56),(.97,.819,-3.56),(.97,.819,-3.74),(.77,.819,-3.74)],(1600,0,448,512))
# Check-in key rack, three proper key profiles, brass hooks.
box('Key holder oak plaque',(-1.38,1.50,-4.365),(.225,.151,.023),wood,.008)
for x in [-1.455,-1.38,-1.305]:
 tube('Key hanger hook',[(x,1.555,-4.352),(x,1.555,-4.328),(x,1.569,-4.321)],.006,bronze)
 for i in range(2):
  r=.018-i*.004
 # one thick oval bow plus separate key shank/teeth
 tube('Key rounded bow',[(x+.018*math.cos(math.tau*i/32),1.517+.021*math.sin(math.tau*i/32),-4.325) for i in range(33)],.005,bronze)
 box('Key shaft',(x,1.471,-4.325),(.008,.066,.007),bronze,.0015)
 for j in range(2):box('Profiled key teeth',(x+.009,1.45+j*.015,-4.325),(.020,.009,.007),bronze,.001)
# Wall-hung apron at rear left, cloth folds (no blocked aisle).
z0=-1.18
box('Apron brass hook block',(-2.615,1.52,z0),(.031,.085,.064),wood,.004)
tube('Apron hook',[(-2.59,1.54,z0),(-2.55,1.54,z0),(-2.54,1.57,z0)],.008,bronze)
# Folded tapered hanging garment as one curved double-sided mesh.
v=[];f=[];U=14;V=17
for j in range(V+1):
 t=j/V;y=1.46-.61*t;w=.16+.18*min(1,t*1.6)
 for i in range(U+1):
  u=i/U;s=2*u-1;x=-2.60+.028*math.sin(math.tau*(u*3+.22*t))*(.4+.6*t)+.028*t
  v.append(B((x,y+.018*math.sin(u*math.pi)*t,z0+s*w*.5)))
for j in range(V):
 for i in range(U):
  a=j*(U+1)+i;f.append((a,a+1,a+U+2,a+U+1))
me=bpy.data.meshes.new('Draped apron');me.from_pydata(v,[],f);me.update();o=bpy.data.objects.new('Draped apron',me);bpy.context.collection.objects.link(o);o.data.materials.append(canvas)
for p in me.polygons:p.use_smooth=True
so=o.modifiers.new('Real canvas thickness','SOLIDIFY');so.thickness=.003
for s in [-1,1]:
 tube('Apron hanging strap',[(-2.57,1.54,z0),(-2.566,1.48,z0+s*.05),(-2.57,1.44,z0+s*.07)],.007,canvas)
# Dog leash by bed, on side wall above all animation paths.
box('Leash hook timber plate',(2.617,1.42,-1.38),(.034,.12,.10),wood,.006)
tube('Leash hanger hook',[(2.595,1.44,-1.38),(2.56,1.44,-1.38),(2.55,1.47,-1.38)],.009,bronze)
pts=[]
for i in range(95):
 a=i/94*math.tau
 pts.append((2.58+.016*math.sin(a),1.195+.215*math.cos(a),-1.38+.086*math.sin(a)))
tube('Looped leather leash',pts,.0105,leather)
tube('Leash clasp tail',[(2.58,1.18,-1.465),(2.576,1.035,-1.43),(2.576,.98,-1.45)],.009,leather)
tube('Leash metal swivel',[ (2.576,.98,-1.45),(2.565,.951,-1.45),(2.565,.943,-1.42)],.006,bronze)
# Real wall lamp by front-left door; opaque milk glass separately powered.
cyl('Wall lamp mounting plate',(-1.38,1.968,-4.365),.066,.028,bronze,'z')
tube('Wall lamp curved bracket',[(-1.38,1.968,-4.35),(-1.38,1.995,-4.30),(-1.38,1.995,-4.23),(-1.38,1.955,-4.205)],.014,bronze)
at=(-1.38,1.929,-4.205)
lathe('WallLamp hood',at,[(.022,.052),(.039,.038),(.066,.012),(.073,.001),(.066,-.007)],bronze)
lathe('WallLampGlass',at,[(.059,0),(.059,-.030),(.052,-.066),(.033,-.092),(.001,-.105)],globe,48)
for h,r in [(-.004,.065),(-.055,.058),(-.093,.036)]:
 tube('Wall lamp cage ring',[(at[0]+r*math.cos(math.tau*i/40),at[1]+h,at[2]+r*math.sin(math.tau*i/40)) for i in range(41)],.0032,bronze)
for i in range(8):
 a=math.tau*i/8
 tube('Wall lamp cage rib',[(at[0]+r*math.cos(a),at[1]+h,at[2]+r*math.sin(a)) for r,h in [(.065,0),(.063,-.027),(.058,-.055),(.045,-.080),(.029,-.10)]],.0032,bronze)
# R14 wall furnishings and functional switch plate are authored independently
# but packed with this existing dressing asset, preserving the runtime contract.
exec(compile((root/'tools/art/guard_dressing_r14/rear_wall.py').read_text(),'rear_wall.py','exec'))
# Material batching, independent glass retained for real power.
groups=defaultdict(list)
for o in bpy.context.scene.objects:
 if o.name=='WallLampGlass' or o.type not in ('MESH','CURVE') or not o.data.materials:continue
 if len(o.data.materials)==1:groups[o.data.materials[0].name].append(o)
for k,obs in groups.items():
 if len(obs)<2:continue
 bpy.ops.object.select_all(action='DESELECT')
 for o in obs:o.select_set(True);bpy.context.view_layer.objects.active=o
 bpy.ops.object.convert(target='MESH');bpy.context.view_layer.objects.active=obs[0];bpy.ops.object.join();bpy.context.object.name=k+' assembly'
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_apply=True)
