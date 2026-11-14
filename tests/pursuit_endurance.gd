extends SceneTree
const Game=preload("res://scripts/game.gd")
const B=preload("res://scripts/balance.gd")
var game
var ticks=0
var member_id=""
var visited={}
var virtual_seen=false
var invariants=true
var route_index=0
var route=[Vector2(5200,6440),Vector2(9200,6440),Vector2(9200,10440),Vector2(5200,10440)]
var navigator=preload("res://scripts/world/agent_route.gd").new()
var distance=0.0
var previous=Vector2.ZERO
var peak_enemies=0
var peak_cars=0
func _initialize():call_deferred("start")
func start():
 game=Game.new();root.add_child(game);game.start_level(73421);game.resume();game.sound.muted=true
 game.strategy.virtualize_all();game.strategy.clock=100000;game.strategy.state.tick_interval=1000000
 for a in game.strategy.state.FACTIONS:
  for b in game.strategy.state.FACTIONS:
   if a!=b:game.strategy.state.treaties[game.strategy.state.pair(a,b)]={"kind":"Military Access","until":1000000.0}

 game.player.position=Vector2(5200,10440);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
 # Lifecycle/load fixture only: survive real attacks/vehicles without firing or rewards.
 # This is not normal-health survival, human difficulty or performance evidence.
 game.player.hp=1000000000;game.player.max_hp=1000000000;previous=game.player.position
  # Start one row behind to exercise streaming before the sprint catches up.
 var enemy=game.create_enemy("engineer",Vector2(4500,11240));enemy.hp=63
 game.level.active_enemies.append(enemy);game.pursuit.register(enemy,"endurance")
 member_id=enemy.pursuit_id;game.pursuit.alert(enemy,game.player.position)
 physics_frame.connect(step)
func step():
 ticks+=1
 var pos=game.player.position
 distance+=pos.distance_to(previous);previous=pos
 visited[Vector2i(pos/800)]=true
 if pos.distance_to(route[route_index])<45:route_index=(route_index+1)%route.size()
 game.controls.left_id=0;game.controls.movement=navigator.direction(game,pos,route[route_index],1.0/60)
 game.controls.right_id=-1;game.controls.aiming=Vector2.ZERO
 if ticks%60==0:
  var record=game.pursuit.members[member_id]
  virtual_seen=virtual_seen or record.virtual
  var references=0
  for actor in game.combatants:
   if is_instance_valid(actor) and not actor.is_queued_for_deletion() and actor.pursuit_id==member_id:references+=1
  for car in game.pursuit.vehicles:
   if is_instance_valid(car) and not car.is_queued_for_deletion() and member_id in car.passengers:references+=1
  invariants=invariants and not record.dead and record.hp==63 and references<=1
  invariants=invariants and game.money==0 and game.kills==0 and game.coins.is_empty()
  peak_enemies=maxi(peak_enemies,game.level.enemy_count());peak_cars=maxi(peak_cars,game.pursuit.vehicles.size())
  invariants=invariants and peak_enemies<=B.ENEMY_CAP and peak_cars<=B.PURSUIT_CAR_CAP and game.level.loaded.size()<=9
 if ticks>=7200:
  physics_frame.disconnect(step)
  var passed=invariants and virtual_seen and visited.size()>=16 and distance>12000
  print("ENDURANCE seconds=",game.elapsed," distance=",distance," visited_chunks=",visited.size()," virtual_seen=",virtual_seen," peak_enemies=",peak_enemies," peak_cars=",peak_cars," invariants=",invariants)
  print("PASS continuous input pursuit, unique wounded identity and zero unload rewards" if passed else "FAIL continuous pursuit endurance")
  game.queue_free();finish(0 if passed else 1)
func finish(code):
 await create_timer(.6).timeout;quit(code)
