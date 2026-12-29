extends "res://tests/digger_quarry_entry.gd"

func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 var world:Node2D=g.world
 var view:SubViewport=g.display.viewport
 var old_mode:=world.process_mode
 var old_render:=view.render_target_update_mode
 var world_id:=world.get_instance_id()
 var original_player:Vector2=g.player.position
 var old_time:float=g.strategy.state.time
 var old_scripts:Array=[g.work_board.is_processing(),g.sound.street.is_processing(),g.sound.district_sound.is_processing(),g.sound.city_horizon.is_processing()]
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("JobTest_digger"))
 lab=g.view.guard_lab
 check(is_instance_valid(lab),"public quarry entered")
 if not is_instance_valid(lab):quit(2);return
 var deadline:=Time.get_ticks_msec()+120000
 while not lab.ready_play and Time.get_ticks_msec()<deadline:await process_frame
 check(lab.ready_play,"quarry fully loaded")
 var active:int=0
 for n in world.find_children("*","",true,false):
  if n.can_process() and (n.is_processing() or n.is_physics_processing()):active+=1
 var city_polls:int=0
 for n in [g.work_board,g.sound.street,g.sound.district_sound,g.sound.city_horizon]:
  if n.can_process() and n.is_processing():city_polls+=1
 print("DIGGER WORLD ISOLATION active=",active," city_polls=",city_polls," viewport=",view.render_target_update_mode," picture_visible=",g.display.picture.visible," world_visible=",world.visible)
 check(g.guard_world_isolated() and world.process_mode==Node.PROCESS_MODE_DISABLED and view.render_target_update_mode==SubViewport.UPDATE_DISABLED and not world.visible and not g.display.picture.visible,"world hidden and paused in quarry")
 check(active==0 and city_polls==0,"no hidden city callbacks")
 var before:float=lab.operations.watch.seconds
 await wait(.5)
 check(lab.operations.watch.seconds==before,"no check-in no work clock")
 check(g.strategy.state.time==old_time and g.player.position==original_player and world.get_instance_id()==world_id,"city identity and state preserved")
 lab.back();await process_frame;await process_frame;await process_frame
 check(not g.guard_world_isolated() and world.process_mode==old_mode and view.render_target_update_mode==old_render,"exact old processing restored")
 check(old_scripts==[g.work_board.is_processing(),g.sound.street.is_processing(),g.sound.district_sound.is_processing(),g.sound.city_horizon.is_processing()],"exact city callback flags restored")
 check(g.world.get_instance_id()==world_id and g.player.position==original_player,"no world recreation or position jump")
 print("DIGGER WORLD ISOLATION R27 ",checks-failures,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failures>0))
