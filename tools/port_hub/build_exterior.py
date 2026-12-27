"""North Harbor Authority architectural art based on accepted concept, Blender 4.x."""
from pathlib import Path
src=Path(__file__).with_name('build_models.py').read_text()
exec(src.split('# Structural geometry')[0])
import random
# Data API avoids running a scene-wide dependency update for each brick.
def box(n,x,y,z,w,d,h,ma,b=.02):
 hw,hd,hh=w/2,d/2,h/2
 v=[(-hw,-hd,-hh),(hw,-hd,-hh),(hw,hd,-hh),(-hw,hd,-hh),(-hw,-hd,hh),(hw,-hd,hh),(hw,hd,hh),(-hw,hd,hh)]
 mesh=bpy.data.meshes.new(n)
 mesh.from_pydata(v,[],[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
 mesh.materials.append(ma)
 o=bpy.data.objects.new(n,mesh);bpy.context.collection.objects.link(o);o.location=(x,-y,z)
 if b and min(w,d,h)>.15:
  be=o.modifiers.new('machined edges','BEVEL');be.width=b;be.segments=1
  no=o.modifiers.new('weighted normals','WEIGHTED_NORMAL');no.keep_sharp=True
 return o
rng=random.Random(1411)
brick=mat('old dock red brick',(.23,.105,.067),.86)
tint=[mat('bonded brick %s'%i,(.20+i*.018,.082+i*.008,.051+i*.006),.86) for i in range(5)]
sand=mat('weathered pale sandstone',(.53,.43,.32),.83)
shadow=mat('sandstone reveals',(.32,.273,.223),.85)
copper=mat('oxidized copper sheet',(.090,.195,.161),.59,.49)
standing=mat('copper standing seams',(.146,.239,.194),.56,.55)
glasses=[mat('warm inward glow %s'%i,(.67+i*.08,.37+i*.07,.12+i*.045),.28,.07,.29+i*.15) for i in range(3)]
night=mat('reflective cold glass',(.097,.154,.182),.25,.25)
mortar=mat('sand bedding grout',(.30,.253,.205),.9)
road=mat('sea damp road surface',(.091,.099,.098),.82)
black=mat('recess shading',(.033,.039,.037),.8)
def hip(name,x,z,y,w,d,h,material):
 v=[(x-w*.5,-z-d*.5,y),(x+w*.5,-z-d*.5,y),(x+w*.5,-z+d*.5,y),(x-w*.5,-z+d*.5,y),
    (x-w*.35,-z-d*.13,y+h),(x+w*.35,-z-d*.13,y+h),(x+w*.35,-z+d*.13,y+h),(x-w*.35,-z+d*.13,y+h)]
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],[(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]);mesh.update()
 obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj);mesh.materials.append(material)
 bevel=obj.modifiers.new('folded perimeter','BEVEL');bevel.width=.05;bevel.segments=2
 for i in range(1,17):
  xx=x+w*(float(i)/18.-.5)
  for sign in [-1,1]:
   curve('folded standing roof seam',[(xx,z+sign*d*.496,y+.018),(x+(xx-x)*.865,z+sign*d*.14,y+h-.018)],.035,standing)
 return obj
def fenestration(x,front,y,w,h,sign=1,blind=False):
 yy=lambda ds:front+ds*sign
 box('dark fitted window casing',x,yy(.045),y,w+.16,.17,h+.21,black,.022)
 box('glazed inset',x,yy(.143),y,w,.045,h,night if blind else rng.choice(glasses),.008)
 box('sandstone sill',x,yy(.21),y-h*.53,w+.28,.34,.16,sand,.02)
 for dx in [-w*.5,0,w*.5]:
  box('weathered bronze mullion',x+dx,yy(.177),y,.065,.060,h+.11,brass,.012)
 for dy in [-h*.48,h*.13,h*.50]:
  box('bolted glazing transom',x,yy(.18),y+dy,w+.06,.055,.062,iron,.014)
def courses(x,z,y0,levels,width,front,wall_h):
 # Recessed mortar joints are expressed in the mesh, with random ironspot
 # bricks and restrained sandstone geometry. No giant smooth facade slab.
 s=1. if front else -1.
 for i in range(levels):
  cy=y0+wall_h*(i+.48)/levels
  box('running bond recessed bed',x,z+s*.038,cy,width,.084,.093,mortar,.005)
 for x0 in [x-width*.42,x-width*.28,x,x+width*.28,x+width*.42]:
  for i in range(6):
   y=y0+wall_h*(i+.5)/6.
   box('ironspot accent masonry',x0+.055*float(i%2),z+s*.065,y,.26,.115,.22,rng.choice(tint),.014)
