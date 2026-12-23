extends RefCounted
## Coach interior. Static hardware uses shared finishes and a small set of
## instanced profiles. All state belongs to this one car, never a global pool.
const GLASS=preload("res://scripts/transit/metro_glass.gdshader")
const PANELS=[-5.,0.,5.]
const POSTS=[-6.9,-2.5,2.5,6.9]
const DECK:=29.32
const CHROME:="c5d0cf"
const BRASS:="ddaa62"
const WALL:="bdd2cc"
const RUBBER:="172a33"
var fixtures:={}
var panes:=[]
var glazing:=ShaderMaterial.new()
var signal_mat:=StandardMaterial3D.new()
var signal_mode:=-1
var sections:=0
var seat_transforms:Array[Transform3D]=[]
var fittings:=0
var glass_count:=0
var passage_count:=0

# Body clearance rather than a point: a player can stand beside a window,
# walk the whole aisle, or step directly in and out at any door. Near the
# threshold we must always leave at least the width that _at_door promises.
func clear(p:Vector2)->bool:
 var z:=p.y-DECK
 if absf(p.x)>7.51 or z>1.91:return false
 if absf(p.x)>7.16 and z>1.345:return false
 if z>1.145:
  for x in PANELS:
   if absf(p.x-x)<1.342:return false
 if z< -1.03:
  for x in POSTS:
   if absf(p.x-x)<(1.1 if absf(x)>6. else 1.46):return false
  if z< -1.59:
   for x in PANELS:
    if absf(p.x-x)<=.65:return true
   return false
 return true

func _part(p:Vector3,d:Vector3,c:String,finish:=0,angle:=Vector3.ZERO)->void:
 if not fixtures.has(finish):fixtures[finish]=[]
 fixtures[finish].append([Transform3D(Basis.from_euler(angle).scaled_local(d),p),Color(c)])

func _tube(a:Vector3,b:Vector3,r:float,c:String)->void:
 var axis:=a.direction_to(b)
 var tangent:=axis.cross(Vector3.BACK if absf(axis.z)<.83 else Vector3.UP).normalized()
 var basis:=Basis(tangent,axis,tangent.cross(axis)).scaled_local(Vector3(r,a.distance_to(b),r))
 if not fixtures.has(4):fixtures[4]=[]
 fixtures[4].append([Transform3D(basis,(a+b)*.5),Color(c)])

func _pane(p:Vector3,w:float,h:float,offset:=0.)->void:
 panes.append([Transform3D(Basis.from_scale(Vector3(w,h,1)),p),Color(offset,w,h,p.y)])

func _publish(parent:Node3D,mesh:Mesh,mat:Material,items:Array,custom:=false)->void:
 var mm:=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.use_colors=not custom;mm.use_custom_data=custom
 mm.mesh=mesh
 mm.instance_count=items.size()
 for i in items.size():
  mm.set_instance_transform(i,items[i][0])
  if custom:mm.set_instance_custom_data(i,items[i][1])
  else:mm.set_instance_color(i,items[i][1])
 var group:=MultiMeshInstance3D.new()
 group.multimesh=mm;group.material_override=mat
 group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 if custom:group.extra_cull_margin=1.
 parent.add_child(group)
 sections+=1;fittings+=items.size()

func _terminal(sign_x:float)->void:
 # Sealed end, inset black gasket, reveal, service leaf and a smoked porthole.
 # The service cab behind the bulkhead is deliberately not a passenger exit.
 var x:=7.897*sign_x
 _part(Vector3(x,1.26,0),Vector3(.038,2.46,4.36),WALL)
 _part(Vector3(x-.036*sign_x,1.12,0),Vector3(.066,2.32,1.58),RUBBER)
 _part(Vector3(x-.068*sign_x,1.1,0),Vector3(.043,2.23,1.39),"527681",2)
 _part(Vector3(x-.094*sign_x,1.51,0),Vector3(.047,.89,1.15),RUBBER)
 _part(Vector3(x-.128*sign_x,1.51,0),Vector3(.031,.77,1.04),"284754",1)
 _part(Vector3(x-.149*sign_x,1.76,0),Vector3(.014,.028,1.04),"829593",1)
 _part(Vector3(x-.119*sign_x,.219,0),Vector3(.035,.36,1.31),CHROME,1)
 for sign_z in [-1.,1.]:
  var edge:float=1.922*sign_z
  _part(Vector3(x-.222*sign_x,1.21,edge),Vector3(.09,2.42,.70),"537379",2,Vector3(0,sign_x*sign_z*.78,0))
  for j in 4:
   _part(Vector3(x-.043*sign_x,1.2,sign_z*(.810+.058*j)),Vector3(.064,2.37,.029),"829995",1)
  _part(Vector3(x-.052*sign_x,.462,sign_z*1.418),Vector3(.065,.64,.65),RUBBER)
  for j in 7:
   _part(Vector3(x-.097*sign_x,.21+.08*j,sign_z*1.417),Vector3(.043,.029,.53),CHROME,1)
  _tube(Vector3(x-.166*sign_x,.73,sign_z*1.24),Vector3(x-.166*sign_x,1.89,sign_z*1.24),.03,BRASS)
  for y in [.73,1.89]:
   _tube(Vector3(x-.166*sign_x,y,sign_z*1.24),Vector3(x,y,sign_z*1.24),.03,CHROME)
 _part(Vector3(x-.10*sign_x,2.334,0),Vector3(.093,.044,1.15),"f7deb2",3)

