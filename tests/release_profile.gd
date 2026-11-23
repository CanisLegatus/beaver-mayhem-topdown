extends SceneTree

const GAME=preload("res://scripts/game.gd")
var game
var elapsed=0.0
var stage=-1
var previous_us=0
var samples=[]
var max_calls=0
var max_objects=0
var traversed={}
var start=Vector2.ZERO

func _initialize():
 call_deferred("run")

func run():
 root.size=Vector2i(960,540)
 root.content_scale_size=root.size
 game=GAME.new();root.add_child(game);game.start_level(42);game.resume()
 game.sound.muted=true;game.immortal=true
 process_frame.connect(sample)

func sample():
 var now=Time.get_ticks_usec()
 var dt=minf(.15,root.get_process_delta_time())
 elapsed+=dt
 var next_stage=mini(3,int(elapsed/6.0))
 if stage!=next_stage:
  if stage>=0:report()
  stage=next_stage
  samples.clear()
  max_calls=0;max_objects=0
  if stage==0:
   var cell=Vector2i(game.player.position/800)
   start=Vector2(cell)*800+Vector2(400,440)
   game.player.position=start
   game.level.stream_at(start,true);game.camera.reset_smoothing()
  elif stage==1:
   game.controls.reset()
   var state=game.strategy.state
   var battle=state.territories[state.key(Vector2i(game.player.position/800))]
   if battle.id=="frontier":battle=state.territories["zone-1-2"]
   game.player.position=battle.control+Vector2(140,-40)
   game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
   state.report_attack(battle.id,game.player.position)
   for i in range(18):
    var point=game.player.position+Vector2.from_angle(i*TAU/18.0)*Vector2(350,240)
    var kind=["engineer","lumberjack"][i%2]
    var actor=game.create_enemy(kind,point);actor.faction="spacex"
    actor.alerted=true;actor.last_seen=game.player.position
   game.controls.right_id=2;game.controls.aiming=Vector2.RIGHT
  elif stage==2:
   game.controls.reset();game.view.toggle_map()
  else:
   process_frame.disconnect(sample)
   print("STREAM crossed_chunks=",traversed.size()," max_slice_us=",game.level.max_stream_slice_us," max_step_us=",game.level.max_stream_step_us," max_publish_us=",game.level.max_publish_us)
   print("STATE ",game.strategy.state.validate())
   game.sound.muted=true
   game.queue_free()
   finish.call_deferred()
   return
 if stage==0:
  game.player.position=start+Vector2(850.0*elapsed,0)
  traversed[Vector2i(game.player.position/800)]=true
 if previous_us>0 and fmod(elapsed,6.0)>.75:
  samples.append((now-previous_us)/1000.0)
  max_calls=maxi(max_calls,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
  max_objects=maxi(max_objects,int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
 previous_us=now

func report():
 if samples.is_empty():return
 samples.sort()
 print("PROFILE ",["traversal","combat","map"][stage]," frames=",samples.size(),
  " median_ms=",samples[samples.size()/2],
  " p95_ms=",samples[mini(samples.size()-1,int(samples.size()*.95))],
  " p99_ms=",samples[mini(samples.size()-1,int(samples.size()*.99))],
  " draw_calls=",max_calls," nodes=",max_objects,
  " static_bytes=",Performance.get_monitor(Performance.MEMORY_STATIC))

func finish():
 await process_frame
 await process_frame
 quit()
