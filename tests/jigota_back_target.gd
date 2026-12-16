extends SceneTree
# Test through the real field HUD. The second entry fixtures the avatar at
# the lake arch to exercise that phase without solving the maze in a UI test.
const Game=preload("res://scripts/game.gd")
const Home=preload("res://scripts/home/state.gd")
const AwaitMount=preload("res://tests/activity_await.gd")
const FieldTap=preload("res://tests/field_hud_tap.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL Jigota return: ",msg)
func _frames(n:=4)->void:
 for _i in n:await process_frame
func _wait(condition:Callable,limit:=400)->bool:
 for _i in limit:
  if condition.call():return true
  await process_frame
 return false
func _touch(at:Vector2,down:bool,index:=12,canceled:=false)->void:
 var event:=InputEventScreenTouch.new()
 event.position=at;event.index=index;event.pressed=down;event.canceled=canceled
 root.push_input(event,true);await _frames(1)
func _drag(from:Vector2,to:Vector2,index:=12)->void:
 var event:=InputEventScreenDrag.new()
 event.position=to;event.index=index;event.relative=to-from;event.screen_relative=to-from
 root.push_input(event,true);await _frames(1)
func _mouse(at:Vector2,down:bool,device:=0)->void:
 var event:=InputEventMouseButton.new()
 event.position=at;event.global_position=at;event.button_index=MOUSE_BUTTON_LEFT
 event.pressed=down;event.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;event.device=device
 root.push_input(event,true);await _frames(1)
func _mouse_drag(from:Vector2,to:Vector2)->void:
 var event:=InputEventMouseMotion.new()
 event.position=to;event.global_position=to;event.relative=to-from;event.screen_relative=to-from
 event.button_mask=MOUSE_BUTTON_MASK_LEFT
 root.push_input(event,true);await _frames(1)
func _open(g,house:Control)->Control:
 house.avatar=house.cell_center(Home.JIGOTA_GATE)-Vector2(13,0);house.last_clear=house.avatar
 house._place_view(0);await _frames(8);await FieldTap.tap(g.view.hud.interact)
 return g.jigota_trial if await AwaitMount.mounted(g,"jigota_trial") else null
func _screen_rect(node:CanvasItem,r:Rect2)->Rect2:
 var tx:=node.get_global_transform_with_canvas()
 var start:=tx*r.position
 return Rect2(start,(tx*r.end)-start)
func _caption_rect(trial,at:Vector2,label:String,font_size:int)->Rect2:
 var font:Font=trial.FONT
 return _screen_rect(trial.hud,Rect2(at-Vector2(0,font.get_ascent(font_size)),font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)).grow(3.))
func _geometry(trial)->void:
 var button:Button=trial.back_button
 var target:=_screen_rect(button,Rect2(Vector2.ZERO,button.size))
 var hall:bool=trial.phase==trial.CORRIDORS
 var banner:="ДЖИГОТНАЯ  /  ЛАБИРИНТ" if hall else "ДЖИГОТНАЯ  /  КОЛОКОЛ"
 var title:=_caption_rect(trial,Vector2(166,49),banner,18)
 var aiming:=_screen_rect(trial,Rect2(trial.size*.5-Vector2(12,12),Vector2(24,24)))
 _check(button.size.y>=48. and button.size.x>=48.,"Return at least 48 logical px, actual "+str(button.size))
 _check(root.get_visible_rect().encloses(target) and target.position.x>=8. and target.position.y>=8.,"Return fits within landscape margin")
 _check(not target.intersects(title) and not target.intersects(aiming),"does not overlap title or reticle")
 if not hall:
  var counter:=_caption_rect(trial,Vector2(740,50),"Попытки: 3 / 3",20)
  var shot:=_screen_rect(trial.throw_button,Rect2(Vector2.ZERO,trial.throw_button.size))
  _check(not target.intersects(counter) and not target.intersects(shot),"does not overlap throw counter or control")
  _check(root.get_visible_rect().encloses(counter) and root.get_visible_rect().encloses(shot),"counter and throw control still inside canvas")
func _returned(g,house:Control,expiry:float)->void:
 var came_back:=await _wait(func():return g.mode=="home" and g.jigota_trial==null,24)
 _check(came_back and g.home_room==house and house.is_visible_in_tree() and not house.suspended,"same live house restored")
 _check(g.jigota_charge.expires_at==expiry and not house.return_won,"abort does not refill partially drained charge")
 _check(house.jigota_eject_left==0. and house.jigota_impact_left==0.,"no third-miss impact on intentional abort")
