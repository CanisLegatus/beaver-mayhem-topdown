extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
var age=0.0
var samples=[]
var process_times=[]
var physics_times=[]
var count=0
var last_frame_us=0
func _initialize():call_deferred("start")
func start():
 game=Game.new();root.add_child(game);game.start_level(42);game.view.panel.hide()
 game.low_quality=OS.get_cmdline_user_args().has("--low");game.atmosphere.refresh=0
 var pos=Vector2(6000,6000);game.player.position=pos;game.level.stream_at(pos,true);game.camera.reset_smoothing()
 for actor in game.level.active_enemies:
  if is_instance_valid(actor):actor.queue_free()
 game.level.active_enemies=[]
 # Benchmark fixture HP only: keep stress running despite real high-damage attacks.
 # This is not a normal gameplay or survival test.
 game.player.hp=100000;game.player.max_hp=100000
 for i in range(64):
  var a=game.create_enemy(("musk" if i%16==0 else "engineer" if i%3==0 else "lumberjack"),pos+Vector2.from_angle(i*TAU/64)*(190+i%4*45))
  a.alerted=true;a.last_seen=pos;game.level.active_enemies.append(a)
 game.sound.muted=true
 process_frame.connect(sample)
func sample():
 var now=Time.get_ticks_usec()
 var dt=(now-last_frame_us)/1000000.0 if last_frame_us>0 else root.get_process_delta_time()
 last_frame_us=now;age+=dt;count+=1
 game.controls.right_id=1;game.controls.aiming=Vector2.from_angle(age*1.4)
 if age>2:
  samples.append(dt*1000);process_times.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000);physics_times.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000)
 if age>15:
  process_frame.disconnect(sample);samples.sort();process_times.sort();physics_times.sort()
  print("QUALITY=",("LOW" if game.low_quality else "HIGH")," framebuffer=",root.size," logical_viewport=",game.get_viewport_rect().size," LINUX GRAPHICAL STRESS: 64 initial live enemies + bounded abilities, rain, shadows and rockets; wall_frame_ms_median=",samples[samples.size()/2]," wall_frame_ms_p95=",samples[int(samples.size()*.95)]," process_ms_p95=",process_times[int(process_times.size()*.95)]," physics_ms_p95=",physics_times[int(physics_times.size()*.95)]," fps=",Engine.get_frames_per_second()," fields=",game.fields.get_child_count()," population=",game.level.enemy_count()," nodes=",Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
  game.queue_free();call_deferred("finish")
func finish():
 await create_timer(.6).timeout;quit()
