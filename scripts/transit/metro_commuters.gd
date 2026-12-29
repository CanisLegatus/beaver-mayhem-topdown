extends RefCounted
## Stations and car exchange the *same* visible 3D actors at the thresholds.
## Local lanes are short, pre-authored walks. No navmesh searches, global agents
## or crowds running once a station is outside the simulated passenger space.
const Track=preload("res://scripts/transit/metro_double_track.gd")
const Octants=preload("res://scripts/visual/octant_art.gd")
const Direction=preload("res://scripts/interiors/station_actor_view.gd")
const Profile=preload("res://scripts/strategy/civilian_crowd_profile.gd")
const MAX_PEOPLE:=12
const AMBIENT_PER_SIDE:=16
const CABIN_PER_SIDE:=4
const TRACK_Z:=29.32
const FLOOR_Y:=-6.4
const MARKS:=[-5.,0.,5.]
var people:Array[Dictionary]=[]
var serial:=0
var stops:=0
var platform:Node3D
var opened:=[false,false]
var renewed:=[-2147483648,-2147483648]
var door_activity:=[0,0]
var last_run:=["",""]
var boarded:=0
var alighted:=0
var walking_in:=0
var high_water:=0
var shade:QuadMesh
var footprints:StandardMaterial3D
const Flow=preload("res://scripts/transit/metro_platform_flow.gd")
var flow:=Flow.new()
var texture_cache:Dictionary={}
const RUSH_PER_SIDE:=48

static func rush_target(time:float)->int:
 return roundi(RUSH_PER_SIDE*smoothstep(.43,1.,Profile.intensity(time)))

static func legacy_slot(i:int)->Vector2:
 var col:=i>>1
 return Vector2((-1. if i%2==0 else 1.)*(2.95+float(col>>2)*7.75+float(col%4)*.85),20.+float(col%4)*.88)

static func waiting_slots()->PackedVector2Array:
 var slots:=PackedVector2Array()
 var occupied:=PackedVector2Array()
 for i in AMBIENT_PER_SIDE:occupied.append(legacy_slot(i))
 # A permuted grid without random regeneration. No people in the middle
 # stair mouth, ticket line, back-wall benches, transfer ramp, or doors.
 for i in 96:
  var cell:=posmod(i*43,96)
  var row:=cell/24
  var k:=cell%24
  var x:float=(-1. if k%2==0 else 1.)*(2.64+(k>>1)*.92+.19*(row%2))
  var z:float=19.92+row*.68+float(k%3)*.035
  var point:=Vector2(x,z)
  var clear:=true
  for taken:Vector2 in occupied:
   if point.distance_squared_to(taken)<.64*.64:clear=false;break
  if clear:slots.append(point);occupied.append(point)
  if slots.size()==RUSH_PER_SIDE:break
 return slots

static func platform_count(time:float)->int:
 return 1+roundi(Profile.intensity(time)*float(AMBIENT_PER_SIDE-1))

static func cabin_count(time:float)->int:
 return roundi(Profile.intensity(time)*float(CABIN_PER_SIDE))

func _owner(s)->String:
 return str(s.services_plan.owners.get(s.current_stop.id,s.current_stop.get("faction","neutral")))

func _skin(sprite:Sprite3D,origin:String,index:int)->void:
 var key:=Profile.art(origin,index)
 sprite.set_meta("octant_look",key)
 if Octants.animated(key):
  sprite.texture=Octants.texture(key,0,0);sprite.pixel_size=1.40/Octants.CONTENT;sprite.modulate=Color.WHITE;return
 if not texture_cache.has(key):texture_cache[key]=load("res://assets/"+key+".png")
 if texture_cache[key]==null:return
 sprite.texture=texture_cache[key]
 sprite.pixel_size=1.40/maxf(1.,sprite.texture.get_height())
 sprite.modulate=Color.WHITE

func install(s,station:Node3D)->void:
 platform=station
 var base:=PackedVector2Array()
 for i in AMBIENT_PER_SIDE:base.append(legacy_slot(i))
 flow.setup(s,platform,waiting_slots(),base)
 flow.seed_station(s,_owner(s),true)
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
 _load_car(s,s.train,s.track_side)
 if not s.rail_clocks[1-s.track_side].current.is_empty():
  _load_car(s,s.gallery.other,1-s.track_side)
 for side in 2:
  renewed[side]=s.rail_clocks[side].ordinal
  last_run[side]=str(s.rail_clocks[side].current.get("run_id",""))
 reset_platform(s,true)

func _load_car(s,car:Node3D,side:int)->void:
 flow.seed_car(s,side,str(s.rail_clocks[side].current.get("operator_id",_owner(s))))
 # An incoming train has one through-passenger. Rotate the occupied gate;
 # seeding the same seat on every train starves the centre queue forever.
 for i in MARKS.size():
  _spawn(s,i,"ride",_seat(i),car,side)

