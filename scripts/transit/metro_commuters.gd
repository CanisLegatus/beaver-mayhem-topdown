extends RefCounted
## Stations and car exchange the *same* visible 3D actors at the thresholds.
## Local lanes are short, pre-authored walks. No navmesh searches, global agents
## or crowds running once a station is outside the simulated passenger space.
const MAX_PEOPLE:=12
const TRACK_Z:=29.32
const FLOOR_Y:=-6.4
const MARKS:=[-5.,0.,5.]
var people:Array[Dictionary]=[]
var serial:=0
var stops:=0
var platform:Node3D
var opened:=false
var boarded:=0
var alighted:=0
var walking_in:=0
var high_water:=0
var shade:QuadMesh
var footprints:StandardMaterial3D

func install(s,station:Node3D)->void:
 platform=station
 shade=QuadMesh.new();shade.size=Vector2(1.05,.65)
 var spread:=GradientTexture2D.new()
 spread.fill=GradientTexture2D.FILL_RADIAL
 spread.fill_from=Vector2(.5,.5);spread.fill_to=Vector2(1.,.5)
 spread.width=32;spread.height=32
 spread.gradient=Gradient.new()
 spread.gradient.colors=PackedColorArray([Color(0,0,0,.62),Color(0,0,0,0)])
 footprints=StandardMaterial3D.new();footprints.albedo_texture=spread
 footprints.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 footprints.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 shade.material=footprints
 _load_car(s)
 reset_platform(s,true)

func _load_car(s)->void:
 # An incoming train has one through-passenger. Rotate the occupied gate;
 # seeding the same seat on every train starves the centre queue forever.
 for i in MARKS.size():
  _spawn(s,i,"ride",_seat(i),s.train)

func _seat(i:int)->Vector2:
 return Vector2(MARKS[i]+.38,30.80)

func _spawn(s,i:int,state:String,p:Vector2,parent:Node3D)->void:
 if people.size()>=MAX_PEOPLE:return
 serial+=1
 var node:=Node3D.new()
 node.name="Passenger_"+str(serial)
 parent.add_child(node)
 var art:Sprite3D=s._beaver(Vector3(0,.71,0),serial,node)
 art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var shadow:=MeshInstance3D.new();shadow.mesh=shade
 shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 shadow.rotation.x=-PI*.5;shadow.position.y=.018;node.add_child(shadow)
 var person:={"id":serial,"gate":i,"node":node,"sprite":art,"state":state,"p":p,"route":PackedVector2Array(),
  "cursor":0,"delay":0.,"speed":1.46+float(serial%5)*.084,"stride":float(serial),
  "hops":2 if i==(stops+1)%MARKS.size() else 1,"on_train":state=="ride","crossings":0,"start":s.current_stop.id}
 people.append(person)
 high_water=maxi(high_water,people.size())
 _pose(s,person,0.)

func _path(person:Dictionary,state:String,route:PackedVector2Array,delay:=0.)->void:
 person.state=state;person.route=route;person.cursor=0;person.delay=delay

func _enter(s,i:int,first:bool)->void:
 var lobby:=Vector2(2.45,-4.88-.93*i)
 var start:=Vector2(.74,16.3) if first and i==0 else lobby
 if people.size()>=MAX_PEOPLE:return
 _spawn(s,i,"enter",start,platform)
 var list:=PackedVector2Array()
 if start==lobby:
  list.append_array(PackedVector2Array([Vector2(2.45,2.38),Vector2(.74,4.),Vector2(.74,16.35)]))
 var x:float=MARKS[i]
 list.append_array(PackedVector2Array([Vector2(.74,19.65),Vector2(x+.94,22.4),Vector2(x+.94,24.93)]))
 _path(people.back(),"enter",list,0. if first and i==0 else 1.15*float(i))

func reset_platform(s,first:=false)->void:
 # Called only while out of sight, deep in the tunnel. Keep all riders.
 for person in people.duplicate():
  if not person.on_train:
   person.node.queue_free()
   people.erase(person)
 for i in MARKS.size():_enter(s,i,first)

