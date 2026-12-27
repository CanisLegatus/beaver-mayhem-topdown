extends Node3D
## North-12: locally authored longitudinal hull loft, twisted bow, open aft
## deck, genuinely walkable wheelhouse. Hull + topside detail is batched.
const FINISH=preload("res://scripts/jobs/maritime/trawler_finish.gdshader")
const HULL:=Color("#21554e")
const BOOT:=Color("#a04333")
const IVORY:=Color("#b9b496")
const ROOF:=Color("#385e66")
const STEEL:=Color("#697c7c")
const DARK:=Color("#2b3333")
const GLASS:=Color(.25,.43,.48,.29)
const SCREEN:=Color("#25414a")
const DECK:=Color("#75664e")
const AMBER:=Color("#dd9142")
# z, breadth, sheer, depth, chine taper. Bow points along local -Z.
const LINES:=[[ -6.5,.085,1.52,1.25,.04],[-6.0,.48,1.35,1.32,.16],[-5.3,1.22,1.21,1.43,.44],[-4.5,1.78,1.06,1.55,.65],[-3.4,2.13,.97,1.58,.74],[-2.2,2.25,.90,1.57,.79],[-.7,2.26,.85,1.48,.81],[1.0,2.24,.81,1.35,.86],[2.65,2.11,.81,1.17,.82],[4.05,1.90,.81,.94,.75],[4.98,1.67,.88,.69,.65]]
var batches:Dictionary={}
var drum:Node3D
var hook:Node3D
var rope:Node3D
var lift_pot:Node3D
var rack_pots:Array[Node3D]=[]
var catch_models:Dictionary={}
var instruments:Dictionary={}
var hull_mesh:MeshInstance3D
var triangles:=0