func _seat(i:int)->Vector2:
 return Vector2(MARKS[i]+.38,30.80)

func _spawn(s,i:int,state:String,p:Vector2,parent:Node3D,side:=0)->void:
 if people.size()>=MAX_PEOPLE:return
 serial+=1
 var node:=Node3D.new()
 node.name="Passenger_"+str(serial)
 parent.add_child(node)
 var art:Sprite3D=s._beaver(Vector3(0,.71,0),serial,node)
 art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var origin:=Profile.origin(_owner(s),serial-1,str(s.current_stop.id))
 _skin(art,origin,serial)
 var shadow:=MeshInstance3D.new();shadow.mesh=shade
 shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 shadow.rotation.x=-PI*.5;shadow.position.y=.018;node.add_child(shadow)
 var person:={"origin":origin,"id":serial,"gate":i,"node":node,"sprite":art,"state":state,"p":p,"route":PackedVector2Array(),
  "side":side,"carrier":parent if state=="ride" else null,"walks_world":state=="enter" and side==1,"cursor":0,"delay":0.,"speed":1.46+float(serial%5)*.084,"stride":float(serial),
  "hops":2 if i==(stops+1)%MARKS.size() else 1,"on_train":state=="ride","crossings":0,"start":s.current_stop.id}
 # A physical commuter keeps this look throughout its route and reparenting.
 var key:String=art.get_meta("octant_look","")
 person.look_key=key;person.stride_m=Octants.stride_for(key,1.40);person.pose_count=Octants.moving_frames(key)
 flow.set_goal(s,person)
 people.append(person)
 high_water=maxi(high_water,people.size())
 _pose(s,person,0.)

func _path(person:Dictionary,state:String,route:PackedVector2Array,delay:=0.)->void:
 person.state=state;person.route=route;person.cursor=0;person.delay=delay

func _bridge_route()->PackedVector2Array:
 return PackedVector2Array([Vector2(6.71,Track.LANDING),Vector2(Track.BRIDGE_X,Track.LANDING),
  Vector2(Track.BRIDGE_X,Track.MIRROR-Track.LANDING),Vector2(6.7,Track.MIRROR-Track.LANDING)])

func _enter(s,i:int,first:bool,side:int)->void:
 if not flow.can_depart(side):return
 # Both platforms share the same street entrance; use distinct lanes
 # through its open turnstile and stairs, not identical spawn points.
 var stair_x:=.74 if side==0 else -.24
 var lobby:=Flow.CITY+Vector2(.16*i,.12*side)
 var start:=Vector2(stair_x,16.3) if first and i==0 else lobby
 if people.size()>=MAX_PEOPLE:return
 var id_before:=serial
 _spawn(s,i,"enter",start,platform,side)
 if serial==id_before:return
 var list:=PackedVector2Array()
 if start==lobby:
  list.append_array(PackedVector2Array([Vector2(stair_x,-9.6),Vector2(stair_x,-6.8),Vector2(stair_x,1.65),Vector2(stair_x,4.),Vector2(stair_x,16.35)]))
 var x:float=MARKS[i]
 var gate:=Vector2(x+.94,24.93)
 if side==1:
  list.append(Vector2(stair_x,20.1))
  list.append_array(_bridge_route())
  list.append(Track.surface(Vector2(x+.94,23.1),1))
  list.append(Track.surface(gate,1))
 else:
  list.append_array(PackedVector2Array([Vector2(.74,19.65),Vector2(x+.94,22.4),gate]))
 _path(people.back(),"enter",list,0. if first and i==0 else 1.15*float(i))

func reset_platform(s,first:=false)->void:
 # Called only while out of sight, deep in the tunnel. Keep all riders.
 for person in people.duplicate():
  if not person.on_train or (not first and person.carrier!=s.train):
   person.node.queue_free()
   people.erase(person)
 opened=[false,false]
 if not first:flow.seed_station(s,str(s.services_plan.owners.get(s.next_stop.id,s.next_stop.get("faction",_owner(s)))),false)
 for side in 2:
  for i in MARKS.size():
   if not first or not s.rail_clocks[side].current.is_empty():_enter(s,i,first,side)

func change_hall(s,sign_x:int)->void:
 for person in people:person.node.queue_free()
 people.clear()
 opened=[false,false];door_activity=[0,0]
 flow.handoff(s,sign_x,_owner(s))
 for side in 2:
  var clock=s.rail_clocks[side]
  renewed[side]=clock.ordinal;last_run[side]=str(clock.current.get("run_id",""))
  if not clock.current.is_empty():_load_car(s,s.train if side==s.track_side else s.gallery.other,side)
 reset_platform(s,true)

