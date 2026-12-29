extends "res://tests/guard_walk_runtime.gd"
const Tray=preload("res://scripts/jobs/guard_durak_tray.gd")
const SupplyModel=preload("res://scripts/jobs/guard_supply.gd")
const W=preload("res://scripts/jobs/guard_night.gd")

func _test()->void:
 root.size=Vector2i(960,540);Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 while table.has_meta("guard_warming"):await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check in");quit(2);return
 head=table.head_look;flow=table.supply;walker=head.walk
 var dog=table.cozy.dog
 var link=table.zhuchka_link
 var start_stock:float=table.supply_stock.satiety
 check(head.dog_satiety.visible and head.dog_satiety.text.contains(str(floori(start_stock))),"real HUD reads real stock")
 var context_point:Vector3=Tray.SURFACE
 await focus("dog_cards")
 check(head.primary.text=="Играть с Жучкой","card stand has a distinct usable context")
 await button(head.primary);await wait(.60)
 check(table.durak_panel.visible and link.behavior.playing,"physical stand opens existing paid picker AND calls dog")
 var priced:=_find_button(table.durak_panel,"Играть за $5")
 await button(priced)
 check(table.durak_panel.has_live_deal(),"actual tap makes a real paid deal")
 await wait(2.4)
 check(dog.global_position.distance_to(link.route_marks[&"table"])<.02 and dog.pose_name==&"sitting","same rig arrived and sits")
 check(table.camera.global_position.distance_to(Tray.PLAYER_EYE)<.015 and not table.camera.is_position_behind(context_point),"new table is framed fully seated")
 await native_frame("guard-durak-left")
 await button(head.back);await wait(.62)
 check(table.durak_panel.has_live_deal() and not table.durak_panel.visible,"exiting keeps real deal")
 await button(walker.button);await wait(1.09)
 check(await walk_to(Vector3(1.10,0.,-3.36)),"leave the actual Durak chair via clear right aisle")
 check(await walk_to(Vector3(.05,0,-2.45)),"right side of chair remains passable")
 check(await walk_to(Vector3(-.48,0,-2.05)),"walk across clear aisle next to moved card stand")
 check(await walk_to(Vector3(.13,0,-1.47)),"walk to rear door without crossing table or dog")
 var clear_clock:int=dog.foot_clip
 var sniffed:=0
 link.performance_cue.connect(func(key:StringName,_s:float):
  if key==&"sniff":dog.set_meta("qa_sniff",true))
 await wait(26.)
 sniffed=int(dog.has_meta("qa_sniff"))
 check(sniffed>0 and dog.foot_clip>clear_clock,"autonomous indoor movement uses actual paws, sniff pose and foley")
 table.night.dogs=0.;table.supply_stock.satiety=89.999
 table.night.index=0;table.night.stage="approach";table.night.progress=.30;table.night.started=table.night.seconds-1.0
 await wait(.10)
 check(table.night.stage=="approach" and table.night.dogs==0.,"below 90% does not automatically intercept")
 table.supply_stock.satiety=90.
 await wait(.10)
 check(table.night.stage=="flee" and table.night.last=="dogs" and table.night.dogs>SupplyModel.dog_cooldown(90.)-.50,"exactly 90% intercepts automatically without input and starts hunger-dependent cooldown")
 var left:=false
 var door_open:=false
 var outside_count:=0
 for i in 315:
  await process_frame
  door_open=door_open or (flow.props.dog_door_open and flow.props.door.rotation.y< -1.5)
  left=left or dog.global_position.z> -.65
  if dog.global_position.z< -4.85:outside_count+=1
 check(left and door_open and outside_count>0,"same actual rig traverses open door and reaches front yard")
 # The revised fenced yard is larger than the old scripted chase path.
 # Verify the full physical return within a bounded 20s, not an arbitrary
 # render-frame count. Record progress to distinguish distance from a hang.
 var was_returned:=false
 var return_started:float=table.night.seconds
 while table.night.seconds-return_started<20.:
  was_returned=not flow.props.dog_door_open and table.yard.cast.dog_mode==0 and dog.is_processing() and dog.global_position.z< -1.3
  if was_returned:break
  await process_frame
 print("DOG RETURN ",was_returned," after initial 315 frames + ",table.night.seconds-return_started,"s; mode=",table.yard.cast.dog_mode," waypoint=",table.yard.cast.waypoint," position=",dog.global_position," door=",flow.props.dog_door_open," rig_process=",dog.is_processing())
 check(was_returned,"yard chase returns ownership, physical rig and door within bounded time")
 check(SupplyModel.dog_mode(90.)=="auto" and SupplyModel.dog_mode(89.999)=="command" and SupplyModel.dog_mode(50.)=="command" and SupplyModel.dog_mode(49.999)=="slow" and SupplyModel.dog_mode(20.)=="slow" and SupplyModel.dog_mode(19.999)=="refuse","inclusive 90% threshold and unchanged lower satiety tiers")
 print("GUARD DOG CARDS R8 ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame
 quit(0 if failure==0 else 1)