func build()->void:
 var sections:Array=[]
 for row in LINES:
  var ring:PackedVector3Array=[]
  for i in range(-8,9):
   var a:=float(i)*PI/16.
   var y:float=lerpf(-row[3],row[2],pow(absf(sin(a)),1.28))
   var b:float=lerpf(row[4],1.,smoothstep(.0,.68,(y+row[3])/(row[2]+row[3])))
   ring.append(Vector3(float(row[1])*sin(a)*b,y,row[0]+(1.-absf(sin(a)))*(.24 if row[0]<-5.0 else 0.)))
  sections.append(ring)
 for z in range(sections.size()-1):
  var a:PackedVector3Array=sections[z];var b:PackedVector3Array=sections[z+1]
  for j in 16:
   var y:float=(a[j].y+a[j+1].y)*.5
   var paint:=BOOT if y<-.10 else HULL if y<.76 else IVORY
   quad(a[j],a[j+1],b[j+1],b[j],paint,true)
  var left:Vector3=a[0];var right:Vector3=a[16];var left_b:Vector3=b[0];var right_b:Vector3=b[16]
  for j in 16:
   var p:=float(j)/16.;var q:=float(j+1)/16.-.0014
   quad(left.lerp(right,p),left_b.lerp(right_b,p),left_b.lerp(right_b,q),left.lerp(right,q),DECK)
  tube(left,left_b,.034,DARK,8)
  tube(right,right_b,.034,DARK,8)
 for j in 16:
  var row:PackedVector3Array=sections[-1]
  tri(row[j+1],row[j],Vector3(0,.88,4.98),HULL)
 # Continuous wheelhouse floor overlay/anti-slip grating. Split rear jamb
 # leaves a real 0.94m entrance, no invisible model covering its gap.
 panel(Vector3(0,.926,-2.16),Vector3(3.21,.095,3.54),DARK,.038)
 panel(Vector3(0,3.05,-2.16),Vector3(3.48,.14,3.65),ROOF,.08)
 panel(Vector3(0,2.865,-3.86),Vector3(3.25,.17,.115),IVORY,.043)
 panel(Vector3(0,1.245,-3.85),Vector3(3.25,.68,.13),IVORY,.05)
 window_bank(Vector3(0.,2.19,-3.89),true,3,.97)
 tube(Vector3(-1.60,1.70,-3.83),Vector3(1.60,1.70,-3.83),.022,STEEL,10)
 tube(Vector3(-1.60,2.67,-3.83),Vector3(1.60,2.67,-3.83),.023,ROOF,10)
 for s in [-1.,1.]:
  var x:float=s*1.6
  panel(Vector3(x,1.40,-2.17),Vector3(.105,.95,3.50),IVORY,.038)
  panel(Vector3(x,2.55,-2.17),Vector3(.105,.18,3.50),IVORY,.04)
  window_bank(Vector3(x,2.16,-2.17),false,3,.89)
  # Four structural sheets around the two open window rebates.
  panel(Vector3(s*1.04,1.435,-.43),Vector3(1.13,.87,.13),IVORY,.055)
  panel(Vector3(s*1.04,2.702,-.43),Vector3(1.13,.48,.13),IVORY,.049)
  for off in [-.443,.443]:
   panel(Vector3(s*1.04+off,2.171,-.43),Vector3(.25,.64,.13),IVORY,.035)
  pane(Vector3(s*1.04,2.175,-.36),true,.634,.637)
  panel(Vector3(s*1.11,2.83,-.34),Vector3(.51,.12,.028),AMBER,.016)
  tube(Vector3(s*.47,1.04,-.35),Vector3(s*.47,2.92,-.35),.034,ROOF,10)
  tube(Vector3(s*1.61,1.04,-.35),Vector3(s*1.61,2.92,-.35),.039,STEEL,10)
  tube(Vector3(s*.48,1.17,-.34),Vector3(s*1.61,1.17,-.34),.028,ROOF,10)
  tube(Vector3(s*.56,2.19,-.322),Vector3(s*.76,2.36,-.322),.011,STEEL,7)
  tube(Vector3(s*.57,2.15,-.310),Vector3(s*.77,2.15,-.310),.008,STEEL,7)
  for yy in [1.31,2.72]:
   for xx in [.65,1.46]:
    tube(Vector3(s*xx,yy,-.350),Vector3(s*xx,yy,-.316),.018,STEEL,7)
  tube(Vector3(s*.47,1.68,-.31),Vector3(s*.47,2.04,-.31),.019,STEEL,8)
  for z in [-5.0,-4.05,.1,1.35,2.5,3.55,4.5]:
   var b:=rail_x(z)
   tube(Vector3(s*b,.91,z),Vector3(s*b,1.52,z),.023,STEEL,8)
  for j in 9:
   var z:=-4.65+j*1.01
   tube(Vector3(s*rail_x(z),1.52,z),Vector3(s*rail_x(z+1.01),1.52,z+1.01),.025,STEEL,8)
   tube(Vector3(s*rail_x(z),1.19,z),Vector3(s*rail_x(z+1.01),1.19,z+1.01),.017,STEEL,6)
  for i in range(16):
   var z:=-4.71+i*.57
   var rivet_x:float=s*(rail_x(z)+.055)
   tube(Vector3(rivet_x,.69,z),Vector3(rivet_x+s*.026,.69,z),.018,IVORY,7)
  for i in 4:
   var z:=.65+float(i)*1.13
   torus(Vector3(s*(rail_x(z)+.085),.49,z),.28,.070,Vector3.RIGHT,DARK,15,7)
  panel(Vector3(s*1.75,1.01,2.90),Vector3(.29,.12,.47),STEEL,.045)
  tube(Vector3(s*1.75,1.01,2.72),Vector3(s*1.75,1.01,3.06),.07,DARK,10)
  # Aft navigation/working lamps and exposed radar gantry braces.
  tube(Vector3(s*1.43,.89,.38),Vector3(s*1.63,3.25,.56),.042,STEEL,10)
  tube(Vector3(s*1.63,3.25,.56),Vector3(s*1.42,3.55,1.32),.040,STEEL,10)
  tube(Vector3(s*1.42,3.55,1.32),Vector3(s*1.36,.91,1.46),.038,STEEL,10)
  panel(Vector3(s*1.26,3.18,.74),Vector3(.22,.15,.13),AMBER,.035)
 tube(Vector3(-1.63,3.25,.56),Vector3(1.63,3.25,.56),.047,STEEL,10)
 tube(Vector3(-1.42,3.55,1.32),Vector3(1.42,3.55,1.32),.048,STEEL,10)
 tube(Vector3(0,3.12,-2.18),Vector3(0,4.58,-2.18),.046,STEEL,10)
 tube(Vector3(-.75,4.27,-2.18),Vector3(.75,4.27,-2.18),.043,IVORY,12)
 tube(Vector3(.35,3.11,-2.56),Vector3(.44,5.08,-2.49),.012,STEEL,7)
 tube(Vector3(-.65,3.11,-1.7),Vector3(-.72,4.13,-1.7),.09,ROOF,12)
 # Consoles fitted within the glazing and physical assembly details.
 var divider:=Color("#828b83")
 var rubber:=Color("#313a36")
 panel(Vector3(0,1.48,-3.47),Vector3(2.94,.26,.54),ROOF,.094)
 panel(Vector3(0,1.635,-3.47),Vector3(2.94,.055,.59),divider,.097)
 panel(Vector3(0,1.670,-3.45),Vector3(2.85,.022,.49),rubber,.065)
 tube(Vector3(-1.31,1.64,-3.185),Vector3(1.34,1.64,-3.185),.020,STEEL,11)
 for pos in [-1.25,-.70,-.31,.31,.89,1.25]:
  tube(Vector3(pos,1.675,-3.36),Vector3(pos,1.687,-3.36),.015,STEEL,7)
 for i in 12:
  var hx:=-1.24+i*.063
  var tint:=Color("#d87d46") if i in [3,8] else Color("#abbca8")
  panel(Vector3(hx,1.697,-3.305),Vector3(.048,.019,.036),tint,.008)
 for i in 6:
  var xx:=-1.25+(i%3)*.10
  var yy:=1.517-floorf(float(i)/3.)*.075
  tube(Vector3(xx,yy,-3.18),Vector3(xx,yy,-3.147),.031,DARK,14)
  tube(Vector3(xx,yy,-3.146),Vector3(xx,yy,-3.135),.021,divider,12)
 # Twin throttle handle + hand-rest, emergency stop atop the side console.
 panel(Vector3(1.14,1.59,-2.94),Vector3(.48,.27,.68),ROOF,.06)
 panel(Vector3(1.13,1.739,-2.95),Vector3(.43,.025,.59),divider,.034)
 for shift in [-.076,.064]:
  tube(Vector3(1.12+shift,1.76,-2.91),Vector3(1.12+shift,1.955,-3.02),.018,STEEL,11)
  tube(Vector3(1.12+shift-.033,1.955,-3.02),Vector3(1.12+shift+.033,1.955,-3.02),.030,DARK,11)
 tube(Vector3(1.15,1.76,-2.75),Vector3(1.15,1.797,-2.75),.057,AMBER,19)
 tube(Vector3(1.15,1.798,-2.75),Vector3(1.15,1.837,-2.75),.042,BOOT,19)
 # Chart bench, radio bracket and ventilation/louver ribs.
 panel(Vector3(-1.22,1.24,-1.62),Vector3(.53,.095,.99),ROOF,.060)
 panel(Vector3(-1.18,1.30,-1.62),Vector3(.51,.035,.94),DECK,.037)
 panel(Vector3(-1.31,1.51,-3.06),Vector3(.33,.22,.11),DARK,.041)
 for i in 8:
  tube(Vector3(-1.45+i*.034,1.468,-2.998),Vector3(-1.45+i*.034,1.558,-2.998),.004,STEEL,5)

 panel(Vector3(.95,1.71,-3.30),Vector3(.70,.14,.35),DARK,.035)
 torus(Vector3(.22,1.72,-3.19),.20,.017,Vector3.BACK,STEEL,26,8)
 for i in 6:
  var ang:=TAU*i/6.
  tube(Vector3(.22,1.72,-3.19),Vector3(.22+.185*cos(ang),1.72+.185*sin(ang),-3.19),.009,DARK,6)
 for i in 6:
  var k:=float(i)*.138
  tube(Vector3(.67+k,1.785,-3.28),Vector3(.67+k,1.81,-3.28),.018,AMBER if i%2==0 else IVORY,9)
 for i in 3:
  var x:=-1.05+float(i)*.55
  panel(Vector3(x,1.91,-3.56),Vector3(.48,.35,.095),DARK,.032)
  panel(Vector3(x,1.91,-3.520),Vector3(.420,.287,.010),SCREEN,.016)
  tube(Vector3(x-.235,1.735,-3.491),Vector3(x+.235,1.735,-3.491),.008,STEEL,8)
  for z in range(3):
   panel(Vector3(x-.115+z*.10,1.754,-3.482),Vector3(.058,.024,.024),AMBER if z==2 else Color("#97a696"),.006)
  instruments[["radar","sonar","gps"][i]]=Vector3(x,1.91,-3.49)
 panel(Vector3(1.07,1.10,-1.99),Vector3(.68,.24,.76),ROOF,.072)
 panel(Vector3(1.07,1.63,-1.68),Vector3(.68,.81,.14),ROOF,.071)
 tube(Vector3(1.07,.95,-2.02),Vector3(1.07,1.07,-2.02),.09,STEEL,12)
 # Deck fittings and chain locker on foredeck, independent rope coils
 # and cleats on working deck. Author actual rope thickness, no decals.
 rope_coil(Vector3(-1.55,.91,.69),.23,7)
 rope_coil(Vector3(.11,.895,4.32),.25,8)
 rope_coil(Vector3(.50,1.035,-4.58),.20,6)
 for p:Vector3 in [Vector3(-.67,1.067,-4.73),Vector3(.89,1.008,-4.38),Vector3(-1.47,.90,3.8),Vector3(1.64,.89,2.08)]:
  cleat(p)
 for j in 10:
  var z:=1.50+j*.33
  for x in [-.92,-.53,.01,.46,.88]:
   tube(Vector3(x,.854,z),Vector3(x,.870,z),.009,DARK,6)
 panel(Vector3(-.8,.93,.58),Vector3(.46,.19,.433),IVORY,.055)
 panel(Vector3(-.8,1.039,.58),Vector3(.47,.034,.45),ROOF,.04)
 tube(Vector3(-.9,1.06,.51),Vector3(-.70,1.06,.51),.010,STEEL,8)
 for s in [-1.,1.]:
  panel(Vector3(s*1.54,.99,4.39),Vector3(.3,.15,.25),ROOF,.035)
  for i in 3:tube(Vector3(s*1.53-.11,1.073,4.30+.06*i),Vector3(s*1.53+.11,1.073,4.30+.06*i),.008,STEEL,6)
 # Workbench and sorting tubs, coil winch and wire pot rack.
 panel(Vector3(-1.38,1.24,2.55),Vector3(.74,.13,1.33),STEEL,.055)
 for k in [-1.,1.]:
  tube(Vector3(-1.50,.88,2.55+k*.48),Vector3(-1.50,1.23,2.55+k*.48),.035,STEEL,8)
  basin(Vector3(-1.37,1.32,2.55+k*.33),.28,.24,.26,ROOF)
 panel(Vector3(.66,1.01,1.58),Vector3(1.01,.26,.54),AMBER,.055)
 tube(Vector3(.19,1.22,1.59),Vector3(1.13,1.22,1.59),.095,DARK,12)
 tube(Vector3(.20,1.24,1.59),Vector3(.20,1.38,1.59),.091,STEEL,12)
 tube(Vector3(1.06,1.24,1.59),Vector3(1.06,1.38,1.59),.091,STEEL,12)
 _finish(self)
 var reg:=Label3D.new();reg.text="СЕВЕР–12";reg.font_size=42;reg.pixel_size=.0041
 reg.position=Vector3(-1.04,1.69,-.349);reg.modulate=Color("#243d3c")
 reg.outline_size=0;add_child(reg)
 drum=Node3D.new();drum.position=Vector3(.65,1.40,1.59);add_child(drum)
 tube(Vector3(-.25,0,0),Vector3(.25,0,0),.166,STEEL,18)
 for j in range(19):
  torus(Vector3(-.23+j*.025,0,0),.168,.010,Vector3.RIGHT,DARK,16,5)
 for s in [-1.,1.]:tube(Vector3(s*.25,0,0),Vector3(s*.28,0,0),.218,AMBER,19)
 _finish(drum)
 hook=Node3D.new();hook.position=Vector3(.85,2.79,1.32);add_child(hook)
 tube(Vector3.ZERO,Vector3(0,-.17,0),.018,STEEL,8)
 torus(Vector3(0,-.215,0),.083,.020,Vector3.RIGHT,AMBER,13,6)
 _finish(hook)
 rope=Node3D.new();rope.position=Vector3(.85,3.50,1.32);add_child(rope)
 tube(Vector3.ZERO,Vector3.DOWN,.009,Color("#4e4c40"),8);_finish(rope)
 lift_pot=Node3D.new();add_child(lift_pot);pot(Vector3.ZERO);_finish(lift_pot);lift_pot.hide();rope.hide();hook.hide()
 for pos:Vector3 in [Vector3(1.31,.91,3.07),Vector3(1.11,.91,3.93),Vector3(1.31,1.35,3.07),Vector3(1.11,1.35,3.93)]:
  var holder:=MeshInstance3D.new();holder.mesh=lift_pot.get_child(0).mesh
  holder.position=pos;add_child(holder);rack_pots.append(holder)
 for species:StringName in [&"crab",&"cod",&"haddock"]:
  var tray:=Node3D.new();tray.position=Vector3(-1.37,1.37,2.22 if species==&"crab" else 2.88)
  add_child(tray)
  if species==&"crab":
   _crab(Vector3(.02,0,-.08));_crab(Vector3(-.052,.049,.10))
  else:
   _fish(Vector3(.075,0,-.065),species==&"cod")
   _fish(Vector3(-.065,.047,.085),species==&"cod")
  _finish(tray);tray.hide();catch_models[species]=tray

