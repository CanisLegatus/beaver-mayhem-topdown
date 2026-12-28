"""R13 authentic front detail, attic sash and shut hatch with fixed access ladder."""
import bpy,math,random,os,struct,json
from mathutils import Vector
from pathlib import Path
from collections import defaultdict
root=Path.cwd();w=root/'.r13-work/cabin';work=root/'.r11-work/cabin'
bpy.ops.wm.open_mainfile(filepath=str(w/'pre-r13.blend'))
src=(work/'model_r11.py').read_text()
mats={m.name:m for m in bpy.data.materials}
def B(p):return (p[0],-p[2],p[1])
# Reuse established authoring tools, UV coordinates in metres and the same
# packed originals; do not generate or replace unrelated furnishings.
exec(src[src.index('groups=defaultdict'):src.index('# Material variants')])
exec(src[src.index('# Tailored custom polygon forms'):src.index('# --- Shell and working openings')])
def make_material(name,color,rough,metal=0.,alpha=1.):
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,alpha);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 if alpha<1:p.inputs['Alpha'].default_value=alpha
 mats[name]=m
make_material('Attic dusty glass',(.085,.135,.145),.31,.07,.87)
make_material('Attic shadow lining',(.037,.045,.040),.96)
make_material('Dark iron ladder shoes',(.095,.093,.083),.49,.50)
make_material('Cream enamel vent plate',(.64,.59,.45),.62,.08)
def materialize():
 out=[]
 for (group,mname),(verts,faces,uvs) in groups.items():
  mesh=bpy.data.meshes.new(group+' / '+mname);mesh.from_pydata(verts,[],faces);mesh.validate(clean_customdata=False);mesh.update()
  uv=mesh.uv_layers.new(name='Metres')
  for face,coords in zip(mesh.polygons,uvs):
   for li,coord in zip(face.loop_indices,coords):uv.data[li].uv=coord
  o=bpy.data.objects.new(group+' · '+mname,mesh);bpy.context.collection.objects.link(o);o.data.materials.append(mats[mname]);out.append(o)
  bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
 groups.clear()
 return out
def original(stem):
 b=(work/(stem+'.glb')).read_bytes();doc=json.loads(b[20:20+struct.unpack_from('<I',b,12)[0]])
 members=[bpy.data.objects.get(n['name']) for n in doc['nodes'] if 'mesh'in n];assert all(members);return members
shell=original('keeper-shell-r11');roof=original('keeper-roof-r11')
X=2.65;Z0=-4.40;Z1=-.94
# Plinth runs under the side siding and should never extend into finished room.
for o in shell:
 if o.name.startswith('plinth ·'):
  for v in o.data.vertices:
   x,y,z=v.co
   if abs(x)>2.58 and -4.43<-y<-.93:v.co.x+=math.copysign(.045,x)
   elif abs(-y-Z0)<.13 and abs(x)<2.57:v.co.y+=.045
   elif abs(-y-Z1)<.13 and abs(x)<2.57:v.co.y-=.045
# Real narrow front window and doorway weather caps. The supporting angled
# drip profile stands above the true window exit cone; no light or fake pane.
def drip(group,cx,y,wid,deep):
 z=Z0-.109
 beam(group,'Warm timber edging',(cx-wid/2,y,z),(cx+wid/2,y,z),.065,deep,(0,0,1),.008)
 poly=[(cx-wid/2,y+.039,z+.055),(cx-wid/2,y+.019,z-deep*.62),(cx-wid/2,y+.007,z-deep*.62),(cx-wid/2,y+.026,z+.055)]
 prism(group,'Galvanised flashing',poly,(wid,0,0),lambda p:(p[0]/.6,p[2]*2))
 for xx in [cx-wid*.40,cx+wid*.40]:
  beam(group,'Dark old wood',(xx,y-.105,z+.007),(xx,y-.016,z-deep*.43),.036,.040,(1,0,0),.005)
