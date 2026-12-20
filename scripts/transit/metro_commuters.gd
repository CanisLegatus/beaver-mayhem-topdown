extends RefCounted
## Stations and car exchange the *same* visible 3D actors at the thresholds.
## Local lanes are short, pre-authored walks. No navmesh searches, global agents
## or crowds running once a station is outside the simulated passenger space.
const Track=preload("res://scripts/transit/metro_double_track.gd")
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
# Pooled sprite-only actors, no per-frame processing or collision. Physical
# door crossings continue to use the original 12 actors and their paths.
var ambiance:Array[Dictionary]=[]
var cabin:Array[Dictionary]=[]
var ambient_clock:=0.
var texture_cache:Dictionary={}

# The original off-peak population and independent walkers stay untouched.
# The two platforms get groups of standees only near the two daily peaks.
# Shared meshes, no processing, navigation, collision, shadows or spawn loops.
const RUSH_PER_SIDE:=48
var rush_batches:Array[Dictionary]=[]
var rush_key:=""
var rush_level:=-1
var rush_slots:=PackedVector2Array()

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

func rush_visible()->int:
 var n:=0
 for batch in rush_batches:n+=batch.multi.visible_instance_count
 return n

func _rush_make(s,key:String,owner:String)->void:
 for batch in rush_batches:
  batch.node.hide()
  batch.node.queue_free()
 rush_batches.clear()
 rush_key=key
 rush_level=-1
 if rush_slots.is_empty():rush_slots=waiting_slots()
 # One small batch per skin, sharing the two decks. The nonuniform scale
 # retains each illustration's native aspect ratio, including tall portraits.
 var by_look:Dictionary={}
 for side in 2:
  if s.rail_clocks[side].current.is_empty():continue
  for i in rush_slots.size():
   var origin:=Profile.origin(owner,i+side*2,str(s.current_stop.id))
   var look:=Profile.art(origin,(i/3)+side)
   if not by_look.has(look):by_look[look]=[]
   var p:=Track.surface(rush_slots[i],side)
   by_look[look].append({"p":Vector3(p.x,s._floor(p),p.y),"i":i,"side":side})
 for look:String in by_look:
  if not texture_cache.has(look):texture_cache[look]=load("res://assets/"+look+".png")
  var tex:Texture2D=texture_cache[look]
  if tex==null:continue
  var mat:=StandardMaterial3D.new()
  mat.albedo_texture=tex
  mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
  mat.alpha_scissor_threshold=.43
  mat.billboard_mode=BaseMaterial3D.BILLBOARD_FIXED_Y
  mat.billboard_keep_scale=true
  mat.cull_mode=BaseMaterial3D.CULL_DISABLED
  mat.vertex_color_use_as_albedo=true
  mat.roughness=1.
  var quad:=QuadMesh.new()
  quad.size=Vector2(float(tex.get_width())/tex.get_height(),1.)
  quad.material=mat
  var multi:=MultiMesh.new()
  multi.transform_format=MultiMesh.TRANSFORM_3D
  multi.use_colors=true
  multi.mesh=quad
  var rows:Array=by_look[look]
  rows.sort_custom(func(a,b):return a.i < b.i)
  multi.instance_count=rows.size()
  var tiers:=PackedInt32Array()
  var points:=PackedVector3Array()
  for j in rows.size():
   var item:Dictionary=rows[j]
   var seed_index:int=item.i*17+item.side*13
   var h:float=1.30+float(seed_index%7)*.035
   var p:Vector3=item.p+Vector3.UP*h*.5
   multi.set_instance_transform(j,Transform3D(Basis.IDENTITY.scaled(Vector3(h,h,h)),p))
   multi.set_instance_color(j,[Color.WHITE,Color(.94,.98,1.),Color(.98,.94,.87),Color(.89,.94,.92)][seed_index%4])
   tiers.append(item.i);points.append(p)
  multi.visible_instance_count=0
  var node:=MultiMeshInstance3D.new()
  node.name="Rush_"+look.replace("/","_")
  node.multimesh=multi
  node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  platform.add_child(node)
  rush_batches.append({"node":node,"multi":multi,"tiers":tiers,"points":points})