func rope_coil(mid:Vector3,r:float,count:int)->void:
 var a:=mid+Vector3.RIGHT*r
 var ochre:=Color("#ab915d")
 for i in range(1,count*38):
  var angle:=float(i)*TAU/38.
  var radius:=r-.007*i/38.
  var b:=mid+Vector3(cos(angle)*radius,.0013*i/38.,sin(angle)*radius)
  tube(a,b,.006,ochre.lightened(float(i%4)*.03),5,false)
  a=b
 tube(a,a+Vector3(.14,.02,-.16),.006,ochre,8)
 tube(a+Vector3(.14,.02,-.16),a+Vector3(.22,.015,-.17),.006,ochre,8)

func cleat(p:Vector3)->void:
 panel(p,Vector3(.16,.045,.30),STEEL,.045)
 tube(p,p+Vector3.UP*.125,.033,STEEL,12)
 tube(p+Vector3(0,.12,-.14),p+Vector3(0,.12,.14),.036,STEEL,12)
 tube(p+Vector3(0,.12,-.14),p+Vector3(0,.161,-.20),.026,STEEL,10)
 tube(p+Vector3(0,.12,.14),p+Vector3(0,.161,.20),.026,STEEL,10)

func _crab(p:Vector3)->void:
 var color:=Color("#a34d38")
 panel(p+Vector3(0,.028,0),Vector3(.106,.055,.077),color,.021)
 panel(p+Vector3(0,.057,-.004),Vector3(.090,.017,.056),color.lightened(.14),.018)
 for s in [-1.,1.]:
  for j in 4:
   var z:=-.025+j*.016
   var a:=p+Vector3(s*.040,.025,z);var b:=p+Vector3(s*.075,.047,z+.017);var c:=p+Vector3(s*.097,.005,z+.033)
   tube(a,b,.006,color,6);tube(b,c,.004,color.darkened(.14),6)
  tube(p+Vector3(s*.040,.020,-.022),p+Vector3(s*.073,.034,-.064),.010,color,7)
  panel(p+Vector3(s*.079,.031,-.084),Vector3(.036,.024,.030),color.lightened(.12),.009)
  tube(p+Vector3(s*.072,.032,-.089),p+Vector3(s*.064,.032,-.108),.005,color,6)
  tube(p+Vector3(s*.086,.032,-.089),p+Vector3(s*.094,.032,-.108),.005,color,6)
  tube(p+Vector3(s*.028,.045,-.032),p+Vector3(s*.029,.055,-.049),.005,DARK,6)

