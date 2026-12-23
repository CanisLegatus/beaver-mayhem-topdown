extends CharacterBody2D
const B=preload("res://scripts/strategy/war_balance.gd")
var runtime
var vehicle_id=""
var faction="neutral"
var dead=false
var slow_time=0.0
var drive_speed=0.0
var blocked_for=0.0
var diagnostic=""
var road_check_from=Vector2.INF
var road_check_to=Vector2.INF
var road_check_wide=false
var art
var shape_node
var contacts=preload("res://scripts/strategy/vehicle_contact.gd").new()
var navigation=preload("res://scripts/strategy/vehicle_navigation.gd").new()
func setup(r,id):
 runtime=r;vehicle_id=id;var v=r.state.fleet.vehicles[id];var spec=r.state.fleet.model(v)
 disable_mode=CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
 faction=v.faction;position=v.position;rotation=v.heading
 collision_layer=4;collision_mask=1;set_meta("field_object",self)
 shape_node=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=spec.size;shape_node.shape=shape;add_child(shape_node)
 art=Sprite2D.new();art.texture=r.game.assets.get_texture(spec.asset)
 if art.texture:art.scale=Vector2(spec.size.x/art.texture.get_width(),spec.size.y/art.texture.get_height())
 add_child(art);z_index=120
func _physics_process(dt):
 if not runtime.game.simulating():return
 drive(dt)

func drive(dt):
 var v=runtime.state.fleet.vehicles.get(vehicle_id,{})
 if v.is_empty() or v.status=="Destroyed":dead=true;queue_free();return
 if runtime.game.debug_hitboxes:
  var reason="exit blocked" if v.get("exit_retries",0)>0 else "route blocked" if blocked_for>0 else v.task
  var visible_status="%s · %d aboard · %s"%[v.status,v.passengers.size(),reason]
  if diagnostic!=visible_status:diagnostic=visible_status;queue_redraw()
 elif diagnostic!="":diagnostic="";queue_redraw()
 if v.has("officers") and v.status=="Traveling" and is_instance_valid(runtime.game.personal_car) and runtime.game.personal_car.respond_vehicle(self,v,dt):return
 if v.status=="Parked" and (v.has("station") or runtime.state.territories[v.home].base.has("metropolis_driveways")):
  position=v.position;rotation=v.heading
 if v.status not in ["Traveling","Returning"] or runtime.state.fleet.route_held(v):velocity=Vector2.ZERO;drive_speed=0;return
 if v.index>=v.route.size():runtime.state.fleet.reached(v);return
 var spec=runtime.state.fleet.model(v)
 var point=Vector2(v.route[v.index]);var previous=Vector2(v.route[maxi(0,v.index-1)])
 var forward=(point-previous).normalized()
 # Offset both ends of a road segment to its right-hand lane. Parking has no lane offset.
 var road=(absf(previous.x-point.x)<1 and absf(fposmod(point.x,800)-400)<1) or (absf(previous.y-point.y)<1 and absf(fposmod(point.y,800)-440)<1)
 var hamlet_lane=preload("res://scripts/world/old_hamlet_preview.gd").main_lane(runtime.game.level.model,previous,point)
 var country=runtime.game.level.model.country
 if previous!=road_check_from or point!=road_check_to:
  road_check_from=previous;road_check_to=point
  road_check_wide=runtime.game.level.model.generation>=7 and country.road_width_for(previous,point)>=156.0
 var offset_lane=hamlet_lane or road_check_wide or (road and previous.distance_to(point)>180)
 var goal=point+forward.orthogonal()*-B.LANE_OFFSET if offset_lane else point
 var desired=(goal-position).normalized()
 if offset_lane:
  var side=forward.orthogonal()*-1
  var lateral=(previous+side*B.LANE_OFFSET-position).dot(side)
  if (goal-position).dot(forward)>25:desired=(forward+side*clampf(lateral/40,-1,1)).normalized()
 var speed=spec.speed*(.5 if v.hp<spec.hp*.3 else 1.0)*(.5 if slow_time>0 else 1.0)
 slow_time=maxf(0,slow_time-dt)
 var goal_door:Vector2=runtime.state.response_door if runtime.state.response_door.is_finite() else runtime.game.player.position
 if v.has("officers") and position.distance_to(goal_door)<178.0 and runtime.game.line_clear(position,goal_door):
  runtime.state.fleet.stop_to_unload(v);return
 if not navigation.points.is_empty() or not navigation.clear(self,position,goal):desired=navigation.direction(self,goal,dt)
 var steering_point=navigation.points[navigation.index] if navigation.index<navigation.points.size() else goal
 var straight=road and navigation.index>=navigation.points.size()
 var limit=speed if straight else minf(speed,180.0)
 if v.index+1<v.route.size():
  var continuation=(Vector2(v.route[v.index+1])-point).normalized()
  if forward.dot(continuation)>.95:limit=speed
 var distance=position.distance_to(steering_point)
 var turn_speed=120.0 if v.index+1<v.route.size() else 0.0
 if v.index+1<v.route.size() and forward.dot((Vector2(v.route[v.index+1])-point).normalized())>.95:turn_speed=limit
 limit=minf(limit,sqrt(turn_speed*turn_speed+2*B.FLEET_BRAKING*distance))
 if desired.length_squared()<.01:limit=0.0
 drive_speed=move_toward(drive_speed,limit,dt*(B.FLEET_ACCELERATION if drive_speed<limit else B.FLEET_BRAKING))
 velocity=desired*minf(drive_speed,distance/maxf(.001,dt))
 var next_heading=rotate_toward(rotation,desired.angle()+PI/2,dt*2.8) if desired.length_squared()>.01 else rotation
 # Static geometry remains authoritative; people, turrets and other cars cannot stop us.
 if navigation.orientation_clear(self,next_heading):rotation=next_heading
 var old=position;move_and_slide();v.position=position;v.heading=rotation
 if old!=position:runtime.battle.vehicle_targets.moved(self)
 navigation.observe_progress(old,position,dt)
 var arrival_radius=maxf(15,speed*dt*1.5)
 if v.status=="Returning" and v.index+1==v.route.size() and runtime.state.territories[v.home].base.has("metropolis_driveways"):
  # Settle the actual collider in the marked bay before restoring its parked
  # heading, rather than snapping a truck 15 units on the last frame.
  arrival_radius=1.25
 blocked_for=blocked_for+dt if old.distance_squared_to(position)<.08 and position.distance_to(goal)>=arrival_radius else 0.0
 if blocked_for>=4.0:
  blocked_for=0.0
  var fleet=runtime.state.fleet
  if v.has("officers"):
   fleet.stop_to_unload(v);return
  if runtime.is_processing():
   if v.status=="Traveling" and fleet.can_drop_early(v) and (v.index==v.route.size()-1 or v.get("walking_drop",false)):
    fleet.stop_to_unload(v)
   else:fleet.queue_reroute(v,goal,"blocked")
   navigation.goal=Vector2.INF
   return
  if v.status=="Traveling" and fleet.can_drop_early(v):
   if v.index==v.route.size()-1 or v.get("walking_drop",false) or not fleet.reroute(v,goal):fleet.stop_to_unload(v)
   navigation.goal=Vector2.INF
   return
  if fleet.reroute(v,goal):
   navigation.goal=Vector2.INF
   return
 if position.distance_squared_to(old)>.001:contacts.sweep(runtime.game,self,old,position,spec.size,rotation,dt)
 runtime.state.fleet.sync_task(v)
 if runtime.state.deliveries.has(v.task):runtime.state.deliveries[v.task].distance+=position.distance_to(old)
 if position.distance_to(goal)<arrival_radius:v.index+=1
 if v.index>=v.route.size():runtime.state.fleet.reached(v)