func _arrivals(s,side:int,car:Node3D,only_exit:bool)->void:
 flow.open_train(s,side,only_exit)
 opened[side]=true;stops+=1
 var free:=[true,true,true]
 for person in people:
  if person.state!="ride" or person.carrier!=car:continue
  person.side=side
  var i:int=person.gate
  person.hops-=1
  if person.hops>0 and not only_exit:free[i]=false;continue
  var x:float=MARKS[i]-.33
  _path(person,"out",PackedVector2Array([Vector2(x,28.32),Vector2(x,25.69),Vector2(x-.69,24.)]),float(i)*.27)
 if only_exit:return
 for person in people:
  var i:int=person.gate
  if not free[i] or person.state!="wait" or person.side!=side:continue
  if person.line!="" and person.line!=str(s.rail_clocks[side].current.get("line","")):continue
  var x:float=MARKS[i]+.33
  _path(person,"in",PackedVector2Array([Vector2(x,25.65),Vector2(x,28.32),_seat(i)]),2.85+.24*i)
  person.carrier=car
  free[i]=false

func panic(s,person:Dictionary,to:Vector2)->void:
 person["panic_resume"]={"state":person.state,"route":person.route,"cursor":person.cursor,"delay":person.delay,"point":person.p}
 person["panic_hit"]=.28
 _path(person,"panic",PackedVector2Array([to if person.walks_world else Track.canonical(to,person.side)]))
 _pose(s,person,0.)

func _arrived(s,person:Dictionary)->void:
 match person.state:
  "panic":
   var old:Dictionary=person.panic_resume
   if old.state=="wait":_path(person,"wait",PackedVector2Array())
   else:
    var resumed:=PackedVector2Array([old.point])
    resumed.append_array(PackedVector2Array(old.route).slice(int(old.cursor)))
    _path(person,old.state,resumed,float(old.delay))
   person.erase("panic_resume")
  "enter":
   if person.walks_world:
    person.p=Track.canonical(person.p,person.side)
    person.walks_world=false
   person.state="wait";walking_in+=1
  "in":
   person.state="ride"
   person.hops=2 if person.gate==0 else 1
   boarded+=1
  "out":
   alighted+=1
   var path:=PackedVector2Array()
   if person.side==1:
    person.p=Track.surface(person.p,1);person.walks_world=true
    var bridge:=_bridge_route();bridge.reverse();path.append_array(bridge)
   path.append_array(PackedVector2Array([Vector2(-.83,20.1),Vector2(-.83,16.2),Vector2(-.83,4.0),Vector2(-.83,1.4),Vector2(-.42,-6.8),Vector2(-.42,-9.6),Flow.CITY]))
   _path(person,"exit",path)
  "exit":
   person.state="done"

func passenger_at_gate()->bool:
 if flow.gate_occupied:return true
 for r in people:
  if r.state in ["enter","exit"] and absf(r.p.x)<1.1 and absf(r.p.y-2.33)<1.:return true
 return false

func doorway_busy(side:=-1)->bool:
 return door_activity[0]+door_activity[1]+flow.doorway[0]+flow.doorway[1]>0 if side<0 else door_activity[side]+flow.doorway[side]>0

func switch_service(s,old_side:int)->void:
 flow.switch_focus(s)
 # The bridge perspective swaps which shell gets near-detail. The people,
 # actual gate, door state, and cadence must not change with that LOD.
 for person in people:
  if person.carrier==null or person.state not in ["ride","in","out"]:continue
  var car:Node3D=s.gallery.other if person.side==old_side else s.train
  if person.on_train:person.node.reparent(car,false)
  person.carrier=car

func arriving_track(s,old_side:int,new_side:int)->void:
 # One physical consist rounds the return curve. Store the travellers'
 # local seat coordinates with that consist, not the former platform index.
 for p in people:
  if p.on_train and p.carrier==s.train:p.side=new_side
 flow.arriving_track(s,old_side,new_side)

