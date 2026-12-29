extends "res://tests/guard_free_look.gd"
var walker
var initial_cards:Array
var initial_time:float
var joy_index:=9
var received_path:Array[Vector3]=[]
var native_stats:=[]
var panorama:=false
var sparse_capture:=false
var keep_rendering:=false

func joy(at:Vector2,pressed:bool)->void:
 var ev:=InputEventScreenTouch.new()
 ev.position=at;ev.pressed=pressed;ev.index=joy_index
 root.push_input(ev,true);await process_frame
func push_stick(at:Vector2)->void:
 var ev:=InputEventScreenDrag.new()
 ev.position=at;ev.index=joy_index
 root.push_input(ev,true);await process_frame
func joy_center()->Vector2:
 return table.table_hit.get_global_rect().position+Vector2(42.,table.table_hit.size.y-122.)
func button(b:Button)->void:
 # Old mechanism tests still ask to sit/stand through the old handle.
 # Follow the same new context path as a real player; never click hidden UI.
 if is_instance_valid(walker) and b==walker.button:
  if walker.active:await align_target(walker.CHAIR)
  elif head.primary.text!="Встать" and (not head.secondary.visible or head.secondary.text!="Встать"):
   await align_target(table.camera.global_position+Vector3(.1,0.,1.))
  await super.button(head.secondary if not walker.active and head.secondary.visible and head.secondary.text=="Встать" else head.primary)
  return
 await super.button(b)
func align_target(target:Vector3)->void:
 var ray:Vector3=(target-table.camera.position).normalized()
 var y:=atan2(-ray.x,-ray.z)
 var p:=asin(ray.y)
 await swipe(Vector2(-wrapf(y-head.yaw,-PI,PI),head.pitch-p)/head.look_sensitivity(),12)
 await wait(.22)
func walk_to(target:Vector3,secs:=5.)->bool:
 var elapsed:=0.
 var p:=joy_center()
 await joy(p,true)
 while walker.horizontal(walker.body.position,target)>.15 and elapsed<secs:
  var offset:Vector3=(target-walker.body.position)
  offset.y=0.;offset=offset.limit_length()
  var basis:=Basis(Vector3.UP,head.yaw)
  var axis:=Vector2(offset.dot(basis.x),offset.dot(basis.z)).limit_length()
  # Full thumb travel until final approach; no programmatic player teleport.
  var dist:float=walker.horizontal(walker.body.position,target)
  axis=axis.normalized()*clampf(dist*2.7,.32,1.)
  await push_stick(p+axis*52.);elapsed+=walker.get_process_delta_time()
  await process_frame;elapsed+=walker.get_process_delta_time()
  received_path.append(walker.body.position)
 await joy(p,false)
 await wait(.14)
 var ok:bool=walker.horizontal(walker.body.position,target)<=.19
 print("WALK WAYPOINT ",target," -> ",walker.body.position," ok=",ok)
 return ok
func native_frame(name:String)->void:
 if DisplayServer.get_name()!="headless":
  if sparse_capture:table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  await process_frame
  await frame(name)
  var row=[name,table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)]
  native_stats.append(row);print("WALK_FRAME_STATS ",row)
  if sparse_capture and not keep_rendering:table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
func outdoor_panorama(label:String,altitude:=0.10,bearings:=8)->void:
 # Actual touch-driven views, no camera pose injection. Time is fixture-set
 # separately so the full shift need not take 12 real minutes to demonstrate.
 for i in range(bearings):
  var bearing:=float(i)*TAU/float(bearings)
  var dir:=Vector3(sin(bearing),altitude,-cos(bearing))
  await align_target(table.camera.position+dir*25.)
  await native_frame(label+"-%02d"%i)