func record_attacker(f):
 if f!="player":return
 if runtime.state.civic_dispatch_ready:
  var car=runtime.state.fleet.vehicles[vehicle_id]
  if car.get("reported_at",-INF)+12.0>runtime.state.time:return
  car["reported_at"]=runtime.state.time
 var zone:String=runtime.state.key(Vector2i(position/800))
 if not runtime.game.record_civic_offense(self,zone,"damage",faction):
  runtime.state.aggression(faction)
  runtime.state.security.assault(zone,position,faction)
func damage(amount):
 var parked:bool=runtime.state.fleet.vehicles[vehicle_id].status=="Parked"
 runtime.state.fleet.damage(vehicle_id,amount)
 if parked and amount>0 and is_instance_valid(runtime.game.sound) and is_instance_valid(runtime.game.sound.street):
  runtime.game.sound.street.alarm_at(position)
 if runtime.state.fleet.vehicles[vehicle_id].status=="Destroyed":
  dead=true;runtime.game.burst(position,Color.ORANGE,24);queue_free()
# Vehicle steering owns movement; impacts cannot displace a fleet asset.
func receive_impulse(_force):return
func _draw():
 if not runtime:return
 var v=runtime.state.fleet.vehicles[vehicle_id];var spec=runtime.state.fleet.model(v)
 draw_circle(Vector2(0,-spec.size.y*.5-8),5,runtime.state.COLORS[faction])
 if v.hp<spec.hp:
  draw_rect(Rect2(-25,-spec.size.y*.5-18,50,4),Color("392b2b"));draw_rect(Rect2(-25,-spec.size.y*.5-18,50*v.hp/spec.hp,4),Color("d2a868"))
 if diagnostic!="":
  draw_set_transform(Vector2.ZERO,-rotation)
  draw_string(ThemeDB.fallback_font,Vector2(-75,-90),diagnostic,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("ffedbf"))
  draw_set_transform(Vector2.ZERO)
