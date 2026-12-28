extends "res://tests/guard_walk_runtime.gd"
## Runtime from ordinary guard job. Use real touches for free-look and
## actual floating-stick locomotion through the authored moving front leaf.
func look_to(world:Vector3)->void:
 await align_target(world)
func action(key:String)->bool:
 await look_to(table.cozy.portals.target_point(key))
 var ok:bool=head.tool==key and head.primary.visible
 check(ok,"contextual physical target "+key+" got "+head.tool)
 if ok:
  await button(head.primary)
  await wait(.62)
 return ok
func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=");sparse_capture=true
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 while table.has_meta("guard_warming"):
  if sparse_capture:table.viewport.size=Vector2i(160,90)
  await process_frame
 if sparse_capture:
  table.viewport.size=Vector2i(960,540)
  table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(2);return
 head=table.head_look;flow=table.supply;walker=head.walk
 g.sound.muted=false;table.sound.set_focused(true)
 print("GUARD AUDIO QA ",table.sound.focused," ",table.can_process()," ",table.get_parent().get("page")," ",g.mode," ",g.sound.muted," ",table.sound._available())
 var portals=table.cozy.portals
 check(portals.moving_meshes.size()==11,"separate actual leaf/sashes, glass and handle")
 var seated:Vector3=table.camera.position
 var leaf:Node3D=portals.front_door
 for h:float in [.30,1.04,1.78]:
  var target:=leaf.to_global(Vector3(.34,h,0.))
  var eye:=target+leaf.global_basis.z*.85
  check(head._door_face_score(leaf,eye,(target-eye).normalized(),.78,2.06)<1.,"whole leaf remains targetable at height %.2f"%h)
 var body:Vector3=walker.body.position
 var before:Basis=table.camera.basis
 await swipe(Vector2(190.,-35.));await wait(.35)
 check(table.camera.position.distance_to(seated)<.001 and walker.body.position==body and not table.camera.basis.is_equal_approx(before),"main desk swipe changes head rotation only")
 await swipe(Vector2(0.,-180.));await wait(.35)
 check(table.camera.position.distance_to(seated)<.001 and not walker.active and not table.night.outside,"old upward quick-look gesture no longer moves camera")
 # Explicitly open the existing card activity. Gameplay UI initiates it;
 # the seat animation is expected once, free-look never translates after.
 await align_target(head._targets()["dog_cards"][0])
 check(head.tool=="dog_cards","physical Durak card table selected")
 if head.tool!="dog_cards":quit(1);return
 await button(head.primary);await wait(.6)
 var dog_eye:Vector3=table.camera.position
 check(table.dog_view and table.durak_panel.visible and dog_eye.distance_to(table.durak_transform.origin)<.005,"explicit activity reaches dog chair")
 var dog_body:Vector3=walker.body.position
 var panel:Control=table.durak_panel
 await button(_find_button(panel,"Играть за $5"))
 check(panel.has_live_deal(),"actual paid Durak hand begins")
 await native_frame("00-seated-durak")
 var saved_wager:Dictionary=table.night.get("durak_stake",{}).duplicate(true)
 var saved_balance:int=panel._stakes.balance.call()
 # Touch on the unoccupied left view; no click inside the right-hand card UI.
 var press:=InputEventScreenTouch.new()
 press.index=12;press.position=Vector2(360,100);press.pressed=true
 root.push_input(press,true);await process_frame
 for i in range(1,7):
  var dr:=InputEventScreenDrag.new();dr.index=12;dr.position=press.position+Vector2(-30.*i,0.);dr.relative=Vector2(-30,0)
  root.push_input(dr,true);await process_frame
 var release:=InputEventScreenTouch.new();release.index=12;release.position=Vector2(180,100);release.pressed=false
 root.push_input(release,true);await process_frame
 await wait(.3)
 check(table.camera.position.distance_to(dog_eye)<.001 and table.dog_view and walker.body.position==dog_body and not panel.visible and head.durak_look_away,"looking aside hides cards; eye stays at the Durak chair")
 var current:Dictionary=table.night.get("durak_stake",{})
 # Native rendering may give the real async opponent time to commit a
 # legal move during the swipe. Preserve the same hand, stake, log prefix
 # and balance; a natural dog turn must not count as a reset.
 var same_hand:bool=current.get("seed")==saved_wager.get("seed") and current.get("amount")==saved_wager.get("amount") and float(current.get("away",-1.))>=0. and current.get("checked")==saved_wager.get("checked")
 var history:Array=current.get("log",[])
 var before_log:Array=saved_wager.get("log",[])
 var appended_only:bool=history.size()>=before_log.size() and history.slice(0,before_log.size())==before_log
 for row:Variant in history.slice(before_log.size()):
  appended_only=appended_only and row is Array and row.size()==4 and int(row[0])==1
 print("DURAK_HAND_QA seed=",saved_wager.get("seed")," same=",same_hand," moves=",before_log.size(),"->",history.size()," append_dog_only=",appended_only," wallet_same=",int(panel._stakes.balance.call())==saved_balance)
 check(same_hand and appended_only and int(panel._stakes.balance.call())==saved_balance and panel.has_live_deal(),"looking cannot reset live hand or card wager")
 await swipe(Vector2(180.,0.));await wait(.25)
 check(panel.visible and not head.durak_look_away and table.camera.position.distance_to(dog_eye)<.001 and panel.has_live_deal(),"look back resumes the same paid hand in the same chair")
 panel.close_game();await wait(.3)
 check(table.camera.position.distance_to(dog_eye)<.001,"closing panel cannot move to another camera origin")
 # An explicit stand button returns physical movement from the Durak chair.
 await align_target(table.camera.position+Vector3(0,0,2.0))
 if head.tool!="stand":
  await align_target(table.camera.position+Vector3(0,2.0,0))
 check(head.tool=="stand","seated dog chair offers stand")
 if head.tool!="stand":quit(1);return
 await button(head.primary);await wait(1.13)
 check(walker.active and walker.horizontal(walker.body.position,dog_eye)<.02,"stand physically begins at same dog chair")
 # Both casements start open as in the authored original.
 check(table.sound.has_open_aperture() and portals.open_amount()>.99,"open physical casements admit outside sound")
 # Navigate via the aisle. Ray targets, hinges, and collisions are all live.
 check(await walk_to(Vector3(1.10,0.,-3.36)),"approach right window beside desk")
 if await action("window_right"):
  check(absf(portals.windows.window_right.rotation.y)<.005 and portals.windows.window_left.rotation.y>1.0,"right casement closes alone")
  check(table.sound.has_open_aperture(),"one window still admits the whole outside mix")
 check(await walk_to(Vector3(.00,0.,-2.45)),"cross central aisle")
 check(await walk_to(Vector3(-1.27,0.,-3.26)),"approach left window")
 if await action("window_left"):
  await wait(.5)
  print("CLOSED AUDIO ",portals.open_amount()," ",table.sound.aperture," ",table.sound.aperture_target()," ",table.sound.wall_filter.cutoff_hz," available=",table.sound._available())
  await native_frame("01-closed-window-sashes")
  check(portals.open_amount()<.001 and table.sound.aperture<.02 and table.sound.wall_filter.cutoff_hz<1100.0 and AudioServer.get_bus_volume_db(AudioServer.get_bus_index(table.sound.bed_bus))< -13.9,"closed windows and doors muffle the outside bed")
 # Door leaf closes a real aperture and moves with collision.
 check(await walk_to(Vector3(-1.80,0.,-3.63)),"walk close to front door")
 if await action("front_door"):
  await wait(.5)
  print("DOOR AUDIO ",portals.front_open()," ",portals.front_door.rotation.y," ",table.sound.aperture," ",table.sound.aperture_target()," ",table.sound.wall_filter.cutoff_hz," available=",table.sound._available()," mode=",g.mode)
  await native_frame("02-open-front-door")
  check(portals.front_open() and portals.front_door.rotation.y>1.55 and table.sound.wall_filter.cutoff_hz>8000. and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(table.sound.bed_bus)))<.01,"front door physically opens and restores outside sound")
  check(await walk_to(Vector3(-2.00,0.,-4.86)),"same physical body walks through the open front doorway")
  check(walker.outdoor and table.sound.has_open_aperture(),"outside listener full mix from physical position")
  await align_target(portals.FRONT_TARGET);await native_frame("03-open-door-exterior")
  check(await walk_to(Vector3(-2.,0.,-3.76)),"walk physically back through doorway")
  if await action("front_door"):
   await wait(.5)
   check(not portals.front_open() and absf(portals.front_door.rotation.y)<.005 and table.sound.aperture<.02,"front door shuts; all closed restores mute")
  # Try the closed door straight on; capsule must stop.
  var p:Vector2=joy_center()
  var target:=Vector3(-2.0,0.,-4.92)
  await joy(p,true)
  for i in range(30):
   var d:Vector3=(target-walker.body.position);d.y=0.;d=d.normalized()
   var basis:=Basis(Vector3.UP,head.yaw)
   await push_stick(p+Vector2(d.dot(basis.x),d.dot(basis.z))*52.)
   await physics_frame
  await joy(p,false)
  check(walker.body.position.z> -4.44 and not walker.outdoor,"closed physical door blocks player capsule")
 # Rear door supplies the same physical bus when both windows are closed.
 flow.props.set_walk_door(true);await wait(1.08)
 check(table.sound.has_open_aperture() and table.sound.aperture>.99,"rear door opening admits street too")
 flow.props.set_walk_door(false);await wait(1.08)
 check(not table.sound.has_open_aperture() and table.sound.aperture<.02,"closing rear door restores muffled mix")
 # Turning the camera alone cannot change acoustic state.
 var prior:float=table.sound.aperture
 await swipe(Vector2(180,0));await wait(.35)
 check(absf(table.sound.aperture-prior)<.02,"camera heading never changes closed/open audio state")
 print("GUARD_PORTALS_R14 ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)
