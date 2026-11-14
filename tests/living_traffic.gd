extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
var failures=0
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await physics_frame
func check(ok,msg):
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func run():
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.player.position=Vector2(2000,11300);game.player.set_physics_process(false);game.level.stream_at(game.player.position,true)
 game.strategy.set_process(false);game.strategy.virtualize_all();game.level.set_process(false)
 for chunk in game.level.loaded.values():
  for npc in chunk.npcs:npc.queue_free()
  chunk.npcs.clear()
 if is_instance_valid(game.keeper):game.keeper.hide();game.keeper.set_process(false)
 await frames(3)
 var s=game.strategy.state;var traffic=game.strategy.traffic
 for scenario in range(4):
  for node in game.strategy.vehicle_nodes.values():node.queue_free()
  game.strategy.vehicle_nodes.clear()
  for v in s.fleet.vehicles.values():v.physical=false
  var pedestrians=[]
  for i in range(3 if scenario==1 else 1):
   var npc=preload("res://scripts/systems/npc.gd").new();npc.setup(game,"keeper",Vector2(1950+i*50,11500));npc.case_id="traffic-"+str(i);npc.set_process(false);game.world.add_child(npc)
   var body=StaticBody2D.new();body.collision_layer=4;body.collision_mask=0
   var shape=CollisionShape2D.new();var circle=CircleShape2D.new();circle.radius=17;shape.shape=circle;body.add_child(shape);npc.add_child(body)
   game.level.loaded[Vector2i(2,14)].npcs.append(npc);pedestrians.append(npc)
  var cars=[];var assets=s.fleet.vehicles.values().filter(func(v):return v.faction=="beaver" and v.role=="infantry")
  for i in range(2 if scenario>=2 else 1):
   var v=assets[i];var opposite=scenario==3 and i==1
   var origin=Vector2(2600,11640) if opposite else Vector2(1600-i*240,11640)
   var goal=Vector2(1200,11640) if opposite else Vector2(2900,11640)
   v.position=origin+Vector2(0,-46 if opposite else 46);v.heading=-PI/2 if opposite else PI/2;v.status="Traveling";v.route=[origin,goal];v.index=1;v.task="";v.physical=true
   var node=preload("res://scripts/strategy/vehicle.gd").new();node.setup(game.strategy,v.id);game.strategy.add_child(node);game.strategy.vehicle_nodes[v.id]=node;cars.append(node)
  traffic.choices.clear();var unsafe=false;var finished=false;var frames_used=0
  for tick in range(1100):
   s.time+=1.0/60;traffic.rebuild()
   for p in pedestrians:
    var desired=Vector2.DOWN*50 if p.position.y<11780 else Vector2.ZERO
    var velocity=traffic.pedestrian(p.case_id,p.position,desired,1.0/60)
    p.walk_direction=velocity.normalized();var next=p.position+velocity/60
    if not game.level.blocked(next,18):p.position=next
    for car in cars:
     var spec=s.fleet.model(s.fleet.vehicles[car.vehicle_id]);var delta=p.position-car.position
     if absf(delta.x)<spec.size.y*.5+12 and absf(delta.y)<spec.size.x*.5+12:unsafe=true
   await frames(1);frames_used=tick+1
   if pedestrians.all(func(p):return p.position.y>=11760) and cars.all(func(c):return absf(c.position.x-1950)>180):finished=true;break
  print("TRAFFIC scenario=",scenario," frames=",frames_used," people=",pedestrians.map(func(p):return p.position)," cars=",cars.map(func(c):return c.position)," unsafe=",unsafe)
  check(finished and not unsafe,["one truck: yields, passes, resumes","several pedestrians: finite crossing","successive cars: waits for whole stream","opposing lanes at crossroads: safe shoulder"][scenario])
  for p in pedestrians:game.level.loaded[Vector2i(2,14)].npcs.erase(p);p.queue_free()
  await frames(2)
 print("LIVING_TRAFFIC failures=",failures)
 game.queue_free();await frames(3);quit(failures)
