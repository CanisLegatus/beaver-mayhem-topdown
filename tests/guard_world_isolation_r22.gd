extends "res://tests/guard_free_look.gd"
## Real public test activity, including normal campaign world already loaded.
func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 # This test deliberately uses the normal entry; the main world must exist.
 check(is_instance_valid(g.world),"campaign world is mounted before guard lab")
 if not is_instance_valid(g.world):g.queue_free();await process_frame;quit(2);return
 var world:Node2D=g.world
 var view:SubViewport=g.display.viewport
 var old_mode:=world.process_mode
 var old_render:=view.render_target_update_mode
 var original_id:=world.get_instance_id()
 var original_player:Vector2=g.player.position
 var old_count:=world.get_child_count()
 var old_time:float=g.strategy.state.time
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 check(g.guard_world_isolated() and world.process_mode==Node.PROCESS_MODE_DISABLED and view.render_target_update_mode==SubViewport.UPDATE_DISABLED and not world.visible and not g.display.picture.visible,"city viewport and world processing disabled during public guard entry")
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(2);return
 var before:float=table.night.seconds
 await wait(1.0)
 check(table.night.seconds>before+.5,"local guard clock still advances")
 check(g.strategy.state.time==old_time and g.player.position==original_player and world.get_instance_id()==original_id and world.get_child_count()==old_count,"city time and population frozen, world remains resident")
 check(view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"no world draw while shift runs")
 g.view.guard_lab.leave();await process_frame;await process_frame;await process_frame
 check(not g.guard_world_isolated() and world.process_mode==old_mode and view.render_target_update_mode==old_render,"leaving restores exact previous process and viewport modes")
 check(world.get_instance_id()==original_id and g.player.position==original_player,"no world recreation or position jump")
 print("GUARD WORLD ISOLATION ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
