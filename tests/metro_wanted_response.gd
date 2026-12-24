extends "res://tests/station_pursuit_ride_preview.gd"
const Response=preload("res://scripts/interiors/metro_response.gd")
func _next_owned(row:Dictionary,owner:String,line:Dictionary)->int:
 var ix:int=line.stop_ids.find(row.id)
 if ix<0:return 0
 for d in [1,-1]:
  if ix+d<0 or ix+d>=line.stop_ids.size():continue
  var other:Dictionary=g.transit_network.stop(line.stop_ids[ix+d])
  var door:Vector2=other.get("street_entrance",other.position)
  var s=g.strategy.state
  var area:Dictionary=s.territories.get(s.key(Vector2i(door/800)),{})
  if area.get("owner","")==owner and not area.get("militia",[]).is_empty():return d
 return 0
func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+90000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":_check(false,"missing world");quit(1);return
 g.resume();g.sound.muted=true;g.money=400;g.set_immortal(true)
 _probe_relocated_house()
 var s=g.strategy.state
 var stop:Dictionary={};var area:Dictionary={};var door:=Vector2.ZERO;var dir:=0
 for row in g.transit_network.stops:
  if row.mode!="metro":continue
  var p:Vector2=row.get("street_entrance",row.position)
  var a:Dictionary=s.territories.get(s.key(Vector2i(p/800)),{})
  if not a.get("owner","") in ["beaver","redneck","spacex"] or a.get("militia",[]).is_empty():continue
  var lines:Array=g.transit_network.lines.filter(func(l):return l.mode=="metro" and l.stop_ids.has(row.id))
  if lines.size()!=1:continue
  var d:=_next_owned(row,str(a.owner),lines[0])
  if d!=0:stop=row;area=a;door=p;dir=d;break
 if stop.is_empty():_check(false,"no consecutive owned stations");quit(1);return
 var faction:=str(area.owner)
 g.player.position=door;g.level.stream_at(door,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames()
 await _tap(g.view.hud.transit_button,"ordinary innocent entry");await _frames()
 _check(g.mode=="station" and g.station_pursuit==null and s.civic_law.level(faction)==0,"no officers mounted or alert on innocent entry")
 if g.mode!="station":quit(1);return
 station=g.separated;station.set_process(false)
 _check(_walk(Vector2(0,-1.23)) and _walk(Vector2(-3.55,-1.23)),"walk to cashier")
 station._advance(.001);await _frames()
 var arc=g.view.hud.arc
 var touch_at:Vector2=arc.get_global_transform_with_canvas()*Vector2(arc.centers.primary)
 _touch(touch_at,true);await process_frame
 _touch(touch_at,false);await process_frame
 _check(station.ticket,"paid ticket through shared action")
 _check(_walk(Vector2(0,-1.23)) and _walk(Vector2(0,4.5)) and _walk(Vector2(0,20.0)),"walk down stairs")
 g.equipment.combat=true
 var shot:bool=station.field_combat_press()
 var bridge=g.station_pursuit
 _check(shot and is_instance_valid(station) and bridge!=null and s.civic_law.metro_alert(faction) and s.civic_law.level(faction)==1,"actual shot with no opponent raises station alert")
 if bridge==null:quit(1);return
 _check(_wait(func():return not bridge.rows.is_empty(),8.),"real station garrison officer admitted")
 var first_ids:Array=bridge.rows.keys()
 for id in first_ids:
  _check(bridge.rows[id].has("metro_route") and area.militia.any(func(r):return r.id==id),"actual living garrison identity")
 var side:=int(dir<0)
 if side==1:_check(await _go_platform(1),"walk to opposing platform")
 _check(_walk(Deck.surface(Vector2(0.,24.95),side)),"stand adjacent to carriage")
 var old_id:=str(station.current_stop.id)
 _check(_wait(func():return station.train_open and station.door_slide>.91 and station.track_side==side,240.),"real timetable offers train")
 var dest:=str(station.next_stop.id)
 _check(_walk(Deck.surface(Vector2(0.,28.75),side)) and station.boarding,"board physically")
 _check(_wait(func():return station.moving,45.),"depart")
 _check(_wait(func():return station.current_stop.id==dest and station.train_open and station.door_slide>.85,station.leg_seconds+20.),"arrive at actual next station")
 _check(_walk(Deck.surface(Vector2(0.,23.0),side)) and not station.boarding,"alight physically")
 var destination:=Response.address(g,station)
 var arrivals:Callable=func():return bridge.rows.keys().any(func(id):return id not in first_ids and destination.territory.militia.any(func(x):return x.id==id))
 _check(station.current_stop.id!=old_id and destination.get("owner","")==faction and _wait(arrivals,10.),"new station contributes own sentries without copying original IDs")
 _check(s.civic_law.level(faction)>0,"wanted survives train journey")
 var restored=load("res://scripts/strategy/civic_law.gd").new()
 restored.restore(s.civic_law.snapshot())
 _check(restored.metro_alert(faction) and restored.level(faction)==s.civic_law.level(faction),"warrant snapshot round-trips the railway alert")
 for other in ["beaver","redneck","spacex","outcast","neutral"]:
  if other!=faction:_check(not restored.metro_alert(other),"no railway alert crosses into "+other)
 restored.on_death()
 _check(not restored.metro_alert(faction) and restored.level(faction)==0,"clearing warrants clears railway alert")
 g._close_separate()
 _check(s.get_meta("metro_detail_ids",{}).is_empty(),"street exit removes all temporary station reservations")
 print("METRO WANTED ",checks-failures,"/",checks)
 g.queue_free();await process_frame;await process_frame
 quit(failures)

func _probe_relocated_house()->void:
 var chosen:Dictionary={}
 for row:Dictionary in g.building_portals.query(["house"]):
  var id:=str(row.id).split("-")
  if id.size()==4 and id[1].is_valid_int() and id[2].is_valid_int() and Vector2i(int(id[1]),int(id[2]))!=row.cell:
   chosen=row;break
 _check(not chosen.is_empty(),"V3 has a house relocated from its canonical address")
 if chosen.is_empty():return
 g.level.stream_at(chosen.approach,true)
 var local=g.level.loaded.get(chosen.cell)
 if is_instance_valid(local):
  var exterior=null
  for candidate in local.buildings:
   if candidate.data.get("id","")==chosen.id:exterior=candidate;break
  _check(exterior!=null and exterior.exterior_only and is_instance_valid(exterior.roof),"ordinary moved lot uses shell-only renderer and preserves roof")
 var entry:Dictionary=g.building_portals.resolve(g.level,str(chosen.id))
 _check(not entry.is_empty() and entry.id==chosen.id and entry.cell==chosen.cell and entry.door==chosen.door,"stable ID resolves actual moved threshold")
 if entry.is_empty():return
 g.player.position=entry.approach
 _check(g.building_portals.nearby(g.level,g.player.position).get("id","")==chosen.id,"nearby query matches canonical ID")
 _check(g._enter_resolved_building(entry) and g.mode=="building" and g.active_portal.id==chosen.id and g.separated!=null,"real moved house opens separate room")
 g._close_separate(true)
 _check(g.mode=="playing" and g.player.position.distance_to(entry.approach)<90.,"exit near new door")
