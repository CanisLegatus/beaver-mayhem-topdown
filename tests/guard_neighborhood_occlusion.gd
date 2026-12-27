extends "res://tests/guard_walk_runtime.gd"
# Actual guard entry, actual touches/free-look. Paired captures freeze only the
# already achieved pose, never change geometry, lighting, or camera transform.
func _pair(label:String,want_visible:bool)->void:
 var site=walker.site
 var old_process:Node.ProcessMode=table.process_mode
 var old_update:SubViewport.UpdateMode=table.viewport.render_target_update_mode
 table.process_mode=Node.PROCESS_MODE_DISABLED
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 site.district.show()
 await process_frame;await RenderingServer.frame_post_draw
 var before:Image=table.viewport.get_texture().get_image()
 var draws0:int=table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
 var tris0:int=table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
 site.sync_district_visibility()
 await process_frame;await RenderingServer.frame_post_draw
 var after:Image=table.viewport.get_texture().get_image()
 var draws1:int=table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
 var tris1:int=table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
 check(site.district.visible==want_visible,label+" expected visibility")
 check(before.get_data()==after.get_data(),label+" exact viewport pixel equality")
 if not pictures.is_empty():
  before.save_png(pictures.path_join(label+"-before.png"))
  after.save_png(pictures.path_join(label+"-after.png"))
 print("DISTRICT_OCCLUSION ",label," visible=",site.district.visible," identical=",before.get_data()==after.get_data()," draws=",draws0,"->",draws1," tris=",tris0,"->",tris1)
 table.viewport.render_target_update_mode=old_update
 table.process_mode=old_process

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
 if DisplayServer.get_name()=="headless":quit(0);return
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 head=table.head_look;flow=table.supply;walker=head.walk
 await _pair("seated-deck",false)
 await button(walker.button);await wait(1.11)
 await align_target(Vector3(0,1.38,-.9))
 await _pair("closed-door",false)
 await align_target(Vector3(0,1.52,-4.4))
 await _pair("front-window",true)
 check(await walk_to(Vector3(.90,0,-1.92)),"walk aisle")
 check(await walk_to(Vector3(.12,0,-1.48)),"walk doorway")
 await align_target(Props.DOOR_FACE)
 await button(head.primary);await wait(.72)
 await _pair("open-door",true)
 check(await walk_to(Vector3(.09,0,-.48)) and walker.outdoor,"real outdoor threshold")
 await align_target(Vector3(0,1.45,25))
 await _pair("outside",true)
 print("DISTRICT_OCCLUSION_RESULT ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)