# Foundation, approach and paved landing, physically matched to the entry scene.
box('jointed stone apron',0,17.,-.21,49,28,.40,sand,.06)
box('harbor road',0,29.,-.24,64,15,.36,road,.045)
for x in range(-24,25,2):box('landing expansion joint',x,17.4,.001,.025,23,.006,shadow,0)
for i in range(9):box('carved granite street stair',0,19.5-i*.43,.08*i,12.6,.46,.20+.16*i,sand,.04)
box('dressed stone forecourt',0,12.7,1.355,34.8,6.6,.22,sand,.053)
for x in [-8.4,8.4]:
 box('solid sloped parapet terminus',x,16.3,1.14,1.09,7.23,1.50,sand,.09)
 box('capstone',x,16.3,1.95,1.25,7.48,.20,shadow,.055)
 for dz in [13.21,19.52]:
  cyl('cast iron lamp plinth',x,dz,2.38,.22,.85,iron)
  cyl('cast iron lamp standard',x,dz,3.8,.091,2.51,iron)
  curve('twin promenade lamp shoulders',[(x-.37,dz,4.87),(x,dz,5.04),(x+.37,dz,4.87)],.055,iron)
  for dx in [-.37,.37]:cyl('opal deco globe',x+dx,dz,4.84,.151,.30,frost)
# Symmetric brick wings with sandstone courses and paired copper sheds.
for s in [-1,1]:
 for offset,width,d,h,front in [(9.7,7.5,17.1,18.35,9.6),(15.5,5.3,15.1,13.2,9.1),(19.9,3.7,13.4,9.1,8.6)]:
  x=s*offset;z=front-d*.5
  box('bonded masonry wing',x,z,h*.5,width,d,h,brick,.087)
  for side in [-1,1]:
   zz=front if side>0 else front-d
   courses(x,zz,1.9,36,width,side>0,h-2.0)
   for yy in [1.50,5.1,h-.88,h-.12]:
    box('continuous carved belt course',x,zz+side*.065,yy,width+.20,.27,.25,sand,.035)
   for dx in [-.43,-.14,.14,.43]:
    for j in range(int(h/3.3)):
     y=2.76+j*3.1
     if y+1.23<h-1.:fenestration(x+width*dx,zz,y,.73 if width<5.4 else .86,1.75,side,rng.random()<.30)
   for dx in [-.50,.50]:
    box('brick reveal stone quoin',x+width*dx,zz+side*.116,h*.5,.34,.30,h,shadow,.06)
  hip('hipped oxidized copper wing cap',x,z,h,width+.56,d+.52,1.66,copper)
  for z0 in [front-1.10,front-d+1.1]:box('rolled rain gutter',x,z0,h+.05,width+.47,.14,.15,standing,.022)
# Tall pale central Deco tower.
box('central tower body',0,0,14.4,12.2,21.8,28.8,sand,.12)
for side in [-1,1]:
 f=10.95*side
 box('dark central vertical window recess',0,f,15.25,8.3,.14,24.3,shadow,.055)
 for i in range(6):
  xx=(i-2.5)*1.32
  for j in range(7):
   fenestration(xx,f,4.65+j*3.13,.91,2.22,side,(i+j)%6==0)
 for i in range(7):
  xx=(i-3)*1.37
  box('vertical stepped sandstone fin',xx,f+side*.29,14.45,.34 if i%2 else .53,.58,26.8,sand,.048)
  box('bronze trim along fluted sandstone',xx,f+side*.609,14.52,.045,.080,25.9,brass,.016)
 for x in [-5.62,5.62]:
  box('stepped sandstone buttress',x,f+side*.34,14.60,.91,.72,27.1,sand,.072)
  box('flanking inner sandstone relief',x*.893,f+side*.715,11.86,.38,.26,20.8,shadow,.037)
for i,(y,w,d,h) in enumerate([(27.40,13.0,22.0,.48),(27.98,12.6,21.6,.57),(28.52,12.01,21.05,.63),(29.15,10.6,15.4,.79)]):
 box('tower stepped cornice',0,0,y,w,d,h,sand,.068)