func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
  elif a=="panorama":panorama=true
  elif a=="sparse":sparse_capture=true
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
 check(is_instance_valid(walker) and walker.collider_count>12,"actual prewarmed physical scene collision")
 initial_cards=table.state.cols.duplicate(true);initial_time=table.night.seconds
 await native_frame("01-seated")
 print("WALK_CAPTURE_BEGIN ",Engine.get_process_frames())
 await button(walker.button);await wait(1.11)
 check(walker.active and not table.is_at_table(),"standing from actual guard UI")
 # Physically approach the relocated desk phone, then resume at the same standing spot.
 check(await walk_to(Vector3(.05,0.,-2.45)),"walk into new central aisle")
 check(await walk_to(Vector3(-1.27,0.,-3.12)),"approach left desk phone")
 await align_target(Props.PHONE_AT+Vector3.UP*.08)
 var previous:Vector3=walker.body.position
 await button(head.primary);await wait(.75)
 check(flow.mode=="phone" and walker.suspended,"nearby phone uses existing order UI")
 await button(flow.return_button);await wait(.70)
 check(walker.active and walker.body.position.distance_to(previous)<.02,"focus returns to actual standing position")
 await align_target(Vector3(0,1.38,-.9))
 await native_frame("02-standing")
 # THUMB starts wherever pressed, not at a painted lower-left origin.
 # Reposition inside the actual TextureRect (not an overlay button).
 var viewport_origin:Vector2=table.table_hit.get_global_rect().position
 var press_at:=viewport_origin+Vector2(184.,223.)
 var neutral:Vector3=walker.body.position
 await joy(press_at,true);await wait(.12)
 check(walker.axis.is_zero_approx() and walker.body.position.distance_to(neutral)<.008,"off-centre pointer-down is neutral")
 check(walker.pad.visible and walker.pad.get_global_rect().get_center().distance_to(press_at)<1.,"stick is drawn under the real touch")
 await push_stick(press_at+Vector2(2.,2.));await wait(.12)
 check(walker.axis.is_zero_approx() and walker.body.position.distance_to(neutral)<.008,"resting thumb jitter stays in dead zone")
 await push_stick(press_at+Vector2(-55.,0.));await wait(.18)
 check(walker.axis.x<-.97 and walker.body.position.distance_to(neutral)>.19,"actual leftward displacement from the floating control")
 var cancel:=InputEventScreenTouch.new()
 cancel.index=joy_index;cancel.position=press_at;cancel.canceled=true
 root.push_input(cancel,true);await process_frame
 check(walker.axis.is_zero_approx() and walker.pointer==-2 and not walker.pad.visible,"cancel cannot leave movement stuck")
 var next_point:=viewport_origin+Vector2(118.,292.)
 await joy(next_point,true)
 check(walker.axis.is_zero_approx() and walker.pad.get_global_rect().get_center().distance_to(next_point)<1.,"second press relocates without inheriting axis")
 await joy(next_point,false)
 # Recover our neutral starting point before the established door route.
 check(await walk_to(Vector3(.05,0.,-2.45)),"round the physical chair via center aisle")
 check(await walk_to(walker.STAND),"new input navigates back toward the chair")
 # Two distinct touch IDs: hold joystick while a second finger turns head.
 var before_dual:Vector3=walker.body.position
 var yaw_before:float=head.yaw
 var center:=joy_center()
 await joy(center,true);await push_stick(center+Vector2(0,-45))
 await swipe(Vector2(30,0),5);await wait(.15);await joy(center,false)
 check(walker.body.position.distance_to(before_dual)>.15 and absf(wrapf(head.yaw-yaw_before,-PI,PI))>.12,"simultaneous movement and right-thumb look")
 check(table.camera.basis.is_equal_approx(head.wanted.basis),"standing camera uses actual look this frame without catch-up")
 check(table.camera.position.distance_to(walker.body.position+Vector3.UP*walker.EYE_HEIGHT)<.06,"standing eye remains within one physics step of its body")
 check(is_equal_approx(table.camera.fov,65.),"standing camera matches Digger FOV, without altering seated optics")
 var before_keys:Vector3=walker.body.position
 var key_event:=InputEventKey.new();key_event.physical_keycode=KEY_W;key_event.pressed=true
 Input.parse_input_event(key_event);await wait(.25);key_event.pressed=false;Input.parse_input_event(key_event)
 check(walker.body.position.distance_to(before_keys)>.12,"desktop WASD drives the same physical body")
 check(await walk_to(Vector3(.05,0,-2.45)),"leave the desk along right aisle")
 check(await walk_to(Vector3(.12,0,-1.48)),"approach physical doorway")
 await align_target(Props.DOOR_FACE)
 check(head.tool=="door" and head.primary.text=="Открыть дверь","walking contextual door target")
 # Attempt to walk through the shut real leaf, then open from near range.
 var through:bool=await walk_to(Vector3(.05,0,-.52),1.6)
 check(not through and walker.body.position.z<-.94,"closed door physically stops body")
 await align_target(Props.DOOR_FACE)
 await button(head.primary);await wait(.72)
 check(flow.props.walk_door_open and flow.props.door.rotation.y< -1.5,"actual leaf opens")
 check(await walk_to(Vector3(.09,0,-.48)) and walker.outdoor,"same scene body crosses real threshold")
 await native_frame("03-rear-street")
 if panorama:
  await outdoor_panorama("rear-dusk",.10,4)
 # The two original yard areas connect physically along the side paths.
 check(await walk_to(Vector3(.10,0,.25),6.),"clear porch in rear apron")
 check(await walk_to(Vector3(2.90,0,.25),6.),"actual rear-to-side passage")
 check(await walk_to(Vector3(3.35,0,-1.22),4.),"side approach clear")
 await align_target(Vector3(-.4,.95,-3.3))
 await native_frame("04-booth-side")
 if sparse_capture:
  keep_rendering=true;table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  await RenderingServer.frame_post_draw
  print("DISTRICT_FILM_BEGIN ",Engine.get_process_frames())
 check(await walk_to(Vector3(3.35,0,-4.88),8.),"walk alongside cabin")
 check(await walk_to(Vector3(1.95,0,-6.75),5.),"connected front yard")
 await align_target(Vector3(0,.65,-10.65))
 await native_frame("05-front-yard")
 check(await walk_to(Vector3(2.15,0,-12.20),7.),"walk further into modeled front courtyard")
 var nearest:Array=[]
 for row:Dictionary in walker.site.actors:
  if row.node.visible:nearest.append(row.node)
 check(not nearest.is_empty() and walker.site.steps>0,"independent moving pedestrians with planted-foot animation")
 if not nearest.is_empty():
  await align_target(nearest[0].global_position+Vector3.UP*.85)
 await wait(.60)
 await native_frame("05b-real-passer")
 if panorama:
  await outdoor_panorama("front-dusk")
  await outdoor_panorama("elevated-dusk",1.3,4)
  if sparse_capture:
   print("DISTRICT_FILM_END ",Engine.get_process_frames())
   keep_rendering=false;table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
  # Exact times are deliberately fixture-selected, all view and locomotion
  # still real input; production tick sets sun, ambient, and street lighting.
  for row in [["night",350.],["daybreak",650.]]:
   table.night.seconds=row[1];table.quiet_paint=0.
   await wait(.42)
   if sparse_capture:
    keep_rendering=true;table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    await RenderingServer.frame_post_draw
    print("DISTRICT_FILM_"+row[0]+"_BEGIN ",Engine.get_process_frames())
   await outdoor_panorama(row[0],.10,4)
   if sparse_capture:
    print("DISTRICT_FILM_"+row[0]+"_END ",Engine.get_process_frames())
    keep_rendering=false;table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
   check(not table.night.finished,"shift still live in "+row[0]+" fixture")
 check(await walk_to(Vector3(3.35,0,-4.80),9.),"return along same authored route")
 check(await walk_to(Vector3(3.35,0,-1.22),8.),"return to rear")
 check(await walk_to(Vector3(2.90,0,.25),4.),"around corner without clipping")
 check(await walk_to(Vector3(.10,0,.25),6.),"cross rear apron outside porch")
 check(await walk_to(Vector3(.09,0,-.48),6.),"find actual entrance")
 # The return waypoint must be beyond the real 43cm door safety zone.
 # At 60Hz the old -1.48 target stopped at -1.34158 (40.4cm), so
 # the runtime correctly refused to swing a door into the player's body.
 check(await walk_to(Vector3(.10,0,-1.64),5.) and not walker.outdoor,"enter same live booth")
 check(absf(walker.body.position.z-Props.DOOR_AT.z)>=.43,"actually clear the safety zone before closing")
 await align_target(Props.DOOR_FACE+Vector3(0,0,.0))
 await button(head.primary);await wait(.73)
 check(not flow.props.walk_door_open and absf(flow.props.door.rotation.y)<.06,"can close rear door on safe side")
 check(await walk_to(Vector3(.05,0,-2.45)),"round chair on return")
 check(await walk_to(walker.STAND),"physically approach chair")
 await button(walker.button);await wait(1.42)
 check(not walker.active and table.is_at_table(),"seat aligns to actual desk")
 check(table.state.cols==initial_cards,"same FreeCell state after movement")
 check(table.night.seconds>initial_time+8. and walker.total_distance>12.,"shift and walking distance progress continuously")
 check(table.camera.position.distance_to(table.table_transform.origin)<.02,"returns to original seated eye")
 check(walker.support_samples>40 and walker.min_support<.035 and walker.max_support>.038,"physical ground rays measure authored timber and driveway height (R11 range up to 4.1 cm)")
 await native_frame("06-returned-deck")
 print("WALK_CAPTURE_END ",Engine.get_process_frames())
 print("WALK_RUNTIME ",checks-failure,"/",checks," stats=",native_stats," distance=",walker.total_distance," colliders=",walker.collider_count)
 quit(0 if failure==0 else 1)
