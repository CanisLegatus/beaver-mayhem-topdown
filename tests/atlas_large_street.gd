extends "res://tests/district_pilot_walk.gd"
## --headless --fixed-fps 60 --script tests/atlas_large_street.gd -- --large-district-test --seed=42 [wide]
## Only the initial player fixture is positioned. Reuse the physical stick and
## live streets thereafter; never inject explored flags, portals or a route.
const AtlasCanvas=preload("res://scripts/strategy/live_map.gd")
var atlas_map

func _street_at(point:Vector2)->Vector2:
 return atlas_map.offset+point*atlas_map.MAP_SCALE*atlas_map.zoom

func _finger(id:int,point:Vector2,down:bool):
 var event:=InputEventScreenTouch.new()
 event.index=id;event.position=atlas_map.get_global_transform()*point;event.pressed=down
 root.push_input(event,true)

func _move_pin(id:int,point:Vector2,delta:Vector2):
 var e:=InputEventScreenDrag.new()
 e.index=id;e.position=atlas_map.get_global_transform()*point;e.relative=delta
 root.push_input(e,true)

func _open_atlas()->bool:
 Input.emulate_mouse_from_touch=true
 await FieldTap.tap(g.view.hud.map_button)
 await _frames()
 var canvases=g.view.panel.get_children().filter(func(n):return n.get_script()==AtlasCanvas)
 _check(g.mode=="map" and canvases.size()==1,"street HUD map touch")
 if canvases.size()!=1:return false
 atlas_map=canvases.front();Input.emulate_mouse_from_touch=false
 return true

func _return_to_street()->bool:
 var buttons=g.view.panel.get_children().filter(func(n):return n is Button and n.text=="В ИГРУ")
 if buttons.is_empty():_check(false,"real return button");return false
 await FieldTap.tap(buttons.front())
 await _frames()
 _check(g.mode=="playing","raw touch back to street")
 Input.emulate_mouse_from_touch=true
 return g.mode=="playing"

func _run():
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 Input.emulate_mouse_from_touch=true
 g=Game.new();game=g;root.add_child(g);await _frames()
 g.resume();g.sound.muted=true;g.set_immortal(true)
 var model=g.level.model
 var s=g.strategy.state
 var pilot:Dictionary=model.district_pilot
 _check(model.generation==10 and model.chunk_count==47 and not pilot.is_empty(),"real large campaign")
 if failures:quit(1);return
 var id:="civic-hospital-"+str(pilot.hospital.zone)
 var portal:Dictionary=g.building_portals.at(id)
 var path:PackedVector2Array=pilot.hospital_walk
 var outward:=path.duplicate();outward.reverse()
 _check(path.size()>=2 and not portal.is_empty(),"real planned portal")
 if failures:quit(1);return
 g.player.position=outward[0];g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await _frames()
 _check(g.nearby_building().get("id")==id and g.level.explored.get(portal.cell,false),"discovered on foot")
 if not await _walk_street(outward,"hospital → physical stop"):quit(1);return
 var station_id:="metro:"+str(pilot.destination_station.zone)
 var stop=g.nearby_transit()
 _check(stop.get("id")==station_id,"walked to actual metro stop")
 if not await _open_atlas():quit(1);return
 var m=atlas_map
 var side:=float(model.world_size())
 _check(is_equal_approx(m.MAP_SCALE*side,450.) and m.zoom==1. and m.atlas.lod==0,"47x47 overview")
 var clicked=0
 for target in s.territories.values():
  if target.id=="frontier":continue
  # Deliberately select the extra outer ring of each 5x5 province.
  var at:Vector2=target.bounds.end-Vector2(100,100)
  var button:=_street_at(at)
  _finger(2,button,true);_finger(2,button,false)
  if m.selected==target.id and s.key(Vector2i(at/800.))==target.id:clicked+=1
 _check(clicked==49,"all 49 outer rings selectable")
 for corner in [Vector2(900,6200),Vector2(side-900,side-900)]:
  var button:=_street_at(corner)
  _finger(2,button,true);_finger(2,button,false)
  _check(m.selected=="frontier","frontier outside core")
 var anchor:=0.
 for k in 4:
  var p:=_street_at(portal.door)
  var a:=p-Vector2(52,0);var b:=p+Vector2(52,0)
  _finger(2,a,true);_finger(3,b,true)
  _move_pin(2,a-Vector2(60,0),Vector2(-60,0))
  _move_pin(3,b+Vector2(60,0),Vector2(60,0))
  _finger(3,b+Vector2(60,0),false);_finger(2,a-Vector2(60,0),false)
  await _frames()
  anchor=maxf(anchor,p.distance_to(_street_at(portal.door)))
  if k==0:_check(m.atlas.lod==1 and m.atlas.index.has(station_id),"district LOD and real station")
 _check(anchor<2. and m.atlas.lod==2 and m.atlas.pin.is_empty(),"four native pinches without accidental pin")
 _check(m.atlas.live.has(id) and m.atlas.lots>0,"discovered service and actual footprints")
 _check(m.atlas.services.size()<g.building_portals.by_id.size() and m.atlas.services.values().all(func(v):return g.level.explored.get(Vector2i(v.pos/800.),false)),"never reveal unexplored service")
 var tap:=_street_at(portal.door)+Vector2(3,-2)
 _finger(4,tap,true)
 root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
 root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
 root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 _finger(4,tap,false);await _frames()
 _check(g.mode=="map" and m.atlas.pin.is_empty() and m.fingers.is_empty(),"background during press cancels selection")
 _finger(4,tap,true);_finger(4,tap,false);await _frames()
 var resolved:Dictionary=g.building_portals.resolve(g.level,id,g.player.position)
 var pin:Dictionary=m.atlas.pin
 _check(pin.get("id")==id and pin.get("access")==resolved.approach and m.selected==portal.province and portal.province==s.key(portal.cell),"exact pin, approach and province")
 var leg:PackedVector2Array=m.atlas.leg
 _check(leg.size()>=2 and leg==s.logistics.route(g.player.position,resolved.approach),"published road path matches the route engine")
 print("Atlas G10 ",root.size," rings=",clicked," pinch anchor=",anchor," zoom=",m.zoom," id=",id," leg=",leg.size()," selected=",m.selected)
 if not await _return_to_street():quit(1);return
 if not await _open_atlas():quit(1);return
 _check(atlas_map.atlas.pin.get("id")==id,"reopened from the same HUD")
 if not await _return_to_street():quit(1);return
 # Use the actual pin path, including the two short dashed connectors.
 var follow:=PackedVector2Array([g.player.position])
 follow.append_array(leg);follow.append(resolved.approach)
 if not await _walk_street(follow,"live pin → service door"):quit(1);return
 _check(g.nearby_building().get("id")==id and max_step<4.1,"door reached by walking")
 var hud=g.view.hud
 await FieldTap.tap(hud.building_button if hud.building_button.visible else hud.interact)
 _check(g.mode=="building" and g.active_portal.id==id,"HUD G enters same hospital as pin")
 print("ATLAS LARGE ",checks-failures,"/",checks," walked frames=",frames_walked," max=",max_step)
 g.queue_free();await _frames()
 quit(int(failures>0))
