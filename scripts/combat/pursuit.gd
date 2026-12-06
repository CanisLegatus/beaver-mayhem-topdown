extends Node
const B=preload("res://scripts/balance.gd")
const Vehicle=preload("res://scripts/combat/pursuit_vehicle.gd")
var game
var groups={}
var members={}
var vehicles=[]
var clock=0.0
var serial=0
var road=preload("res://scripts/world/road_network.gd").new()
var alerts=0
var trail=[]
var trail_base=0
const NEAR_MISS_INDEX_MIN_ACTORS=20
const NEAR_MISS_INDEX_WARM_QUERIES=3
const NEAR_MISS_INDEX_IDLE_SECONDS=1.0
var near_miss_cells={}
var near_miss_index_active=false
var near_miss_serial=0
var near_miss_last_query=-INF
var near_miss_query_frame=-1
var near_miss_query_count=0
var near_miss_dense_queries=0
var near_miss_retry_at=-INF
func setup(g):
 game=g
 road.setup(game.level.model)
func register(actor,group_id:String=""):
 if actor.pursuit_id!="" or actor.strategic_id!="":return
 serial+=1
 if group_id=="":group_id="support-"+str(serial/4)
 if not groups.has(group_id):
  groups[group_id]={"ids":[],"alerted":false,"last_seen":actor.position,"contact":-100.0,"broadcast":-100.0,"patrol":posmod(int(actor.position.y/100)+actor.home_cell.x,4),"wait":5.0+fmod(actor.position.x,4),"car_cooldown":0.0,"rides_left":B.PURSUIT_RIDES_PER_GROUP,"trace":0,"transport_target":actor.position,"pickup":Vector2.ZERO,"board_wait":0.0,"next_attack":0.0}
 var id="enemy-"+str(serial)
 actor.pursuit_id=id;actor.group_id=group_id
 members[id]={"id":id,"home_cell":actor.home_cell,"patrol_origin":actor.patrol_origin,"kind":actor.kind,"faction":actor.faction,"hp":actor.hp,"position":actor.position,"actor":actor,"dead":false,"virtual":false,"group":group_id,"vehicle":null,"waves":0,"cooldowns":{},"combat":{},"shield":0.0,"slow":0.0}
 groups[group_id].ids.append(id)
 if groups[group_id].alerted:actor.alerted=true;actor.last_seen=groups[group_id].last_seen
func sync(actor):
 if not members.has(actor.pursuit_id):return
 var record=members[actor.pursuit_id]
 record.hp=actor.hp;record.position=actor.position;record.dead=actor.dead
 record["motion"]=game.strategy.motion.capture(actor)
 record.faction=actor.faction
 record.combat={"cooldown":actor.cooldown,"charge_clock":actor.charge_clock,"reflect_clock":actor.tactics.reflect_clock,"evade_clock":actor.tactics.evade_clock}
 record.waves=actor.abilities.waves;record.shield=actor.shield_time;record.slow=actor.slow_time;record["confused"]=actor.confused_time
 if actor.rage:record["rage"]=actor.rage.snapshot()
 for key in ["turret_clock","drone_clock","radio_clock","orbital_clock","shield_clock"]:record.cooldowns[key]=actor.abilities.get(key)
func virtualize(actor):
 if actor.pursuit_id=="":register(actor)
 sync(actor);members[actor.pursuit_id].actor=null;members[actor.pursuit_id].virtual=true
 actor.queue_free()
func killed(actor):
 if not members.has(actor.pursuit_id):return
 sync(actor);members[actor.pursuit_id].dead=true;members[actor.pursuit_id].actor=null
func alert(actor,where:Vector2,confirmed=true):
 if actor.dead or actor.strategic_id!="" or actor.is_queued_for_deletion() or not is_pursuit_enemy(actor):return
 apply_alert(actor,where,confirmed)