func _run()->void:
 var args:=OS.get_cmdline_user_args()
 var wide:bool="wide" in args
 root.size=Vector2i(1200 if wide else 960,540)
 Input.emulate_mouse_from_touch=wide
 var game:=Game.new();root.add_child(game);await _frames()
 game.low_quality="low" in args
 game.start_level(42,8);game.resume();game.sound.muted=true;game.set_immortal(true)
 game.player.position=game.level.home_site.door;game.level.stream_at(game.player.position,true)
 for _i in 7:await physics_frame
 await FieldTap.tap(game.view.hud.interact)
 var house:Control=game.home_room
 _check(is_instance_valid(house),"native field HUD opened actual house")
 if not is_instance_valid(house):quit(1);return
 game.jigota_charge.expires_at=game.jigota_charge.now()+175.0
 var expiry:float=game.jigota_charge.expires_at
 var trial:=await _open(game,house)
 _check(is_instance_valid(trial),"native field HUD opened actual trial")
 if not is_instance_valid(trial):quit(1);return
 _check(await _wait(func():return trial.phase==trial.CORRIDORS),"real entry completes into walking")
 _geometry(trial)
 var r:=_screen_rect(trial.back_button,Rect2(Vector2.ZERO,trial.back_button.size))
 # Local row 46 is below the shipped 43px control and within the fixed 48px.
 var edge:Vector2=trial.back_button.get_global_transform_with_canvas()*Vector2(60,46)
 var out:=r.end+Vector2(12,7)
 if "baseline" in args:
  await _touch(edge,true);await _touch(edge,false)
  _check(game.mode=="home","old lower edge cannot start a real return")
  if game.mode=="jigota":
   await _touch(r.get_center(),true);await _touch(r.get_center(),false)
   print("Baseline native center on ",root.size," produced mode ",game.mode)
  quit(1 if failures>0 else 0);return
 var steps_before:Vector3=trial.maze.avatar.position
 var look_before:float=trial.maze.avatar.rotation.y
 await _touch(edge,true)
 _check(game.mode=="jigota" and trial.maze._move_touch<0,"lower-edge down waits and doesn't start the walking stick")
 await _drag(edge,out);await _drag(out,edge);await _touch(edge,false)
 _check(game.mode=="jigota" and trial.maze._move_touch<0 and trial.maze.avatar.position.distance_to(steps_before)<.1 and is_equal_approx(trial.maze.avatar.rotation.y,look_before),"touch leaving and re-entering cannot exit or walk/turn")
 await _touch(edge,true);await _touch(edge,false,12,true)
 _check(game.mode=="jigota","canceled touch never commits")
 await _touch(edge,true)
 root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 await _touch(edge,false)
 _check(game.mode=="jigota","application blur clears old touch")
 root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 await _mouse(edge,true,InputEvent.DEVICE_ID_EMULATION);await _mouse(edge,false,InputEvent.DEVICE_ID_EMULATION)
 _check(game.mode=="jigota","synthesized mouse alone does not return")
 var joystick:=Vector2(205,245)
 await _touch(joystick,true,20);await _drag(joystick,joystick+Vector2(0,-35),20)
 for _i in 22:await physics_frame
 await _touch(joystick+Vector2(0,-35),false,20)
 _check(trial.maze.avatar.position.distance_to(steps_before)>.25 and trial.maze._move_touch<0,"separate native stick still walks the live corridor")
 await _touch(edge,true);await _touch(edge,false)
 await _returned(game,house,expiry)
 if game.mode!="home":quit(1);return
 var home_pos:Vector2=house.avatar
 await _touch(Vector2(105,400),true,20);await _drag(Vector2(105,400),Vector2(56,400),20)
 for _i in 14:await physics_frame
 await _touch(Vector2(56,400),false,20)
 _check(house.avatar.distance_to(home_pos)>5.,"restored house accepts native walking")
 trial=await _open(game,house)
 _check(is_instance_valid(trial),"native house HUD reopens Trial after abort")
 if not is_instance_valid(trial):quit(1);return
 _check(await _wait(func():return trial.phase==trial.CORRIDORS),"second entry completes")
 trial.maze.avatar.position=trial.maze.arena_root.position+Vector3(0.,.02,.5)
 _check(await _wait(func():return trial.phase==trial.LAKE),"live physics at lake arch enters genuine lake")
 _geometry(trial)
 edge=trial.back_button.get_global_transform_with_canvas()*Vector2(60,46)
 await _mouse(edge,true)
 _check(game.mode=="jigota","desktop down waits for release")
 await _mouse_drag(edge,out);await _mouse_drag(out,edge);await _mouse(edge,false)
 _check(game.mode=="jigota" and trial.remaining==3 and not trial.in_flight,"mouse leaving and re-entering neither exits nor throws")
 await _mouse(edge,true)
 root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
 await _mouse(edge,false)
 _check(game.mode=="jigota" and trial.remaining==3,"window blur clears mouse without throwing")
 root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
 await _mouse(edge,true);await _mouse(edge,false)
 await _returned(game,house,expiry)
 print("Jigota back target ",root.size,": ",checks," checks, ",failures," failures; ",DisplayServer.get_name())
 game.queue_free();await _frames();quit(1 if failures>0 else 0)
