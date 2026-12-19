extends SceneTree
# Seeded city. Exercise production buttons and lethal damage in a real Game;
# only fixtures for available premises and observed crimes are controlled.
const Game=preload("res://scripts/game.gd")
const Dispatch=preload("res://scripts/strategy/civic_dispatch.gd")
var g
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,title:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",title)
func frames()->void:
 await physics_frame;await physics_frame;await process_frame
func button(node:Node,prefix:String)->Button:
 if node is Button and node.text.begins_with(prefix):return node
 for c:Node in node.get_children():
  var b:=button(c,prefix)
  if b!=null:return b
 return null
func click(b:Button)->void:
 for down:bool in [true,false]:
  var e:=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
  e.position=b.get_global_rect().get_center()
  root.push_input(e,true)
  await process_frame
func move_at(point:Vector2)->void:
 g.player.position=point;g.level.stream_at(point,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
func dialog(f:String)->void:
 Dispatch._dialogue(g,f,g.strategy.state.civic_law.encounter(f))
func _run()->void:
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true
 var s=g.strategy.state
 var area:Dictionary={}
 for row:Dictionary in s.civic_sites.values():
  if row.has_all(["hospital","police"]):area=row;break
 check(not area.is_empty(),"seed provisions a hospital and police station")
 if area.is_empty():quit(1);return
 var zone:String=area.police.province
 var f:String=s.territories[zone].owner
 var other:String=""
 for faction:String in s.FACTIONS:
  if faction!=f and faction!="outcast":other=faction;break
 var law=s.civic_law
 move_at(area.police.approach)
 g.money=39
 s.record_player_crime(zone,"damage",true,false,f,"qa-law-first")
 dialog(f);await frames()
 var fine:=button(g.view.panel,"Оплатить штраф")
 check(fine!=null and fine.disabled and g.mode=="dialogue","wallet $39 cannot pay a $40 fine in the real dialogue")
 if fine==null:quit(1);return
 await click(fine)
 fine.pressed.emit()
 check(g.money==39 and law.level(f)==1 and s.reputation[f]==-10,"low-balance HUD and callback leave wallet, warrant and standing unchanged")
 g.money=60
 dialog(f);await frames()
 fine=button(g.view.panel,"Оплатить штраф")
 check(fine!=null and not fine.disabled,"$60 enables the same fine")
 if fine==null:quit(1);return
 await click(fine)
 check(g.mode=="playing" and g.money==20 and law.level(f)==0 and s.reputation[f]==-10,"one actual payment ends only the warrant")
 fine.pressed.emit()
 check(g.money==20,"stale/repeated fine cannot debit again")
 s.record_player_crime(zone,"assault",true,false,f,"qa-law-second")
 s.record_player_crime(zone,"damage",true,false,f,"qa-law-third")
 check(law.level(f)==2 and not law.may_enter(f) and not s.civic_services_allowed(zone),"midcampaign standing loss independently bans entry and services")
 s.clear_player_warrants()
 check(law.level(f)==0 and not s.security.allowed(zone),"removing wanted level does not grant a border pass")
 s.security.player_position=g.player.position
 s.security.observe(f,"qa-observing-officer",g.player.position)
 s.security.observe(f,"qa-observing-officer",g.player.position)
 check(law.level(f)==1 and s.reputation[f]==-44,"guard observation creates one trespass case during a visit")
 s.record_player_crime(zone,"trespass",true,false,other,"qa-law-other")
 var unavailable:Array[Dictionary]=[]
 for province:String in s.civic_sites:
  if s.territories[province].owner!=f:continue
  var site:Dictionary=s.civic_sites[province].get("police",{})
  var portal:Dictionary=g.building_portals.by_id.get(site.get("id",""),{})
  if portal.is_empty():continue
  unavailable.append(portal.building);portal.building.destroyed=true
 var original:Vector2=g.player.position
 dialog(f);await frames()
 var jail:=button(g.view.panel,"Сдаться")
 check(jail!=null,"surrender option available at a non-aggressive encounter")
 if jail==null:quit(1);return
 await click(jail)
 check(g.mode=="dialogue" and law.level(f)==1 and g.player.position==original and g.money==20,"no usable station: arrest fails atomically and leaves fine/flee available")
 for b:Dictionary in unavailable:b.erase("destroyed")
 if law.level(f)==0:s.record_player_crime(zone,"trespass",true,false,f,"qa-baseline-rearm")
 var prior:int=s.reputation[f]
 dialog(f);await frames()
 jail=button(g.view.panel,"Сдаться")
 await click(jail)
 check(g.mode=="building" and g.active_portal.get("kind")=="police","surrender mounts the real police interior")
 check(law.level(f)==0 and law.level(other)==1 and s.reputation[f]==prior and g.money==20,"arrest clears only this faction's case; no fine or standing refund")
 if is_instance_valid(jail):jail.pressed.emit()
 if g.mode=="building" and is_instance_valid(g.separated):
  var room=g.separated
  var cell:Vector2i=room._cell(room.avatar)
  check(room.plan.rooms.any(func(r):return r.kind=="jail" and r.rect.has_point(cell)) and room._clear(room.avatar),"arrest starts inside the existing jail on free floor")
  check(not room._route(cell,room.plan.entry).is_empty(),"real jail has an indoor path to the exit")
  var target:Vector2=room._centre(room.plan.entry+Vector2i.UP)
  room.walk_route=room._route(cell,room.plan.entry+Vector2i.UP);room.walk_goal=target
  for i in range(500):
   if room.at_exit():break
   room._physics_process(1.0/60)
  check(room.at_exit(),"normal path follower reaches exit without forcing a teleport")
  if room.at_exit():room.interact()
  else:room.request_exit(true)
  await frames()
  check(g.mode=="playing" and law.level(f)==0 and g.player.position.distance_to(area.police.approach)<95,"normal exit resumes street and does not re-charge or re-arrest immediately")
 # A lethal hit clears all warrants without changing standing or appearing at a banned clinic.
 move_at(area.hospital.approach)
 s.record_player_crime(zone,"damage",true,false,f,"qa-law-death")
 var blocked_standing:int=s.reputation[f]
 var former:Dictionary=s.reputation.duplicate()
 for faction:String in law.DEFAULT_FACTIONS:s.reputation[faction]=-80
 var paid_before:int=g.money
 g.player.hit_grace=0.0;g.player.damage(g.player.max_hp+1)
 check(g.mode=="dead" and law.level(f)==0 and law.level(other)==0,"lethal damage clears both warrants")
 check(s.reputation[f]==-80 and g.money==paid_before,"being killed changes neither standing nor money before recovery")
 while g.death_presentation_active():await process_frame
 check(g.mode=="dead" and g.player.dead and g.recovery_notice!="" and g.money==paid_before,"no eligible hospital keeps the player dead and does not charge")
 for faction in former:s.reputation[faction]=former[faction]
 var first:Dictionary=g.strategy.civic_hospital_for(area.hospital.approach)
 check(not first.is_empty() and first.id!=area.hospital.id,"closest banned clinic is skipped after access is partially restored")
 if first.is_empty():quit(1);return
 var bad_portal:Dictionary=g.building_portals.by_id[first.id]
 bad_portal.building.destroyed=true
 var skipped:Array[String]=[str(first.id)]
 var expected:Dictionary=g.strategy.civic_hospital_for(area.hospital.approach,skipped)
 check(not expected.is_empty(),"there is a farther eligible clinic behind the broken one")
 g.restart();await frames()
 check(g.mode=="building" and not g.player.dead and g.active_portal.get("kind")=="hospital","retry after conditions change mounts a real hospital")
 check(g.active_portal.get("id","")==expected.get("id") and g.money==int(paid_before*.5),"closest operational and permitted clinic used, one recovery charge")
 check(s.reputation[f]==blocked_standing and law.level(f)==0,"recovery did not buy forgiveness")
 print("Civic law recovery: ",checks," checks, ",failures," failures")
 quit(1 if failures>0 else 0)
