extends SceneTree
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
 home.kitchen_button.pressed.emit()
 _check(is_instance_valid(game.activity_veil),"loading state is cancellable before mounting")
 game._cancel_activity_load()
 await process_frame;await process_frame
 _check(game.mode=="home" and not home.suspended and game.kitchen_room==null and game.activity_veil==null,"cancel restores current home without loading the scene")
 var outside:float=game.elapsed
 var balance:int=game.money
 var flows=[
  ["kitchen","kitchen_interaction_point","kitchen_button"],
  ["billiards","billiards_interaction_point","billiards_button"],
  ["chess","chess_interaction_point","chess_button"],
  ["go","go_interaction_point","go_button"],
  ["twenty_one","twenty_one_interaction_point","twenty_one_button"],
  ["kitchen","kitchen_interaction_point","kitchen_button"],
 ]
 for flow in flows:
  var id:String=flow[0]
  var approach:Vector2=home.call(flow[1])
  _check(approach.is_finite(),id+" is reachable in the unified layout")
  if not approach.is_finite():continue
  home.avatar=approach
  await process_frame;await process_frame
  var button:Button=home.get(flow[2])
  _check(button.visible,id+" shows its action")
  button.pressed.emit()
  _check(game.mode=="activity_loading" and is_instance_valid(game.activity_veil) and game.get(id+"_room")==null,id+" displays the preloader before building the 3D scene")
  await ActivityAwait.mounted(game,id+"_room")
  var room:Control=game.get(id+"_room")
  _check(room!=null and game.mode==id and home.suspended,id+" opens with the house suspended")
  if room==null or game.mode!=id:
   quit(1);return
  _check(game.elapsed==outside and game.money==balance,id+" pauses the world, no fee on entrance")
  if id=="chess":game._return_from_chess()
  elif id=="go":game._return_from_go()
  elif id=="twenty_one":game._return_from_twenty_one()
  else:room.cancel()
  await process_frame;await process_frame
  _check(game.mode=="home" and not home.suspended and home.visible and game.get(id+"_room")==null,id+" returns to the same house")
  if game.mode!="home":
   quit(1);return
 _check(game.elapsed==outside and not game.simulating(),"no exterior ticks across all five activities")
 game.queue_free()
 await process_frame
 print("Family Life unified home: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