drip('Front window rain cap',0,1.971,1.98,.107)
drip('Front door rain cap',-2.,2.183,1.06,.105)
# A genuine exterior louver grille over service room, small enough not to
# dominate broad siding. Recessed black backing gives real depth; frame has
# mitred edges, open visual slats and screws rather than painted stripes.
vx,vy,vz=1.77,1.91,Z0-.111
panel('Service ventilation back','Attic shadow lining',(vx,vy,vz+.010),(.39,.245,.023),.012)
for x in [vx-.22,vx+.22]:
 beam('Vent mortised frame','Faded teal trim',(x,vy-.15,vz),(x,vy+.15,vz),.052,.049,(0,0,1),.006)
for y in [vy-.15,vy+.15]:
 beam('Vent mortised frame','Faded teal trim',(vx-.22,y,vz),(vx+.22,y,vz),.048,.053,(0,0,1),.006)
for i in range(6):
 y=vy-.105+i*.041
 poly=[(vx-.184,y+.013,vz+.010),(vx-.184,y-.008,vz-.026),(vx-.184,y-.017,vz-.026),(vx-.184,y+.003,vz+.010)]
 prism('Vent angled louvers','Cream enamel vent plate',poly,(.368,0,0),lambda p:(p[0]*2,p[1]*2))
for xx in [vx-.216,vx+.216]:
 for yy in [vy-.125,vy+.125]:
  lathe('Vent countersunk screws','Blackened steel',(xx,yy,vz-.027),[(-.002,.007),(0,.006),(.001,0)],12,ax='Z')
# Slim front corner braces and service sill flashing, purposeful rain shedding.
for x in [-2.58,2.58]:
 beam('Front masonry drip trim','Faded teal trim',(x,.065,Z0-.108),(x,2.419,Z0-.108),.079,.058,(0,0,1),.006)
for a,b in [(-2.51,-2.49),(-1.50,2.51)]:
 if b-a>.1:beam('Front bottom drip moulding','Warm timber edging',(a,.111,Z0-.101),(b,.111,Z0-.101),.060,.047,(0,0,1),.005)
# Fixed lean ladder at left wall; low course leaves main route untouched.
# Actual rail joinery and evenly-spaced shaped rungs, rubber/iron foot shoes.
lz=-3.10;bx=-2.025;tx=-2.46;by=.021;ty=2.404
for z in [lz-.205,lz+.205]:
 beam('Attic access ladder rails','Dark old wood',(bx,by+.026,z),(tx,ty,z),.060,.075,(1,0,0),.010)
 panel('Ladder iron shoe','Dark iron ladder shoes',(bx+.005,.040,z),(.095,.046,.078),.008,side='x')
 # Steel anti-slip top wall restraint, not floating ladder.
 path=[(tx,ty-.09,z),(tx-.105,ty-.09,z),(tx-.149,ty-.035,z)]
 tube('Attic ladder top stay','Blackened steel',path,.012,10)
for k in range(9):
 y=.245+k*.235;x=bx+(tx-bx)*(y-by)/(ty-by)
 beam('Ladder individual mortised rungs','Hand-oiled furniture',(x,y,lz-.207),(x,y,lz+.207),.043,.061,(1,0,0),.006)
 for z in [lz-.201,lz+.201]:
  lathe('Ladder visible peg heads','Warm timber edging',(x+.036,y,z),[(0,.010),(.003,.010)],12,ax='Z')
shell+=materialize()
# Rebuild the original gable boards and ceiling only (same original wood
# materials, spacing, roof and all other geometry), adding true cutouts.
for o in roof[:]:
 if o.name.startswith(('gable · ','ceiling_boards ·')):
  roof.remove(o);bpy.data.objects.remove(o,do_unlink=True)
