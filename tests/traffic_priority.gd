extends SceneTree
var game
var errors=0
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await physics_frame
func check(ok,message):
 if ok:print("PASS ",message)
 else:errors+=1;push_error("FAIL "+message)
func solid(pos,size):
 var node=StaticBody2D.new();node.position=pos;node.collision_layer=1;node.collision_mask=0
 var shape=CollisionShape2D.new();var rect=RectangleShape2D.new();rect.size=size;shape.shape=rect;node.add_child(shape);game.world.add_child(node);return node
func car(asset,origin,destination):
 asset.position=origin+Vector2(0,46 if destination.x>origin.x else -46);asset.heading=PI/2 if destination.x>origin.x else -PI/2;asset.route=[origin,destination];asset.index=1;asset.status="Traveling";asset.task="";asset.physical=true
 var node=preload("res://scripts/strategy/vehicle.gd").new();node.setup(game.strategy,asset.id);game.strategy.add_child(node);game.strategy.vehicle_nodes[asset.id]=node;return node
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true;game.set_immortal(true)
 game.player.position=Vector2(1800,11640);game.player.set_physics_process(false);game.level.stream_at(game.player.position,true)
 game.strategy.set_process(false);game.level.set_process(false);game.strategy.virtualize_all()
 for actor in game.combatants:actor.queue_free()
 for chunk in game.level.loaded.values():
  for npc in chunk.npcs:npc.queue_free()
  chunk.npcs.clear()
 if is_instance_valid(game.keeper):game.keeper.set_process(false)
 await frames(3)
 var fleet=game.strategy.state.fleet;var assets=fleet.vehicles.values().filter(func(v):return v.faction=="beaver" and v.role=="infantry")
 var pedestrian=game.create_enemy("lumberjack",Vector2(1900,11686));pedestrian.set_physics_process(false);pedestrian.hp=500
 var civilian=preload("res://scripts/systems/npc.gd").new();civilian.setup(game,"keeper",Vector2(2000,11686));game.world.add_child(civilian);civilian.set_process(false)
 var body=StaticBody2D.new();body.collision_layer=4;body.set_meta("civilian",civilian);var circle=CircleShape2D.new();circle.radius=17;var collision=CollisionShape2D.new();collision.shape=circle;body.add_child(collision);civilian.add_child(body)
 var turret=game.fields.spawn("turret",Vector2(2100,11686),pedestrian);turret.set_physics_process(false)
 var truck=car(assets[0],Vector2(1600,11640),Vector2(2500,11640))
 var opposing=car(assets[1],Vector2(2500,11640),Vector2(1600,11640))
 opposing.position.y=11686;assets[1].position=opposing.position;assets[1].route=[Vector2(2500,11686),Vector2(1600,11686)] # deliberately overlap lanes
 var arrived=false;var met=false;var peak=0.0
 for i in range(650):
  if truck.position.distance_to(opposing.position)<120:met=true
  await frames(1)
  peak=maxf(peak,truck.get_real_velocity().length())
  if truck.position.x>2470 and opposing.position.x<1630:arrived=true;break
 print("PRIORITY truck=",truck.position," other=",opposing.position," soldier=",pedestrian.position," hp=",pedestrian.hp," civilian=",civilian.position)
 print("MEASURED_CLEAR_LANE_PEAK ",peak)
 check(peak>300,"actual lane speed exceeds the fastest ordinary sprint")
 check(arrived and met,"opposing trucks cross through one another and both reach their real route endpoints")
 check(not is_instance_valid(turret) or turret.is_queued_for_deletion(),"truck destroys a turret blocking its lane")
 check(pedestrian.hp==500 and absf(pedestrian.position.y-11686)>24 and pedestrian.impacts.velocity.length()<=320,"stationary soldier is shoved aside without lethal damage or unbounded impulse")
 check(absf(civilian.position.y-11686)>24,"a stationary civilian cannot hold up a truck")
 var hp=assets[0].hp;truck.damage(7);check(assets[0].hp==hp-7,"priority vehicles retain normal fleet HP and combat damage")
 truck.queue_free();opposing.queue_free();pedestrian.queue_free();civilian.queue_free();await frames(3)
 game.strategy.vehicle_nodes.clear()
 var wall=solid(Vector2(2040,11686),Vector2(30,30));await frames(2)
 var detour=car(assets[2],Vector2(1650,11640),Vector2(2450,11640))
 var clipped=false
 for i in range(950):
  await frames(1)
  var query=PhysicsShapeQueryParameters2D.new();query.shape=detour.shape_node.shape;query.transform=detour.global_transform;query.collision_mask=1;query.exclude=[detour.get_rid()]
  for hit in detour.get_world_2d().direct_space_state.intersect_shape(query,16):
   if hit.collider==wall:clipped=true
  if detour.position.x>2420:break
 check(not clipped,"static obstacles remain solid")
 check(detour.position.x>2420 and detour.navigation.plans>0,"a blocked road gets a static detour instead of permanent reversing or teleporting")
 print("DETOUR position=",detour.position," plans=",detour.navigation.plans," points=",detour.navigation.points," failure=",detour.navigation.last_failure)
 wall.queue_free();detour.queue_free();await frames(3)
 game.pursuit.set_physics_process(false)
 var group="priority-pursuit";game.pursuit.groups[group]={"transport_target":Vector2(2400,11640)}
 game.player.position=Vector2(1900,11640);game.set_immortal(false);var player_hp=game.player.hp
 var leased=preload("res://scripts/combat/pursuit_vehicle.gd").new()
 leased.setup(game.pursuit,group,[],PackedVector2Array([Vector2(1600,11640),Vector2(2400,11640)]),assets[3].id);game.world.add_child(leased);leased.age=2
 for i in range(250):
  await frames(1)
  if leased.position.x>2150:break
 check(leased.position.x>2150 and game.player.hp==player_hp and absf(game.player.position.y-11640)>15,"leased pursuit cars use the same priority contacts without instant player death")
 leased.queue_free();await frames(3)
 print("TRAFFIC_PRIORITY errors=",errors)
 game.queue_free();await frames(3);quit(errors)