func _arrivals(s)->void:
 opened=true;stops+=1
 var free:=[true,true,true]
 for person in people:
  if person.state!="ride":continue
  var i:int=person.gate
  person.hops-=1
  if person.hops>0:free[i]=false;continue
  var x:float=MARKS[i]-.33
  _path(person,"out",PackedVector2Array([Vector2(x,28.32),Vector2(x,25.69),Vector2(x-.69,24.)]),float(i)*.27)
 for person in people:
  var i:int=person.gate
  if not free[i] or person.state!="wait":continue
  var x:float=MARKS[i]+.33
  _path(person,"in",PackedVector2Array([Vector2(x,25.65),Vector2(x,28.32),_seat(i)]),2.85+.24*i)
  free[i]=false

func _arrived(s,person:Dictionary)->void:
 match person.state:
  "enter":
   person.state="wait";walking_in+=1
  "in":
   person.state="ride"
   person.hops=2 if person.gate==0 else 1
   boarded+=1
  "out":
   alighted+=1
   _path(person,"exit",PackedVector2Array([Vector2(-.83,20.1),Vector2(-.83,16.2),Vector2(-.83,4.0),Vector2(-2.39,2.2),Vector2(-2.39,-.85),Vector2(1.15,-3.96),Vector2(1.15,-7.33)]))
  "exit":
   person.state="done"

func doorway_busy()->bool:
 for person in people:
  if person.state in ["in","out"]:return true
 return false

func _pose(s,person:Dictionary,dt:float)->void:
 var p:Vector2=person.p
 var walk:bool=person.state in ["enter","exit","in","out"] and person.delay<=0.
 if walk:person.stride+=dt*9.5
 var lift:float=absf(sin(person.stride))*.075 if walk else .008*sin(s.phase*1.72+float(person.id))
 var bob:=.96 if person.state=="ride" else .70
 var local:Vector3=Vector3(p.x,0.,p.y-TRACK_Z) if person.on_train else Vector3(p.x,s._floor(p),p.y)
 # Close to an oncoming player give way slightly to preserve the sight line.
 if not s.moving and p.distance_squared_to(s.pose)<.85*.85 and (p.y<26. or p.y>27.55):
  local.x+=(.85-p.distance_to(s.pose))*(1. if p.x>=s.pose.x else -1.)*.48
 person.node.position=local
 person.sprite.position.y=bob+lift
 person.sprite.position.x=sin(person.stride)*.035 if walk else 0.

func step(s,dt:float)->void:
 if not s.train_open:opened=false
 elif not opened and s.door_slide>=.91:_arrivals(s)
 if not s.train.visible and not s.moving:
  # Previous service is out of the platform sightline. Retire only that
  # train's riders and seed the arriving car before its headlamps appear.
  if stops>0 and s.leaving<=0. and not s.reached_train and s.wait_left>8. and s.train.get_meta("last_population",0)!=stops:
   s.train.set_meta("last_population",stops)
   for person in people.duplicate():
    if person.on_train:
     person.node.queue_free()
     people.erase(person)
   _load_car(s)
   for i in MARKS.size():
    var waiting:=false
    for person in people:
     if person.gate==i and person.state in ["enter","wait"]:waiting=true
    if not waiting:_enter(s,i,false)
 for person in people:
  if person.state=="done":continue
  if person.delay>0.:
   person.delay-=dt
  elif person.cursor<person.route.size():
   var goal:Vector2=person.route[person.cursor]
   var previous:Vector2=person.p
   var speed:float=person.speed
   if previous.y>4. and previous.y<16.:speed+=1.15
   var point:=previous.move_toward(goal,speed*minf(dt,.1))
   var crossing:bool=person.state in ["in","out"] and point.y>26.18 and point.y<27.5
   if crossing and (not s.train_open or s.door_slide<.78):continue
   if not is_zero_approx(point.x-previous.x):person.sprite.flip_h=point.x<previous.x
   if (person.state=="in" and not person.on_train and point.y>=27.12) or (person.state=="out" and person.on_train and point.y<27.12):
    person.on_train=not person.on_train
    person.node.reparent(s.train if person.on_train else platform,false)
    person.crossings+=1
   person.p=point
   if point==goal:
    person.cursor+=1
    if person.cursor>=person.route.size():_arrived(s,person)
  _pose(s,person,dt)
 for i in range(people.size()-1,-1,-1):
  if people[i].state!="done":continue
  people[i].node.queue_free()
  people.remove_at(i)