hx0,hx1=-2.46,-1.84;hz0,hz1=-3.405,-2.795
for i in range(26):
 x=-X+i*(2*X/26);xr=x+2*X/26-.0015
 intervals=[(x,xr,Z0,Z1)]
 if x<hx1 and xr>hx0:
  intervals=[]
  if x<hx0:intervals.append((x,hx0,Z0,Z1))
  if xr>hx1:intervals.append((hx1,xr,Z0,Z1))
  mid0=max(x,hx0);mid1=min(xr,hx1)
  intervals.extend([(mid0,mid1,Z0,hz0),(mid0,mid1,hz1,Z1)])
 for aa,bb,za,zb in intervals:
  if bb-aa>.0001 and zb-za>.0001:rounded_prism('ceiling_boards','Cabin pine %02d'%(i%6),((aa+bb)/2,2.49,(za+zb)/2),(bb-aa,.079,zb-za),.004)
# Closed real lid fills opening with narrow rebate and matching timber boards.
for i in range(4):
 xa=hx0+.012+i*(hx1-hx0-.024)/4
 xb=hx0+.012+(i+1)*(hx1-hx0-.024)/4-.001
 rounded_prism('Closed attic lid','Hand-oiled furniture',((xa+xb)/2,2.484,(hz0+hz1)/2),(xb-xa,.073,hz1-hz0-.024),.003)
for x in [hx0,hx1]:beam('Hatch rebated jamb','Warm timber edging',(x,2.466,hz0-.021),(x,2.466,hz1+.021),.049,.056,(1,0,0),.006)
for z in [hz0,hz1]:beam('Hatch rebated jamb','Warm timber edging',(hx0-.022,2.466,z),(hx1+.022,2.466,z),.049,.056,(0,0,1),.006)
for z in [hz0+.105,hz1-.105]:
 # Cast hinge leaves/knuckles sit on ceiling underside.
 rounded_prism('Hatch hinge leaves','Blackened steel',(hx0+.055,2.443,z),(.092,.006,.056),.005)
 tube('Hatch hinge pins','Old brass',[(hx0+.023,2.435,z-.027),(hx0+.023,2.435,z+.027)],.009,12)
 for x in [hx0+.036,hx0+.078]:
  lathe('Hatch hinge screws','Old brass',(x,2.437,z),[(-.001,.005),(0,.004),(.002,0)],10,ax='Y')
px=hx1-.097;pz=(hz0+hz1)/2
rounded_prism('Hatch ring pull mount','Blackened steel',(px,2.441,pz),(.07,.006,.044),.006)
tube('Hatch hanging ring pull','Old brass',[(px+.022*math.cos(math.tau*j/18),2.422+.012*math.sin(math.tau*j/18),pz)for j in range(19)],.0038,8)
# True gable window cut at front only. Each physical ageing board has
# a routed interruption; dark attic inner panel prevents seeing sky.
half=2.93;eave=2.535;ridge=3.62
def ry(x):return ridge-abs(x)*(ridge-eave)/half
wx0,wx1=-.33,.33;wy0,wy1=2.735,3.235
for side,z in [(-1,Z0-.08),(1,Z1+.08)]:
 for i in range(42):
  x0=-2.70+i*.129;x1=min(2.70,x0+.127)
  if x1<=x0:continue
  xs=[(x0,x1,False)]
  if side==-1 and x0<wx1 and x1>wx0:
   xs=[]
   if x0<wx0:xs.append((x0,wx0,False))
   xs.append((max(x0,wx0),min(x1,wx1),True))
   if x1>wx1:xs.append((wx1,x1,False))
  for aa,bb,cut in xs:
   if bb-aa<.0001:continue
   h0=ry(aa)-.025;h1=ry(bb)-.025;low=2.45
   bands=[(low,h0,h1)] if not cut else [(low,wy0,wy0),(wy1,h0,h1)]
   for bottom,top0,top1 in bands:
    if min(top0,top1)-bottom<.0001:continue
    poly=[(aa,bottom,z),(bb,bottom,z),(bb,top1,z),(aa,top0,z)]
    prism('gable','Cabin pine %02d'%(i%6),poly,(0,0,side*.025),lambda p:(p[1]/1.3,p[0]/.50))
