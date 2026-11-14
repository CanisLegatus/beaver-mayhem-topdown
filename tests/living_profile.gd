extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
var elapsed=0.0
var frames=0
var last=0
var times=[]
var physics=[]
var max_actors=0
var max_vehicles=0
var max_nodes=0
var max_draw_calls=0
var max_collision_pairs=0
var max_projectiles=0
var process_times=[]
var last_move=-1
var duration=120.0
var stage_duration=15.0
func _initialize():call_deferred("start")
func start():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--duration="):duration=maxf(8,float(arg.trim_prefix("--duration=")));stage_duration=duration/8
 root.size=Vector2i(540,960);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true;game.player.hp=10000000;game.player.max_hp=10000000
 for r in game.strategy.state.leaders.records.values():r.hp=100000
 if "--low" in OS.get_cmdline_user_args():game.low_quality=true
 last=Time.get_ticks_usec();process_frame.connect(sample)
func sample():
 var now=Time.get_ticks_usec();var wall=(now-last)/1000.0;last=now;var dt=root.get_process_delta_time();elapsed+=dt;frames+=1
 var stage=int(elapsed/stage_duration)
 if stage!=last_move:
  last_move=stage
  var leaders=game.strategy.state.leaders.records
  var centers=[Vector2(2800,11600),leaders.elder.position+Vector2(150,0),leaders.raskolnikov.position+Vector2(150,0),leaders.musk.position+Vector2(150,0)]
  game.player.position=centers[stage%centers.size()];game.level.stream_at(game.player.position,true);game.camera.reset_smoothing()
  var s=game.strategy.state;var zone=s.key(Vector2i(game.player.position/800));s.report_attack(zone,game.player.position)
  s.security.assault(zone,game.player.position)
  game.resume()
 game.controls.right_id=2;game.controls.aiming=Vector2.from_angle(elapsed)
 if elapsed>minf(5,duration*.1):
  process_times.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000);times.append(wall);physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000)
 max_actors=maxi(max_actors,game.level.enemy_count());max_vehicles=maxi(max_vehicles,game.strategy.vehicle_nodes.size());max_nodes=maxi(max_nodes,Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
 max_draw_calls=maxi(max_draw_calls,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME));max_collision_pairs=maxi(max_collision_pairs,Performance.get_monitor(Performance.PHYSICS_2D_COLLISION_PAIRS));max_projectiles=maxi(max_projectiles,game.shots.get_child_count())
 if elapsed>=duration:
  process_frame.disconnect(sample);times.sort();physics.sort();process_times.sort()
  print("LIVING_PROFILE renderer=",RenderingServer.get_video_adapter_name()," simulated_seconds=",elapsed," frames=",frames," wall_frame_ms_median=",times[times.size()/2]," wall_frame_ms_p95=",times[int(times.size()*.95)]," physics_ms_p95=",physics[int(physics.size()*.95)]," process_ms_p95=",process_times[int(process_times.size()*.95)]," max_draw_calls=",max_draw_calls," max_collision_pairs=",max_collision_pairs," max_projectiles=",max_projectiles," max_actors=",max_actors," max_vehicles=",max_vehicles," max_nodes=",max_nodes," static_memory=",Performance.get_monitor(Performance.MEMORY_STATIC)," state_errors=",game.strategy.state.validate())
  game.mode="menu";game.atmosphere.set_process(false)
  for player in [game.sound.music_player,game.atmosphere.ambient]:
   if is_instance_valid(player):player.stream_paused=false;player.stop();player.stream=null
  call_deferred("finish")
func finish():
 await create_timer(.25).timeout
 game.queue_free();await process_frame;await process_frame;quit()
