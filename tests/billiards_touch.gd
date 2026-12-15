extends SceneTree
# Run with: --script tests/billiards_touch.gd -- --legacy-world --family-touch-qa

const Game=preload("res://scripts/game.gd")
const ActivityAwait=preload("res://tests/activity_await.gd")
const Physics=preload("res://scripts/billiards/physics.gd")
var checks:=0
var failures:=0
var room:Control

func _initialize()->void:_run.call_deferred()

func _check(condition:bool,description:String)->void:
 checks+=1
 if not condition:
  failures+=1
  printerr("FAIL billiards touch: ",description)

func _finger(point:Vector2,pressed:bool,index:=0)->void:
 var event:=InputEventScreenTouch.new()
 event.index=index;event.pressed=pressed
 event.position=point
 Input.parse_input_event(event)
 Input.flush_buffered_events()

func _move(point:Vector2,delta:Vector2,index:=0)->void:
 var event:=InputEventScreenDrag.new()
 event.index=index;event.position=point
 event.relative=delta;event.screen_relative=delta
 Input.parse_input_event(event)
 Input.flush_buffered_events()

func _screen(point:Vector2)->Vector2:
 return point*Vector2(root.size)/room.size

func _center(control:Control)->Vector2:
 return _screen(control.get_global_rect().get_center())

func _tap(control:Control)->void:
 var point:=_center(control)
 _finger(point,true)
 await process_frame
 _finger(point,false)
 await process_frame

func _tap_slider(control:HSlider,ratio:float)->void:
 var rect:=control.get_global_rect()
 var point:=_screen(rect.position+rect.size*Vector2(ratio,.5))
 _finger(point,true)
 await process_frame
 _finger(point,false)
 await process_frame

func _fits(control:Control)->bool:
 return Rect2(Vector2.ZERO,room.size).encloses(control.get_global_rect())

