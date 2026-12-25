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

func _capture_table(name:String)->void:
 if not OS.get_cmdline_user_args().has("--capture") or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("/tmp/beaver-"+name+".png")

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
 check(room.sub.audio_listener_enable_3d and room.sub.msaa_3d!=Viewport.MSAA_DISABLED and Vector2(room.sub.size).distance_to(room.scene.get_global_rect().size*Vector2(root.size)/root.get_visible_rect().size)<2.,"full-resolution antialiased view with real isolated audio listener")
 check(stage.sounds.cue.bus==&"SFX" and stage.sounds.ball.bus==&"SFX","table impacts honor game SFX channel")
 var front:Vector2=Physics.RACK_APEX
 check(room.aim.dot((front-spot).normalized())>.999 and stage.ghost.visible,"first break automatically lines up with rack and shows the true imminent contact")
 room.overhead_button.pressed.emit()
 check(stage.view_camera()==stage.table_camera,"dedicated view shows the whole table from overhead")
 check(stage.table_camera.position.y<2.42 and stage.table_camera.position.y>stage.CLOTH,"table camera starts under opaque ceiling and lamps")
 check((stage.table_camera.cull_mask & stage.opponent.layers)==0 and (stage.camera.cull_mask & stage.opponent.layers)!=0,
  "spectator can't block overhead but remains in the walk view")
 await process_frame;await process_frame
 room._frame_overhead()
 var safe_box:Rect2=room.overhead_safe_rect()
 for pocket:Vector2 in stage.POCKETS:
  var pocket_px:Vector2=stage.table_camera.unproject_position(Vector3(pocket.x,stage.CLOTH,pocket.y))*room.size/Vector2(room.sub.size)
  check(safe_box.has_point(pocket_px),"real pocket is visible between heading and bottom controls")
 var wide:=SubViewport.new();wide.size=Vector2i(1280,540);wide.own_world_3d=true;root.add_child(wide)
 var wide_stage:Node3D=stage.get_script().new();wide.add_child(wide_stage)
 wide_stage.overhead(true);wide_stage.frame_overhead(.12,.65)
 var wide_safe:=Rect2(12,540*.12,1256,540*.53)
 for pocket:Vector2 in wide_stage.POCKETS:
  var pocket_px:Vector2=wide_stage.table_camera.unproject_position(Vector3(pocket.x,wide_stage.CLOTH,pocket.y))
  check(wide_safe.has_point(pocket_px),"wide-view pocket is visible between heading and bottom controls")
 wide.queue_free()
 await _capture_table("billiards-overhead-fixed")
 var target:=Vector2(.31,-.42)
 var projected:Vector2=stage.view_camera().unproject_position(Vector3(target.x,stage.CLOTH+stage.BALL,target.y))
 var screen:Vector2=projected*room.size/Vector2(room.sub.size)
 var touch:=InputEventScreenTouch.new()
 touch.index=3;touch.pressed=true;touch.position=screen
 room._gui_input(touch)
 touch.pressed=false;room._gui_input(touch)
 check(room.aim.dot((target-spot).normalized())>.999,"Android-style tap-release aims toward the real tabletop point")
 room.overhead_button.pressed.emit()
 check(stage.view_camera()==stage.address_camera,"address view restored without leaving the shot")
 stage.opponent.position=Vector3(stage.RIVAL_HOME.x,.89,stage.RIVAL_HOME.y)
 var rival_start:Vector3=stage.opponent.position
 var safe:=true
 for i in range(95):
  stage.update_opponent_stance(1.0/60.0,true)
  safe=safe and stage.opponent.position.z< -1.99 and absf(stage.opponent.position.x)<=1.67
 check(safe and stage.opponent.position.distance_to(rival_start)>.9 and stage.opponent.position.z<-2.9,
  "opponent walks to a safe stand in the rear aisle, never across table")
 await _capture_table("billiards-spectator-fixed")
 for i in range(95):stage.update_opponent_stance(1.0/60.0,false)
 check(stage.opponent.position.distance_to(rival_start)<.10,"rival can walk back on its own turn")
 room.aim=(front-spot).normalized()
 room.power.value=.92
 room.shoot.pressed.emit()
 check(room.timing and room.pending_hit.is_empty() and not room.table.moving(),"first press charges, never instantly hits")
 var shot_eye:Camera3D=stage.view_camera()
 var ball_screen:Vector2=shot_eye.unproject_position(Vector3(spot.x,stage.CLOTH+stage.BALL,spot.y))
 var tip_screen:Vector2=shot_eye.unproject_position(stage.cue.global_position)
 check(ball_screen.y<float(room.sub.size.y)*.64 and tip_screen.y<float(room.sub.size.y)*.73 and not room.power_row.visible,
  "timing UI leaves both cue ball and cue tip above it, without a duplicate disabled power slider")
 room._advance_meter((room.target_power-.035)/.965*room.TIMING_TRAVEL)
 check(absf(room.marker-room.target_power)<.001,"timing marker traverses the user's exact target")
 room.set_focused(false)
 check(not room.timing and room.pending_hit.is_empty(),"focus loss cancels charge, never fires")
 room.set_focused(true)
 room.power.value=.48
 room.shoot.pressed.emit()
 room._advance_meter((.92-.035)/.965*room.TIMING_TRAVEL)
 room.shoot.pressed.emit()
 check(not room.timing and room.last_target_error>.4 and not room.pending_hit.is_empty(),"outside the target is still a valid shot at the player's actual chosen instant")
 var measured:=.16+pow(.92,1.25)*7.0
 check(absf(float(room.pending_hit.speed)-measured)<.015 and not room.table.moving(),"actual cue impulse uses measured release, not requested target or RNG")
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