func _rush_refresh(s,initial:bool,target:int,owner:String)->void:
 # No scans or resource work at constant density (normal case).
 var mask:=int(not s.rail_clocks[0].current.is_empty())+2*int(not s.rail_clocks[1].current.is_empty())
 var key:="%s:%s:%d"%[s.current_stop.id,owner,mask]
 if initial or key!=rush_key:
  if target==0 and rush_batches.is_empty():return
  if key!=rush_key:_rush_make(s,key,owner)
 elif target==rush_level:return
 var complete:=true
 for batch in rush_batches:
  var multi:MultiMesh=batch.multi
  var tiers:PackedInt32Array=batch.tiers
  var wanted:=tiers.bsearch(target)
  var now:=multi.visible_instance_count
  if initial:multi.visible_instance_count=wanted;continue
  # Only adjust unseen people; never dissolve standees in the player's face.
  while now!=wanted:
   var idx:=now if now<wanted else now-1
   if _visible(s,platform.to_global(batch.points[idx])):complete=false;break
   now+=1 if now<wanted else -1
  multi.visible_instance_count=now
 rush_level=target if complete else -1

static func platform_count(time:float)->int:
 return 1+roundi(Profile.intensity(time)*float(AMBIENT_PER_SIDE-1))

static func cabin_count(time:float)->int:
 return roundi(Profile.intensity(time)*float(CABIN_PER_SIDE))

func _owner(s)->String:
 return str(s.services_plan.owners.get(s.current_stop.id,s.current_stop.get("faction","neutral")))

func _skin(sprite:Sprite3D,origin:String,index:int)->void:
 var key:=Profile.art(origin,index)
 if not texture_cache.has(key):texture_cache[key]=load("res://assets/"+key+".png")
 if texture_cache[key]==null:return
 sprite.texture=texture_cache[key]
 sprite.pixel_size=1.40/maxf(1.,sprite.texture.get_height())
 sprite.modulate=Color.WHITE

func _visible(s,p:Vector3)->bool:
 if not is_instance_valid(s.camera):return true
 return not s.camera.is_position_behind(p) and s.camera.get_viewport().get_visible_rect().grow(80.).has_point(s.camera.unproject_position(p))

func _platform_refresh(s,initial:bool=false)->void:
 var target:=platform_count(s.clock_epoch+s.phase)
 var owner:=_owner(s)
 _rush_refresh(s,initial,rush_target(s.clock_epoch+s.phase),owner)
 # Only change offscreen occupancy during play; distribute allocations.
 for side in 2:
  for i in AMBIENT_PER_SIDE:
   var local:=legacy_slot(i)
   var point:=Track.surface(local,side)
   var position:=Vector3(point.x,s._floor(point)+.70,point.y)
   var wanted:bool=i<target and not s.rail_clocks[side].current.is_empty()
   var row:Dictionary=ambiance[side*AMBIENT_PER_SIDE+i]
   if wanted==row.active and not initial:continue
   if not initial and _visible(s,platform.to_global(position)):continue
   if not row.has("node"):
    if not wanted:continue
    var art:Sprite3D=s._beaver(position,i,platform)
    art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    row.node=art
   if wanted:
    _skin(row.node,Profile.origin(owner,i+side*2,str(s.current_stop.id)),i)
    row.node.position=position
   row.node.visible=wanted
   row.active=wanted
   if not initial:return

func _cabin_refresh(s,car:Node3D,side:int)->void:
 var wanted:=cabin_count(s.clock_epoch+s.phase)
 var operator_id:String=str(s.rail_clocks[side].current.get("operator_id",_owner(s)))
 for i in CABIN_PER_SIDE:
  var row:Dictionary=cabin[side*CABIN_PER_SIDE+i]
  if not row.has("node"):
   if i>=wanted:continue
   var art:Sprite3D=s._beaver(Vector3.ZERO,i,car)
   art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   row.node=art
  elif row.node.get_parent()!=car:row.node.reparent(car,false)
  row.node.position=Vector3([-8.1,-2.36,2.38,8.05][i],.91,1.43)
  _skin(row.node,Profile.origin(operator_id,i+2,str(s.current_stop.id)),i)
  row.node.visible=i<wanted


func install(s,station:Node3D)->void:
 platform=station
 for i in AMBIENT_PER_SIDE*2:ambiance.append({"active":false})
 for i in CABIN_PER_SIDE*2:cabin.append({})
 _platform_refresh(s,true)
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
 for side in 2:renewed[side]=s.rail_clocks[side].ordinal
 reset_platform(s,true)

func _load_car(s,car:Node3D,side:int)->void:
 _cabin_refresh(s,car,side)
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
 people.append(person)
 high_water=maxi(high_water,people.size())
 _pose(s,person,0.)

func _path(person:Dictionary,state:String,route:PackedVector2Array,delay:=0.)->void:
 person.state=state;person.route=route;person.cursor=0;person.delay=delay

