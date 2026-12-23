extends "res://tests/guard_yard_3d_stage.gd"
## Same rendered clockwork yard; test the third camera, touch, lamp, and door-to-window flow.
func _click(at:Vector2)->void:
 for pressed:bool in [true,false]:
  var e:=InputEventScreenTouch.new()
  e.position=at;e.index=4;e.pressed=pressed
  root.push_input(e,true);await process_frame

func _guard_check()->void:
 var s:=Rules.create(42);s.night=Night.create(42)
 var t:=Guard.new()
 t.setup(s,func(_a):pass,false);root.add_child(t)
 Input.emulate_mouse_from_touch=false
 await _frames()
 check(t.is_at_table() and t.lamp_on,"starts at desk with lamp on")
 check(not t.view_button.get_rect().intersects(t.dog_button.get_rect()) and t.dog_button.size.y>=48.,"two full-height distinct navigation actions")
 var requested:Array[bool]=[false]
 t.durak_requested.connect(func():requested[0]=true)
 while s.night.seconds<338.:
  if Night.active(s.night):Night.intercept(s.night,"dogs" if s.night.dogs<=0.0 else "bang")
  t._process(.1)
 await _capture("01-night-solitaire")
 var start:float=s.night.seconds
 var world:World3D=t.viewport.world_3d
 await _click(t.dog_button.get_global_rect().get_center())
 t.camera_tween.custom_step(.67)
 await _frames(3)
 check(t.dog_view and not t.is_at_table() and not s.night.outside,"touch turns left without leaving the shift")
 check(t.viewport.world_3d==world and t.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"same live 3D booth from the third angle")
 check(t.cozy.bulb!=null and t.shed_light.light_energy>0.0 and t.cozy.fill.visible,"lamp and its warm bounce both light the set")
 var dog:Node3D=t.cozy.dog
 check(not t.camera.is_position_behind(dog.global_position+Vector3.UP*.25) and Rect2(Vector2.ZERO,Vector2(t.viewport.size)).has_point(t.camera.unproject_position(dog.global_position+Vector3.UP*.25)),"real dog sits inside the view")
 await _capture("02-zhuchka-lamp-on")
 var c:Camera3D=t.camera
 var orig:=c.global_transform
 var fov:=c.fov
 c.fov=52;c.global_position=Vector3(-.14,1.15,-3.69);c.look_at(Vector3(-.699,1.025,-3.88));await _frames();await _capture("keeper-keypress")
 c.global_position=Vector3(-.25,1.26,-4.04);c.look_at(Vector3(-.663,1.19,-4.25));await _frames();await _capture("keeper-radio")
 c.global_transform=orig;c.fov=fov
 await _click(t.durak_button.get_global_rect().get_center())
 check(requested[0],"Жучка emits a single stable Durak entry signal")
 await _click(t.lamp_button.get_global_rect().get_center())
 check(not t.lamp_on and is_zero_approx(t.shed_light.light_energy) and not t.cozy.fill.visible,"same switch darkens actual scene lights")
 check(is_zero_approx(float(t.cozy.glass.get_shader_parameter("desk_lamp"))),"lamplight reflection also goes out")
 await _capture("03-zhuchka-lamp-off")
 await _click(t.view_button.get_global_rect().get_center())
 t.camera_tween.custom_step(.67)
 await _frames(3)
 check(s.night.outside and not t.dog_view and t.yard.lamp.visible,"window reached immediately from the dog view; security light unaffected")
 check(s.night.seconds>start,"clock running continuously across moves and lamp toggles")
 var frame:=Rect2(Vector2.ZERO,Vector2(t.viewport.size)).grow(-10.)
 for bag:Node3D in t.yard.bags:
  var focus:=bag.global_position+Vector3.UP*.29
  check(frame.has_point(t.camera.unproject_position(focus)) and _world_window(t,focus),"sack readable from unblocked glazed window")
 await _capture("04-glazed-window")
 t.queue_free();await _frames()