func _fish(p:Vector3,cod:bool)->void:
 var color:=Color("#a6aaa0") if cod else Color("#76858e")
 var last:=PackedVector3Array()
 for row:Vector3 in [Vector3(-.125,.006,.007),Vector3(-.097,.029,.028),Vector3(-.034,.046,.039),Vector3(.044,.033,.031),Vector3(.100,.012,.014),Vector3(.115,.006,.008)]:
  var ring:=PackedVector3Array()
  for i in 12:
   var a:=TAU*i/12.
   ring.append(p+Vector3(row.y*cos(a),.040+row.z*sin(a),row.x))
  if not last.is_empty():
   for i in 12:
    var j:=(i+1)%12
    quad(last[i],last[j],ring[j],ring[i],color.lightened(.11) if i>=6 else color.darkened(.13),true)
  last=ring
 tri(p+Vector3(0,.040,.095),p+Vector3(0,.075,.153),p+Vector3(0,.032,.144),color.darkened(.24))
 tri(p+Vector3(0,.038,.095),p+Vector3(0,.006,.153),p+Vector3(0,.033,.137),color.darkened(.24))
 tri(p+Vector3(0,.070,-.058),p+Vector3(0,.110,-.024),p+Vector3(0,.067,.028),color.darkened(.26))
 for s in [-1.,1.]:
  tube(p+Vector3(s*.025,.058,-.098),p+Vector3(s*.031,.058,-.100),.005,DARK,8)

