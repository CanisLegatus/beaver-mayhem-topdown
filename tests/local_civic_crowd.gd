extends SceneTree
const Game=preload("res://scripts/game.gd")
const Crowd=preload("res://scripts/strategy/local_crowd.gd")
var checks:=0
var bad:=0
var game
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,label:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL civic crowd: ",label)
func _run()->void:
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume()
 var crowd=game.strategy.local_crowd
 var city=game.level.model.civilians
 var people:Dictionary=game.level.model.investigation.people
 var residents:=people.values().filter(func(row):return city.nominal_household(row))
 _check(not residents.is_empty(),"real generated households supplied")
 if residents.is_empty():quit(1);return
 var sample:Dictionary=residents[0]
 var house:String=sample.home_building
 var named:=sample.duplicate(true);named.id="witness-specific"
 _check(not city.nominal_household(named),"authored case identity remains persistent")
 named=sample.duplicate(true);named.name="Агафья"
 _check(not city.nominal_household(named),"authored name on citizen slot remains persistent")
 named=sample.duplicate(true);named.talked=["question"]
 _check(not city.nominal_household(named),"legacy interviewed resident remains persistent")
 _check(Crowd.target_count({"population_density":.35},50)<Crowd.target_count({"population_density":1.5},50),"per-sector override changes local population")
 _check(Crowd.target_count({"population_density":1.5},390)==0,"dusk no longer emits pedestrians")
 _check(Crowd.target_count({"population_density":0.0},50)==0,"empty sector has none")
 game.strategy.state.time=50
 _check(city.current_home(sample,game.strategy.state).is_empty(),"daytime room is not falsely occupied")
 game.strategy.state.time=420
 _check(city.current_home(sample,game.strategy.state)==house and not city.home_occupants(house,game.strategy.state).is_empty(),"night room assigned occupants with no walking sim")
 game.strategy.state.time=50
 var choose:Vector2=city.door(city.buildings[house])
 var populated:=false
 for i in range(10):
  var row:Dictionary=residents[posmod(i*9,residents.size())]
  choose=city.door(city.buildings[row.home_building])
  game.player.position=choose
  game.level.stream_at(choose,true)
  game.camera.reset_smoothing();game.camera.force_update_scroll()
  var center_cell:=Vector2i((choose/800.0).floor())
  var territory:Dictionary=game.strategy.state.territories[game.strategy.state.key(center_cell)]
  territory["population_density"]=1.0
  var view:=Rect2(choose-Vector2(350,240),Vector2(700,480))
  for j in range(22):crowd.maintain(choose,view)
  if not crowd.people.is_empty():
   populated=true
   for entry:Dictionary in crowd.people:
    _check(str(entry.actor.case_id).is_empty() and not view.has_point(entry.actor.position),"spawn is disposable and offscreen")
   break
 _check(populated,"real generated roads spawn a local crowd")
 if populated:
  var spawned:int=crowd.spawns
  var row:Dictionary=crowd.people[0]
  var initial:Vector2=row.actor.position
  for i in range(48):crowd._process(.03)
  _check(initial.distance_to(row.actor.position)>3,"walker progresses through world frames")
  game.strategy.state.time=380
  crowd._process(.05)
  _check(row.returning and row.target==city.door(city.buildings[row.home]),"evening walker goes to a real doorway")
  row.actor.position=row.target
  crowd.maintain(choose,Rect2(choose-Vector2.ONE*100,Vector2.ONE*200))
  _check(row.actor.is_queued_for_deletion() and crowd.spawns==spawned,"doorway removes local actor and dusk does not respawn")
  _check(not people.has("citizen-extra-0"),"temporary actor never enters investigation save data")
 var patrol_times:=0
 for tick in range(60):
  if Crowd.patrol_window("cap-test",tick*20.0):patrol_times+=1
 _check(patrol_times>0 and patrol_times<18,"idle patrol has rare seeded appearance windows")
 game.queue_free();await process_frame
 print("Local civic crowd: ",checks," checks, ",bad," failures.")
 quit(1 if bad>0 else 0)