func _bridge_route()->PackedVector2Array:
 return PackedVector2Array([Vector2(6.71,Track.LANDING),Vector2(Track.BRIDGE_X,Track.LANDING),
  Vector2(Track.BRIDGE_X,Track.MIRROR-Track.LANDING),Vector2(6.7,Track.MIRROR-Track.LANDING)])

func _enter(s,i:int,first:bool,side:int)->void:
 # Both platforms share the same street entrance; use distinct lanes
 # through its open turnstile and stairs, not identical spawn points.
 var stair_x:=.74 if side==0 else -.24
 var lobby_x:=2.45 if side==0 else 3.40
 var lobby:=Vector2(lobby_x,-4.88-.93*i)
 var start:=Vector2(stair_x,16.3) if first and i==0 else lobby
 if people.size()>=MAX_PEOPLE:return
 var id_before:=serial
 _spawn(s,i,"enter",start,platform,side)
 if serial==id_before:return
 var list:=PackedVector2Array()
 if start==lobby:
  list.append_array(PackedVector2Array([Vector2(lobby_x,1.28),Vector2(stair_x,1.65),Vector2(stair_x,4.),Vector2(stair_x,16.35)]))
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
 _platform_refresh(s,true)
 for side in 2:
  for i in MARKS.size():
   if not first or not s.rail_clocks[side].current.is_empty():_enter(s,i,first,side)

func change_hall(s)->void:
 for person in people:person.node.queue_free()
 people.clear()
 opened=[false,false];door_activity=[0,0]
 for row in cabin:
  if row.has("node"):row.node.hide()
 for side in 2:
  var clock=s.rail_clocks[side]
  renewed[side]=clock.ordinal
  if not clock.current.is_empty():_load_car(s,s.train if side==s.track_side else s.gallery.other,side)
 reset_platform(s,true)

func _arrivals(s,side:int,car:Node3D,only_exit:bool)->void:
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
  var x:float=MARKS[i]+.33
  _path(person,"in",PackedVector2Array([Vector2(x,25.65),Vector2(x,28.32),_seat(i)]),2.85+.24*i)
  person.carrier=car
  free[i]=false

func _arrived(s,person:Dictionary)->void:
 match person.state:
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
   path.append_array(PackedVector2Array([Vector2(-.83,20.1),Vector2(-.83,16.2),Vector2(-.83,4.0),Vector2(-2.39,2.2),Vector2(-2.39,-.85),Vector2(1.15,-3.96),Vector2(1.15,-7.33)]))
   _path(person,"exit",path)
  "exit":
   person.state="done"

func doorway_busy(side:=-1)->bool:
 return door_activity[0]+door_activity[1]>0 if side<0 else door_activity[side]>0

func switch_service(s,old_side:int)->void:
 for side in 2:
  var target:Node3D=s.gallery.other if side==old_side else s.train
  for i in CABIN_PER_SIDE:
   var row:Dictionary=cabin[side*CABIN_PER_SIDE+i]
   if row.has("node") and row.node.get_parent()!=target:row.node.reparent(target,false)
 # The bridge perspective swaps which shell gets near-detail. The people,
 # actual gate, door state, and cadence must not change with that LOD.
 for person in people:
  if person.carrier==null or person.state not in ["ride","in","out"]:continue
  var car:Node3D=s.gallery.other if person.side==old_side else s.train
  if person.on_train:person.node.reparent(car,false)
  person.carrier=car

func _pose(s,person:Dictionary,dt:float)->void:
 var p:Vector2=person.p
 var walk:bool=person.state in ["enter","exit","in","out"] and person.delay<=0.
 if walk:person.stride+=dt*9.5
 var lift:float=absf(sin(person.stride))*.075 if walk else .008*sin(s.phase*1.72+float(person.id))
 var bob:=.96 if person.state=="ride" else .70
 var place:Vector2=p if person.walks_world else Track.surface(p,person.side)
 var local:Vector3=Vector3(p.x,0.,p.y-TRACK_Z) if person.on_train else Vector3(place.x,s._floor(place),place.y)
 # Close to an oncoming player give way slightly to preserve the sight line.
 if not person.on_train and not s.moving and place.distance_squared_to(s.pose)<.85*.85 and p.y<26.:
  local.x+=(.85-place.distance_to(s.pose))*(1. if place.x>=s.pose.x else -1.)*.48
 person.node.position=local
 person.sprite.position.y=bob+lift
 person.sprite.position.x=sin(person.stride)*.035 if walk else 0.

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
 if not s.moving:
  ambient_clock-=dt
  if ambient_clock<=0.:
   ambient_clock=.25
   _platform_refresh(s)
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
   var speed:float=person.speed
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
