extends SceneTree
const Game=preload("res://scripts/game.gd")
const B=preload("res://scripts/balance.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const ORIGIN=Vector2(5376,5632)
var game
var failed=0
var checks=0

func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func check(ok:bool,label:String):
 checks+=1
 if ok:print("PASS ",label)
 else:failed+=1;push_error("FAIL "+label)

func enemy(at:Vector2):
 var a=game.create_enemy("engineer",at)
 a.set_physics_process(false)
 return a

func exact(source:Array,a:Vector2,b:Vector2)->Array:
 var result=[]
 for actor in source:
  if not is_instance_valid(actor) or actor.dead or actor.is_queued_for_deletion():continue
  var point=Geometry2D.get_closest_point_to_segment(actor.position,a,b)
  if actor.position.distance_to(point)<B.NEAR_MISS_RADIUS:result.append(actor)
 return result

func reference(a:Vector2,b:Vector2):
 # Original 0.10.6 alert implementation: geometry, BOTH rays, then alert.
 for actor in game.combatants:
  if not is_instance_valid(actor) or actor.dead or actor.is_queued_for_deletion():continue
  var point=Geometry2D.get_closest_point_to_segment(actor.position,a,b)
  if actor.position.distance_to(point)<B.NEAR_MISS_RADIUS and game.line_clear(point,actor.position) and game.line_clear(a,actor.position):game.pursuit.alert(actor,a,false)

func sample(reference_scan:bool,poses:Array,segments:Array,sweeps_per_tick:int)->Vector2i:
 game.pursuit.near_miss_last_query=-INF
 game.pursuit.release_idle_near_miss_index()
 game.pursuit.near_miss_retry_at=-INF
 var actors=game.combatants
 var movement_us=0
 var query_us=0
 for frame in range(60):
  var t:=Time.get_ticks_usec()
  # Include transform notifications and bucket crossings in every timed sample.
  for i in range(actors.size()):
   actors[i].position=poses[i]+Vector2((frame%30)-15,((i+frame)%24)-12)
  movement_us+=Time.get_ticks_usec()-t
  t=Time.get_ticks_usec()
  for j in range(sweeps_per_tick):
   var pair=segments[frame*sweeps_per_tick+j]
   if reference_scan:reference(pair[0],pair[1])
   else:game.pursuit.near_miss(pair[0],pair[1])
  query_us+=Time.get_ticks_usec()-t
 return Vector2i(query_us,movement_us)

func benchmark(label:String,rng:RandomNumberGenerator,span:float,sweeps_per_tick=16):
 var poses=game.combatants.map(func(actor):return actor.position)
 var segments=[]
 for i in range(60*sweeps_per_tick):
  var p=ORIGIN+Vector2(rng.randf_range(-span,span),rng.randf_range(-span,span))
  segments.append([p,p+Vector2(15,9)])
 # Compare two interleaved pairs to limit one-sided effects of machine load.
 var old=sample(true,poses,segments,sweeps_per_tick)
 var fresh=sample(false,poses,segments,sweeps_per_tick)
 fresh+=sample(false,poses,segments,sweeps_per_tick)
 old+=sample(true,poses,segments,sweeps_per_tick)
 print("NEAR MISS BENCHMARK ",label," actors=",poses.size()," queries=",2*segments.size()," old_query_move_us=",old," new_query_move_us=",fresh)

func keep_near_fighters(count:int):
 for actor in game.combatants.slice(count):actor.queue_free()
 await frames(2)
 for i in range(count):
  game.combatants[i].position=ORIGIN+Vector2.from_angle(i*TAU/count)*(180+(i%3)*115)

func run():
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true
 game.strategy.virtualize_all();game.strategy.set_process(false);game.strategy.set_physics_process(false)
 game.strategy.state.reputation.spacex=-100
 game.strategy.state.treaties.clear()
 game.pursuit.set_physics_process(false)
 game.player.position=ORIGIN;game.player.set_physics_process(false)
 game.level.stream_at(ORIGIN,true);game.level.set_process(false);game.camera.reset_smoothing()
 for a in game.combatants:
  if is_instance_valid(a):a.queue_free()
 game.combatants.clear()
 for chunk in game.level.loaded.values():
  for n in chunk.get_children():n.queue_free()
 await frames(3)

 var rng=RandomNumberGenerator.new()
 rng.seed=6012
 for i in range(90):enemy(ORIGIN+Vector2(rng.randf_range(-2200,2200),rng.randf_range(-2200,2200)))
 var right=enemy(ORIGIN+Vector2(5,-35))
 var left=enemy(ORIGIN+Vector2(-5,-66))
 var edge=enemy(ORIGIN+Vector2(80,B.NEAR_MISS_RADIUS))
 var inner=enemy(ORIGIN+Vector2(80,B.NEAR_MISS_RADIUS-0.01))
 var strategic=enemy(ORIGIN+Vector2(80,-45))
 strategic.strategic_id="no-legacy-alert-from-passing-log"
 var a=ORIGIN-Vector2(140,0)
 var b=ORIGIN+Vector2(140,0)
 var start=Time.get_ticks_usec()
 game.pursuit.near_miss(a,b)
 var lone_us=Time.get_ticks_usec()-start
 check(not game.pursuit.near_miss_index_active,"lone city shot does not build the index")
 for i in range(2):
  await frames(1)
  game.pursuit.near_miss_candidates(a,b)
 check(not game.pursuit.near_miss_index_active,"single projectile over several physics ticks remains on the direct path")
 game.pursuit.near_miss_candidates(a,b)
 start=Time.get_ticks_usec()
 var candidates=game.pursuit.near_miss_candidates(a,b)
 var build_us=Time.get_ticks_usec()-start
 print("NEAR MISS COLD lone_sweep_us=",lone_us," index_activation_candidates_us=",build_us," actors=",game.combatants.size())
 check(candidates.find(right)<candidates.find(left) and candidates.has(right) and candidates.has(left),"cross-bucket candidates keep combatant order")
 check(edge not in exact(candidates,a,b) and inner in exact(candidates,a,b),"strict near-miss boundary retained")
 check(candidates.size()<game.combatants.size()/3.0,"local shot avoids inspecting most of the world")

 var mover=enemy(ORIGIN+Vector2(870,26))
 check(mover not in game.pursuit.near_miss_candidates(a,b),"late-spawn initially in the right bucket")
 mover.position=ORIGIN+Vector2(-40,60)
 check(mover in exact(game.pursuit.near_miss_candidates(a,b),a,b),"same-frame teleport across cells immediately visible")
 var queued=enemy(ORIGIN+Vector2(75,60))
 queued.queue_free()
 check(queued not in exact(game.pursuit.near_miss_candidates(a,b),a,b),"queued actor cannot receive alert")
 var before_size=game.pursuit.near_miss_cells.values().reduce(func(total,bucket):return total+bucket.size(),0)
 await frames(2)
 var after_size=game.pursuit.near_miss_cells.values().reduce(func(total,bucket):return total+bucket.size(),0)
 check(after_size==before_size-1,"tree exit removes the exact bucket entry")

 var sliding=enemy(ORIGIN+Vector2(-1,180))
 sliding.velocity=Vector2(280,0)
 sliding.move_and_slide()
 check(sliding.position.x>=ORIGIN.x and sliding in game.pursuit.near_miss_cells[game.proximity_cell(sliding.position)],"move_and_slide immediately updates the live bucket")

 var blocked=enemy(ORIGIN+Vector2(97,60))
 # Closest point has clear sight; the segment origin does not. This exercises
 # the second ray even though the actor is a valid geometric near miss.
 game.level.solid(Rect2(ORIGIN+Vector2(-35,14),Vector2(25,36)))
 await frames(2)
 check(game.line_clear(ORIGIN+Vector2(97,0),blocked.position) and not game.line_clear(a,blocked.position),"fixture isolates the second visibility ray")
 game.pursuit.near_miss(a,b)
 check(right.alerted and left.alerted and mover.alerted and not blocked.alerted and not strategic.alerted,"near miss preserves alert, wall and strategic ownership rules")

 var mismatches=0
 for i in range(480):
  var from=ORIGIN+Vector2(rng.randf_range(-2200,2200),rng.randf_range(-2200,2200))
  var to=from+Vector2(rng.randf_range(-730,730),rng.randf_range(-730,730))
  if exact(game.pursuit.near_miss_candidates(from,to),from,to)!=exact(game.combatants,from,to):mismatches+=1
  if i%7==0:
   mover.position=from+Vector2(1,-1)
 check(mismatches==0,"480 sweeps including same-frame moves match brute force exactly")

 # Use a real player projectile so clipping, collisions and routing still
 # go through the public gameplay entry point, not just the lookup helper.
 var pass_by=enemy(ORIGIN+Vector2(-20,-200))
 game.launch(ORIGIN-Vector2(190,280),Vector2.RIGHT,"log",true,"player",null,false)
 await frames(31)
 check(pass_by.alerted and pass_by.hp==pass_by.max_hp,"real projectile warns an untouched enemy")

 game.pursuit.near_miss_last_query=game.elapsed-2
 game.pursuit.release_idle_near_miss_index()
 check(not game.pursuit.near_miss_index_active and mover.near_miss_owner==null,"idle battle releases transform tracking for travel")
 mover.position=ORIGIN+Vector2(100,50)
 for i in range(3):candidates=game.pursuit.near_miss_candidates(a,b)
 check(game.pursuit.near_miss_index_active and mover in exact(candidates,a,b),"next volley after idle rebuilds from live positions")

 # These are not frame times or phone measurements. Each pair reports query
 # cost and position-write cost separately for the same deterministic workload.
 benchmark("scattered battles",rng,2000)
 benchmark("scattered, three sweeps per tick",rng,2000,3)
 await keep_near_fighters(30)
 for i in range(30):game.combatants[i].position=ORIGIN+Vector2(i%6*41-100,int(i/6)*41-82)
 game.pursuit.stop_near_miss_index()
 for i in range(3):candidates=game.pursuit.near_miss_candidates(a,b)
 check(candidates==game.combatants and not game.pursuit.near_miss_index_active and game.pursuit.near_miss_retry_at>game.elapsed,"tight crowd falls back to the ordered direct scan without active movement hooks")
 benchmark("30 tightly grouped legacy engineers",rng,160,3)
 await keep_near_fighters(15)
 benchmark("15 local legacy engineers",rng,350)
 for i in range(15):game.combatants[i].strategic_id="benchmark-engineer-"+str(i)
 benchmark("15 strategic engineers",rng,350)
 for actor in game.combatants:actor.strategic_id=""
 await keep_near_fighters(8)
 benchmark("8 local legacy engineers",rng,350)

 for i in range(23):enemy(ORIGIN+Vector2(i*18,-70))
 for i in range(3):game.pursuit.near_miss_candidates(a+Vector2(0,600),b+Vector2(0,600))
 check(game.pursuit.near_miss_index_active,"previous world has a live index before save/load")
 var old_pursuit=game.pursuit
 var save=Save.new()
 var path="user://near-miss-regression.dat"
 check(save.save_game(game,path)==OK and save.load_game(game,path)==OK,"live campaign saves and reloads")
 check(game.pursuit!=old_pursuit and not game.pursuit.near_miss_index_active,"restored campaign starts with no stale spatial entries")
 DirAccess.remove_absolute(path)
 print(checks-failed,"/",checks," near-miss checks passed")
 quit(failed)