func is_pursuit_enemy(actor)->bool:
 return actor.get_parent()==game.world and (not is_instance_valid(game.strategy) or game.strategy.state.hostile(actor.faction,"player"))
func apply_alert(actor,where:Vector2,confirmed:bool):
 if actor.pursuit_id=="":register(actor)
 var now=game.elapsed
 if not groups.has(actor.group_id):return
 var group=groups[actor.group_id]
 var broadcast=not group.alerted or now-group.broadcast>.7
 if confirmed or group.contact< -99 or now-group.contact>.7:group.last_seen=where
 group.alerted=true;where=group.last_seen
 if confirmed:group.contact=now;group.trace=trail_base+maxi(0,trail.size()-1)
 actor.alerted=true;actor.last_seen=where
 if not broadcast:return
 group.broadcast=now
 alerts+=1
 # Awareness belongs to this squad, including distant/virtual members.
 # Other squads must detect the player or a nearby projectile themselves.
 for id in group.ids:
  var ally=members[id].actor
  if not is_instance_valid(ally) or ally.dead or ally.is_queued_for_deletion():continue
  ally.alerted=true;ally.last_seen=where
func near_miss(a:Vector2,b:Vector2):
 var area=near_miss_area(a,b)
 var candidates=game.combatants
 if candidates.size()>=NEAR_MISS_INDEX_MIN_ACTORS:candidates=query_near_miss_area(area)
 for actor in candidates:
  # Strategic soldiers react through battle AI, never through pursuit.alert.
  # Drop them before geometry or line-of-sight queries.
  if not is_instance_valid(actor) or actor.dead or actor.strategic_id!="" or actor.is_queued_for_deletion():continue
  var at:Vector2=actor.position
  if not area.has_point(at):continue
  var point=Geometry2D.get_closest_point_to_segment(at,a,b)
  if at.distance_to(point)<B.NEAR_MISS_RADIUS and is_pursuit_enemy(actor) and game.line_clear(point,at) and game.line_clear(a,at):apply_alert(actor,a,false)
func near_miss_area(a:Vector2,b:Vector2)->Rect2:
 # Leave a small numeric margin in the rectangular broad phase. Only the
 # exact distance to the segment decides whether an actor is close enough.
 return Rect2(a,Vector2.ZERO).expand(b).grow(B.NEAR_MISS_RADIUS+1.0)
func near_miss_candidates(a:Vector2,b:Vector2)->Array:
 if game.combatants.size()<NEAR_MISS_INDEX_MIN_ACTORS:return game.combatants
 return query_near_miss_area(near_miss_area(a,b))
func query_near_miss_area(area:Rect2)->Array:
 var warming=not near_miss_index_active
 if not near_miss_index_active:
  if game.elapsed<near_miss_retry_at:return game.combatants
  var frame=Engine.get_physics_frames()
  if near_miss_query_frame!=frame:
   near_miss_query_frame=frame
   near_miss_query_count=0
  near_miss_query_count+=1
  # Never build the index for a lone shot, including the first city shot.
  if near_miss_query_count<NEAR_MISS_INDEX_WARM_QUERIES:return game.combatants
  near_miss_index_active=true
  for actor in game.combatants:
   if is_instance_valid(actor):track_near_miss_actor(actor)
 near_miss_last_query=game.elapsed
 var candidates=game.proximity_candidates(near_miss_cells,area)
 # A single crowded fight can fill every searched bucket. Avoid sorting
 # almost the whole combatant list, and stop tracking if this density sticks.
 if candidates.size()*4>=game.combatants.size()*3:
  near_miss_dense_queries+=1
  if warming or near_miss_dense_queries>=8:
   stop_near_miss_index()
   near_miss_retry_at=game.elapsed+NEAR_MISS_INDEX_IDLE_SECONDS
  return game.combatants
 near_miss_dense_queries=0
 # Query order by bucket differs from insertion order. Group broadcasts and
 # pursuit registration must still see actors in the original combatant order.
 if candidates.size()>1:candidates.sort_custom(func(x,y):return x.near_miss_order<y.near_miss_order)
 return candidates
