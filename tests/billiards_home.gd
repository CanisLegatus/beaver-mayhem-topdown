extends SceneTree
const ActivityAwait=preload("res://tests/activity_await.gd")

const Game=preload("res://scripts/game.gd")
const Physics=preload("res://scripts/billiards/physics.gd")
var n:=0
var failed:=0

func _initialize()->void:
 _run.call_deferred()

func check(ok:bool,label:String)->void:
 n+=1
 if not ok:
  failed+=1
  printerr("FAIL billiards home: ",label)

func wait_for(pred:Callable,ms:int)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await physics_frame
 return pred.call()

func _run()->void:
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1);game.resume();game.sound.muted=true
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 game.interact()
 if game.home_room==null:
  check(false,"real house entry");quit(1);return
 var house=game.home_room
 var seat:Vector2=house.billiards_interaction_point()
 check(seat.is_finite() and house.billiards_item.id=="billiards_table","starter placement has genuine walkable seat against the billiards table")
 house.avatar=seat
 house.interact()
 await ActivityAwait.mounted(game,"billiards_room")
 if game.billiards_room==null:
  check(false,"real table opens billiards");quit(1);return
 var room=game.billiards_room
 var cam:Camera3D=room.stage.camera
 check(room.stage.camera is Camera3D and room.sub.own_world_3d and house.suspended,"first-person 3D and house paused")
 var outdoor:float=game.elapsed
 check(room.table.balls.size()==16 and not room.active,"triangle and opening ball, no match by default")
 var funds:int=game.money
 room.play.pressed.emit()
 check(not room.active and funds==int(game.money),"unfunded player cannot start")
 game.money=100
 room.play.pressed.emit()
 check(room.active and room.held==5 and int(game.money)==95,"lobby debits a single in-game stake")
 var stage=room.stage
 var walk_before:Vector2=Vector2(stage.player.position.x,stage.player.position.z)
 for i in 12:
  stage.walk(Vector2.RIGHT,Vector2.ZERO,1.0/60)
  await physics_frame
 var walk_after:Vector2=Vector2(stage.player.position.x,stage.player.position.z)
 check(walk_after.distance_to(walk_before)>.10,"camera physically walks with the cue")
 var spot:Vector2=room.table.ball(0).position
 stage.player.position=Vector3(spot.x,stage.player.position.y,spot.y+.85)
 await physics_frame
 room.address_button.pressed.emit()
 check(room.addressed and stage.view_camera()!=cam,"address cue camera opens only at ball reach")
 var front:Vector2=Physics.RACK_APEX
 room.aim=(front-spot).normalized()
 room.power.value=.92
 room.shoot.pressed.emit()
 check(not room.pending_hit.is_empty() and not room.table.moving(),"cue has a physical strike timing, not instant ball movement")
 check(await wait_for(func():return room.shot_live and room.table.moving(),1200),"button sends real cue impulse")
 check(await wait_for(func():return not room.rules.opening,15000),"opening shot adjudicates after physical rest")
 check(room.table.balls.any(func(b):return int(b.id)>0 and Vector2(b.position).distance_to(front)>.3),"rack actually breaks apart")
 if not room.shot_live and room.pending_hit.is_empty():
  # Explicitly exercise the matching live route for the AI even when the
  # opening position awarded the player another turn.
  room.rules.turn=1
  room.opponent_time=.02
 check(await wait_for(func():return room.shot_live and room.table.moving(),6000),"opponent chooses and plays a real moving shot through the same solver")
 check(game.elapsed==outdoor and not game.simulating(),"no outdoor progress during the match")
 room.cancel()
 check(room.hold_prompt.visible and game.billiards_room==room,"leaving a wager has a confirmation")
 room._leave()
 await process_frame;await process_frame
 check(game.mode=="home" and not house.suspended and house.visible and game.billiards_room==null,"returns to original home scene")
 check(game.money==95,"leaving a live match never refunds or double-debits")
 print("Billiards through the house: %d checks, %d failures."%[n,failed])
 quit(1 if failed>0 else 0)
