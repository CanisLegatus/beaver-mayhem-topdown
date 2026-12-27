extends "res://tests/guard_free_look.gd"
# True native production gameplay. Same camera, light, clock and state for each
# old/new comparison; only the new material overrides and side mesh visibility
# are toggled. No image synthesis, no camera teleports or changed resolution.
var source_materials:Array=[]
var extension:Node3D
var measurements:=[]
var surface_only:=false

func collect(root_node:Node3D)->int:
 var count:=0
 for part:MeshInstance3D in root_node.find_children("*","MeshInstance3D",true,false):
  for i in part.mesh.get_surface_count():
   var m:=part.get_surface_override_material(i)
   if m!=null and m.resource_name.begins_with("Warm satin oak wood"):
    source_materials.append([part,i,m]);count+=1
    check(m is StandardMaterial3D and m.normal_enabled and m.normal_texture!=null and m.roughness_texture!=null and m.uv1_triplanar,"physical PBR maps")
 return count

func select_art(on:bool)->void:
 flow.props.rear_environment_enabled=on
 flow.props._sync_rear_environment()
 for r in source_materials:
  r[0].set_surface_override_material(r[1],r[2] if on else null)

func stats()->Array:
 var v:Viewport=table.viewport
 return [v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),v.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),v.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)]

func pair(name:String)->void:
 table.set_process(false)
 await process_frame
 var p:Transform3D=table.camera.transform
 var time:float=table.night.seconds
 var resolution:Vector2i=table.viewport.size
 select_art(false)
 await process_frame;await RenderingServer.frame_post_draw
 var old:=stats()
 await frame(name+"-before")
 select_art(true)
 await process_frame;await RenderingServer.frame_post_draw
 var new:=stats()
 await frame(name+"-after")
 measurements.append([name,old,new])
 check(table.camera.transform==p and table.night.seconds==time and table.viewport.size==resolution,"same physical camera/clock/resolution "+name)
 table.set_process(true)

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
  elif a=="surface-only":surface_only=true
 if DisplayServer.get_name()=="headless":printerr("native proof required");quit(2);return
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 var lab=g.view.guard_lab;table=lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 head=table.head_look;flow=table.supply
 extension=flow.props.find_child("RearServiceDistrict",true,false)
 if not is_instance_valid(extension):check(false,"extension was mounted in production");quit(1);return
 check(collect(flow.props.cabinet)>0 and collect(flow.props.door)>0,"both oak objects resolve actual changed materials")
 brief=true
 await pair("01-desk")
 await focus("tea")
 await pair("02-cabinet-closed")
 await button(head.primary);await wait(.80)
 check(flow.mode=="tea","cabinet retains physical contents")
 await pair("03-cabinet-open")
 await button(flow.return_button);await wait(.42)
 await focus("door")
 await pair("04-door-closed")
 if surface_only:
  print("YARD_SURFACE_REVIEW ",checks-failure,"/",checks," STATS ",JSON.stringify(measurements))
  quit(0 if failure==0 else 1);return
 await button(head.primary);await wait(1.05)
 await pair("05-neutral")
 await swipe(Vector2(220.,0.),7);await wait(.38)
 check(table.camera.position.z> -2.35,"actual outside lean to first side")
 await pair("06-side-one")
 await swipe(Vector2(-440.,0.),12);await wait(.38)
 check(table.camera.position.z> -2.35,"actual outside lean to opposite side")
 await pair("07-side-two")
 await button(flow.return_button);await wait(1.25)
 check(is_zero_approx(flow.props.door.rotation.y),"door still closes after safe retreat")
 print("YARD_REVIEW ",checks-failure,"/",checks," STATS ",JSON.stringify(measurements))
 quit(0 if failure==0 else 1)
