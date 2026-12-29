extends "res://tests/guard_walk_runtime.gd"
const Context=preload("res://tests/guard_context_fixture.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
func target_key(venue,key:String)->void:
 var target:Vector3=venue.targets()[key][0]
 walker.active=true;walker.suspended=false;walker._reset_motion(Vector3(1.71,.032,-3.72));walker._set_outdoor(false)
 var eye:Vector3=walker.body.position+Vector3.UP*walker.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 table.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
func await_host(venue)->void:
 var until:=Time.get_ticks_msec()+15000
 while Time.get_ticks_msec()<until:
  if is_instance_valid(venue.host) and venue.host._ready_session:return
  await process_frame
func await_camera_ready()->void:
 var deadline:=Time.get_ticks_msec()+5000
 while table.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame
 await wait(.10)
 while table.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame
func swipe_venue(venue,delta:Vector2,from:=Vector2(942.,505.))->void:
 var touch:=InputEventScreenTouch.new();touch.index=11;touch.position=from;touch.pressed=true;venue.input(touch)
 for i in range(1,7):
  var drag:=InputEventScreenDrag.new();drag.index=11;drag.position=from+delta*float(i)/6.;drag.relative=delta/6.;venue.input(drag);await wait(.025)
 var end:=InputEventScreenTouch.new();end.index=11;end.position=from+delta;end.pressed=false;venue.input(end)
func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):pictures=arg.trim_prefix("capture=")
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var graphics:=DisplayServer.get_name()!="headless"
 if graphics:table.viewport.disable_3d=true;sparse_capture=true
 var started:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-started<180000:await process_frame
 if table.has_meta("guard_warming"):printerr("FAIL guard warm did not complete");quit(1);return
 if graphics:table.viewport.disable_3d=false;table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 head=table.head_look;flow=table.supply;walker=head.walk
 check(Context.checked_in(table),"original guard check-in")
 if graphics:table.toggle_guard_breaker("breaker_7");table.toggle_guard_breaker("breaker_8")
 var venue=table.intellectual_venue
 check(is_instance_valid(venue) and is_instance_valid(venue.cabinet),"real guard cabinet mounted")
 if not is_instance_valid(venue) or not is_instance_valid(venue.cabinet):quit(1);return
 check(venue.targets().size()==21,"21 physical addressable cases")
 var key:="int_slot_rubik"
 target_key(venue,key)
 check(head.tool==key,"actual camera context targets Rubik case")
 await native_frame("intellectual-guard-cabinet")
 # Context dispatch, not a separately opened fake room.
 await button(head.primary);await await_host(venue)
 check(is_instance_valid(venue.host) and venue.host._ready_session,"picked real case and mounted held object in same camera")
 if not is_instance_valid(venue.host) or not venue.host._ready_session:quit(1);return
 var id:String=venue.held_id
 check(venue.anchor.get_parent()==table.camera and venue.cabinet.instance_for(key).is_empty() and not venue.cabinet._cases.rubik.visible,"held case removed from cabinet")
 var host=venue.host;var before:Dictionary=host.record.state.duplicate(true)
 var choices:Array=host.provider.legal_actions(before,0)
 check(not choices.is_empty() and host.action_requested(choices[0]),"actual twisty action accepted")
 var deadline:=Time.get_ticks_msec()+8000
 while host.busy() and Time.get_ticks_msec()<deadline:await process_frame
 check(host.record.state!=before,"actual state changed")
 var saved:Dictionary=host.record.state.duplicate(true)
 var clock:float=table.night.seconds;await wait(.45)
 check(table.night.seconds>clock+.25,"shift clock continues with manipulation")
 await native_frame("intellectual-guard-rubik")
 venue._open_book();await wait(.3)
 check(is_instance_valid(venue.book_reader) and venue.book_reader.get_parent()==venue.book_anchor and venue.book_anchor.get_parent()==table.camera and not venue.anchor.visible,"same physical 3D reader, held cube not blocking book")
 if is_instance_valid(venue.book_reader):
  await native_frame("intellectual-guard-book")
  var point:Vector3=venue.book_reader._model.to_global(Vector3(.145,.012,0))
  var px:Vector2=table.camera.unproject_position(point)/Vector2(table.viewport.size)*table.table_hit.size
  var press:=InputEventScreenTouch.new();press.index=12;press.position=px;press.pressed=true;venue.input(press)
  var release:=InputEventScreenTouch.new();release.index=12;release.position=px;release.pressed=false;venue.input(release)
  var until:=Time.get_ticks_msec()+5000
  while venue.book_reader.is_transitioning() and Time.get_ticks_msec()<until:await process_frame
  check(not venue.book_reader.is_inspecting(),"tap physical book cover opens pages in same world")
  await native_frame("intellectual-guard-book-open")
  await swipe_venue(venue,Vector2(0,100),Vector2(18,400))
  until=Time.get_ticks_msec()+5000
  while is_instance_valid(venue.book_reader) and venue.book_reader.is_transitioning() and Time.get_ticks_msec()<until:await process_frame
  check(is_instance_valid(venue.book_reader) and venue.book_reader.is_inspecting(),"downward gesture closes physical book")
  await swipe_venue(venue,Vector2(0,100),Vector2(18,400))
  check(not is_instance_valid(venue.book_reader),"second downward gesture puts book away")
 await wait(.10)
 check(host.record.state==saved,"opening book did not destroy puzzle")
 table.close_guard_overlay();await await_camera_ready()
 check(venue.data.instances[id].state==saved,"close preserves exact instance state")
 check(venue.return_to_cabinet(),"returned same instance to shelf")
 target_key(venue,key);await wait(.25);head.refresh()
 print("reacquire tool=",head.tool," active=",walker.active," looking=",head.looking," transition=",table.view_in_motion," modal=",table.guard_overlay_open())
 check(head.tool==key,"reacquire original physical case")
 await button(head.primary);await await_host(venue)
 check(is_instance_valid(venue.host) and venue.host.record.id==id and venue.host.record.state==saved,"same ID and state restored")
 table.close_guard_overlay();await await_camera_ready()
 check(venue.return_to_cabinet(),"returned held cube after second inspection")
 # A board case is transported to the existing guard desk, not a new room.
 target_key(venue,"int_slot_fifteen");await wait(.25);head.refresh()
 print("board target=",head.tool," active=",walker.active," looking=",head.looking," transition=",table.view_in_motion," modal=",table.guard_overlay_open())
 check(head.tool=="int_slot_fifteen","real reticle selects Fifteen case")
 await button(head.primary)
 check(venue.has_carry() and not is_instance_valid(venue.host),"board taken into canonical inventory")
 walker._reset_motion(Vector3(0,.032,-3.18));walker._set_outdoor(false)
 walker.sit();await await_camera_ready()
 check(table.is_at_table(),"sat at actual existing desk")
 if table.is_at_table():
  head.refresh();check(head.tool=="int_place" and head.primary.text=="Разложить игру","real desk context accepts carried board")
  await button(head.primary);await await_host(venue)
  check(is_instance_valid(venue.host) and is_instance_valid(venue.host.surface) and venue.anchor.get_parent()==table.space,"no duplicate viewport for tabletop")
  if not is_instance_valid(venue.host) or not is_instance_valid(venue.host.surface):quit(1);return
  await await_camera_ready()
  var board_id:String=venue.held_id
  var board_state:Dictionary=venue.host.record.state.duplicate(true)
  var body_before:Vector3=walker.body.position
  await swipe_venue(venue,Vector2(-120.,0.))
  print("glance=",venue.glancing," focused=",venue.host.focused," body_delta=",walker.body.position-body_before," board_hit=",venue.board_hit," transition=",table.view_in_motion)
  check(venue.glancing and not venue.host.focused and walker.body.position.is_equal_approx(body_before),"edge swipe turns freely without moving the body")
  await swipe_venue(venue,Vector2(120.,0.),Vector2(810.,505.))
  await wait(.4)
  check(not venue.glancing and venue.host.focused and venue.host.record.state==board_state,"return gaze restores table and untouched state")
  await native_frame("intellectual-guard-fifteen")
  table.close_guard_overlay();await await_camera_ready()
  check(is_instance_valid(venue.parked_host) and is_instance_valid(venue.parked_host.surface) and venue.data.instances[board_id].anchor=="workbench","physical board remains on desk after game focus closes")
  head.refresh();check(head.tool=="int_workbench" and head.primary.text=="Продолжить игру","parked actual board has real resume context")
  await button(head.primary);await await_host(venue)
  check(venue.host.record.id==board_id and venue.host.record.state==board_state,"parked board same identity and state")
  table.night.finished=true
  table._begin_morning()
  await await_camera_ready()
  check(not table.guard_overlay_open() and is_instance_valid(venue.parked_host) and venue.data.instances[board_id].state==board_state,"morning leaves no modal or lost unfinished party")
  check(table.checkout_waiting() and not venue.open_carried(),"manual checkout remains required; finished shift cannot reopen game")
 check(Store.restore(bytes_to_var(var_to_bytes(venue.data))).instances.has(id),"native save preserves exact instance")
 print("INTELLECTUAL GUARD ENTRY ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