func _bench(x:float,side:float,count:int)->void:
 var width:=count*.67
 var z:=side*1.725
 for j in count:
  seat_transforms.append(Transform3D(Basis(Vector3.UP,PI if side>0. else 0.),Vector3(x+(float(j)-.5*(count-1))*.67,0.,z)))
 for edge in [-1.,1.]:
  var end:float=x+edge*(width*.5+.062)
  _tube(Vector3(end,.116,z),Vector3(end,1.923,z),.03,CHROME)
  _tube(Vector3(end,1.923,z),Vector3(end,2.13,side*1.39),.03,CHROME)
  _tube(Vector3(end,2.13,side*1.39),Vector3(end,2.41,side*1.39),.03,CHROME)
  _tube(Vector3(end,.638,z),Vector3(end,1.463,z),.035,BRASS)
  _part(Vector3(end,.524,z),Vector3(.068,.27,.54),"698486",2)

func _ceiling(side:float)->void:
 # Rolled coves and acoustical panel joints run continuously down the car.
 _part(Vector3(0,2.381,side*1.824),Vector3(15.68,.083,.696),"86a49e",2,Vector3(side*.461,0,0))
 _part(Vector3(0,2.456,side*1.482),Vector3(15.78,.054,.072),"b8dadd",3)
 _part(Vector3(0,2.435,side*.73),Vector3(15.79,.063,.125),WALL,2)
 _tube(Vector3(-7.52,2.060,side*1.32),Vector3(7.52,2.060,side*1.32),.025,CHROME)
 for i in range(-7,8):
  var center:=float(i)+.176
  # Rubber safety loops hang above the seat/wall line, never in the aisle.
  for edge in [-1.,1.]:
   _tube(Vector3(center,2.056,side*1.32),Vector3(center+.088*edge,1.879,side*1.32),.013,BRASS)
  _tube(Vector3(center-.094,1.879,side*1.32),Vector3(center+.094,1.879,side*1.32),.019,"af652f")
  _part(Vector3(float(i),2.511,side*.34),Vector3(.018,.04,.647),"40535b",1)

func _side_window(x:float,w:float,z:float,bottom:float,top:float)->void:
 var inward:=-signf(z)
 _pane(Vector3(x,(bottom+top)*.5,z),w,top-bottom)
 for y in [bottom,top]:
  _part(Vector3(x,y,z+.046*inward),Vector3(w,.044,.067),RUBBER)
  _part(Vector3(x,y+.039*signf(y-1.42),z+.099*inward),Vector3(w,.019,.073),CHROME,1)
 for side in [-1.,1.]:
  _part(Vector3(x+side*(w*.5-.028),(bottom+top)*.5,z+.054*inward),Vector3(.052,top-bottom,.085),RUBBER)

func _door_pair(x:float)->void:
 _bench(x,1.,3)
 # The signal is visible from both platform and aisle in the lintel.
 for edge in [-1.,1.]:
  _part(Vector3(x+edge*.953,1.09,-2.098),Vector3(.143,2.17,.117),RUBBER)
  _tube(Vector3(x+edge*.970,.18,-1.993),Vector3(x+edge*.970,2.232,-1.993),.024,BRASS)
  _part(Vector3(x+edge*.969,.52,-1.988),Vector3(.076,.124,.069),CHROME,1)
  _part(Vector3(x+edge*.969,.52,-1.942),Vector3(.048,.019,.017),RUBBER)
  _pane(Vector3(x+edge*.437,1.452,-2.22),.619,.898,.79*edge)
 for y in [-2.386,-2.084]:
  _part(Vector3(x,2.053,y),Vector3(1.736,.083,.049),RUBBER)
  _part(Vector3(x,2.056,y-.026 if y< -2.22 else y+.026),Vector3(1.61,.043,.019),"ffffff",5)
 for j in 9:
  _part(Vector3(x-.703+j*.176,.012,-1.70),Vector3(.112,.007,.123),"e4b770",2,Vector3(0,.37,0))
 for j in 6:
  _part(Vector3(x,.008,-2.21+j*.033),Vector3(1.74,.01,.018),CHROME,1)
 passage_count+=1

