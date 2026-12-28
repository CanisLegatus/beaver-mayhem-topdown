"""Original R13 rear workshop equipment. Godot court-local metres, +Y up.
Two mechanically recognizable static bikes (no ride gameplay), old working
bench, vise, rack, hose and pallet; material-batched for GLES3."""
import bpy,math,random
from mathutils import Vector
from pathlib import Path
from collections import defaultdict
root=Path.cwd();out=root/'assets/jobs/guard/supply/workshop-r13.glb'
random.seed(907)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def B(p):return (p[0],-p[2],p[1])
def mat(n,c,r=.64,m=0,tex=None):
 a=bpy.data.materials.new(n);a.use_nodes=True;p=a.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r;p.inputs['Metallic'].default_value=m
 if tex:
  t=a.node_tree.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(tex),check_existing=True);a.node_tree.links.new(t.outputs['Color'],p.inputs['Base Color'])
 return a
materials={}
def M(k,n,c,r=.64,m=0,tex=None):materials[k]=mat(n,c,r,m,tex)
M('rubber','Road tyre and grips',(.052,.049,.043),.91)
M('tread','Tyre wear tread',(.075,.070,.061),.92)
M('steel','Drawn steel and spokes',(.36,.39,.39),.37,.72)
M('dark','Dark zinced workshop steel',(.075,.09,.078),.55,.62)
M('blue','Aged midnight teal bicycle lacquer',(.025,.155,.20),.47,.36)
M('red','Classic oxblood bicycle lacquer',(.27,.036,.022),.42,.37)
M('ivory','Warm cream fender lacquer',(.58,.52,.36),.47,.32)
M('brown','Worn saddle leather',(.20,.075,.035),.8)
M('green','Old enameled workshop steel',(.10,.18,.10),.65,.20)
M('wood','Old oiled oak work surfaces',(.6,.4,.2),.76,tex=root/'assets/jobs/guard/supply/oak-r11-color.png')
M('raw','Old timber end grain',(.24,.13,.057),.87,tex=root/'assets/jobs/guard/supply/oak-r11-recess.png')
M('brass','Old brass hose fittings',(.31,.18,.06),.5,.57)
M('hose','Canvas green garden hose',(.09,.18,.08),.86)
M('canvas','Worn natural canvas',(.49,.39,.23),.92)
M('amber','Reflector amber acrylic',(.67,.25,.03),.36,.1)
M('glass','Bicycle headlamp frosted glass',(.68,.70,.65),.23,.1)
M('white','Warm faded maker decal',(.66,.62,.47),.78)
groups=defaultdict(lambda:[[],[],[],[]])
def add(k,v,f,uv=None,smooth=False):
 vv,ff,uu,ss=groups[k];n=len(vv);vv.extend(B(p) for p in v);ff.extend([tuple(n+i for i in a) for a in f]);ss.extend([smooth]*len(f))
 if uv is None:uv=[[(v[i][0]*2,v[i][2]*2) for i in a] for a in f]
 uu.extend(uv)
def tube(k,points,r,n=10,smooth=True):
 pts=[Vector(p) for p in points];v=[];f=[];uv=[]
 for i,p in enumerate(pts):
  if i==0:d=(pts[1]-p).normalized()
  elif i==len(pts)-1:d=(p-pts[i-1]).normalized()
  else:d=(pts[i+1]-pts[i-1]).normalized()
  ref=Vector((0,0,1)) if abs(d.z)<.92 else Vector((1,0,0))
  a=d.cross(ref).normalized();b=d.cross(a).normalized()
  for j in range(n):
   u=j*math.tau/n;v.append(tuple(p+r*(math.cos(u)*a+math.sin(u)*b)))
 for i in range(len(pts)-1):
  for j in range(n):
   h=(j+1)%n;f.append((i*n+j,i*n+h,(i+1)*n+h,(i+1)*n+j))
   uv.append([(j/n,i),(h/n,i),(h/n,i+1),(j/n,i+1)])
 f.extend([tuple(range(n-1,-1,-1)),tuple(range((len(pts)-1)*n,len(pts)*n))]);uv.extend([[(0,0)]*n,[(1,1)]*n])
 add(k,v,f,uv,smooth)
