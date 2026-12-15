extends SceneTree

const Kitchen=preload("res://scripts/kitchen/room.gd")
var checks:=0
var failures:=0
var touch_index:=0

func _initialize()->void:
 _run.call_deferred()

func _check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL kitchen touch: ",label)

func _input_touch(pos:Vector2,pressed:bool,index:int)->void:
 var event:=InputEventScreenTouch.new()
 event.index=index;event.position=pos*Vector2(root.size)/root.get_visible_rect().size;event.pressed=pressed
 Input.parse_input_event(event)
 Input.flush_buffered_events()

func _tap(control:Control)->void:
 touch_index+=1
 var point:=control.get_global_rect().get_center()
 _input_touch(point,true,touch_index)
 await process_frame
 _input_touch(point,false,touch_index)
 await process_frame;await process_frame

func _button(room:Control,label:String)->Button:
 for node:Control in room.tools_row.get_children():
  if node is Button and (node as Button).text==label:return node
 return null

func _inside(rect:Rect2,outer:Rect2)->bool:
 return outer.grow(.5).encloses(rect)

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(640,360)
 var shell:=Control.new()
 shell.size=Vector2(768,432)
 root.add_child(shell)
 var room:=Kitchen.new()
 room.touch_controls=true
 shell.add_child(room)
 await process_frame;await process_frame;await physics_frame
 room.hover_enabled=false
 room._choose("pot")
 await process_frame;await process_frame
 var grab:=_button(room,"Взять")
 _check(grab!=null and minf(grab.size.x,grab.size.y)>=Kitchen.TOUCH_TARGET,"grab target reaches touch floor")
 if grab==null:quit(1);return
 await _tap(grab)
 _check(room.holding=="pot","actual synthetic screen tap drives Godot button, not its signal directly")
 if room.holding.is_empty():
  quit(1);return
 room._choose("sink")
 await process_frame;await process_frame
 var limits:=room.get_global_rect()
 _check(_inside(room.panel_rect.get_global_rect(),limits),"action dock remains within compact viewport")
 _check(not room.move_pad.get_global_rect().intersects(room.panel_rect.get_global_rect()),"left movement and right actions do not overlap")
 _check(not room.panel_rect.get_global_rect().has_point(limits.get_center()),"dock leaves centre aiming free")
 for node:Control in room.tools_row.get_children():
  _check(_inside(node.get_global_rect(),room.panel_rect.get_global_rect()) and minf(node.size.x,node.size.y)>=Kitchen.TOUCH_TARGET,"sink action has a full, visible hit box: "+(node as Button).text)
 _check(room.tilt.size.y>=Kitchen.TOUCH_TARGET and room.amount.size.y>=Kitchen.TOUCH_TARGET,"continuous tilt and editable measurement have large targets")
 var open:=_button(room,"Открыть кран")
 if open!=null:await _tap(open)
 _check(room.stream_on and room.stage.flow.visible,"tap can open the faucet while a pot is held")
 var close_button:=_button(room,"Закрыть кран")
 if close_button!=null:await _tap(close_button)
 _check(not room.stream_on and not room.stage.flow.visible,"tap closes an already open faucet")
 var more:Button
 for node:Control in room.tools_row.get_children():
  if node is Button and (node as Button).text.begins_with("Ещё"):more=node
 if more!=null:await _tap(more)
 _check(room.more_panel.visible and room.more_list.get_child_count()>=2,"secondary tap opens a dedicated list instead of covering aim by default")
 var visible_extras:=room.more_list.get_children()
 for extra:Control in visible_extras:
  _check(_inside(extra.get_global_rect(),limits) and extra.size.y>=Kitchen.TOUCH_TARGET,"overflow action still has a visible touch target")
 room.cancel()
 _check(not room.more_panel.visible and not room.closed_already,"back closes extra actions before leaving the kitchen")
 var pad_rect:=room.move_pad.get_global_rect()
 var movement:=pad_rect.get_center()+Vector2(30,0)
 var old:Vector3=room.stage.player.global_position
 _input_touch(movement,true,0)
 await create_timer(.11).timeout
 _check(room.stick.x>.3 and room.stage.player.global_position.distance_to(old)>.025,"left-thumb movement is independent of the action dock")
 var valve:=_button(room,"Открыть кран")
 if valve!=null:await _tap(valve)
 _check(room.stream_on and room.move_index==0,"right-thumb action works with the left thumb still on the stick")
 _input_touch(movement,false,0)
 await physics_frame;await process_frame
 _check(room.stick==Vector2.ZERO and room.move_index<0,"releasing stops the stick")
 room.cancel()
 shell.queue_free()
 await create_timer(.20).timeout
 print("Kitchen touch: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
