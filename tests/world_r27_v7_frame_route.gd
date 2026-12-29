extends SceneTree
# Headless frame intervals only: no physical Android present/GPU claim.
const Game=preload("res://scripts/game.gd")
func _initialize():run.call_deferred()
func stats(s:Array)->Array:
 var a=s.duplicate();a.sort()
 return [a[ceili(.5*a.size())-1],a[ceili(.95*a.size())-1],a[ceili(.99*a.size())-1],a[ceili(.999*a.size())-1],a[-1]]
func run():
 if "--district-identity-v7" not in OS.get_cmdline_user_args():quit(2);return
 var g=Game.new();root.add_child(g)
 var deadline=Time.get_ticks_msec()+120000
 while not is_instance_valid(g.player) and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):quit(1);return
 g.resume();g.set_immortal(true);g.sound.muted=true
 for n in 60:await process_frame
 var at:Vector2=g.player.position
 var frame=[];var cpu=[];var physics=[];var over=[0,0,0];var tick=Engine.get_physics_frames();var last=Time.get_ticks_usec()
 var dirs=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]
 for f in 1200:
  g.controls.left_id=1;g.controls.movement=dirs[((Engine.get_physics_frames()-tick)/90)%4]
  await process_frame
  var now=Time.get_ticks_usec();var ms=(now-last)/1000.;last=now;frame.append(ms)
  cpu.append(1000.*Performance.get_monitor(Performance.TIME_PROCESS));physics.append(1000.*Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
  if ms>16.67:over[0]+=1
  if ms>33.33:over[1]+=1
  if ms>50.:over[2]+=1
 print("R27V7WALK start=",at," end=",g.player.position," n=",frame.size()," wall_ms p50/p95/p99/p999/max=",stats(frame)," above_16.67/33.33/50=",over," engine_CPU_ms=",stats(cpu)," physics_ms=",stats(physics)," engine_static_MiB=",Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.)
 g.queue_free();await process_frame;await process_frame;quit()
