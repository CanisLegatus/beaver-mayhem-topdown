extends "res://tests/guard_walk_runtime.gd"
var cues:Array=[]
var props
var portals
func _cue(key:String,phase:String)->void:
 var pose:=0.
 match key:
  "front_door":pose=portals.front_door.rotation.y
  "window_left","window_right":pose=portals.windows[key].rotation.y
  "rear_door":pose=props.door.rotation.y
  "gate":pose=walker.gate.rotation.y
  "vehicle_gate":pose=props.vehicle_gate_aperture
  "cabinet":pose=props.cabinet_door.rotation.y
 cues.append([key,phase,pose])
func phases(key:String)->Array:
 return cues.filter(func(c):return c[0]==key).map(func(c):return c[1])
func contacts_at_rest()->bool:
 for c in cues:
  if c[1]=="latch" and absf(float(c[2]))>.008:return false
 return true
func _test()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 while table.has_meta("guard_warming"):await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(2);return
 head=table.head_look;flow=table.supply;walker=head.walk;props=flow.props;portals=table.cozy.portals
 g.sound.muted=false;table.sound.set_focused(true)
 props.hinge_cue.connect(_cue)
 check(table.sound._available(),"actual shift focused and unmuted")
 check(is_equal_approx(walker.WALK_SPEED,2.05) and walker.WALK_SPEED/walker.STEP_DISTANCE<2.5,"same walk speed, heel strikes at brisk natural cadence")
 var max_clip:=0.
 for bank in walker.FOOT_BANKS.values():
  check(bank.size()==6,"six non-overlapping variants per walking surface")
  for clip in bank:
   max_clip=maxf(max_clip,clip.get_length())
   check(not clip.loop,"footstep is a one-shot, never a loop")
 check(max_clip<walker.STEP_DISTANCE/walker.WALK_SPEED,"longest clip ends before next full-speed strike")
 for key:String in props.HINGE_CUES:
  for phase:String in ["open","close_move","latch"]:
   var clip:AudioStreamOggVorbis=props.sound_cache.get(String(props.HINGE_CUES[key])+"_"+phase)
   check(is_instance_valid(clip) and not clip.loop,"preloaded discrete hinge clip "+key+" "+phase)
 check(props.sound_cache.front_open!=props.sound_cache.rear_open and props.sound_cache.front_latch!=props.sound_cache.rear_latch,"front and rear door audio differs")
 await button(walker.button);await wait(1.11)
 check(walker.active,"stand in actual guard activity")
 var start_steps:int=walker.physical_steps;var start_distance:float=walker.total_distance
 check(await walk_to(Vector3(.05,0.,-2.45)),"walk central aisle")
 check(await walk_to(Vector3(1.10,0.,-3.36)),"approach real right window")
 var distance:float=walker.total_distance-start_distance
 var steps:int=walker.physical_steps-start_steps
 print("FOLEY_WALK distance=",distance," steps=",steps," max_cadence=",walker.WALK_SPEED/walker.STEP_DISTANCE," max_sample=",max_clip)
 check(steps>=2 and absf(float(steps)-distance/walker.STEP_DISTANCE)<1.02,"steps follow actual traveled distance")
 await align_target(portals.target_point("window_right"));check(head.tool=="window_right","frame interaction at real sash")
 await button(head.primary);await wait(.16)
 check(phases("window_right")==["close_move"],"window swing begins without early slam")
 await wait(.5)
 check(phases("window_right")==["close_move","latch"],"window latch once at physical closure")
 await align_target(portals.target_point("window_right"))
 check(portals.toggle("window_right",walker.body.position),"actual window reopens")
 await wait(.62)
 check(phases("window_right")==["close_move","latch","open"],"window opening different sample, no close cue")
 check(await walk_to(Vector3(.00,0.,-2.45)),"cross central aisle")
 check(await walk_to(Vector3(-1.80,0.,-3.63)),"near front door")
 await align_target(portals.target_point("front_door"));check(head.tool=="front_door","context selects real door")
 await button(head.primary);await wait(.62)
 check(phases("front_door")==["open"],"opening front door one-shot")
 await align_target(portals.target_point("front_door"))
 check(portals.toggle("front_door",walker.body.position),"actual door closes")
 await wait(.16)
 check(phases("front_door")==["open","close_move"],"front close begins without impact")
 await wait(.55)
 check(phases("front_door")==["open","close_move","latch"],"front closing contact one-shot")
 # Walk through the actual leaf, close it on the weather side, and use the
 # new exterior knob through the real contextual action.
 await align_target(portals.target_point("front_door"))
 await button(head.primary);await wait(.62)
 check(await walk_to(Vector3(-2.00,0.,-5.62),5.) and walker.outdoor,"physical walk outside front door")
 check(portals.toggle("front_door",walker.body.position),"close front leaf from weather side")
 await wait(.62)
 var outside_handle:Vector3=portals.front_door.to_global(portals.FRONT_HANDLE_OUTSIDE)
 check(portals.target_point("front_door").distance_to(outside_handle)<.002,"context chooses genuine exterior handle")
 await align_target(outside_handle)
 check(head.tool=="front_door" and head.primary.visible,"actual outdoor front handle selectable")
 await button(head.primary);await wait(.62)
 check(portals.front_open(),"outdoor action physically reopens front leaf")
 check(await walk_to(Vector3(-2.00,0.,-3.76)) and not walker.outdoor,"same doorway permits walking back inside")
 props.set_walk_door(true);await wait(.72)
 props.set_walk_door(false);await wait(.72)
 check(phases("rear_door")==["open","close_move","latch"],"rear door phases use actual leaf motion")
 # Isolate gate motion from auto-close triggered by our already checked-in
 # player's position. The actual component and sound remain live.
 walker.set_physics_process(false)
 walker._animate_gate(true);await wait(.75);walker._animate_gate(false);await wait(.75)
 walker.set_physics_process(true)
 check(phases("gate")==["open","close_move","latch"],"personnel gate independently uses metal recordings")
 for aperture in [.1,.4,.6,.85,1.,.98,.8,.42,.1,.0006,.0001,0.]:
  props.set_vehicle_gate_aperture(aperture);await process_frame
 check(phases("vehicle_gate")==["open","close_move","latch"],"vehicle gate emits once per phase even many aperture samples")
 props.animate_action("tea");await wait(.61);props.animate_action("coffee");await wait(.61);props.animate_action("close");await wait(.48)
 check(phases("cabinet")==["open","close_move","latch"],"cabinet real swing, repeat inspect not repeated opening")
 var exterior:=portals.front_door.find_child("FrontDoorLeaf · Exterior brass",false,false) as MeshInstance3D
 var interior:=portals.front_door.find_child("FrontDoorLeaf · Old brass",false,false) as MeshInstance3D
 check(is_instance_valid(exterior) and is_instance_valid(interior) and exterior.get_active_material(0)==interior.get_active_material(0),"both matching brass handle meshes follow real hinge")
 check(contacts_at_rest(),"all actual close impulses coincide with the physical closed position")
 print("FOLEY_CUES ",cues)
 print("GUARD_FOLEY_R15 ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)
