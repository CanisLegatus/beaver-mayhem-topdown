extends SceneTree
# Hold the roster fixed for the 45 s locomotion comparison only.
# local_civic_crowd.gd covers actual creation and retirement at dusk.
const Game=preload("res://scripts/game.gd")
var g
var failures:=0
var checks:=0
func check(ok:bool,what:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",what)
func _initialize():run.call_deferred()
func stats(samples:Array)->String:
 samples.sort()
 return "p50=%d p95=%d p99=%d max=%d us"%[samples[samples.size()/2],samples[floori(.95*samples.size())],samples[floori(.99*samples.size())],samples[-1]]
func run():
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true
 var crowd=g.strategy.local_crowd
 var city=g.level.model.civilians
 var people:Dictionary=g.level.model.investigation.people
 var residents:=people.values().filter(func(row):return city.nominal_household(row))
 g.strategy.state.time=50
 var choose:Vector2=city.door(city.buildings[residents[0].home_building])
 g.player.position=choose
 g.level.stream_at(choose,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 var cell:=Vector2i(choose/800.)
 var state=g.strategy.state
 var area=state.territories[state.key(cell)]
 area.population_density=1.0
 var view:=Rect2(choose-Vector2(350,240),Vector2(700,480))
 for j in 55:crowd.maintain(choose,view)
 print("Actors ",crowd.people.size()," center ",choose)
 check(crowd.people.size()==9,"constant nine walkers")
 if crowd.people.size()!=9:quit(1);return
 var samples:=[]
 var panic:=[]
 var starts:=[]
 var axes:=[]
 var moved:=[]
 var prev:=[]
 var turns:=0
 var corners:=0
 var aims:={}
 var progress:=0.
 var length:=0.
 var goals:=0
 for row in crowd.people:
  starts.append(row.actor.position);axes.append(Vector2.ZERO);moved.append(0.);prev.append(row.actor.position)
 crowd.clock=100.0
 for frame in 2700:
  var begin:=Time.get_ticks_usec()
  crowd._process(1./60.)
  samples.append(Time.get_ticks_usec()-begin)
  if frame%15!=0:continue
  for i in crowd.people.size():
   var row=crowd.people[i]
   var at:Vector2=row.actor.position
   var delta:Vector2=at-prev[i]
   if delta.length()>3.:
    var alignment:float=delta.normalized().dot(axes[i])
    if alignment<-.75:turns+=1
    elif axes[i]!=Vector2.ZERO and alignment<.55:corners+=1
    axes[i]=delta.normalized()
   moved[i]+=delta.length()
   prev[i]=at
   if not row.get("intent",{}).is_empty():aims[row.intent.key]=row.intent.kind
 for i in crowd.people.size():
  progress+=starts[i].distance_to(prev[i]);length+=moved[i]
  goals+=int(crowd.people[i].get("arrivals",0))
 print("45s × 9: ",stats(samples)," net ",roundi(progress)," path ",roundi(length)," backwards ",turns," bends ",corners," arrivals ",goals," unique intents ",aims.size())
 print(aims)
 check(progress>3000 and turns<35 and corners>=2,"progress, bends and no repeated shuttle")
 check(goals>0 and aims.size()>9,"arrival and new errands")
 # Same real player-shot entry even on the pre-fix comparison pass.
 var focus:Vector2=starts[0]
 var patch=[]
 for i in crowd.people.size():
  var row=crowd.people[i]
  row.actor.position=starts[i]
  if row.has("done"):row.done=false
  for k in 16:
   var p:Vector2=focus+Vector2.from_angle(k*TAU/16.)*(76.+14.*i)
   if not g.level.blocked(p,19.):row.actor.position=p;break
  patch.append(row.actor.position.distance_to(focus))
 g.player.position=focus
 var tick:=Time.get_ticks_usec()
 var shot=g.launch(focus,Vector2.LEFT,"log",true,"player",g.player)
 var launch:=Time.get_ticks_usec()-tick
 if shot:shot.queue_free()
 var scared:int=crowd.people.filter(func(r):return r.actor.afraid).size()
 for frame in 120:
  tick=Time.get_ticks_usec()
  crowd._process(1./60.)
  panic.append(Time.get_ticks_usec()-tick)
 var fled:=0
 for i in crowd.people.size():
  if crowd.people[i].actor.position.distance_to(focus)>patch[i]+60:fled+=1
 print("One shot ",launch," us; alert ",scared," fled ",fled,"; 2s response ",stats(panic))
 check(scared>=7 and fled>=6,"one shared alarm and real movement away from shot")
 # Benchmark another 128 isolated dispatches with the same nine listeners.
 # Keep destruction outside the timing and release slots before the next shot.
 # No hardware threshold: this checks sample validity, not Android performance.
 var dispatches:=[]
 for n in 128:
  for i in crowd.people.size():
   var listener=crowd.people[i]
   listener.actor.position=focus+Vector2.from_angle(i*TAU/9.)*(76.+14.*i)
   listener.actor.afraid=false
   listener.fear=0.
  var begin:=Time.get_ticks_usec()
  var sample=g.launch(focus,Vector2.LEFT,"log",true,"player",g.player)
  var elapsed:=Time.get_ticks_usec()-begin
  if sample:
   dispatches.append(elapsed)
   sample.free()
 print("128 independent launches × 9 listeners: ",stats(dispatches) if not dispatches.is_empty() else "none")
 check(dispatches.size()==128,"all timed shots are actual launches")
 for i in crowd.people.size():
  crowd.people[i].actor.position=starts[i]
  if crowd.people[i].has("done"):crowd.people[i].done=false


 # The benchmark's last shot is intentionally live. Freeze automatic
 # crowd ticks just for this fixture; advance the real crowd timer below
 # without depending on the machine's time between simulated touches.
 crowd.set_process(false)
 var row:Dictionary=crowd.people[0]
 var passerby:Node2D=row.actor
 await approach_passerby(passerby)
 var hud=g.view.hud
 var button:Button=hud.interact
 check(g.nearby_npc()==passerby and passerby.get("afraid") and row.fear>0.0,"last timed shot left the selected passerby frightened")
 check(button.visible and "ГОВОРИТЬ" in button.text,"live passerby action")
 await tap_passerby(button)
 check(g.mode=="playing" and g.merchant!=passerby and hud.talk_note.visible,"frightened target declines with an unavailable hint")

 # Let fear expire through the same simulation which handles flight.
 # Do not set afraid/fear or change the chosen actor to satisfy the tap.
 for frame in 360:
  if not passerby.get("afraid"):break
  crowd._process(1./60.)
 check(not passerby.get("afraid") and row.fear<=0.0,"same passerby recovers through the normal timer")
 await approach_passerby(passerby)
 check(g.nearby_npc()==passerby and button.visible and "ГОВОРИТЬ" in button.text,"same recovered passerby is the live HUD target")
 await tap_passerby(button)
 check(g.mode=="greet" and is_instance_valid(g.merchant) and g.merchant==passerby and g.merchant.role=="passerby","native touch opens street dialogue")
 print("Street mode ",g.mode)
 g.queue_free();await process_frame
 print("Civic observation: ",checks," checks, ",failures," failures")
 quit(1 if failures else 0)

func approach_passerby(passerby:Node2D)->void:
 var origin:=passerby.position
 for delta:Vector2 in [Vector2(4.,4.),Vector2(14.,0.),Vector2(-14.,0.),Vector2(0.,14.),Vector2(0.,-14.)]:
  g.player.position=origin+delta
  g.level.stream_at(g.player.position,true)
  if g.nearby_npc()==passerby:break
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await process_frame;await process_frame;await process_frame

func tap_passerby(button:Button)->void:
 var pos:=button.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.pressed=pressed;t.position=pos;root.push_input(t,true)
  await process_frame