cyl('octagonal warm lookout base',0,0,30.50,4.40,2.82,brick,12)
for i in range(12):
 a=i*math.tau/12
 xx=4.18*math.cos(a);zz=4.18*math.sin(a)
 w=box('lookout window with glowing panes',xx,zz,30.75,1.88,.18,1.80,glasses[i%3],.05);w.rotation_euler.z=-a+math.pi*.5
 p=box('lookout corner sandstone rib',4.34*math.cos(a+.25),4.34*math.sin(a+.25),30.75,.24,.25,2.30,sand,.025)
cyl('bronze observation cupola eaves',0,0,32.10,4.75,.33,copper,12)
bpy.ops.mesh.primitive_cone_add(vertices=12,radius1=4.64,radius2=1.6,depth=1.56,location=(0,0,32.82))
bpy.context.object.name='faceted patinated copper cupola';bpy.context.object.data.materials.append(copper)
cyl('beacon lantern',0,0,33.85,1.03,1.18,glasses[0],12)
cyl('beacon crown',0,0,34.5,1.21,.25,standing,12)
cyl('marine flag mast',0,0,36,.052,3.20,brass,12)
# Side returns get real punched windows, belt courses and corner quoining,
# not a blank dollhouse wall in the diagonal street / harbor view.
for s in [-1,1]:
 for column in range(5):
  zz=(column-2)*3.95
  for j in range(7):
   y=4.65+j*3.13
   box('wing-return dark window recess',s*6.145,zz,y,.14,1.14,2.38,shadow,.038)
   box('side glazing',s*6.238,zz,y,.045,.93,2.06,night if (j+column)%4==0 else rng.choice(glasses),.009)
   box('side stone sill',s*6.265,zz,y-1.11,.32,1.31,.16,sand,.018)
   for d in [-.47,0,.47]:
    box('side window mullion',s*6.266,zz+d,y,.057,.055,2.2,iron,.006)
   box('side window transom',s*6.266,zz,y+.42,.052,.99,.071,brass,.009)
 for zz in [-10.3,-6.2,-2.05,2.05,6.2,10.3]:
  box('side sandstone pilaster',s*6.21,zz,15.10,.33,.23,24.3,sand,.024)
# Waterfront shoulder sheds and continuous landward dock pavement.
box('landward pavement tile base',0,35.6,-.36,134,51,.42,road,.04)
for s in [-1,1]:
 for i in range(3):
  x=s*(25.9+i*9.85);z=3.0+(i%2)*7.6;h=5.1+float(i%2)*1.31
  box('dock shed brick envelope',x,z,h*.5,8.0,12.4,h,brick,.075)
  hip('shed copper cap',x,z,h,8.2,12.7,1.12,copper)
  for zz in [z-6.21,z+6.21]:
   box('folded dock shed door',x,zz,h*.30,3.8,.18,2.94,iron,.063)
   for dx in [-3.10,3.10]:fenestration(x+dx,zz,h*.56,1.09,1.54,1. if zz>z else -1.,False)
  for j in [-1,1]:
   box('bollard plankside footing',x+j*2,z+7.13,.29,.26,.26,.58,brass,.019)
# Entrance canopy and stepped triumphal sunburst.
box('recessed vestibule back',0,11.08,2.99,8.44,.36,4.90,black,.068)
for x in [-3.40,-1.70,0,1.70,3.40]:
 fenestration(x,11.38,3.19,1.54,3.15,1,False)
for j in range(4):
 for x in [-4.56,4.56]:
  box('stepped entrance jamb',x+math.copysign(j*.34,x),11.80-j*.13,3.62,.45,.97-j*.13,5.12-j*.35,sand,.057)
 box('canopy projecting stone course',0,12.02-j*.07,5.72+j*.45,9.57-j*1.1,1.3-j*.17,.40,sand,.047)
for i in range(-4,5):
 xx=i*.475
 b=box('carved sunray',xx,12.21,7.13-abs(i)*.163,.23,.36,1.86,sand,.055);b.rotation_euler.y=-i*.113
box('marquee brass nameplate',0,12.16,5.60,6.5,.18,.35,bronze,.032)
# Loading fixtures and storage flanking the stair.
for s in [-1,1]:
 for i in range(6):
  z=13.0+i*1.45
  for h,mat0 in [(0.23,rust),(0.76,teal)]:
   if h>.5 and i%2:continue
   box('weathered crate aligned to loading yard',s*(11.2+i*.55),z,h,1.14,.94,.46,mat0,.032)
   for off in [-.40,.40]:box('wood crate hooped edge',s*(11.2+i*.55)+off,z,h+.238,.051,.966,.018,brass,.003)
save('terminal-exterior')