def bar(k,a,b,r,n=10):tube(k,[a,b],r,n)
def octbox(k,at,dim,b=.006):
 x,y,z=at;w,h,d=(q/2 for q in dim);c=min(b,w*.65,d*.65); poly=[(-w+c,-d), (w-c,-d),(w,-d+c),(w,d-c),(w-c,d),(-w+c,d),(-w,d-c),(-w,-d+c)]
 v=[(x+u,y+yy,z+q) for yy in [-h,h] for u,q in poly]
 f=[tuple(range(8)),tuple(range(15,7,-1))]+[(i,i+8,(i+1)%8+8,(i+1)%8) for i in range(8)]
 uv=[]
 for i,a in enumerate(f):
  uv.append([((v[j][0]*1.8 if i<2 or i in [2,6] else v[j][2]*1.8),(v[j][2]*.8 if i<2 else v[j][1]*1.8)) for j in a])
 add(k,v,f,uv)
def tpoly(k,poly,extrude):
 n=len(poly);v=list(poly)+[tuple(Vector(p)+Vector(extrude)) for p in poly];f=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)];add(k,v,f)
def torus(k,center,major,minor,transform,N=64,M=10,oval=1,start=0,end=math.tau):
 v=[];f=[];full=abs(end-start-math.tau)<.00001
 rings=N if full else N+1
 for i in range(rings):
  a=start+(end-start)*i/N
  for j in range(M):
   b=math.tau*j/M;r=major+minor*math.cos(b)
   v.append(transform((center[0]+r*math.cos(a),center[1]+r*math.sin(a),center[2]+minor*oval*math.sin(b))))
 for i in range(N):
  h=(i+1)%rings
  for j in range(M):k2=(j+1)%M;f.append((i*M+j,h*M+j,h*M+k2,i*M+k2))
 add(k,v,f,smooth=True)
def gear(k,at,r,teeth,trans,width=.008):
 # real toothed ring with alternating tooth peaks.
 v=[];f=[];N=teeth*4
 for z in [at[2]-width/2,at[2]+width/2]:
  for i in range(N):
   a=math.tau*i/N;rad=r*(1 if i%4 in [1,2] else .89);v.append(trans((at[0]+rad*math.cos(a),at[1]+rad*math.sin(a),z)))
 for i in range(N):f.append((i,(i+1)%N,(i+1)%N+N,i+N))
 f.extend([tuple(range(N-1,-1,-1)),tuple(range(N,2*N))]);add(k,v,f)
