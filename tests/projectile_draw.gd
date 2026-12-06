extends SceneTree

const Game=preload("res://scripts/game.gd")
const STEP=1.0/60.0
const ROAD=Vector2(2800,11600)
var game
var draws={}
var failures=0
var checks=0

func _initialize():run.call_deferred()

func check(ok:bool,message:String):
 checks+=1
 if ok:print("PASS ",message)
 else:failures+=1;push_error("FAIL "+message)

func canvas_frame():
 # CanvasItem dispatches queued _draw calls deferred, even with no GPU.
 await process_frame
 await process_frame

func launch_at(kind:String,pos:Vector2):
 var shot=game.launch(pos,Vector2.RIGHT,kind,kind=="log","",null,false)
 if shot==null:return null
 shot.set_physics_process(false)
 draws[kind]=0
 shot.draw.connect(func():draws[kind]+=1)
 return shot

func run():
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.resume()
 game.sound.muted=true;game.immortal=true
 game.strategy.set_process(false);game.strategy.set_physics_process(false)
 game.level.set_process(false)
 game.player.set_physics_process(false)
 game.player.position=ROAD;game.camera.reset_smoothing();game.level.stream_at(ROAD,true)
 for actor in game.combatants:actor.set_physics_process(false)
 await canvas_frame()
 var log_shot=launch_at("log",ROAD+Vector2(42,0))
 var mist_shot=launch_at("mist",ROAD+Vector2(42,-30))
 var axe=launch_at("axe",ROAD+Vector2(42,30))
 var blueprint=launch_at("blueprint",ROAD+Vector2(60,0))
 var rocket=launch_at("rocket",ROAD+Vector2(42,12))
 var shots=[log_shot,mist_shot,axe,blueprint,rocket]
 check(not shots.has(null),"gameplay launch creates all five projectile visuals")
 if shots.has(null):
  game.queue_free();await canvas_frame();quit(failures);return
 await canvas_frame()
 check(draws.values()==[1,1,1,1,1],"each projectile submits one initial draw")
 for i in range(5):
  for shot in shots:
   if is_instance_valid(shot):shot._projectile_step(STEP)
  await canvas_frame()
 check(is_instance_valid(log_shot) and log_shot.position.is_equal_approx(ROAD+Vector2(42+60,0)),"ordinary log still travels 12 units per step")
 check(draws.log==1 and draws.mist==1 and draws.rocket==1,"ordinary log, mist and unignited rocket retain draw commands over five steps")
 check(draws.axe==6 and draws.blueprint==6,"axe spin and blueprint flutter remain animated")
 game.debug_hitboxes=true
 if is_instance_valid(log_shot):log_shot._projectile_step(STEP)
 await canvas_frame()
 check(draws.log==2,"debug hitbox invalidates cached log drawing once")
 if is_instance_valid(log_shot):log_shot._projectile_step(STEP)
 await canvas_frame()
 check(draws.log==2,"an unchanged debug line does not rebuild every step")
 game.debug_hitboxes=false
 if is_instance_valid(log_shot):log_shot._projectile_step(STEP)
 await canvas_frame()
 check(draws.log==3,"switching off debug clears the line")
 # Reflect through the same tactics method called by a physical log hit.
 var lumberjack=game.create_enemy("lumberjack",ROAD+Vector2(230,0))
 lumberjack.set_physics_process(false);lumberjack.tactics.reflect_window=.25;lumberjack.tactics.reflect_clock=0.0
 var reflected_ok=is_instance_valid(log_shot) and lumberjack.tactics.reflect(log_shot)
 await canvas_frame()
 check(reflected_ok and log_shot.reflected and not log_shot.friendly and log_shot.direction.is_equal_approx(Vector2.LEFT) and draws.log==4,"reflection updates drawing even before the next flight step")
 if is_instance_valid(log_shot):log_shot._projectile_step(STEP)
 await canvas_frame()
 check(draws.log==4,"reflected log retains its aura while travelling")
 if is_instance_valid(rocket):rocket.age=.12;rocket._projectile_step(STEP)
 await canvas_frame()
 check(is_instance_valid(rocket) and rocket.phase==1 and draws.rocket==2,"ignition adds the rocket exhaust")
 if is_instance_valid(rocket):rocket._projectile_step(STEP)
 await canvas_frame()
 check(draws.rocket==3,"ignited exhaust continues animating")
 print("PROJECTILE_DRAW checks=",checks," failures=",failures)
 game.queue_free();await canvas_frame();quit(failures)
