extends Node2D
const B=preload("res://scripts/balance.gd")
var manager
var vehicle_id=""
var faction="spacex"
var dead=false
var slow_time=0.0
var game
var group_id=""
var passengers=[]
var route=PackedVector2Array()
var index=0
var age=0.0
var direction=Vector2.UP
var blocked_time=0.0
var deployed=false
var depart_time=0.0
var refresh=3.0
var visual:Sprite2D
func setup(owner_manager,group,ids,path,fleet_id=""):
 manager=owner_manager;game=manager.game;group_id=group;passengers=ids.duplicate();route=path
 vehicle_id=fleet_id
 if vehicle_id!="":
  var v=game.strategy.state.fleet.vehicles[vehicle_id];v.status="Leased";v.task="pursuit:"+group;v.passengers=passengers.duplicate();faction=v.faction
 position=route[0];index=1;z_index=2000
 visual=Sprite2D.new();visual.texture=game.assets.get_texture(game.strategy.state.fleet.model(game.strategy.state.fleet.vehicles[vehicle_id]).asset if vehicle_id!="" else "cybertruck");visual.scale=Vector2.ONE*(game.strategy.state.fleet.model(game.strategy.state.fleet.vehicles[vehicle_id]).size.y/visual.texture.get_height());add_child(visual)
 var body=StaticBody2D.new();body.collision_layer=4;body.collision_mask=0;body.set_meta("field_object",self)
 var shape=CollisionShape2D.new();var rect=RectangleShape2D.new();rect.size=Vector2(46,82) if vehicle_id=="" else game.strategy.state.fleet.model(game.strategy.state.fleet.vehicles[vehicle_id]).size;shape.shape=rect;body.add_child(shape);add_child(body)
func _physics_process(dt):
 if is_queued_for_deletion() or not game.simulating() or get_parent()!=game.world:return
 if not manager.groups.has(group_id):queue_free();return
 age+=dt;refresh-=dt
 visible=position.distance_to(game.player.position)<1600
 if age<1.2:queue_redraw();return
 if deployed:
  depart_time+=dt
  if depart_time>5:queue_free();return
 elif refresh<=0 and index<route.size():
  refresh=3
  var updated=manager.road.route(position,manager.groups[group_id].transport_target)
  if updated.size()>1 and updated[updated.size()-1].distance_to(route[route.size()-1])>500:
   route=updated;index=0
 if index>=route.size():
  if not deployed:disembark()
  else:queue_free()
  return
 var goal=route[index]
 if position.distance_to(goal)<8:index+=1;return
 direction=(goal-position).normalized()
 var spec=game.strategy.state.fleet.model(game.strategy.state.fleet.vehicles[vehicle_id])
 var traffic_scale=game.strategy.traffic.speed_scale(vehicle_id,position,direction,spec.size,B.PURSUIT_CAR_SPEED)
 var next=position.move_toward(goal,B.PURSUIT_CAR_SPEED*traffic_scale*dt)
 var clear=not game.level.blocked(next,36) if visible else true
 for offset in [-24,0,24]:
  if visible and not game.line_clear(position+direction.orthogonal()*offset,next+direction*72+direction.orthogonal()*offset):clear=false
 if not clear:
  blocked_time+=dt
  if blocked_time>3:
   if not deployed:disembark()
   else:queue_free()
  queue_redraw();return
 blocked_time=0
 var rel=game.player.position-position
 if absf(rel.cross(direction))<36 and rel.dot(direction)>-72 and rel.dot(direction)<position.distance_to(next)+72:game.player.damage(9999)
 position=next
 if vehicle_id!="":
  var v=game.strategy.state.fleet.vehicles[vehicle_id];v.position=position;v.heading=direction.angle()+PI/2;v.route=Array(route);v.index=index
 visual.rotation=direction.angle()+PI/2
 for id in passengers:manager.members[id].position=position
 queue_redraw()
func disembark():
 # Same saved identities/HP, visible unloading is intentional and warned by the car.
 var remaining=[]
 for i in range(passengers.size()):
  var id=passengers[i]
  if manager.members[id].dead:continue
  var desired=position+direction.orthogonal()*(75 if i%2==0 else -75)+direction*(int(i/2)*48-24)
  var pos=desired if not game.level.blocked(desired,22) else game.fields.free_position(desired,22)
  var actor=null
  if not game.level.loaded.has(Vector2i(position/800)):
   manager.members[id].position=desired;manager.members[id].vehicle=null;manager.members[id].virtual=true;continue
  if pos!=Vector2.ZERO:actor=manager.materialize(id,pos,true)
  if actor:
   manager.members[id].vehicle=null;actor.cooldown=maxf(actor.cooldown,1.0)
   actor.charge_clock=maxf(actor.charge_clock,2.0)
  else:remaining.append(id)
 passengers=remaining
 if vehicle_id!="":game.strategy.state.fleet.vehicles[vehicle_id].passengers=passengers.duplicate()
 if not passengers.is_empty():return # Capacity or obstructed exits: retry, never discard passengers.
 deployed=true
 game.sound.play_sfx("radio")
 var end=manager.road.graph.get_point_position(manager.road.nearest(position-direction*900))
 route=manager.road.route(position,end);index=1
func _exit_tree():
 if is_instance_valid(game) and is_instance_valid(game.strategy) and vehicle_id!="" and game.strategy.state.fleet.vehicles.has(vehicle_id):
  var v=game.strategy.state.fleet.vehicles[vehicle_id]
  v.position=position;v.passengers=[]
  if v.status=="Leased":game.strategy.state.fleet.return_home(v)
 if not is_instance_valid(manager):return
 for id in passengers:
  if manager.members.has(id):manager.members[id].vehicle=null;manager.members[id].position=position
func _draw():
 if age<2.0 or not deployed:
  draw_string(ThemeDB.fallback_font,Vector2(-80,-105),"PURSUIT — CLEAR THE ROAD",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("ffd394"))
 var side=direction.orthogonal()*24
 for offset in [-side,side]:
  draw_colored_polygon(PackedVector2Array([direction*70+offset,direction*185+offset+side*.7,direction*185+offset-side*.7]),Color(1,.9,.6,.12))

func record_attacker(f):
 if f=="player":game.strategy.state.aggression(faction)
func damage(amount):
 if dead or vehicle_id=="":return
 var fleet=game.strategy.state.fleet;var v=fleet.vehicles[vehicle_id]
 fleet.damage(vehicle_id,amount)
 if v.status!="Destroyed":return
 dead=true
 for id in passengers:
  var r=manager.members[id]
  if absi(id.hash())%2==0:r.hp=maxi(1,r.hp-40)
  else:r.dead=true
  r.position=position;r.vehicle=null;r.virtual=true
 passengers=[];queue_free()
func receive_impulse(_force):pass