func rail_x(z:float)->float:
 for i in range(LINES.size()-1):
  if z<=float(LINES[i+1][0]):
   return lerpf(LINES[i][1],LINES[i+1][1],clampf(inverse_lerp(LINES[i][0],LINES[i+1][0],z),0.,1.))-.09
 return 1.55

func _st(c:Color)->SurfaceTool:
 var key:="glass" if c==GLASS else "deck" if c==DECK else "metal" if c==STEEL else "screen" if c==SCREEN else "paint"
 if not batches.has(key):
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  if c==GLASS:
   var glass:=StandardMaterial3D.new();glass.albedo_color=c
   glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
   glass.cull_mode=BaseMaterial3D.CULL_DISABLED
   glass.roughness=.22
   st.set_material(glass)
  else:
   var mat:=ShaderMaterial.new();mat.shader=FINISH
   mat.set_shader_parameter("gloss",.62 if c==SCREEN else .31)
   mat.set_shader_parameter("metal",.55 if c==STEEL else .11)
   mat.set_shader_parameter("weathering",.13 if c==SCREEN else .86)
   mat.set_shader_parameter("deck_plank",c==DECK)
   st.set_material(mat)
  batches[key]=st
 return batches[key]

func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,smooth:=false)->void:
 var st:=_st(tint);st.set_smooth_group(0 if smooth else -1);st.set_color(tint);st.add_vertex(a);st.add_vertex(b);st.add_vertex(c);triangles+=1

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,smooth:=false)->void:
 tri(a,b,c,tint,smooth);tri(a,c,d,tint,smooth)