func track_near_miss_actor(actor):
 if not near_miss_index_active or actor.dead or actor.is_queued_for_deletion() or actor.get_parent()!=game.world:return
 near_miss_serial+=1
 actor.near_miss_owner=self;actor.near_miss_order=near_miss_serial
 actor.near_miss_cell=game.proximity_cell(actor.position)
 add_near_miss_actor(actor,actor.near_miss_cell)
 actor.set_notify_local_transform(true)
func add_near_miss_actor(actor,cell:Vector2i):
 if not near_miss_cells.has(cell):near_miss_cells[cell]=[]
 near_miss_cells[cell].append(actor)
func forget_near_miss_actor(actor):
 var cell:Vector2i=actor.near_miss_cell
 if not near_miss_cells.has(cell):return
 var bucket:Array=near_miss_cells[cell]
 bucket.erase(actor)
 if bucket.is_empty():near_miss_cells.erase(cell)
func move_near_miss_actor(actor):
 var cell:Vector2i=game.proximity_cell(actor.position)
 if cell==actor.near_miss_cell:return
 forget_near_miss_actor(actor)
 actor.near_miss_cell=cell
 add_near_miss_actor(actor,cell)
func release_idle_near_miss_index():
 if not near_miss_index_active or game.elapsed-near_miss_last_query<NEAR_MISS_INDEX_IDLE_SECONDS:return
 stop_near_miss_index()
func stop_near_miss_index():
 near_miss_index_active=false
 for bucket in near_miss_cells.values():
  for actor in bucket:
   if is_instance_valid(actor):
    actor.near_miss_owner=null
    actor.set_notify_local_transform(false)
 near_miss_cells.clear()
 near_miss_serial=0
 near_miss_query_frame=-1
 near_miss_query_count=0
 near_miss_dense_queries=0
func attack_window(actor)->bool:
 if not groups.has(actor.group_id):return true
 var group=groups[actor.group_id]
 if game.elapsed<group.next_attack:return false
 group.next_attack=game.elapsed+.3
 return true
func sprinting(actor)->bool:
 if not actor.alerted:return false
 var half=game.view_world_half()
 return not Rect2(game.player.position-half,half*2).grow(35).has_point(actor.position)
func patrol_target(actor)->Vector2:
 if not groups.has(actor.group_id):return actor.patrol_origin
 var group=groups[actor.group_id]
 var origin=Vector2(actor.home_cell)*800+Vector2(400,440)
 var route=[origin+Vector2(-220,0),origin+Vector2(210,0),origin+Vector2(0,-230),origin+Vector2(0,210)]
 var index=group.patrol%route.size()
 var slot=groups[actor.group_id].ids.find(actor.pursuit_id)
 return route[index]+Vector2((slot%2)*48-24,(slot/2)*46-23)
func _physics_process(dt):
 if not game.simulating() or game.pursuit!=self or is_queued_for_deletion() or not is_instance_valid(game.player):return
 clock-=dt
 if clock>0:return
 clock=B.PURSUIT_TICK
 release_idle_near_miss_index()
 update_groups(B.PURSUIT_TICK)
