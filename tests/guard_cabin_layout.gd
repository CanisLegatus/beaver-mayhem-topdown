extends "res://tests/guard_free_look.gd"
# Opens the real guard activity, pans by touch only, and samples the actual scene.
# The separate top-down cutaway is explicitly outside normal gameplay.

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g)
 await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 head=table.head_look;flow=table.supply
 var original:Vector3=table.table_transform.origin
 check(original==Vector3(0,1.447,-3.420),"original seated working eye preserved")
 check(absf(Props.DOOR_AT.z-original.z)>2.4,"real usable depth beyond the seat")
 var clock:Node3D=table.board_space.get_node("DeskClock")
 var radio_bounds:=bounds(flow.props.radio)
 var clock_bounds:=bounds(clock)
 var separation:=clock_bounds.position.x-radio_bounds.end.x
 check(not radio_bounds.intersects(clock_bounds) and separation>.25,"radio housing and clock do not clip")
 print("CABIN GEOMETRY ",JSON.stringify({"radio_clock_gap_m":separation,"depth_m":3.50,"width_m":3.00,"eye_to_door_m":Props.DOOR_AT.z-original.z}))
 print("CABIN_PLAY_BEGIN_FRAME ",Engine.get_process_frames())
 await frame("01-desk")
 await wait(.35)
 await swipe(Vector2(15.,10.))
 await wait(.24)
 await swipe(Vector2(58.,(head.pitch+.30)/head.SENSITIVITY),8)
 await swipe(Vector2(-58.,0.),6)
 for op:int in range(8):
  await swipe(Vector2(PI/4./head.SENSITIVITY,0.),10)
  await wait(.38)
  check(table.camera.position.distance_to(original)<.013,"head remains seated throughout actual 360° pan")
  if op==1:await frame("02-first-side")
  if op==3:await frame("03-rear-wall")
  if op==5:await frame("04-other-side")
  if op==7:await frame("04a-window")
 await focus("clock");await frame("05-clock")
 await focus("radio");await button(head.primary);await wait(.67);await frame("06-radio")
 check(flow.mode=="radio","radio remains a separate physical interaction")
 await button(flow.return_button);await wait(.33)
 await focus("door");await button(head.primary);await wait(1.38)
 check(flow.mode=="peek","swiped from seat to actual threshold")
 await frame("07-back-door")
 await swipe(Vector2(225.,0.),12);await wait(.38);await frame("08-peek")
 await button(flow.return_button);await wait(1.82)
 check(head.looking and is_zero_approx(flow.props.door.rotation.y),"body remains in cabin and returns to chair")
 check(table.camera.position.distance_to(original)<.025,"returns via aisle to original seated eye")
 await wait(.32)
 print("CABIN_PLAY_END_FRAME ",Engine.get_process_frames())
 if not pictures.is_empty() and DisplayServer.get_name()!="headless":
  # Dedicated cutaway proof using the exact same live meshes; not gameplay.
  table.set_process(false);head.set_process(false)
  table.booth_roof.hide()
  var cam:Camera3D=table.camera
  cam.global_position=Vector3(0,6.8,-2.62)
  cam.look_at(Vector3(0,0,-2.64),Vector3.FORWARD)
  cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=4.0
  await process_frame
  await RenderingServer.frame_post_draw
  check(table.viewport.get_texture().get_image().save_png(pictures.path_join("09-cutaway.png"))==OK,"native cutaway capture")
  table.booth_roof.show()
  cam.global_position=Vector3(3.55,3.54,1.52)
  cam.look_at(Vector3(0,1.25,-2.14),Vector3.UP)
  cam.projection=Camera3D.PROJECTION_PERSPECTIVE;cam.fov=52.
  await process_frame
  await RenderingServer.frame_post_draw
  check(table.viewport.get_texture().get_image().save_png(pictures.path_join("10-exterior.png"))==OK,"native roof and exterior capture")
 print("GUARD_CABIN_LAYOUT ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)

func bounds(n:Node3D)->AABB:
 var joined:=AABB()
 var first:=true
 for part:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
  if not part.visible or not part.mesh:continue
  var a:AABB=part.global_transform*part.get_aabb()
  joined=a if first else joined.merge(a)
  first=false
 return joined