func panel(a:Vector3,s:Vector3,c:Color,bevel:float)->void:
 # Octagonal sheet profile, solid top/bottom with bevelled corners.
 var r:=minf(bevel,minf(s.x,s.z)*.37)
 var x:=s.x*.5;var z:=s.z*.5;var y:=s.y*.5
 var lower:PackedVector3Array=[];var upper:PackedVector3Array=[]
 for p:Vector2 in [Vector2(-x+r,-z),Vector2(x-r,-z),Vector2(x,-z+r),Vector2(x,z-r),Vector2(x-r,z),Vector2(-x+r,z),Vector2(-x,z-r),Vector2(-x,-z+r)]:
  lower.append(a+Vector3(p.x,-y,p.y));upper.append(a+Vector3(p.x,y,p.y))
 for i in 8:
  var j:=(i+1)%8
  quad(lower[i],upper[i],upper[j],lower[j],c)
  tri(a+Vector3.UP*y,upper[i],upper[j],c)
  tri(a-Vector3.UP*y,lower[j],lower[i],c.darkened(.07))

func window_bank(center:Vector3,front:bool,count:int,height:float)->void:
 for i in count:
  var k:=(i-1)*1.085
  var offset:=Vector3(k,0,0) if front else Vector3(0,0,k)
  pane(center+offset,front,1.012,height)
  for s in [-1.,1.]:
   var jamb:=Vector3(s*.512,0,0) if front else Vector3(0,0,s*.512)
   tube(center+offset+jamb-Vector3.UP*height*.51,center+offset+jamb+Vector3.UP*height*.51,.016,IVORY,7)

func pane(mid:Vector3,front:bool,w:float,h:float)->void:
 var x:=(Vector3.RIGHT if front else Vector3.BACK)*w*.5
 var y:=Vector3.UP*h*.5
 quad(mid-x-y,mid-x+y,mid+x+y,mid+x-y,GLASS)