func update_groups(dt):
 if trail.is_empty() or trail[-1].distance_to(game.player.position)>40:trail.append(game.player.position)
 if trail.size()>4096:trail.pop_front();trail_base+=1
 vehicles=vehicles.filter(func(v):return is_instance_valid(v) and not v.is_queued_for_deletion())
 for group_id in groups:
  var group=groups[group_id]
  group.car_cooldown=maxf(0,group.car_cooldown-dt)
  var live=[];var centroid=Vector2.ZERO
  for id in group.ids:
   var record=members[id]
   if record.dead:continue
   var actor=record.actor
   if not is_instance_valid(actor) and not record.virtual:record.dead=true;continue
   if is_instance_valid(actor) and not actor.is_queued_for_deletion():sync(actor)
   if record.dead:continue
   live.append(id);centroid+=record.position
  if live.is_empty():continue
  centroid/=live.size()
  if group.alerted and game.elapsed-group.contact>180 and centroid.distance_to(game.player.position)>2000 and group.rides_left==0:
   group.alerted=false;group.pickup=Vector2.ZERO
   for id in live:
    var actor=members[id].actor
    if is_instance_valid(actor):actor.alerted=false;actor.windup=0;actor.state="Patrol"
  var stuck=false
  for id in live:
   var actor=members[id].actor
   if is_instance_valid(actor) and actor.stuck_time>2.5:stuck=true
  if group.alerted and group.contact> -99 and game.elapsed-group.contact>.3 and not trail.is_empty():
   var trace=clampi(group.trace-trail_base,0,trail.size()-1)
   # Follow the recorded trail sequentially. Lost sight does not reveal a new direct target through walls.
   for step in range(8):
    if trace>=trail.size()-1 or centroid.distance_to(trail[trace])>400:break
    trace+=1
   group.trace=trace+trail_base;group.last_seen=trail[trace]
   group.transport_target=trail[mini(trace+24,trail.size()-1)]
  else:group.transport_target=group.last_seen
  var behind=group.contact> -99 and not trail.is_empty() and trail_base+trail.size()-1-group.trace>20
  if not group.alerted:
   group.wait-=dt
   if group.wait<=0:
    group.wait=8.0;group.patrol+=1
  elif group.contact> -99 and group.rides_left>0 and group.pickup==Vector2.ZERO and group.car_cooldown<=0 and vehicles.size()<B.PURSUIT_CAR_CAP and (centroid.distance_to(group.last_seen)>B.CAR_DISTANCE or behind or stuck):
   var node=road.nearest(centroid)
   if node>=0:
    group.pickup=road.graph.get_point_position(node);group.board_wait=0
  if group.pickup!=Vector2.ZERO:
   group.board_wait+=dt
   var ready=[]
   for id in live:
    if members[id].position.distance_to(group.pickup)<95 and members[id].vehicle==null:ready.append(id)
   if not ready.is_empty() and (ready.size()==live.size() or group.board_wait>5):
    var path=road.route(group.pickup,group.transport_target)
    if path.size()>1 and vehicles.size()<B.PURSUIT_CAR_CAP and path_available(path):
     var fleet=game.strategy.state.fleet
     var request=group.get("fleet_request","")
     if request=="" or not fleet.vehicles.has(request) or fleet.vehicles[request].status=="Destroyed":
      var f=members[ready[0]].get("faction","redneck" if members[ready[0]].kind=="lumberjack" else "spacex")
      var source="";var best=INF
      for t in game.strategy.state.territories.values():
       if t.owner!=f or fleet.available(t.id,"infantry").is_empty():continue
       var access_route=game.strategy.state.logistics.route(t.control,group.pickup,f)
       if access_route.is_empty():continue
       var distance=t.control.distance_to(group.pickup)
       if distance<best:source=t.id;best=distance
      if source=="":continue
      var vehicle=fleet.available(source,"infantry")[0]
      fleet.assign(vehicle,"pursuit-pickup:"+group_id,game.strategy.state.logistics.route(game.strategy.state.territories[source].control,group.pickup,f))
      group["fleet_request"]=vehicle.id
      continue
     var vehicle=fleet.vehicles[request]
     if vehicle.status!="AwaitingBoarding":continue
     group.rides_left-=1
     var car=Vehicle.new();car.setup(self,group_id,ready.slice(0,mini(4,fleet.model(vehicle).capacity)),path,request);game.world.add_child(car);vehicles.append(car)
     for id in car.passengers:
      var record=members[id]
      if is_instance_valid(record.actor):virtualize(record.actor)
      record.vehicle=car
     game.sound.play_sfx("engine")
    group.pickup=Vector2.ZERO;group.car_cooldown=B.PURSUIT_CAR_COOLDOWN
   elif group.board_wait>18:
    group.pickup=Vector2.ZERO;group.car_cooldown=5
  for id in live:
   var record=members[id]
   if is_instance_valid(record.vehicle):continue
   var actor=record.actor
   if is_instance_valid(actor) and not actor.is_queued_for_deletion():
    if group.alerted:actor.alerted=true;actor.last_seen=group.last_seen
    continue
   record.actor=null
   var p=record.position
   var cell=Vector2i(p/800)
   if game.level.loaded.has(cell) and p.distance_to(game.player.position)<1450 :
    if materialize(id,p)!=null:continue
   # A forced stream/teleport can precede the next strategic tick. Use the
   # live player position so the newly distant pursuer does not take a last step.
   var local_radius:float=game.strategy.state.local_simulation_radius
   if p.distance_squared_to(game.player.position)>local_radius*local_radius:continue
   game.strategy.state.motion.age(record,dt)
   var faction=record.get("faction","redneck" if record.kind=="lumberjack" else "spacex")
   if group.alerted:
    var destination=group.pickup if group.pickup!=Vector2.ZERO else group.last_seen
    if game.strategy.state.security.may_chase(faction,destination):game.strategy.state.motion.go(record,destination,dt,preload("res://scripts/strategy/war_balance.gd").UNIT_MOTION[record.kind].sprint,faction)
   else:
    var home=Vector2(record.get("home_cell",Vector2i(p/800)))*800+Vector2(400,440)
    var patrol=home+[Vector2(-220,0),Vector2(210,0),Vector2(0,-230),Vector2(0,210)][group.patrol%4]
    game.strategy.state.motion.go(record,patrol,dt,preload("res://scripts/strategy/war_balance.gd").UNIT_MOTION[record.kind].patrol,faction)
