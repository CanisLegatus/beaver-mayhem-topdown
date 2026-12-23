extends "res://tests/district_pilot_walk.gd"
func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 g=Game.new();game=g;root.add_child(g);await process_frame
 while g.level==null or g.mode=="loading":await process_frame
 g.resume();g.sound.muted=true
 var s=g.strategy.state;var portal:Dictionary={};var t:Dictionary={};var origin:=Vector2.INF
 for candidate in g.building_portals.by_id.values():
  if candidate.kind!="house":continue
  var b:Dictionary=g.building_portals.resolve(g.level,candidate.id)
  if b.is_empty():continue
  var ter:Dictionary=s.territories.get(s.key(Vector2i(b.approach/800)),{})
  if ter.get("owner","") not in ["beaver","redneck","spacex"] or ter.militia.is_empty():continue
  for i in 12:
   var p:Vector2=b.approach+Vector2.from_angle(i*TAU/12)*90.
   if g._door_pursuit_segment(p,b.approach,17.):origin=p;break
  if origin.is_finite():portal=b;t=ter;break
 if portal.is_empty():_check(false,"missing physical house");quit(1);return
 g.player.position=portal.approach;g.level.stream_at(portal.approach,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.;await _frames()
 var r:Dictionary=t.militia[0];var a=g.strategy.soldiers.get(r.id)
 if not is_instance_valid(a):a=g.strategy._restore_soldier(r,origin)
 a.position=origin;a.faction=t.owner;a.home_cell=t.cell;a.operation_id="patrol:"+s.key(t.cell);a.set_meta("policing",true);a.set_physics_process(false)
 r.policing=true;r.position=origin;r.physical=true;g.strategy.soldier_records[r.id]=r
 s.record_player_crime(s.key(t.cell),"trespass",true,true,t.owner,"house-preview",portal.approach)
 g.external_action_age=0.;g._update_external_actions(true);g.proximity_frame=-1;await _frames()
 await _tap(g.view.hud.building_button if g.view.hud.building_button.visible else g.view.hud.interact,"ordinary native residential entry")
 _check(g.mode=="building" and g.active_portal.id==portal.id,"real residential entrance opens native room")
 if g.mode!="building":quit(1);return
 for i in 200:
  await physics_frame
  if g.indoor_encounter._inside.has(a.get_instance_id()):break
 var inside:bool=g.indoor_encounter._inside.has(a.get_instance_id())
 _check(inside and a.position.distance_to(portal.approach)<12.2,"original officer actually walks in through the same residential door")
 _check(g.station_pursuit==null and g.indoor_encounter.occupants().size()>=1,"existing house representation stays separate from metro")
 print("RESIDENTIAL ",portal.id," ",r.id," ",checks," checks, ",failures," failures");quit(failures)
