extends SceneTree
const Proof=preload("res://tests/family_capture.gd")
# Guard desk is native Room movement / collision / swinging door / field HUD.
# Check the production overlay and returning to the very same room.
const Game=preload("res://scripts/game.gd")
const Guard=preload("res://scripts/jobs/guard_post.gd")
const Layout=preload("res://scripts/interiors/layout.gd")
const Interior=preload("res://scripts/interiors/room.gd")
var g
var failures:=0
var checks:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL guard interior: ",what)

func _frames()->void:
 await physics_frame;await physics_frame
 await process_frame;await process_frame

func _move_world(at:Vector2)->void:
 g.player.position=at
 g.level.stream_at(at,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.0
 await _frames()

func _tap(button:Button)->void:
 if not is_instance_valid(button) or not button.visible or button.disabled:return
 var pos:=button.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.pressed=pressed;t.position=pos
  root.push_input(t,true)
  await process_frame

func _press(label:String)->void:
 for control in g.view.panel.find_children("*","Button",true,false):
  if control.text==label and control.is_visible_in_tree() and not control.disabled:
   var p=control.get_global_rect().get_center()
   for down in [true,false]:
    var click=InputEventMouseButton.new()
    click.button_index=MOUSE_BUTTON_LEFT;click.position=p;click.pressed=down
    root.push_input(click,true)
    await process_frame
   await _frames()
   return
 _check(false,"missing on-screen control "+label)

func _swipe(table,delta:Vector2)->void:
 # Real pointer input through the board viewport, not a direct camera setter.
 var start:Vector2=table.table_hit.get_global_rect().position+Vector2(12.,200.)
 var touch:=InputEventScreenTouch.new()
 touch.index=15;touch.position=start;touch.pressed=true
 root.push_input(touch,true)
 await process_frame
 for i in range(1,9):
  var drag:=InputEventScreenDrag.new()
  drag.index=15;drag.position=start+delta*float(i)/8.;drag.relative=delta/8.
  root.push_input(drag,true)
  await process_frame
 var end:=InputEventScreenTouch.new()
 end.index=15;end.position=start+delta;end.pressed=false
 root.push_input(end,true)
 await process_frame

func _settle_camera(table)->void:
 var deadline:=Time.get_ticks_msec()+5000
 while table.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame
 await create_timer(.30).timeout

func _key(k:Key)->void:
 for pressed in [true,false]:
  var event:=InputEventKey.new()
  event.keycode=k;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
 await _frames()

func _walk(room,goal:Vector2i)->bool:
 # Perform the same route as the room's click-to-walk handler. Allow the
 # physics engine to open the leaf and take every step without teleporting.
 room.walk_route=room._route(room._cell(room.avatar),goal)
 room.walk_goal=room._centre(goal)
 var deadline:=Time.get_ticks_msec()+7500
 while room.avatar.distance_to(room.walk_goal)>8.0 and Time.get_ticks_msec()<deadline:
  await physics_frame
 return room.avatar.distance_to(room._centre(goal))<9.0

func _plans()->void:
 for i in 18:
  var plan:=Layout.generate(42+i,"guard-test-"+str(i),"waste_post")
  var blockers:Dictionary={}
  for p:Dictionary in plan.props:
   if not p.solid:continue
   for c:Vector2i in p.cells:blockers[c]=true
  var free:=Layout.reachable(plan.floors,Vector2i(plan.width,plan.height),plan.entry,blockers)
  var count:=0
  for f:String in plan.floors:
   if not f.is_empty():count+=1
  _check(free.size()==count-blockers.size() and free.has(plan.guard_seat),"all free cells reachable with seated worker path")
  _check(plan.internal_doors.size()==1 and plan.archetype=="waste_post" and plan.service_room.is_empty(),"real vestibule leaf but not civic service")
  _check(plan==Layout.generate(42+i,"guard-test-"+str(i),"waste_post"),"deterministic reversible interior")
 for kind in ["police","hospital","civil_admin","shop","house"]:
  var other:=Layout.generate(42,"control-"+kind,kind)
  _check(not other.has("guard_seat") and other.archetype!="waste_post","ordinary layout stays ordinary: "+kind)

func _run()->void:
 _plans()
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if Game.metropolis_requested():
  var deadline:=Time.get_ticks_msec()+120000
  while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
  _check(g.level!=null and g.level.model.world_pack!=null and g.level.model.world_pack.layout_id==preload("res://scripts/world/district_identity.gd").ID,"world opened through the actual V7 Metropolis launcher")
  if g.level==null or g.mode=="loading":quit(1);return
 elif g.level.model.generation!=8 or g.world_seed!=42:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true)
 var registry:=Guard.install(g)
 if registry==null or registry.selected.is_empty():quit(1);return
 var p:Dictionary=g.building_portals.resolve(g.level,registry.selected[0].id)
 await _move_world(p.approach)
 _check(p.kind=="waste_post" and g.work_board.at_site(p),"regular exterior approach remains usable for quick/board route")
 _check(g.nearby_building().get("id","")==p.id,"normal outside portal index points to actual landfill booth")
 await Proof.frame(self,"guard-entrance")
 await _key(KEY_G)
 var room=g.separated
 _check(g.mode=="building" and room is Interior and g.indoor_field_room()==room and room.portal.id==p.id,"G uses original building entry and shared indoor HUD")
 if not room is Interior or g.mode!="building":quit(1);return
 _check(room.ambient!=null and room.plan.archetype==p.kind and room.door_leaves.size()==1,"native chamber, swinging door and continuous light")
 _check(room.field_action_text()=="Выйти на улицу","entry only shows exit, not a remote game launch")
 room._open_guard_desk()
 _check(g.mode=="building" and not is_instance_valid(g.work_board.screen),"cannot launch a board from the outside vestibule")
 var initial:Vector2=room.avatar
 _check(await _walk(room,room.plan.guard_seat),"native walking reaches free desk stance through the leaf")
 await _frames()
 _check(initial.distance_to(room.avatar)>100.0 and room.field_action_text()=="Сесть за стол","real approach enables the contextual desk action")
 _check(g.view.hud.interact.visible and "Сесть за стол" in g.view.hud.interact.text,"shared field HUD carries the action")
 await Proof.frame(self,"guard-seat")
 var at:Vector2=room.avatar
 await _tap(g.view.hud.interact)
 await _frames()
 var b=g.work_board
 _check(g.mode=="jobs" and b.guard_room==p.id and b.screen.page=="detail","one real touch handed the exact physical site to board")
 if g.mode!="jobs":quit(1);return
 var seated:Vector2=room.avatar
 print("Entry drift before touch completed: ",at.distance_to(seated),", initial state ",room.can_process())
 _check(at.distance_to(seated)<3.0,"finishing the tap did not teleport avatar")
 await _press("Пройти на пост")
 for i in 12:await physics_frame
 var table=g.work_board.screen.content
 if Game.metropolis_requested():
  var warm_deadline:=Time.get_ticks_msec()+120000
  while table.has_meta("guard_warming") and Time.get_ticks_msec()<warm_deadline:await process_frame
  _check(not table.has_meta("guard_warming") and is_instance_valid(table.supply) and is_instance_valid(table.supply.props) and is_instance_valid(table.supply.props.courier),"V7 real shift warms the approved guard delivery scene")
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 await Proof.frame(self,"guard-night-table")
 _check(g.mode=="jobs" and b.contract.id=="guard" and b.contract.site==p.id and b.screen.page=="shift","shift begins at the real desk")
 _check(room.avatar.is_equal_approx(seated) and not room.can_process(),"handoff freezes room pose")
 var head=table.head_look
 var seated_eye:Vector3=table.camera.position
 await _swipe(table,Vector2(0.,-165.))
 await _settle_camera(table)
 _check(not table.night.outside and not table.view_in_motion and table.camera.position.distance_to(seated_eye)<.002,"actual upward swipe rotates head without changing physical seat")
 await Proof.frame(self,"guard-night-look-up")
 var aim:Vector3=(head._targets()["desk"][0]-table.table_transform.origin).normalized()
 var y:=atan2(-aim.x,-aim.z)
 var pitch:=asin(aim.y)
 await _swipe(table,Vector2(-wrapf(y-head.yaw,-PI,PI),head.pitch-pitch)/head.SENSITIVITY)
 await create_timer(.35).timeout
 _check(head.tool=="desk" and head.primary.is_visible_in_tree() and head.primary.text=="Разложить пасьянс","physical desk selected through free look")
 await _tap(head.primary)
 await _settle_camera(table)
 _check(table.is_at_table() and not head.looking and table.camera.transform.is_equal_approx(table.table_transform),"actual contextual action restores the same solitaire desk")
 await _press("К смене")
 await _press("В будку")
 _check(g.mode=="building" and g.separated==room and room.avatar.distance_to(at)<3 and room.is_visible_in_tree() and room.can_process(),"same instance and place on return from production board")
 _check(not b.contract.is_empty() and b.contract.site==p.id,"shift still in progress")
 _check(await _walk(room,room.plan.entry+Vector2i.UP),"usual exit path is still reachable")
 await _frames();await _tap(g.view.hud.interact);await _frames()
 _check(g.mode=="playing" and g.player.position.distance_to(p.approach)<20.,"original exit returns to its real apron")
 var station:Dictionary
 for row:Dictionary in g.building_portals.by_id.values():
  if row.kind=="police":
   # Load real collision and stream data before resolving this independent fixture.
   g.level.stream_at(row.approach,true)
   var candidate:Dictionary=g.building_portals.resolve(g.level,row.id)
   if row.id!="civic-police-zone-0-0":continue
   station=candidate;break
 _check(not station.is_empty(),"real police facility exists")
 if not station.is_empty():
  await _move_world(station.approach)
  # Let physical parking actors appear. Previously the police car
  # displaced this stationary player by 41 units and the G prompt vanished.
  for i in 16:await physics_frame
  _check(g.player.position.distance_to(station.approach)<3.0,"player never materializes inside the parked police car")
  _check(g.nearby_building().get("id","")==station.id,"precinct prompt survives the vehicle loading")
  await _key(KEY_G)
  var precinct=g.separated
  _check(precinct is Interior and precinct.portal.kind=="police" and not precinct._near_guard_desk(),"police no longer confusable with new guard job")
  if precinct is Interior:
   _check(precinct.place_in_holding() and not precinct._route(precinct._cell(precinct.avatar),precinct.plan.entry+Vector2i.UP).is_empty(),"real police cell, doors and release path unaffected")
 g.queue_free();await _frames()
 print("GUARD ROOM ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
