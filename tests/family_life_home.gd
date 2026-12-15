extends SceneTree
const FieldTap=preload("res://tests/field_hud_tap.gd")
const ActivityAwait=preload("res://tests/activity_await.gd")

const Game=preload("res://scripts/game.gd")
var failures:=0
var checks:=0

func _initialize()->void:
 _run.call_deferred()

func _check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL family life: ",label)

func _run()->void:
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 game.interact()
 var home=game.home_room
 if home==null:
  _check(false,"real house entry");quit(1);return
 home.avatar=home.kitchen_interaction_point()
 await process_frame;await process_frame
 await FieldTap.tap(game.view.hud.interact)
 _check(is_instance_valid(game.activity_veil),"loading state is cancellable before mounting")
 var loading_macro:float=game.strategy.state.time
 var loading_exterior:float=game.elapsed
 game._process(.55)
 _check(game.strategy.state.time>loading_macro and game.elapsed==loading_exterior and game.mode=="activity_loading","activity preloader advances only macro time")
 game._cancel_activity_load()
 await process_frame;await process_frame
 _check(game.mode=="home" and not home.suspended and game.kitchen_room==null and game.activity_veil==null,"cancel restores current home without loading the scene")
 var outside:float=game.elapsed
 var macro_before:float=game.strategy.state.time
 var balance:int=game.money
 var flows=[
  ["kitchen","kitchen_interaction_point","Готовить"],
  ["billiards","billiards_interaction_point","Играть в бильярд"],
  ["chess","chess_interaction_point","Сесть за шахматы"],
  ["go","go_interaction_point","Сесть за го"],
  ["twenty_one","twenty_one_interaction_point","Сесть за «21»"],
  ["kitchen","kitchen_interaction_point","Готовить"],
 ]
 for flow in flows:
  var id:String=flow[0]
  var approach:Vector2=home.call(flow[1])
  _check(approach.is_finite(),id+" is reachable in the unified layout")
  if not approach.is_finite():continue
  home.avatar=approach
  await process_frame;await process_frame
  var action:Button=game.view.hud.interact
  _check(action.is_visible_in_tree() and action.text=="E · "+flow[2],id+" shows the exact shared HUD action")
  await FieldTap.tap(action)
  _check(game.mode=="activity_loading" and is_instance_valid(game.activity_veil) and game.get(id+"_room")==null,id+" displays the preloader before building the 3D scene")
  await ActivityAwait.mounted(game,id+"_room")
  var room:Control=game.get(id+"_room")
  _check(room!=null and game.mode==id and home.suspended,id+" opens with the house suspended")
  if room==null or game.mode!=id:
   quit(1);return
  var before:float=game.strategy.state.time
  await create_timer(.57).timeout
  _check(game.elapsed==outside and game.money==balance and not game.world.visible,id+" freezes exterior time/rendering, no fee on entrance")
  _check(game.strategy.state.time>before,id+" continues the macro world through the entire activity")
  if id=="chess":game._return_from_chess()
  elif id=="go":game._return_from_go()
  elif id=="twenty_one":game._return_from_twenty_one()
  else:room.cancel()
  await process_frame;await process_frame
  _check(game.mode=="home" and not home.suspended and home.visible and game.get(id+"_room")==null,id+" returns to the same house")
  if game.mode!="home":
   quit(1);return
 _check(game.elapsed==outside and not game.simulating() and game.strategy.state.time>macro_before,"no exterior ticks but macro time advances across all five activities")
 game.queue_free()
 await process_frame
 print("Family Life unified home: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
