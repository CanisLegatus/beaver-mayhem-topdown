extends SceneTree

const Game=preload("res://scripts/game.gd")
const Background=preload("res://scripts/strategy/runtime_background.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
var failures=0
var checks=0

func _initialize():call_deferred("run")

func check(ok:bool,message:String):
 checks+=1
 if not ok:failures+=1;push_error("FAIL "+message)

func probe_budget():
 var schedule=Background.new()
 var clock=[0]
 var observed=[]
 var lanes:Array[Callable]=[]
 var lane_limits=[650,650,650,650,650,650,650]
 for i in range(7):
  lanes.append(func(deadline:int):
   observed.append([i,clock[0],deadline])
   clock[0]+=600
  )
 schedule.now=func():return clock[0]
 schedule.pump(lanes,lane_limits,0)
 check(observed.is_empty(),"an exhausted frame never starts a background task")
 for i in range(7):
  var stop=clock[0]+1000
  var prior=observed.size()
  schedule.pump(lanes,lane_limits,stop)
  check(observed.size()==prior+2,"two tasks fit a saturated frame with one non-preemptible tail")
  check(observed.back()[2]==stop,"the second lane inherits the same absolute deadline")
  check(observed[prior][2]==observed[prior][1]+650,"the first lane preserves its own smaller limit")
 check(observed.map(func(info):return info[0])==[0,1,2,3,4,5,6,0,1,2,3,4,5,6],"a saturated queue cannot starve any other lane")

func run():
 probe_budget()
 var game=Game.new()
 root.add_child(game)
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 game.set_immortal(true)
 game.set_process(false)
 game.player.set_physics_process(false)
 var runtime=game.strategy
 runtime.set_process(false)
 var state=runtime.state
 var home=state.territories["zone-2-0"]
 var destination=state.territories["zone-2-1"]
 game.player.position=home.control
 game.level.stream_at(home.control,true)
 runtime.update_presence()
 check(not runtime.soldiers.is_empty(),"real Godot scene materializes soldiers")
 if not runtime.soldiers.is_empty():
  var actor=runtime.soldiers.values()[0]
  actor.set_physics_process(false)
  var record=runtime.soldier_records[actor.strategic_id]
  var last_position=record.position
  actor.position+=Vector2(7,3)
  runtime.clock=1.0;runtime.strategic_clock=0.0
  for i in range(12):runtime._process(.016)
  check(record.position==last_position and runtime.live_position(record)==actor.position,"idle frames do not copy all soldier poses; gameplay/UI can obtain live position")
  actor.damage(1)
  check(record.hp==actor.hp,"physical damage updates the strategic record in the same frame")
  runtime._process(.5)
  check(record.position==actor.position and record.get("physical",false),"strategic boundary has the current pose, wounds, and locality")
  actor.position+=Vector2(3,2)
  actor.slow_time=.77
  var file_path="user://runtime-loop-test.dat"
  check(Save.new().save_game(game,file_path)==OK,"the real save entry point still serializes live state")
  check(record.position==actor.position and is_equal_approx(record.get("slow_time",0.0),.77),"save flush includes changed pose and full status outside the world tick")
  if FileAccess.file_exists(file_path):DirAccess.remove_absolute(file_path)
  actor.last_attacker="player"
  actor.damage(actor.hp)
  check(actor.dead and not runtime.soldiers.has(actor.strategic_id),"death removes the actor immediately, without a background slice")
 game.player.aim=Vector2.LEFT
 game.particles.clear();game.explosions.clear();game.coins.clear()
 game.redraw_effects()
 check(not game.effects_drawn and game.aim_indicator.visible and game.aim_indicator.position==game.player.position+Vector2.LEFT*100,"idle aim feedback no longer depends on rebuilding the effects canvas")
 game.impact(game.player.position)
 game.redraw_effects()
 check(game.effects_drawn,"a real hit marks the effect layer active")
 game._process(.41)
 check(not game.effects_drawn and game.explosions.is_empty(),"expired last effect clears the canvas and stops continuous redraw")
 game.show_screen("paused");game.redraw_effects()
 check(not game.aim_indicator.visible,"aim marker is hidden outside active play")
 game.resume()
 state.report_attack(destination.id,destination.control)
 state.open_reserve_alert(destination)
 state.request_reserves(destination,"spacex",destination.militia.size(),20,"",true)
 check(not state.pending_reserves.is_empty(),"reinforcement request enters the live scheduler")
 var timeout=Time.get_ticks_msec()+5000
 while not state.pending_reserves.is_empty() and Time.get_ticks_msec()<timeout:
  runtime._process(.016)
  await process_frame
 check(state.pending_reserves.is_empty() and not state.operations.is_empty(),"shared lanes dispatch a real reserve convoy")
 state.accumulator=state.tick_interval-1
 runtime.supply_prepare_pending=true
 timeout=Time.get_ticks_msec()+5000
 while not state.logistics.batch_jobs.ready("supply") and Time.get_ticks_msec()<timeout:
  runtime._process(0.0)
  await process_frame
 check(state.logistics.batch_jobs.ready("supply"),"shared supply lane prefetched route connectivity before the economy tick")
 runtime._process(1.0)
 check(not state.logistics.batch_jobs.tasks.has("supply"),"ready supply is consumed on the economy boundary, not one frame later")
 check(state.validate().is_empty(),"real world invariants hold after background and strategic work")
 print("RUNTIME_LOOP checks=",checks," failures=",failures)
 game.queue_free()
 await process_frame
 await process_frame
 quit(failures)