func _wait(pred:Callable,ms:=1000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await physics_frame
 return pred.call()

func _capture(name:String)->void:
 if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--capture"):return
 await create_timer(.30).timeout
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if image!=null and not image.is_empty():image.save_png("/tmp/beaver_touch_"+name+".png")

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.content_scale_size=Vector2i(960,540)
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
 root.size=Vector2i(640,360)
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1);game.resume();game.sound.muted=true
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 game.interact()
 if game.home_room==null:
  _check(false,"real house entry");quit(1);return
 var house=game.home_room
 house.avatar=house.billiards_interaction_point()
 house.interact()
 await ActivityAwait.mounted(game,"billiards_room")
 room=game.billiards_room
 if room==null or not room.touch_ui:
  _check(false,"real mobile-profile billiards room");quit(1);return
 _check(room.size.x>=959.0 and root.size.x==640,"640 × 360 view uses the real 960 nominal game canvas")
 await process_frame
 for control:Control in [room.btn_help,room.btn_home,room.play,room.rival,room.wager]:
  _check(_fits(control) and _screen(control.size).y>=47.9 and _screen(control.size).x>=47.9,"touch target fits and is >=48 px: "+str(control.name))
 _check(not room.move_pad.visible,"no inactive joystick over the purchase lobby")
 game.money=100
 room._update_hud()
 await _tap(room.play)
 _check(room.active and room.held==5 and int(game.money)==95,"real touch starts exactly one match and debits one in-game stake")
 if not room.active:
  quit(1);return
 _check(room.move_pad.visible,"walk gets its own left input zone")
 var start:Vector3=room.stage.player.position
 var center:=_center(room.move_pad)
 _finger(center,true,1)
 await process_frame
 _move(center+Vector2(24,0),Vector2(24,0),1)
 await create_timer(.20).timeout
 _check(room.move_axis.length()>.3 and start.distance_to(room.stage.player.position)>.10,"native extra finger walks without false POV aim")
 _finger(center+Vector2(24,0),false,1)
 await process_frame
 _check(room.move_axis.is_zero_approx(),"joystick release stops walking")
 var ball:Vector2=room.table.ball(0).position
 room.stage.player.position=Vector3(ball.x,room.stage.player.position.y,ball.y+.81)
 await physics_frame
 var primary_walk:Vector2=_center(room.address_button)
 await _tap(room.overhead_button)
 _check(room.centered and room.stage.view_camera()==room.stage.table_camera and not room.move_pad.visible,"whole-table overview from walking mode")
 await _tap(room.overhead_button)
 _check(not room.centered and room.stage.view_camera()==room.stage.camera,"overview toggle returns to the walking position")
 await _tap(room.address_button)
 _check(room.addressed and not room.move_pad.visible and room.stage.ghost.visible,"touch opens aiming and hides the competing walking joystick")
 if not room.addressed:
  quit(1);return
 _check(_center(room.shoot).distance_to(primary_walk)<.6,"primary action stays in the same right-thumb slot")
 for control:Control in [room.shoot,room.overhead_button,room.leave_address_button,room.power,room.spin_button]:
  _check(_fits(control) and _screen(control.size).y>=47.9 and _screen(control.size).x>=47.9,"aim target fits and is >=48 px: "+str(control.name))
 var yaw_before:Vector2=room.aim
 var space:=_screen(Vector2(400,216))
 _finger(space,true,1)
 await process_frame
 _move(space+Vector2(26.,0.),Vector2(26.,0.),1)
 _finger(space+Vector2(26.,0.),false,1)
 await process_frame
 _check(yaw_before.distance_to(room.aim)>.025,"horizontal touch drag really changes aiming, not walking")
 await _tap(room.spin_button)
 _check(room.touch_spin_panel.visible and _fits(room.touch_spin_panel) and _screen(room.spin_x.size).y>=47.9,"spin controls open separately with no hidden tiny targets")
 await _tap_slider(room.spin_x,.79)
 _check(room.spin_x.value>.45,"actual horizontal touch controls cue-ball English")
 await _tap(room.spin_button)
 _check(not room.touch_spin_panel.visible,"spin panel closes without leaving aim")
 room.aim=(Physics.RACK_APEX-ball).normalized()
 await _tap_slider(room.power,.73)
 _check(room.power.value>.64 and room.power.value<.86,"actual touch selects a desired power through the full-height slider")
 room.power.value=.68
 await _tap(room.shoot)
 _check(room.timing and room.pending_hit.is_empty() and not room.table.moving(),"one tap arms the timing meter, never auto-fires")
 if not room.timing:
  quit(1);return
 _check(_center(room.shoot).distance_to(primary_walk)<.6,"meter does not move the strike target")
 room.set_physics_process(false)
 room.timing_age=0.0
 room._advance_meter((room.target_power-.035)/.965*room.TIMING_TRAVEL)
 var camera:Camera3D=room.stage.view_camera()
 var projected:Vector2=camera.unproject_position(Vector3(ball.x,room.stage.CLOTH+room.stage.BALL,ball.y))
 var tip:Vector2=camera.unproject_position(room.stage.cue.global_position)
 var pane:Rect2=room.shot_hud.get_global_rect()
 _check(tip.y<pane.position.y and projected.y<pane.position.y,"timing HUD is below the cue tip and struck ball")
 await _capture("aim_meter")
 var shot_point:=_center(room.shoot)
 _finger(shot_point,true)
 await process_frame
 _check(not room.pending_hit.is_empty() and absf(room.released_power-room.target_power)<.001 and not room.timing,"strike locks power on initial touch, not on finger release")
 _finger(shot_point,false)
 await process_frame
 room.set_physics_process(true)
 _check(await _wait(func():return room.shot_live and room.table.moving(),1200),"measured touch strike reaches the unchanged billiards solver")
 await _tap(room.btn_home)
 _check(room.hold_prompt.visible and not room.move_pad.visible,"leave confirmation preserves match and suspends the joystick")
 room._leave()
 await process_frame;await process_frame
 print("Billiards mobile touch audit: %d checks, %d failures."%[checks,failures])
 game.queue_free();await process_frame
 quit(1 if failures>0 else 0)