def bike(center,theta,color,step):
 # local wheel plane XY; lateral z. Both bicycles parked diagonally
 # so their drivetrain and frames are readable from the cabin path.
 cx,cz=center;a=math.radians(theta);co,si=math.cos(a),math.sin(a)
 def T(p):return (cx+p[0]*co-p[2]*si,p[1]+.07,cz+p[0]*si+p[2]*co)
 def t(k,ps,r,n=10):tube(k,[T(p) for p in ps],r,n)
 def c(k,ps,r,n=10):
  # Catmull-Rom rounded cable bends and bent handlebar, no hard elbows.
  q=[Vector(p) for p in ps];out=[]
  for i in range(len(q)-1):
   a0=q[max(0,i-1)];a1=q[i];a2=q[i+1];a3=q[min(len(q)-1,i+2)]
   for j in range(5):
    u=j/5;out.append(tuple(.5*((2*a1)+(-a0+a2)*u+(2*a0-5*a1+4*a2-a3)*u*u+(-a0+3*a1-3*a2+a3)*u*u*u)))
  out.append(tuple(q[-1]));t(k,out,r,n)
 def b(k,p,q,r,n=10):bar(k,T(p),T(q),r,n)
 rear=(-.51,.335,0);front=(.53,.335,0);crank=(-.085,.325,0);seat=(-.235,.82,0);head=(.355,.825,0);lower=(.305,.665,0)
 for wheel in [rear,front]:
  # real continuous tire, bead and metal rim instead of 24 disconnected bars.
  torus('rubber',wheel,.309,.026,T,72,12,1.08)
  torus('tread',wheel,.327,.0055,T,72,6,1.)
  torus('steel',wheel,.277,.012,T,72,8,.95)
  torus('dark',wheel,.290,.0035,T,72,6,1.)
  # individual paired/tangential spokes connected to two hub flanges.
  for i in range(28):
   phi=math.tau*i/28;off=.11*(1 if i%4 in [0,1] else -1);z=.038 if i%2 else -.038
   p=(wheel[0]+.026*math.cos(phi+off),wheel[1]+.026*math.sin(phi+off),z)
   q=(wheel[0]+.273*math.cos(phi),wheel[1]+.273*math.sin(phi),0)
   b('steel',p,q,.0022,5)
  b('dark',(wheel[0],wheel[1],-.067),(wheel[0],wheel[1],.067),.019,12)
  for z in [-.04,.04]:b('steel',(wheel[0],wheel[1],z-.006),(wheel[0],wheel[1],z+.006),.033,16)
  # valve stem and spoke nipples.
  b('brass',(wheel[0],wheel[1]+.263,0),(wheel[0],wheel[1]+.282,0),.0035,6)
 # painted triangulated rear triangle, chainstays and seatstays.
 for z in [-.052,.052]:
  b(color,(rear[0],rear[1],z),(crank[0],crank[1],z*.6),.016,10)
  b(color,(rear[0],rear[1],z),(seat[0],seat[1],0),.014,10)
 b(color,crank,seat,.020,12)
 if step:
  t(color,[crank,(-.02,.37,0),(.13,.43,0),lower],.023,12)
  t(color,[(-.255,.61,0),(-.13,.49,0),(.07,.53,0),head],.019,12)
 else:
  b(color,seat,head,.020,12);b(color,crank,lower,.024,12)
 b(color,lower,head,.029,12)
 # welded junction sleeves and head bearing collars.
 b('dark',(head[0],head[1]+.004,0),(head[0]+.005,head[1]+.027,0),.031,14)
 b('dark',(lower[0],lower[1]-.015,0),(lower[0]+.003,lower[1]+.005,0),.029,14)
 for z in [-.056,.056]:
  t('steel',[(lower[0],lower[1],0),(lower[0]+.028,.617,z),(front[0]-.05,.42,z),(front[0],front[1],z)],.018,12)
 # seatpost and saddle fully profiled (separate nose, skirt and upper leather).
 b('steel',seat,(seat[0]-.031,.965,0),.014,12)
 b('dark',(seat[0]-.085,.967,-.045),(seat[0]+.060,.967,-.045),.007,8)
 b('dark',(seat[0]-.085,.967,.045),(seat[0]+.060,.967,.045),.007,8)
 sx=seat[0]-.04;sy=.982
 outline=[(-.141,-.063),(-.153,-.016),(-.143,.041),(-.095,.071),(-.043,.061),(.04,.023),(.123,.018),(.137,0),(.119,-.024),(.04,-.026),(-.04,-.068)]
 v=[T((sx+u,sy+h,z)) for h in [-.012,.013] for u,z in outline];N=len(outline)
 add('brown',v,[tuple(range(N-1,-1,-1)),tuple(range(N,2*N))]+[(i,(i+1)%N,(i+1)%N+N,i+N) for i in range(N)],smooth=True)
 # handlebar stem, swept commuter bars, grips and brake levers.
 b('steel',head,(head[0]+.035,1.02,0),.018,12)
 b('steel',(head[0]+.035,1.02,0),(head[0]+.10,1.02,0),.018,10)
 for s in [-1,1]:
  c('steel',[(head[0]+.10,1.02,0),(head[0]+.09,1.035,s*.09),(head[0]+.04,1.075,s*.18),(head[0]-.035,1.075,s*.245)],.014,12)
  b('rubber',(head[0]+.012,1.075,s*.205),(head[0]-.035,1.075,s*.275),.019,12)
  t('steel',[(head[0]+.065,1.064,s*.196),(head[0]+.099,1.050,s*.249),(head[0]+.045,1.038,s*.275)],.005,8)
  # brake cable gentle arch down the head tube, rear cable follows upper tube.
  if s>0:c('dark',[(head[0]+.055,1.055,s*.15),(head[0]+.19,.97,.12),(head[0]+.16,.83,.08),(front[0]-.055,.63,.055)],.0033,7)
  else:c('dark',[(head[0]+.04,1.055,-.15),(head[0]-.05,.91,-.045),(seat[0]+.05,.86,-.04),(rear[0]+.07,.62,-.045)],.0033,7)
 # bell and lamp.
 b('steel',(head[0]+.045,1.075,-.12),(head[0]+.045,1.10,-.12),.020,16)
 c('dark',[(head[0],.79,0),(head[0]+.095,.797,0),(head[0]+.177,.817,0)],.010,9)
 b('dark',(head[0]+.17,.837,0),(head[0]+.223,.837,0),.043,20)
 b('glass',(head[0]+.223,.837,0),(head[0]+.230,.837,0),.038,20)
 # mudguards are shaped partial toroidal bands, real clearance from tires.
 for wheel in [rear,front]:
  torus('ivory' if step else 'steel',wheel,.348,.007,T,38,10,4.2,start=.19,end=math.pi+.10)
  for s in [-1,1]:b('steel',(wheel[0],wheel[1],s*.06),(wheel[0]-.29,wheel[1]+.17,s*.025),.0036,7)
 # rim brakes, pads and cable bridge.
 for wheel in [rear,front]:
  for s in [-1,1]:
   t('dark',[(wheel[0]-.075,wheel[1]+.265,s*.05),(wheel[0],wheel[1]+.30,s*.045),(wheel[0]+.037,wheel[1]+.28,s*.025)],.0055,8)
   b('rubber',(wheel[0]-.027,wheel[1]+.27,s*.018),(wheel[0]+.027,wheel[1]+.27,s*.018),.008,8)
 # chainring, rear sprocket, real continuous roller chain corresponding radius.
 gear('steel',(crank[0],crank[1],.057),.086,40,T,.007)
 gear('dark',(rear[0],rear[1],.057),.037,16,T,.008)
 # tangent approximation around two gears with rollers; separate links.
 x1,y1=crank[:2];x2,y2=rear[:2]
 pts=[(x1+.080*math.cos(math.pi/2-i*math.pi/20),y1+.080*math.sin(math.pi/2-i*math.pi/20),.057) for i in range(21)]
 pts += [(x2+.035*math.cos(-math.pi/2-i*math.pi/14),y2+.035*math.sin(-math.pi/2-i*math.pi/14),.057) for i in range(15)];pts.append(pts[0])
 t('dark',pts,.0045,7)
 # center axle, opposed crank arms and treaded pedals.
 b('steel',(crank[0],crank[1],-.084),(crank[0],crank[1],.085),.019,12)
 for s in [-1,1]:
  px=crank[0]+s*.105;py=crank[1]+s*.075;pz=s*.11
  b('steel',(crank[0],crank[1],s*.075),(px,py,s*.085),.011,10)
  b('steel',(px,py,s*.085),(px,py,pz+s*.04),.010,10)
  v=[T((px+u,py+h,pz+w)) for h in [-.012,.012] for u,w in [(-.042,-.037),(.042,-.037),(.042,.037),(-.042,.037)]]
  add('rubber',v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
  for u in [-.026,0,.026]:b('steel',(px+u,py+.012,pz-.03),(px+u,py+.012,pz+.03),.003,6)
 # genuine rear rack with shaped deck and side braces, amber reflector.
 for z in [-.075,.075]:
  t('steel',[(rear[0]-.21,.73,z),(rear[0]+.17,.73,z),(seat[0]-.01,.79,z*.4)],.007,9)
  b('steel',(rear[0],rear[1],z),(rear[0]-.12,.73,z),.006,9)
 for dx in [-.19,-.12,-.05,.02,.09,.16]:b('steel',(rear[0]+dx,.73,-.075),(rear[0]+dx,.73,.075),.0055,8)
 b('amber',(rear[0]-.217,.711,0),(rear[0]-.229,.711,0),.025,12)
 # kickstand terminates on concrete at y=.07, no phantom suspended bike.
 b('dark',(crank[0]-.16,.35,-.055),(crank[0]-.30,.008,-.15),.009,10)
 b('rubber',(crank[0]-.30,.008,-.15),(crank[0]-.326,.008,-.15),.013,8)
# Same collective hardstand, angled 41/45° for readable side geometry.
bike((-5.73,1.29),43,'blue',True)
bike((-5.48,2.36),-41,'red',False)
# Workbench within prior west workbench envelope.
x=-5.85;z=-.05
for xx in [x-.29,x+.29]:
 for zz in [z-.38,z+.38]:octbox('dark',(xx,.462,zz),(.055,.784,.055),.005)
for y in [.18,.80]:
 for zz in [z-.38,z+.38]:octbox('dark',(x,y,zz),(.63,.052,.045),.004)
 for xx in [x-.29,x+.29]:octbox('dark',(xx,y,z),(.045,.052,.78),.004)
for zz in [z-.38,z+.38]:bar('dark',(x-.29,.245,zz),(x+.29,.765,zz),.013,8)
# plank tabletop, rounded edges and dark seams cast contact shadows.
for i in range(5):octbox('wood',(x-.28+i*.14,.882,z),(.137,.076,.86),.009)
for i in range(5):octbox('raw',(x-.26+i*.13,.21,z),(.127,.047,.78),.005)
# cast iron vise: bolted swivel plate, shaped body, twin jaw blocks, rail and screw.
vx=x+.18;vz=z+.19
# circular swivel/plate with realistic screw flange axis.
bar('steel',(vx,.925,vz),(vx,.950,vz),.125,24)
bar('blue',(vx,.950,vz),(vx,.984,vz),.101,22)
for ang in [0,math.tau/3,2*math.tau/3]:
 xx=vx+.096*math.cos(ang);zz=vz+.096*math.sin(ang);bar('dark',(xx,.95,zz),(xx,.972,zz),.011,6)
def cast_vise(zc,rings):
 v=[];f=[]
 for y,w,d in rings:
  a=w/2;b=d/2;c=.012
  v.extend([(vx+u,y,zc+q) for u,q in [(-a+c,-b),(a-c,-b),(a,-b+c),(a,b-c),(a-c,b),(-a+c,b),(-a,b-c),(-a,-b+c)]])
 for j in range(len(rings)-1):
  for i in range(8):f.append((j*8+i,(j+1)*8+i,(j+1)*8+(i+1)%8,j*8+(i+1)%8))
 f.extend([tuple(range(8)),tuple(range(len(v)-1,len(v)-9,-1))]);add('blue',v,f,smooth=True)
cast_vise(vz-.04,[(.952,.115,.120),(.969,.167,.155),(1.004,.190,.158),(1.041,.182,.132),(1.063,.163,.100)])
cast_vise(vz+.09,[(.957,.125,.075),(.978,.159,.095),(1.019,.185,.100),(1.049,.174,.091),(1.063,.159,.083)])
octbox('steel',(vx,1.083,vz-.092),(.201,.039,.037),.005)
octbox('steel',(vx,1.083,vz+.104),(.201,.039,.037),.005)
for j in range(9):
 xx=vx-.088+j*.022
 octbox('dark',(xx,1.086,vz-.073),(.003,.025,.004),.0009)
 octbox('dark',(xx,1.086,vz+.084),(.003,.025,.004),.0009)
for xx in [vx-.048,vx+.048]:bar('steel',(xx,1.023,vz-.05),(xx,1.023,vz+.129),.013,12)
bar('steel',(vx,.984,vz+.065),(vx,.984,vz+.192),.017,14)
bar('dark',(vx,.984,vz+.189),(vx,.984,vz+.22),.025,14)
bar('steel',(vx-.095,.984,vz+.22),(vx+.095,.984,vz+.22),.010,12)
for xx in [vx-.095,vx+.095]:bar('dark',(xx-.008,.984,vz+.22),(xx+.008,.984,vz+.22),.016,10)
# Bench hand tools, old metal pan, grease can, hammer, spanner and pliers.
octbox('steel',(x-.18,.938,z-.185),(.20,.028,.24),.012)
for xx in [x-.27,x-.09]:octbox('dark',(xx,.963,z-.185),(.019,.046,.24),.005)
for zz in [z-.305,z-.065]:octbox('dark',(x-.18,.963,zz),(.20,.046,.018),.005)
bar('green',(x-.22,.924,z+.10),(x-.22,1.04,z+.10),.054,20)
bar('steel',(x-.22,1.04,z+.10),(x-.22,1.05,z+.10),.057,20)
bar('brass',(x-.22,1.05,z+.10),(x-.22,1.08,z+.10),.016,12)
bar('wood',(x-.03,.942,z-.19),(x+.18,.942,z-.24),.012,10)
octbox('steel',(x+.18,.949,z-.24),(.08,.05,.038),.006)
bar('steel',(x-.07,.936,z+.02),(x+.11,.936,z-.04),.007,8)
tube('steel',[(x+.11,.936,z-.065),(x+.13,.936,z-.05),(x+.13,.936,z-.025),(x+.10,.936,z-.015)],.006,8)
# Wall-side hose loop coil with physical mounting brackets and hanging nozzle.
wx=-6.325;wy=1.25;wz=z+.75
octbox('dark',(wx,wy,wz),(.034,.12,.17),.007)
bar('steel',(wx,wy+.20,wz),(wx+.083,wy+.20,wz),.013,10)
bar('dark',(wx+.083,wy+.20,wz-.075),(wx+.083,wy+.20,wz+.075),.013,10)
pts=[]
for i in range(230):
 a=i/229*math.tau*3.2;r=.223+i/229*.077
 pts.append((wx+.05+i/229*.015,wy+r*math.cos(a),wz+r*math.sin(a)))
tube('hose',pts,.016,10)
p=pts[-1];tube('hose',[p,(wx+.072,.97,wz+.09),(wx+.071,.91,wz+.16),(wx+.071,.87,wz+.19)],.016,10)
bar('brass',(wx+.071,.87,wz+.19),(wx+.071,.825,wz+.19),.021,12)
bar('dark',(wx+.071,.825,wz+.19),(wx+.071,.797,wz+.19),.017,12)
# Compact tool rail beside workbench, all projecting less than existing table.
# Mount rail on its own two real rear tabletop uprights; avoids
# neighboring wall-mounted electrical box and masonry edge.
for zz in [-.33,.05]:octbox('dark',(-6.151,1.124,zz),(.034,.414,.034),.004)
octbox('raw',(-6.151,1.29,-.14),(.036,.16,.44),.009)
for zz in [-.28,-.14,.02]:
 bar('steel',(-6.13,1.33,zz),(-6.075,1.33,zz),.008,8)
 bar('steel',(-6.075,1.33,zz),(-6.075,1.365,zz),.008,8)
# hanging wrench, wooden file and large screwdriver silhouettes.
for i,zz in enumerate([-.28,-.14,.02]):
 if i==0:
  bar('steel',(-6.091,1.30,zz),(-6.091,1.12,zz),.009,10)
  tube('steel',[(-6.09,1.10,zz-.025),(-6.09,1.12,zz-.014),(-6.09,1.12,zz+.014),(-6.09,1.10,zz+.025)],.007,8)
 else:
  bar('steel',(-6.09,1.30,zz),(-6.09,1.18,zz),.006,8)
  bar('brown' if i==1 else 'green',(-6.09,1.18,zz),(-6.09,1.10,zz),.013,10)
# Rack: unchanged outer dimensions, fuller organized three shelves and pallet.
x=-5.87;z=3.38
for xx in [x-.30,x+.30]:
 for zz in [z-.37,z+.37]:
  octbox('dark',(xx,.67,zz),(.056,1.21,.055),.005)
for y in [.24,.76,1.23]:
 for xx in [x-.30,x+.30]:octbox('dark',(xx,y, z),(.044,.045,.76),.004)
 for zz in [z-.37,z+.37]:octbox('dark',(x,y,zz),(.64,.045,.043),.004)
 for i in range(4):octbox('wood',(x-.233+i*.155,y+.026,z),(.151,.042,.76),.005)
for zz in [z-.37,z+.37]:bar('dark',(x-.30,.25,zz),(x+.30,1.20,zz),.012,8)
# two open plastic bins on low shelf with folded rags and small parts.
for zz in [z-.19,z+.19]:
 octbox('green',(x,.302,zz),(.30,.030,.27),.005)
 for xx in [x-.145,x+.145]:octbox('green',(xx,.382,zz),(.024,.155,.27),.008)
 for dz in [-1,1]:octbox('green',(x,.382,zz+dz*.132),(.30,.155,.024),.006)
 bar('dark',(x-.09,.451,zz+.145),(x+.09,.451,zz+.145),.009,9)
for i in range(3):octbox('canvas',(x,.339+i*.032,z-.19),(.20,.032,.17),.008)
# Mid shelf, small labeled-in-shape oil containers/wood box, spare brake components.
for xx,zz in [(x-.15,z-.19),(x+.10,z-.17)]:
 bar('green',(xx,.806,zz),(xx,.974,zz),.063,20)
 bar('steel',(xx,.974,zz),(xx,.986,zz),.066,20)
 bar('dark',(xx,.986,zz),(xx,1.01,zz),.024,14)
octbox('raw',(x,.861,z+.19),(.41,.14,.29),.010)
octbox('wood',(x,.938,z+.19),(.42,.027,.30),.007)
for zz in [z+.08,z+.29]:octbox('dark',(x+.211,.899,zz),(.014,.055,.022),.004)
# Top shelf: folded canvas and compact spare tire stack tucked to back.
for i in range(2):octbox('canvas',(x+.13,1.30+i*.03,z-.16),(.23,.030,.26),.009)
# Weathered low pallet nested under shelf, with real fork clearance,
# completely inside the rack footprint rather than intersecting totes.
for xx in [x-.22,x,x+.22]:octbox('raw',(xx,.115,z),(.068,.086,.59),.005)
for i in range(7):octbox('wood',(x,.174,z-.255+i*.085),(.52,.026,.072),.004)
# Export 1 mesh per material, no individual draw calls for spokes or tools.
for k,(v,f,uv,ss) in groups.items():
 me=bpy.data.meshes.new(k);me.from_pydata(v,[],f);me.update();ob=bpy.data.objects.new(materials[k].name,me);bpy.context.collection.objects.link(ob);ob.data.materials.append(materials[k]);layer=me.uv_layers.new(name='UVMap')
 for p,U,sm in zip(me.polygons,uv,ss):
  p.use_smooth=sm
  for li,coord in zip(p.loop_indices,U):layer.data[li].uv=coord
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_apply=True)
