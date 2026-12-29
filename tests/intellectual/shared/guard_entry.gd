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
 check(is_instance_valid(venue.book_reader) and venue.book_reader.get_parent()==venue.book_anchor and venue.book_anchor.get_parent()==table.camera,"same physical 3D reader for intellectual book")
 if is_instance_valid(venue.book_reader):
  await native_frame("intellectual-guard-book")
  venue._dismiss_book()
 await wait(.10)
 check(host.record.state==saved,"opening book did not destroy puzzle")
 table.close_guard_overlay();await wait(.7)
 check(venue.data.instances[id].state==saved,"close preserves exact instance state")
 check(venue.return_to_cabinet(),"returned same instance to shelf")
 target_key(venue,key);await wait(.25);head.refresh()
 print("reacquire tool=",head.tool," active=",walker.active," looking=",head.looking," transition=",table.view_in_motion," modal=",table.guard_overlay_open())
 check(head.tool==key,"reacquire original physical case")
 await button(head.primary);await await_host(venue)
 check(is_instance_valid(venue.host) and venue.host.record.id==id and venue.host.record.state==saved,"same ID and state restored")
 table.close_guard_overlay();await wait(.2)
 venue.return_to_cabinet()
 # A board case is transported to the existing guard desk, not a new room.
 target_key(venue,"int_slot_fifteen");await button(head.primary)
 check(venue.has_carry() and not is_instance_valid(venue.host),"board taken into canonical inventory")
 walker._reset_motion(Vector3(0,.032,-3.18));walker._set_outdoor(false)
 walker.sit();await wait(.7)
 check(table.is_at_table(),"sat at actual existing desk")
 if table.is_at_table():
  check(venue.open_carried(),"real desk accepts carried board")
  await await_host(venue)
  check(is_instance_valid(venue.host) and is_instance_valid(venue.host.surface) and venue.anchor.get_parent()==table.space,"no duplicate viewport for tabletop")
  await native_frame("intellectual-guard-fifteen")
  table.close_guard_overlay()
 check(Store.restore(bytes_to_var(var_to_bytes(venue.data))).instances.has(id),"native save preserves exact instance")
 print("INTELLECTUAL GUARD ENTRY ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
