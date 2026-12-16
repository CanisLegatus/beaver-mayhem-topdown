extends SceneTree
const Game=preload("res://scripts/game.gd")
const Bus=preload("res://scripts/transit/bus_service.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(status:bool,label:String)->void:
 print("PASS " if status else "FAIL ",label)
 if not status:failures+=1
func run()->void:
 var background:=OS.get_cmdline_user_args().has("--world10x-background-proof")
 var gen:=11 if background or "--world-10x-experiment" in OS.get_cmdline_user_args() else 10
 var start:=Time.get_ticks_msec()
 var game=Game.new()
 root.add_child(game)
 if background:
  check(is_instance_valid(game.experiment_screen),"loading overlay created before worker")
  var jobs=game.experiment_jobs
  if "--cancel" in OS.get_cmdline_user_args():
   for i in 12:await process_frame
   var cancel_at:=Time.get_ticks_msec()
   game.queue_free();await process_frame;await process_frame
   check(jobs.tasks.is_empty(),"shutdown retires cancelled generation handle")
   print("CANCEL_JOIN_MS ",Time.get_ticks_msec()-cancel_at)
   quit(0 if failures==0 else 3);return
  var frames:=0
  var max_gap:=0
  var last:=Time.get_ticks_msec()
  var alive:=last
  while is_instance_valid(game.experiment_screen) and Time.get_ticks_msec()-alive<220000:
   await process_frame
   var now:=Time.get_ticks_msec()
   if game.experiment_gate!=null:
    max_gap=maxi(max_gap,now-last)
    frames+=1
   last=now
  print("LOADING_FRAMES ",frames," max_process_gap_ms ",max_gap," completed ",jobs.completed)
  check(frames>60 and max_gap<3000 and jobs.completed==1 and jobs.tasks.is_empty(),"loading processes frames and joins the worker")
 if game.level==null:quit(1);return
 game.resume()
 await process_frame
 print("BOOT_MS ",Time.get_ticks_msec()-start)
 var model=game.level.model
 check(model.generation==gen,"correct generation")
 check(game.strategy.state.validate().is_empty(),"political state invariants")
 check(game.level.loaded.size()<=9 and not game.level.loaded.is_empty(),"bounded initial stream")
 var transit=game.transit_network
 var counts:Dictionary={"bus":0,"metro":0}
 for line:Dictionary in transit.lines:
  counts[line.mode]+=1
 print("TRANSIT ",JSON.stringify(counts))
 check(counts.bus>0 and counts.metro>1,"surface and rail services")
 check(not game.surface_bus.routes.is_empty(),"continuous bus service phases")
 if not game.surface_bus.routes.is_empty():
  var best:float=0.
  var max_speed:float=0.
  for run:Dictionary in game.surface_bus.routes:
   for phase:Dictionary in run.phases:
    max_speed=maxf(max_speed,Bus.speed_at(phase,phase.seconds*.5))
    best=maxf(best,phase.length)
  print("BUS longest leg units ",best," peak units/sec ",max_speed)
 var origin:Vector2=game.player.position
 game.player.position=(origin+Vector2(1650.,0.)).clamp(Vector2.ONE*10,Vector2.ONE*(model.world_size()-10))
 game.level.stream_at(game.player.position,true)
 for i in 12:await process_frame
 check(game.level.loaded.size()<=9 and not game.level.loaded.is_empty(),"bounded post-crossing stream")
 print("BUS_DOOR_TO_DOOR ",JSON.stringify(preload("res://tests/world_10x_trip_cost.gd").costs(game)))
 var atlas=preload("res://scripts/strategy/live_map.gd").new()
 atlas.setup(game,func(_id):pass)
 root.add_child(atlas)
 await process_frame
 atlas.zoom_at(Vector2(225,225),2.)
 check(atlas.zoom>1.,"live atlas zoom")
 atlas.queue_free()
 game.queue_free()
 await process_frame
 quit(0 if failures==0 else 3)