func _leaf(a,door:Node3D,k:float)->void:
 # Replace the two placeholder solid surfaces with four jambs surrounding
 # a real aperture. Retain the moving node, local slide and input unchanged.
 for child in door.get_children():
  if child is MeshInstance3D and child.mesh is BoxMesh:child.free()
 for band in [[.505,1.01],[2.06,.32]]:
  a._piece(door,Vector3(k*.437,band[0],0),Vector3(.865,band[1],.108),WALL,2)
 for x in [.070,.804]:
  a._piece(door,Vector3(x*k,1.455,0),Vector3(.13,.905,.108),WALL,2)
 for y in [1.01,1.902]:
  a._piece(door,Vector3(.437*k,y,0),Vector3(.659,.041,.134),RUBBER)
 for x in [.13,.744]:
  a._piece(door,Vector3(x*k,1.451,0),Vector3(.035,.897,.134),RUBBER)
 a._piece(door,Vector3(.027*k,1.108,0),Vector3(.038,2.21,.134),RUBBER)
 a._piece(door,Vector3(.431*k,.193,0),Vector3(.774,.325,.125),CHROME,1)
 for z in [-.065,.065]:
  a._piece(door,Vector3(.438*k,.776,z),Vector3(.84,.083,.020),"b17942",2)
 a._batch(door)

func _floor()->void:
 _part(Vector3(0,.001,0),Vector3(15.96,.008,4.30),"344950")
 for side in [-1.,1.]:
  _part(Vector3(0,.006,side*.961),Vector3(15.95,.002,.023),"7b908e")
  _part(Vector3(0,.006,side*.907),Vector3(15.95,.002,.056),"20383f")
 for j in range(-7,8):
  _part(Vector3(j,.006,0),Vector3(.014,.002,4.26),"273c43")
 # Short irregular shoe marks in the vestibules, never animated per-frame.
 var random:=RandomNumberGenerator.new()
 random.seed=341
 for j in 93:
  var x:float=PANELS[j%3]+random.randf_range(-.71,.71)
  var angle:=random.randf_range(-.5,.5)
  var z:=random.randf_range(-1.655,.89)
  _part(Vector3(x,.008,z),Vector3(random.randf_range(.017,.041),.002,random.randf_range(.038,.186)),"3b5055" if j%3 else "2c4148",0,Vector3(0,angle,0))

func install(a)->void:
 var train:Node3D=a.s.train
 # Lower the old placeholder bench slab to a seated scale, and clear the
 # two end panels' overlap with the outer doors on the original shell.
 for n in train.get_children():
  if not n is MeshInstance3D or not n.mesh is BoxMesh:continue
  if is_equal_approx(n.position.y,.54) and is_equal_approx(n.position.z,1.72):n.free();continue
  if is_equal_approx(absf(n.position.x),6.90) and is_equal_approx(n.position.z,-2.23) and n.mesh.size.x>2.20:
   n.mesh.size.x=2.155
 _floor()
 for sign_value in [-1.,1.]:
  _terminal(sign_value);_ceiling(sign_value)
 for mark in PANELS:_door_pair(mark)
 for x in POSTS:
  _bench(x,-1.,2 if absf(x)>6. else 4)
  _side_window(x,2.164 if absf(x)>6. else 3.08,-2.173,1.031,1.739)
 for x in range(-6,7,2):_side_window(x,1.922,2.222,1.015,1.804)
 for x in [-7.47,7.47]:_side_window(x,.919,2.222,1.015,1.804)
 for i in a.s.doors.size():_leaf(a,a.s.doors[i],-1. if i%2==0 else 1.)
 # All seven benches share one ArrayMesh and one set of surface draws, not seven distinct submissions.
 var template:=load("res://assets/interior_craft/city_seat.scn").instantiate() as Node3D
 var mi:=template.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mi.mesh;mm.instance_count=seat_transforms.size()
 for i in seat_transforms.size():mm.set_instance_transform(i,seat_transforms[i])
 var seats:=MultiMeshInstance3D.new();seats.name="UpholsteredCabinSeats";seats.multimesh=mm;seats.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;train.add_child(seats);template.free()
 var tubing:=CylinderMesh.new()
 tubing.top_radius=1.;tubing.bottom_radius=1.;tubing.height=1.;tubing.radial_segments=8;tubing.rings=0
 signal_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 for id in fixtures:
  var mat:Material=signal_mat if id==5 else a.styles[1 if id==4 else id]
  _publish(train,tubing if id==4 else BoxMesh.new(),mat,fixtures[id])
 fixtures.clear()
 glazing.shader=GLASS;glass_count=panes.size()
 _publish(train,QuadMesh.new(),glazing,panes,true)
 panes.clear()
 step(a.s,0.,0.)

func step(s,dark:float,pulse:float)->void:
 var state:=3 if s.closing or (s.train_open and s.dwell_left<2.6) else 2 if s.train_open and s.door_slide>=.78 else 1 if s.train_open else 0
 if signal_mode!=state:
  signal_mode=state
  signal_mat.albedo_color=Color(["8f3827","ffb637","57f4af","ff472b"][state])
 glazing.set_shader_parameter("slide",s.door_slide)
 glazing.set_shader_parameter("nocturne",dark)
 glazing.set_shader_parameter("streak",dark*pulse)
