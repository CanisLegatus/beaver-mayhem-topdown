extends "res://tests/guard_walk_runtime.gd"
## Public test starts in the yard. All travel and the check-in use the same
## physical control / context route as the phone. Wall clock moves, watch doesn't.
func walk_to(target:Vector3,secs:=5.)->bool:
 var elapsed:=0.
 var p:=joy_center();await joy(p,true)
 while walker.horizontal(walker.body.position,target)>.15 and elapsed<secs:
  var offset:Vector3=target-walker.body.position;offset.y=0.;offset=offset.limit_length()
  var basis:=Basis(Vector3.UP,head.yaw)
  var direction:=Vector2(offset.dot(basis.x),offset.dot(basis.z)).limit_length()
  direction=direction.normalized()*clampf(walker.horizontal(walker.body.position,target)*2.7,.32,1.)
  await push_stick(p+direction*52.);elapsed+=walker.get_process_delta_time();await process_frame;elapsed+=walker.get_process_delta_time()
 await joy(p,false);await wait(.14)
 var ok:bool=walker.horizontal(walker.body.position,target)<=.19
 print("CHECKIN WALK ",target," -> ",walker.body.position," ok=",ok)
 return ok
class LabOwner extends Node:
 var lab_front:=false
 var mode:="jobs"
 var separated:Node
 var low_quality:=false
func _test()->void:
 var direct:=false
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
  elif a=="lab_entry":direct=true
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 if direct:
  var owner:=LabOwner.new();root.add_child(owner)
  var host:=Control.new();host.size=Vector2(960,540);owner.add_child(host)
  var lab:=preload("res://scripts/jobs/guard_shift_lab.gd").new();owner.add_child(lab);lab.begin(owner,host)
  table=lab.screen.content
 else:
  g=Game.new();root.add_child(g);await process_frame
  await button(g.view.panel.get_node("FrontMenu").actions.Districts)
  await button(g.view.panel.get_node("OpenTestJobs"))
  await button(g.view.panel.get_node("GuardShiftLab"))
  table=g.view.guard_lab.screen.content
 var deadline:=Time.get_ticks_msec()+120000
 while table.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:await process_frame
 head=table.head_look;flow=table.supply;walker=head.walk
 if not pictures.is_empty():sparse_capture=true;table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 check(table.checkin_waiting() and walker.active and walker.outdoor,"arrive physically in outside corner before clock")
 var original=table.state.cols.duplicate(true);var stock=table.supply_stock.duplicate(true)
 var solar:float=table.sky.solar_elevation
 await wait(.35)
 check(is_zero_approx(table.night.seconds) and table.sky.solar_elevation==solar,"clock and solar elevation unchanged prior to check-in")
 table._activate(Vector2i(0,0));table._undo();table._open_durak();table._tea_action();table._intercept("dogs");flow.show_mode("phone")
 check(table.state.cols==original and not table.durak_panel.visible and stock==table.supply_stock and flow.mode.is_empty(),"cards, Durak, supplies and working actions locked")
 check(not table.check_in(),"cannot remotely check in outside")
 await native_frame("01-arrival")
 check(walker.body.position.z<walker.GATE_PIVOT.z and walker.gate.get_child_count()>0,"start outside real fence")
 await align_target(walker.GATE_TARGET)
 check(head.tool=="gate" and head.primary.text=="Открыть калитку","authored front gate chosen by reticle")
 await button(head.primary);await wait(.75)
 check(walker.gate_open and walker.gate.rotation.y>1.3,"physical moving gate opens before crossing")
 check(await walk_to(Vector3(5.04,0.,-17.05),6.),"enter physical gate from street using touch")
 await wait(.75)
 check(not walker.gate_open and walker.crossed_entrance,"entrance closes safely behind walker")
 check(await walk_to(Vector3(2.42,0.,-15.35),8.),"cross clear corner away from dumpster")
 check(await walk_to(Vector3(2.00,0.,-12.40),8.),"follow actual gap between dumpster and bags")
 check(await walk_to(Vector3(1.95,0.,-6.75),12.),"walk from gate to cabin")
 check(await walk_to(Vector3(3.35,0.,-4.80),8.),"walk to cabin side")
 check(await walk_to(Vector3(3.35,0.,-1.22),8.),"walk along cabin wall")
 check(await walk_to(Vector3(2.90,0.,.25),6.),"walk into clear rear approach")
 check(await walk_to(Vector3(.10,0.,.25),6.),"cross rear apron around porch furniture")
 check(await walk_to(Vector3(.10,0.,-.48),6.),"walk to exterior door")
 await align_target(Props.DOOR_FACE)
 check(head.tool=="door","door context before check-in")
 await button(head.primary);await wait(.72)
 check(flow.props.walk_door_open,"open physical door")
 check(await walk_to(Vector3(.10,0.,-1.65),6.),"enter room before clock starts")
 check(not walker.outdoor and is_zero_approx(table.night.seconds),"inside without loss of work time")
 check(await walk_to(Vector3(.05,0.,-2.45),6.),"clear inside path to seat")
 check(await walk_to(walker.STAND,6.),"walk to work chair")
 await align_target(walker.CHAIR)
 check(head.tool=="chair" and head.primary.text=="Сесть","look at actual chair exposes the action button")
 await button(head.primary);await wait(1.38)
 check(not walker.active and table.is_at_table() and is_zero_approx(table.night.seconds),"sit freely before shift")
 table._activate(Vector2i(0,0));table._ask_durak()
 check(table.state.cols==original and not table.durak_panel.visible and table.notice.text.contains("Начните смену"),"seated card actions still locked")
 check(head.primary.text=="Встать","sit to stand uses same primary action")
 await button(head.primary);await wait(1.11)
 check(walker.active and await walk_to(Vector3(.05,0.,-2.45),6.),"stand into central aisle")
 check(await walk_to(Vector3(-1.55,0.,-3.18),6.),"walk along left clear aisle to physical clock")
 await align_target(table.CHECKIN_TARGET)
 check(is_instance_valid(table.checkin_terminal) and head.tool=="checkin" and head.primary.text=="Начать смену","physical clock target shows Check-in")
 await native_frame("02-check-in")
 await button(head.primary);await wait(.3)
 check(not table.checkin_waiting() and table.night.seconds>0. and table.night.seconds<2.,"clock starts once upon actual touch")
 check(table.positions.is_empty() and not table.state.get("dealt",true),"new shift starts on an empty physical table")
 var before:float=table.night.seconds
 check(not table.check_in(),"repeated clock press cannot restart")
 await wait(.3)
 check(table.night.seconds>before,"timer keeps running")
 await native_frame("03-clock-running")
 print("Guard check-in actual route: ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)
