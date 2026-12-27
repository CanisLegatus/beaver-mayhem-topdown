extends SceneTree
const Entry=preload("res://scenes/port_city_entry_preview.tscn")
func _initialize()->void:_test.call_deferred()
func _test()->void:
 root.size=Vector2i(960,540)
 var scene:=Entry.instantiate();root.add_child(scene);await process_frame
 var a:Node3D=scene.get_child(0)
 var start:=InputEventScreenTouch.new()
 start.position=Vector2(70.,441.);start.index=3;start.pressed=true;a._unhandled_input(start)
 var drag:=InputEventScreenDrag.new()
 drag.position=Vector2(70.,371.);drag.index=3;a._unhandled_input(drag)
 for i in 300:
  await physics_frame
  if a.enter_button.visible:break
 start.pressed=false;a._unhandled_input(start)
 var start_pose:Vector3=a.character.position
 print("EXTERIOR WALK ",start_pose," context=",a.enter_button.visible)
 if not a.enter_button.visible or start_pose.y<1.38:
  printerr("FAIL approach: character did not climb the authored stone stairs and reach physical gate");quit(1);return
 a.enter_button.pressed.emit()
 await create_timer(.90).timeout
 var inside=scene.get_child(0)
 if inside==a or not inside.has_method("fit_full_frame"):
  printerr("FAIL approach: physical entry button did not mount main harbor building");quit(1);return
 print("PORT_CITY_ENTRY 2/2 doorway=",start_pose)
 inside.stop_audio();await create_timer(.25).timeout
 quit()