gz=Z0-.114
# Recessed wood shadow box, closed glazing and cross bars. Actual back lining
# is within dark loft not outside; no new light/passage.
panel('Attic closed inner boarding','Attic shadow lining',(0,(wy0+wy1)/2,gz+.087),(.67,.51,.025),.006)
for x in [wx0-.021,wx1+.021]:beam('Attic sash weathered casing','Faded teal trim',(x,wy0-.037,gz-.013),(x,wy1+.037,gz-.013),.075,.079,(0,0,1),.007)
for y in [wy0-.026,wy1+.026]:beam('Attic sash weathered casing','Faded teal trim',(wx0-.063,y,gz-.013),(wx1+.063,y,gz-.013),.066,.084,(0,0,1),.007)
for x in [-.151,.151]:
 panel('Attic dusty closed panes','Attic dusty glass',(x,(wy0+wy1)/2,gz+.015),(.278,.436,.009),.004)
beam('Attic cross muntin','Warm timber edging',(0,wy0+.023,gz-.025),(0,wy1-.023,gz-.025),.035,.037,(0,0,1),.003)
beam('Attic cross muntin','Warm timber edging',(wx0+.025,(wy0+wy1)/2,gz-.025),(wx1-.025,(wy0+wy1)/2,gz-.025),.030,.035,(0,0,1),.003)
beam('Attic exterior sill drip','Warm timber edging',(wx0-.10,wy0-.053,gz-.030),(wx1+.10,wy0-.053,gz-.030),.039,.137,(0,0,1),.007)
# Reuse appropriate metal weather cap at attic window top.
poly=[(wx0-.075,wy1+.087,gz+.047),(wx0-.075,wy1+.046,gz-.086),(wx0-.075,wy1+.034,gz-.086),(wx0-.075,wy1+.073,gz+.047)]
prism('Attic sill and flashing','Galvanised flashing',poly,(2*(-wx0+.075),0,0),lambda p:(p[0]*2,p[2]*2))
roof+=materialize()
# Source packed all previous furnished assets plus R13 precise shell/roof.
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(w/'cabin_r13_source.blend'))
colors=json.loads((work/'material-factors.json').read_text())
for stem,members in [('keeper-shell-r11',shell),('keeper-roof-r11',roof)]:
 buckets={}
 for o in members:
  key=o.data.materials[0].name if len(o.data.materials) else o.name
  cp=o.copy();cp.data=o.data.copy();bpy.context.collection.objects.link(cp);buckets.setdefault(key,[]).append(cp)
 out=[]
 for key,objects in buckets.items():
  bpy.ops.object.select_all(action='DESELECT')
  for o in objects:o.select_set(True)
  bpy.context.view_layer.objects.active=objects[0]
  if len(objects)>1:bpy.ops.object.join()
  active=bpy.context.object;active.name='PorchLens' if key=='Porch amber lens' else stem+' · '+key
  out.append(active)
 bpy.ops.object.select_all(action='DESELECT')
 for o in out:o.select_set(True)
 target=w/(stem+'-r13.glb')
 bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT',export_image_format='AUTO',export_apply=True)
 b=target.read_bytes();l,typ=struct.unpack_from('<II',b,12);doc=json.loads(b[20:20+l]);tail=b[20+l:]
 for m in doc['materials']:
  pbr=m['pbrMetallicRoughness'];c=colors.get(m['name'])
  if c and 'baseColorTexture'in pbr:pbr['baseColorFactor']=[*c,1]
  if m['name']=='Attic dusty glass':pbr['baseColorFactor'][3]=.87;m['alphaMode']='BLEND'
 j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4);blob=b[:8]+struct.pack('<I',12+8+len(j)+len(tail))+struct.pack('<II',len(j),typ)+j+tail
 p=root/'assets/jobs/guard'/(stem+'.glb');tmp=p.with_suffix('.tmp');tmp.write_bytes(blob);os.replace(tmp,p)
 tris=sum(doc['accessors'][t['indices']]['count']//3 for m in doc['meshes'] for t in m['primitives'])
 print('R13',p,len(blob),len(doc['nodes']),tris)
 for o in out:bpy.data.objects.remove(o,do_unlink=True)