func path_available(path:PackedVector2Array)->bool:
 if game.fields.count("car")>0:return false
 for car in vehicles:
  if not is_instance_valid(car) or car.is_queued_for_deletion():continue
  for point in path:
   if point.distance_to(car.position)<220:return false
   for other in car.route:
    if point.distance_to(other)<180:return false
 return true
func reserved_seats()->int:
 var seats=0
 for car in vehicles:
  if is_instance_valid(car) and not car.is_queued_for_deletion():seats+=car.passengers.size()
 return seats
func materialize(id:String,pos:Vector2,allow_visible=false):
 var record=members[id]
 if record.dead or is_instance_valid(record.actor):return null
 var actor=game.create_enemy(record.kind,pos)
 if actor.rage:actor.rage.restore(record.get("rage",{}))
 actor.pursuit_id=id;actor.group_id=record.group;actor.hp=record.hp;actor.faction=record.get("faction",actor.faction)
 game.fields.restore_engineer(actor,record.id)
 actor.home_cell=Vector2i(pos/800);actor.abilities.waves=record.waves
 for key in record.cooldowns:actor.abilities.set(key,record.cooldowns[key])
 actor.shield_time=record.shield;actor.slow_time=record.slow;actor.confused_time=record.get("confused",0.0)
 actor.cooldown=record.combat.get("cooldown",0.0);actor.charge_clock=record.combat.get("charge_clock",6.0)
 actor.tactics.reflect_clock=record.combat.get("reflect_clock",0.0);actor.tactics.evade_clock=record.combat.get("evade_clock",1.0)
 game.strategy.motion.restore(actor,record.get("motion",{}))
 var group=groups[record.group];actor.alerted=group.alerted;actor.last_seen=group.last_seen
 record.actor=actor;record.virtual=false;game.level.active_enemies.append(actor)
 return actor
func target(actor)->Vector2:
 if groups.has(actor.group_id) and groups[actor.group_id].pickup!=Vector2.ZERO:return groups[actor.group_id].pickup
 return actor.last_seen
