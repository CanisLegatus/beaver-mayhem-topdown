extends SceneTree
# Uses the real packed map, actual actor spawner, portals and field UI. No fixture corpus.
const Game=preload("res://scripts/game.gd")
const Places=preload("res://scripts/social_dialogue/placements.gd")
var bad:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,what:String)->bool:
 print(("PASS " if ok else "FAIL ")+what)
 bad+=int(not ok)
 return ok
func seek(g,pt:Vector2)->void:
 g.player.position=pt;g.level.stream_at(pt,true)
func _run()->void:
 var g:=Game.new();g.low_quality=true;root.add_child(g);g.sound.muted=true
 var deadline:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if not check(g.level!=null and Places.supported(g) and Places.SITES.size()==10,"exact intended packed world / ten authored IDs"):quit(1);return
 g.resume()
 var ids:Dictionary={}
 for row:Dictionary in Places.SITES:ids[row.id]=true
 var residents:int=g.level.model.investigation.people.size()
 check(ids.size()==10 and g.social_cast.get_child_count()<=8 and residents>40000,"unique authored IDs; bounded local cast separate from census")
 if OS.get_cmdline_user_args().has("--diagnose-savva-anchor"):
  var old:Vector2=g.player.position
  seek(g,Vector2(103306,103445))
  for point in [Vector2(103306,103445),Vector2(103306,103424),Vector2(103414,103440)]:
   print("SAVVA_CLEARANCE point=",point," radius22=",not g.level.blocked(point,22.)," connected=",g._door_pursuit_segment(Vector2(103360,103390),point,15.))
  seek(g,old)
 var pos0:Vector2=g.player.position
 for row:Dictionary in Places.SITES:
  if row.place!="street":continue
  var xy:Vector2=row.at
  seek(g,xy)
  # Let the real cast clock materialize the initial encounter. Never force it.
  await create_timer(.36).timeout
  var actor:Node2D=g.social_cast.live.get(row.id)
  if not check(is_instance_valid(actor) and actor.position.is_equal_approx(xy) and not g.level.blocked(xy,16.) and g.social_cast.owns(actor),"physical street "+row.id):continue
  await create_timer(.27).timeout
  check(g.social_cast.live[row.id]==actor and g.social_cast.get_child_count()==g.social_cast.live.size(),"same actor after repeated scan + timer "+row.id)
  g.interact()
  check(g.social_field.opened() and g.social_field.sheet.expected_id==row.id,"real nearby E opens correct authored actor "+row.id)
  if g.social_field.opened():
   check(not g.social_field.sheet.current_topics.has("t.basket"),"no facts revealed by opening the sheet "+row.id)
  g.social_field.close();g.resume()
  seek(g,pos0+Vector2(0.,9000.));g.social_cast.refresh_local()
  check(not g.social_cast.live.has(row.id),"unstreamed anchor has no persistent actor "+row.id)
  await process_frame
  seek(g,xy);await create_timer(.36).timeout
  check(g.social_cast.live.has(row.id) and g.social_cast.get_child_count()==g.social_cast.live.size(),"one same ID after return "+row.id)
 var inside:Dictionary=Places.by_id("dialogue.clerk.nina")
 var chunks:=str(inside.site).split("-")
 var cell:=Vector2i(int(chunks[1]),int(chunks[2]))
 seek(g,Vector2(cell)*800.+Vector2.ONE*400.)
 var portal:Dictionary=g.building_portals.resolve(g.level,inside.site)
 if check(not portal.is_empty(),"real Nina business portal exists"):
  seek(g,portal.approach);g.enter_building();await process_frame
  if check(g.mode=="building" and g.active_portal.id==inside.site,"normal enter_building mounts exact indoor endpoint"):
   var room=g.separated
   var matches:=0
   for person:Dictionary in room.people:matches+=int(person.id==inside.id)
   check(matches==1 and room.person_slots.has(inside.id),"exact named real room occupant once")
   if room.person_slots.has(inside.id):
    var xy:Vector2=room._centre(room.plan.anchors[room.person_slots[inside.id]])
    var prompt_found:=false
    for radius in [4.0,12.0,20.0,32.0,44.0,52.0]:
     for k in range(16):
      room.avatar=xy+Vector2.from_angle(k*TAU/16.)*radius
      if room.can_talk_to(inside.id) and room.person_nearby().get("resident","")==inside.id and room._clear(room.avatar):
       prompt_found=true;break
     if prompt_found:break
    check(prompt_found,"Nina has a walkable talk context with original E service priority")
    if prompt_found:
     await process_frame
     var hud=g.view.hud
     var button:Button=hud.building_button if hud.building_button.visible else hud.interact
     check(button.visible and button.text.contains("Нина"),"real touch control is distinct and identifies Nina")
     var tap:=InputEventMouseButton.new()
     tap.position=button.get_global_rect().get_center();tap.button_index=MOUSE_BUTTON_LEFT;tap.pressed=true
     var grabbed:bool=hud.handle_context_mouse(tap);tap.pressed=false
     check(grabbed and hud.handle_context_mouse(tap) and room.speaking_to==inside.id,"normal mouse path opens Nina and not the shop")
    var trigger:Button=g.social_field.trigger
    check(is_instance_valid(trigger),"default indoor NPC conversation offers optional dialogue separately")
    if is_instance_valid(trigger):
     trigger.pressed.emit()
     check(g.social_field.opened() and g.social_field.sheet.expected_id==inside.id,"normal optional indoor control resolves Nina")
    g.social_field.close()
   g._close_separate();await process_frame
   seek(g,portal.approach);g.enter_building();await process_frame
   if g.mode=="building":
    var revisit:=0
    for person:Dictionary in g.separated.people:revisit+=int(person.id==inside.id)
    check(revisit==1,"one Nina after room re-entry")
    g._close_separate();await process_frame
 var stop:Dictionary=g.transit_network.stop("metro:zone-3-3")
 if check(not stop.is_empty() and stop.get("pa_key","")=="plotina","actual requested Plotina metro"):
  for visit in 2:
   seek(g,stop.street_entrance);g.open_transit("metro:"+str(stop.id));await process_frame
   if not check(g.mode=="station" and is_instance_valid(g.separated.station_resident.visual),"same actual dedicated station endpoint "+str(visit)):break
   var st=g.separated
   check(not st.station_resident.near(st),"normal station spawn doesn't expose remote/crowd dialog")
   st.pose=Vector2(2.85,-3.38);st.yaw=PI;st._advance(0.);st._feedback()
   check(st._can_move(st.pose),"Dunya reached on physically walkable floor")
   var press:=InputEventKey.new();press.keycode=KEY_E;press.pressed=true;st._unhandled_key_input(press)
   check(st.station_resident.opened() and st.station_resident.sheet.expected_id==Places.DUNYA,"real station E opens exact actor, no duplicate after re-entry")
   st.station_resident.close();g._close_separate();await process_frame
 check(g.level.model.investigation.people.size()==residents,"authored people never attached to 41k registry rows")
 g.queue_free();await process_frame;await process_frame
 print("AUTHORED_PLACEMENT_QA failures=",bad)
 quit(0 if bad==0 else 1)
