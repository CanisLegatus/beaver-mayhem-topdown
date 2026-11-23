extends SceneTree

const Game=preload("res://scripts/game.gd")
const Data=preload("res://scripts/world/world_data.gd")
const LiveMap=preload("res://scripts/strategy/live_map.gd")
var selections=[]
const SaveStore=preload("res://scripts/investigation/save_store.gd")
var failures=0
var game

func _initialize():
 call_deferred("run")

func check(ok:bool,message:String):
 if ok:print("PASS ",message)
 else:
  failures+=1
  push_error("FAIL "+message)

func run():
 var layouts={}
 for seed_value in [7,8,42,195]:
  var model=Data.new();model.generate(seed_value,2)
  layouts[str(model.owners)]=true
  check(model.chunks.size()==529 and model.bases.size()==49,"expanded layout seed %d"%seed_value)
  var ring=0
  for cell in model.chunks:
   if model.province(cell)=="frontier":ring+=1
  check(ring==88 and model.owner_at(Vector2i.ZERO)=="neutral","complete neutral ring seed %d"%seed_value)
  var curve=model.road_curve(Vector2i(7,7),Vector2i(7,8))
  var reverse=model.road_curve(Vector2i(7,8),Vector2i(7,7));reverse.reverse()
  var joined=true
  for i in range(curve.size()):joined=joined and curve[i].is_equal_approx(reverse[i])
  check(joined,"curve matches both halves seed %d"%seed_value)
  var strategy=preload("res://scripts/strategy/world_state.gd").new();strategy.setup(model)
  check(strategy.validate().is_empty(),"initial strategy invariants seed %d: %s"%[seed_value,str(strategy.validate())])
  var start=strategy.logistics.nearest(model.spawn)
  check(strategy.logistics.reachable(start,"").size()==strategy.logistics.points.size(),"connected road network seed %d"%seed_value)
 check(layouts.size()==4,"seed changes initial faction layout")
 game=Game.new();root.add_child(game);game.start_level(42,2);game.resume()
 game.sound.muted=true
 var model=game.level.model
 var s=game.strategy.state
 var t=s.territories["zone-0-0"]
 game.player.position=t.control
 s.report_attack(t.id,t.control)
 for i in range(70):s.advance_defense(.5)
 check(not t.reserve_alert,"one player firing does not open reserve alert")
 s.patrol_loss(t.id,"player");s.patrol_loss(t.id,"player")
 check(not t.reserve_alert,"two of nine defenders remain below threshold")
 s.patrol_loss(t.id,"player")
 check(t.reserve_alert,"three of nine defenders open reserve alert")
 var hostile_shot=game.launch(game.player.position,Vector2.RIGHT,"axe",false)
 check(hostile_shot.max_distance>600 and hostile_shot.max_distance<4000,"ordinary hostile shot range uses viewport width")
 var engineer=game.create_enemy("engineer",game.player.position+Vector2(20,100))
 var turret=game.fields.spawn("turret",engineer.position,engineer)
 check(turret.lifetime==INF and engineer.abilities.deployed(),"turret has no fixed expiry and locks further deployment")
 check(engineer.abilities.engineer_angles()==[0.0],"deployed engineer can only fire a single blueprint")
 game.player.position+=Vector2(900,0)
 turret._physics_process(6.0)
 check(not turret.is_queued_for_deletion(),"turret survives a short absence")
 turret._physics_process(6.1)
 check(turret.is_queued_for_deletion() and not engineer.abilities.deployed(),"abandoned turret expires and frees ability")
 var map=LiveMap.new()
 map.setup(game,func(id):selections.append(id))
 root.add_child(map)
 touch(map,0,Vector2(150,200),true)
 touch(map,1,Vector2(250,200),true)
 drag(map,1,Vector2(375,200))
 touch(map,1,Vector2(375,200),false)
 touch(map,0,Vector2(150,200),false)
 check(map.zoom>2.0 and selections.is_empty(),"pinch scales without selecting")
 var offset_before=map.offset
 touch(map,0,Vector2(200,200),true)
 drag(map,0,Vector2(230,225))
 touch(map,0,Vector2(230,225),false)
 check(map.offset!=offset_before and selections.is_empty(),"single-finger drag pans without selecting")
 touch(map,0,Vector2(210,210),true)
 touch(map,0,Vector2(210,210),false)
 check(selections.size()==1,"short touch selects after zoom")
 map.queue_free()
 var path="user://expanded-world-test.dat"
 var store=SaveStore.new()
 check(store.save_game(game,path)==OK and store.load_game(game,path)==OK and game.level.model.generation==2,"expanded save reloads its generator")
 game.start_level(42,1)
 check(store.save_game(game,path)==OK and store.load_game(game,path)==OK and game.level.model.generation==1,"legacy geometry reloads using 16x16")
 DirAccess.remove_absolute(path)
 game.queue_free()
 await process_frame
 await process_frame
 quit(1 if failures else 0)

func touch(map,index:int,pos:Vector2,pressed:bool):
 var event=InputEventScreenTouch.new()
 event.index=index;event.position=pos;event.pressed=pressed
 map._gui_input(event)

func drag(map,index:int,pos:Vector2):
 var event=InputEventScreenDrag.new()
 event.index=index;event.position=pos
 map._gui_input(event)
