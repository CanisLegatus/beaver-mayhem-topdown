extends CharacterBody2D
const B=preload("res://scripts/strategy/war_balance.gd")
var runtime
var vehicle_id=""
var faction="neutral"
var dead=false
var slow_time=0.0
var art
var shape_node
var progress=Vector2.ZERO
var stuck=0.0
var avoid_clock=0.0
var steer_scale=1.0
var pedestrian_wait=0.0
func setup(r,id):
 runtime=r;vehicle_id=id;var v=r.state.fleet.vehicles[id];var spec=r.state.fleet.model(v)
 faction=v.faction;position=v.position;rotation=v.heading;progress=position
 collision_layer=4;collision_mask=1|2|4;set_meta("field_object",self)
 shape_node=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=spec.size;shape_node.shape=shape;add_child(shape_node)
 art=Sprite2D.new();art.texture=r.game.assets.get_texture(spec.asset)
 if art.texture:art.scale=Vector2(spec.size.x/art.texture.get_width(),spec.size.y/art.texture.get_height())
 add_child(art);z_index=120
func _physics_process(dt):
 if not runtime.game.simulating():return
 var v=runtime.state.fleet.vehicles.get(vehicle_id,{})
 if v.is_empty() or v.status=="Destroyed":dead=true;queue_free();return
 if v.status not in ["Traveling","Returning"]:velocity=Vector2.ZERO;return
 if v.index>=v.route.size():runtime.state.fleet.reached(v);return
 var spec=runtime.state.fleet.model(v)
 var point=Vector2(v.route[v.index]);var previous=Vector2(v.route[maxi(0,v.index-1)])
 var forward=(point-previous).normalized()
 # Offset both ends of a road segment to its right-hand lane. Parking has no lane offset.
 var road=(absf(previous.x-point.x)<1 and absf(fposmod(point.x,800)-400)<1) or (absf(previous.y-point.y)<1 and absf(fposmod(point.y,800)-440)<1)
 var goal=point+forward.orthogonal()*-B.LANE_OFFSET if road and previous.distance_to(point)>180 else point
 var desired=(goal-position).normalized()
 if road and previous.distance_to(point)>180:
  var side=forward.orthogonal()*-1
  var lateral=(previous+side*B.LANE_OFFSET-position).dot(side)
  if (goal-position).dot(forward)>25:desired=(forward+side*clampf(lateral/40,-1,1)).normalized()
 avoid_clock-=dt
 if avoid_clock<=0:
  avoid_clock=.12;steer_scale=1.0
  for other in runtime.vehicle_nodes.values():
   if not is_instance_valid(other) or other==self:continue
   var delta=other.position-position;var along=delta.dot(desired);var across=absf(delta.cross(desired))
   if along>0 and along<spec.size.y*.7+95 and across<55:
    # Stable ID priority breaks symmetric yielding at junctions.
    if vehicle_id>other.vehicle_id:steer_scale=.0 if along<spec.size.y*.7+45 else .35
    elif along<spec.size.y*.6:steer_scale=.25
 var speed=spec.speed*(.5 if v.hp<spec.hp*.3 else 1.0)*(.5 if slow_time>0 else 1.0)
 slow_time=maxf(0,slow_time-dt)
 stuck=stuck+dt if position.distance_to(progress)<3 else 0.0
 if position.distance_to(progress)>=3:progress=position
 if stuck>2.0:
  var side=desired.orthogonal()*(1 if vehicle_id.hash()%2==0 else -1)
  desired=(side*.85-desired*.35).normalized();steer_scale=.4
  if stuck>4.0:stuck=0.0;avoid_clock=0
 var pedestrian_scale=runtime.traffic.speed_scale(vehicle_id,position,desired,spec.size,speed)
 pedestrian_wait=pedestrian_wait+dt if pedestrian_scale<.1 else 0.0
 if pedestrian_scale<.1:stuck=0.0
 if pedestrian_wait>3.0 and pedestrian_wait<4.5:
  var reverse=-desired
  var rear_clear=runtime.traffic.speed_scale(vehicle_id,position,reverse,spec.size,speed)
  if rear_clear>.9:desired=reverse;pedestrian_scale=.22
 elif pedestrian_wait>=4.5:pedestrian_wait=0.0
 velocity=desired*speed*minf(steer_scale,pedestrian_scale)
 rotation=rotate_toward(rotation,desired.angle()+PI/2,dt*2.8)
 var old=position;move_and_slide();v.position=position;v.heading=rotation
 runtime.state.fleet.sync_task(v)
 if runtime.state.deliveries.has(v.task):runtime.state.deliveries[v.task].distance+=position.distance_to(old)
 if position.distance_to(goal)<maxf(15,speed*dt*1.5):v.index+=1
 if v.index>=v.route.size():runtime.state.fleet.reached(v)
func record_attacker(f):
 if f=="player":runtime.state.aggression(faction);runtime.state.security.assault(runtime.state.key(Vector2i(position/800)),position,faction)
func damage(amount):
 runtime.state.fleet.damage(vehicle_id,amount)
 if runtime.state.fleet.vehicles[vehicle_id].status=="Destroyed":
  dead=true;runtime.game.burst(position,Color.ORANGE,24);queue_free()
func receive_impulse(force):velocity+=force*.1
func _draw():
 if not runtime:return
 var v=runtime.state.fleet.vehicles[vehicle_id];var spec=runtime.state.fleet.model(v)
 draw_circle(Vector2(0,-spec.size.y*.5-8),5,runtime.state.COLORS[faction])
 if v.hp<spec.hp:
  draw_rect(Rect2(-25,-spec.size.y*.5-18,50,4),Color("392b2b"));draw_rect(Rect2(-25,-spec.size.y*.5-18,50*v.hp/spec.hp,4),Color("d2a868"))