func tube(a:Vector3,b:Vector3,r:float,c:Color,n:int,cap:=true)->void:
 var axis:=(b-a).normalized()
 var x:=axis.cross(Vector3.UP if absf(axis.y)<.91 else Vector3.RIGHT).normalized()
 var z:=axis.cross(x)
 for i in n:
  var t:=TAU*i/n;var u:=TAU*(i+1)/n
  var p:=(x*cos(t)+z*sin(t))*r;var q:=(x*cos(u)+z*sin(u))*r
  quad(a+p,b+p,b+q,a+q,c)
  if cap:tri(a,a+p,a+q,c);tri(b,b+q,b+p,c)

func torus(a:Vector3,r:float,wall:float,axis:Vector3,c:Color,n:int,m:int)->void:
 var x:=axis.cross(Vector3.UP if absf(axis.y)<.91 else Vector3.RIGHT).normalized()
 var y:=axis.cross(x)
 for i in n:
  var t:=TAU*i/n;var u:=TAU*(i+1)/n
  var p:=x*cos(t)+y*sin(t);var q:=x*cos(u)+y*sin(u)
  for j in m:
   var v:=TAU*j/m;var w:=TAU*(j+1)/m
   quad(a+p*(r+wall*cos(v))+axis*wall*sin(v),a+q*(r+wall*cos(v))+axis*wall*sin(v),a+q*(r+wall*cos(w))+axis*wall*sin(w),a+p*(r+wall*cos(w))+axis*wall*sin(w),c)

func basin(p:Vector3,x:float,z:float,h:float,tint:Color)->void:
 panel(p,Vector3(x*1.72,.035,z*1.72),tint.darkened(.23),.034)
 for s in [-1.,1.]:
  quad(p+Vector3(s*x*.86,0,-z*.86),p+Vector3(s*x,h,-z),p+Vector3(s*x,h,z),p+Vector3(s*x*.86,0,z*.86),tint)
  quad(p+Vector3(-x*.86,0,s*z*.86),p+Vector3(-x,h,s*z),p+Vector3(x,h,s*z),p+Vector3(x*.86,0,s*z*.86),tint.lightened(.08))
  tube(p+Vector3(s*x,h,-z),p+Vector3(s*x,h,z),.012,STEEL,7)
  tube(p+Vector3(-x,h,s*z),p+Vector3(x,h,s*z),.012,STEEL,7)
  for i in [1,2,3]:
   var z_rib:float=-z+float(i)*z*.5
   tube(p+Vector3(s*x*.86,.025,z_rib*.86),p+Vector3(s*x,h-.030,z_rib),.007,tint.darkened(.22),6)
 for i in range(-2,3):
  var y:=i*.045
  tube(p+Vector3(-.12,.025,y),p+Vector3(.12,.025,y),.006,STEEL,6)

func pot(p:Vector3)->void:
 for i in 5:
  var angle:=PI*i/4.
  var x:=cos(angle)*.43;var y:=sin(angle)*.44
  tube(p+Vector3(x,y,-.37),p+Vector3(x,y,.37),.012,STEEL,6)
 for j in 9:
  var z:=-.37+j*.0925
  for i in 8:
   var a:=PI*i/8.;var b:=PI*(i+1)/8.
   tube(p+Vector3(cos(a)*.43,sin(a)*.44,z),p+Vector3(cos(b)*.43,sin(b)*.44,z),.008,STEEL,5)
 var weave:=Color("#4c6258")
 for j in 13:
  var offset:=-.37+j*.060
  for i in 9:
   var ang:=PI*i/9.
   var end:=ang+.33
   var q:=p+Vector3(cos(ang)*.432,sin(ang)*.445,offset)
   var rr:=p+Vector3(cos(end)*.432,sin(end)*.445,minf(.371,offset+.066))
   var rr2:=p+Vector3(cos(end)*.432,sin(end)*.445,maxf(-.371,offset-.066))
   tube(q,rr,.0026,weave,4,false);tube(q,rr2,.0027,weave,4,false)
 tube(p+Vector3(-.43,0,-.37),p+Vector3(.43,0,-.37),.02,AMBER,6)
 tube(p+Vector3(-.43,0,.37),p+Vector3(.43,0,.37),.02,AMBER,6)

func _finish(owner_node:Node3D)->void:
 var mesh:=ArrayMesh.new()
 for st:SurfaceTool in batches.values():
  st.generate_normals();st.index();st.commit(mesh)
 var node:=MeshInstance3D.new();node.mesh=mesh;owner_node.add_child(node)
 if owner_node==self:hull_mesh=node
 batches.clear()