func _pose(s,person:Dictionary,dt:float)->void:
 var p:Vector2=person.p
 var walk:bool=person.state in ["enter","exit","in","out","panic"] and person.delay<=0.
 var node:Node3D=person.node
 var sprite:Sprite3D=person.sprite
 var lift:float=0.
 var bob:=.96 if person.state=="ride" else .70
 var place:Vector2=p if person.walks_world else Track.surface(p,person.side)
 var local:Vector3=Vector3(p.x,0.,p.y-TRACK_Z) if person.on_train else Vector3(place.x,s._floor(place),place.y)
 if not person.on_train and not s.moving and place.distance_squared_to(s.pose)<.85*.85 and p.y<26.:
  local.x+=(.85-place.distance_to(s.pose))*(1. if place.x>=s.pose.x else -1.)*.48
 var delta:=Vector3.ZERO
 if node.position!=local:
  var previous:Vector3=node.global_position
  node.position=local
  delta=node.global_position-previous
 var moving:=walk and Vector2(delta.x,delta.z).length()>.0001 and delta.length()<.75
 var key:String=person.look_key
 if moving:
  person.stride+=delta.length()/person.stride_m*TAU
  person.heading=delta
  lift=absf(sin(person.stride))*.026
 var count:int=person.pose_count
 if count>=2:
  var heading:Vector3=person.get("heading",Vector3(0.,0.,1. if person.side==0 else -1.))
  var sector:=Direction.sector(heading,s.camera.global_position-node.global_position,int(person.get("octant_sector",0)))
  var pose:int=Octants.pose_index(count,float(person.stride)/TAU,moving,key)
  lift=0.
  # The atlas tile is immutable. A stationary rider commonly keeps the
  # same sector and pose for hundreds of frames, including aboard a train.
  # The orientation calculation still uses the real camera every tick.
  if sector!=person.get("octant_sector",-1) or pose!=person.get("draw_pose",-1):
   sprite.texture=Octants.texture(key,sector,pose)
   person.octant_sector=sector
   person.draw_pose=pose
  if sprite.flip_h!=(sector>4):sprite.flip_h=sector>4
 if person.has("panic_hit"):
  person.panic_hit=maxf(0.,person.panic_hit-dt)
  person.sprite.modulate=Color.WHITE.lerp(Color(1.,.49,.28),person.panic_hit/.28)
  if person.panic_hit<=0.:person.erase("panic_hit")
 var at:Vector3=sprite.position
 if at.x!=0.0 or at.y!=bob+lift:sprite.position=Vector3(0.,bob+lift,at.z)

func _live_side(s,side:int)->void:
 var focused:bool=side==s.track_side
 var car:Node3D=s.train if focused else s.gallery.other
 var clock=s.rail_clocks[side]
 var open:bool=s.train_open if focused else clock.stage==1 and not clock.current.is_empty()
 var slide:float=s.door_slide if focused else clock.slide
 if not open:opened[side]=false
 elif not opened[side] and slide>=.91:
  var terminal:bool=clock.current.get("alight_only",false) or (focused and Track.rail(s.direction)!=side)
  _arrivals(s,side,car,terminal)
 if clock.current.is_empty() or clock.stage!=0:return
 if s.services_plan.enabled:
  if last_run[side]==clock.current.run_id:return
  last_run[side]=clock.current.run_id
 elif clock.wait_left<minf(8.,clock.gap) or renewed[side]==clock.ordinal:return
 if focused and not s.idle_scene:return
 # As the previous consist clears the camera range, recycle only its
 # carried riders. Do not touch the waiting queue on the other platform.
 renewed[side]=clock.ordinal
 for person in people.duplicate():
  if person.on_train and person.carrier==car:
   person.node.queue_free();people.erase(person)
 _load_car(s,car,side)
 for i in MARKS.size():
  var waiting:=false
  for person in people:
   if person.gate==i and person.side==side and person.state in ["enter","wait"]:waiting=true
  if not waiting:_enter(s,i,false,side)

func step(s,dt:float)->void:
 flow.step(s,dt,_owner(s))
 if not s.moving:
  for side in 2:_live_side(s,side)
 else:
  opened[s.track_side]=false
 door_activity[0]=0;door_activity[1]=0
 for person in people:
  if person.state=="done":continue
  if person.state in ["in","out"]:door_activity[person.side]+=1
  if person.delay>0.:
   person.delay-=dt
  elif person.cursor<person.route.size():
   var goal:Vector2=person.route[person.cursor]
   var previous:Vector2=person.p
   var speed:float=person.speed*(2.15 if person.state=="panic" else 1.)
   if previous.y>4. and previous.y<16.:speed+=1.15
   var point:=previous.move_toward(goal,speed*minf(dt,.1))
   var crossing:bool=person.state in ["in","out"] and point.y>26.18 and point.y<27.5
   if crossing:
    var clock=s.rail_clocks[person.side]
    var open:bool=s.train_open if person.side==s.track_side else clock.stage==1
    var slide:float=s.door_slide if person.side==s.track_side else clock.slide
    if not open or slide<.78:continue
   if not is_zero_approx(point.x-previous.x):person.sprite.flip_h=point.x<previous.x
   if (person.state=="in" and not person.on_train and point.y>=27.12) or (person.state=="out" and person.on_train and point.y<27.12):
    person.on_train=not person.on_train
    person.node.reparent(person.carrier if person.on_train else platform,false)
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
