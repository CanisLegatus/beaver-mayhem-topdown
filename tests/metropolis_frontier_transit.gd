extends "res://tests/district_pilot_walk.gd"
const Services=preload("res://scripts/transit/metro_services.gd")
const Roads=preload("res://scripts/world/road_network.gd")
const Frontier=preload("res://scripts/world/frontier_transit_pack.gd")
const Hub:="metro:zone-3-0"
const LINE:="metro:П1"
const BusLine:="bus:П1"
var rail_legs:=0

func _hail(k:int,operator_id:String):
 if not await _go_platform(k):return false
 var ready:=false
 for i in 4200:
  if station.train_open and station.door_slide>.91 and station.track_side==k and station.line.id==LINE and station.operator_id==operator_id and not station.rail_clocks[k].current.get("alight_only",false):
   if station.gallery.vehicle.faction==operator_id and is_instance_valid(station.gallery.vehicle.body) and station.gallery.vehicle.body.visible:
    ready=true;break
   # Arrival is already physical; permit the normal async asset queue to
   # finish in real render frames without accidentally simulating past it.
   await process_frame
  station._advance(.075)
  if i%20==0:await process_frame
 _check(ready,"real visible boardable consist on path %d operator=%s"%( [k,operator_id]));return ready

func _line_gallery(id:String):
 var attempts:=0
 while station.services_plan.hall_id()!=id and attempts<4:
  print("FRONTIER_HALLS stop=",station.current_stop.id," hall=",station.services_plan.hall_id()," available=",station.services_plan.halls.map(func(a):return a.id)," pose=",station.pose," requested=",id)
  var target:int=station.services_plan.halls.find(station.metro_map.line_info(id))
  if target<0:
   for j in station.services_plan.halls.size():
    if station.services_plan.halls[j].id==id:target=j;break
  if target<0:return false
  var next:int=station.services_plan.hall+signi(target-station.services_plan.hall)
  if not await _walk_to_service_hall(station.services_plan.halls[next].id):return false
  attempts+=1
 return station.services_plan.hall_id()==id

func _travel(k:int,id:String,operator_id:String,limit:=false):
 if not await _hail(k,operator_id):return false
 var detail:Dictionary=station.rail_clocks[k].current
 var physical_id:=String(detail.get("run_id",""))
 var train_id:int=station.train.get_instance_id()
 if not _walk(Deck.surface(Vector2(0.,28.72),k)) or not station.boarding:
  _check(false,"boarding failed at actual open door, pos=%s gate=%s body=%s"%( [station.pose,station.door_slide,station.gallery.vehicle.faction]))
  return false
 _check(_in_motion(),"actually departed, no selection teleport")
 var before:float=station.travel
 station._advance(3.0)
 _check(station.travel>before and station.train.get_instance_id()==train_id and station.run_id==physical_id,"continuous travel in same run and same world node")
 if station.next_stop.id.begins_with("metro:frontier-"):
  _check(station.announcer.last_clip=="next_"+str(station.next_stop.pa_key),"named PA announcement in moving train")
 _check(station.direction==(1 if k==0 else -1),"physical two directions")
 if not _wait(func():return station.train_open and station.door_slide>.86,station.leg_seconds+33.):return false
 _check(station.current_stop.id==id and station.boarding and station.gallery.vehicle.faction==operator_id,"arrived in same operator to signed next station")
 if limit:
  _check(station.terminal_reason=="frontier","turnback at the physical political limit")
 await _screen("frontier-boundary" if limit else "frontier-neutral-ride")
 var got_off:bool=_walk(Deck.surface(Vector2(0.,24.55),k)) and not station.boarding
 _check(got_off,"exit onto target platform through real door")
 rail_legs+=1
 return got_off

func read_map_art():
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 g.view.toggle_map()
 await _screen("frontier-live-world-map")
 g.resume()
 await process_frame

func bus_real(net):
 await process_frame
 var service=g.surface_bus
 var row:Dictionary=net._line_index.get(BusLine,{})
 if row.is_empty():return false
 var start:Dictionary=net.stop(row.stop_ids[1])
 var end:Dictionary=net.stop(row.stop_ids[2])
 g.player.position=start.position;g.player.velocity=Vector2.ZERO
 g.level.stream_at(start.position,true);g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.;await _frames()
 var run:Dictionary={}
 for i in 20000:
  service.step(.12)
  for ready:Dictionary in service.doors:
   if not str(ready.id).begins_with(BusLine+"/") or ready.phase.stop.id!=start.id or ready.phase.next.id!=end.id:continue
   run=ready;break
  if not run.is_empty():break
 _check(not run.is_empty(),"real bus stopped at neutral shelter in desired direction")
 if run.is_empty():return false
 g.player.position=Vector2(run.door).move_toward(start.position,39.)
 g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames()
 var button:Button=g.view.hud.transit_button
 await _tap(button,"neutral coach actual door")
 if g.mode!="transit":return false
 var ride=g.separated
 var node=ride.vehicle
 var from:Vector2=node.position
 var drift:=0.
 for i in 20000:
  var previous:Vector2=node.position
  service.step(1./60.);ride._step(1./60.)
  drift=maxf(drift,previous.distance_to(node.position))
  if run.open and run.phase.stop.id==end.id:break
 _check(run.open and run.phase.stop.id==end.id and node==ride.vehicle and drift<36. and node.position.distance_to(from)>800.,"same bus drove actual road through frontier, no teleport")
 await _tap(ride.exit_button,"exit at current neutral curb")
 print("FRONTIER_COACH_EXIT ",g.mode," actor=",g.player.position," door=",run.door)
 _check(g.mode=="playing" and g.player.position.distance_to(run.door)<96. and not g.level.blocked(g.player.position,17.),"returned to open pavement beside coach")
 return g.mode=="playing"

func _run():
 Input.emulate_mouse_from_touch=true
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 if not capture_dir.is_empty():DirAccess.make_dir_recursive_absolute(capture_dir)
 root.size=Vector2i(1280,800)
 g=Game.new();game=g;root.add_child(g)
 var began:=Time.get_ticks_msec()
 var deadline:=began+120000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if g.level==null:quit(1);return
 var m=g.level.model;var net=g.transit_network
 print("FRONTIER_COLD elapsed_ms=",Time.get_ticks_msec()-began," pages=",m.world_pack.page_reads," cache=",m.world_pack.cache.size()," scene_ring=",g.level.loaded.size())
 var original:=0
 for s:Dictionary in Frontier.read(m.world_pack).coverage:
  var where:Vector2=s.place
  var a:Dictionary=net.stop(s.bus);var b:Dictionary=net.stop(s.metro)
  _check(not a.is_empty() and not b.is_empty(),"both physical stations exist "+s.name)
  if a.is_empty() or b.is_empty():continue
  _check(a.zone=="frontier" and b.zone=="frontier" and m.owner_at(Vector2i(b.position/800.))=="neutral","actual neutral jurisdiction "+s.name)
  _check(where.distance_to(a.position)<1410. and where.distance_to(b.position)<1410. and s.lots>=8,"near real village amenities "+s.name)
  _check(net.station_off_road(a.position,58.) and net.station_off_road(b.position,90.),"all station monuments outside driving lanes "+s.name)
  var key:String=b.get("pa_key","")
  _check(ResourceLoader.exists("res://assets/audio/metro/pa_ru/next_"+key+".ogg") and ResourceLoader.exists("res://assets/audio/metro/pa_ru/arrival_"+key+".ogg"),"both actual PA clips "+s.name)
 var cov:Array=m.get_meta("frontier_public_coverage",[])
 var hamlets:int=0
 for p:Vector2 in m.hamlets:
  if m.province(Vector2i(p/800.))=="frontier":hamlets+=1
 _check(cov.size()==hamlets and hamlets==14 and g.strategy.state.territories.frontier.owner=="neutral","all populated frontier anchors served; politics unchanged")
 var S:=Services.new();S.snapshot(g)
 var branch_count:=0;var two_ways:=0
 for line:Dictionary in net.lines:
  if not line.get("frontier_transport",false):
   original+=1;continue
  if line.mode=="metro":
   branch_count+=1
   var first:String=line.stop_ids[0];var next:String=line.stop_ids[1]
   _check(net.stop(first).transfer_lines.size()>=3,"new hall shares the actual old ring station "+first)
   var expected_owner:String=S.owners[first]
   var out:=S.endpoint(line,first,1,expected_owner);var back:=S.endpoint(line,next,-1,"neutral")
   _check(out.terminal_id==next and out.reason=="frontier" and back.terminal_id==first and back.reason=="frontier","both physical boundary handoffs "+line.id)
  else:
   two_ways+=1
   for j in range(1,line.stop_ids.size()):
    var a:String=line.stop_ids[j-1];var b:String=line.stop_ids[j]
    var f:PackedVector2Array=net._bus_legs[a+">"+b]
    var reverse:PackedVector2Array=net._bus_legs[b+">"+a].duplicate();reverse.reverse()
    _check(f.size()>=2 and reverse==f,"baked physical road usable in both directions "+b)
    var continuous:=true
    for k in range(1,f.size()):
     if m.country.road_width_for(f[k-1],f[k])<Roads.BUS_MIN_WIDTH:continuous=false;break
    _check(continuous,"no graph skip or invisible lane in the neutral route")
 _check(original>=18 and branch_count==4 and two_ways==4 and net._line_index.has("metro:БК") and net._line_index.has("metro:К"),"preserved old lines and two rings")
 g.resume();g.sound.muted=false;g.sound.music_muted=true
 await read_map_art()
 if not await bus_real(net):_check(false,"real neutral bus");quit(2);return
 var line:Dictionary=net._line_index[LINE]
 var station0:Dictionary=net.stop(line.stop_ids[0])
 var door:Vector2=station0.street_entrance
 g.player.position=door;g.player.velocity=Vector2.ZERO;g.level.stream_at(door,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.0;g.money=25
 await _frames();await _tap(g.view.hud.transit_button,"existing ring street entrance")
 await _frames();station=g.separated
 if not is_instance_valid(station):quit(3);return
 camera_id=station.camera.get_instance_id()
 if not (_walk(Vector2(0.,0.)) and _walk(Vector2(-3.55,-1.23))):quit(3);return
 await _tap(station.action,"one fare")
 if not (_walk(Vector2(0.,.1)) and _walk(Vector2(0.,18.3)) and await _line_gallery(LINE)):quit(3);return
 _check(station.handover_count>0,"new branch entered through real transfer corridors")
 if not capture_dir.is_empty() and DisplayServer.get_name()!="headless":
  await _tap(station.map_button,"actual hall map")
  await _screen("frontier-live-metro-map")
  await _tap(station.metro_map.dismiss_button,"fold the real hall map")
 if not await _travel(0,line.stop_ids[1],S.owners[line.stop_ids[0]],true):quit(4);return
 if not await _travel(0,line.stop_ids[2],"neutral"):quit(4);return
 if not await _travel(1,line.stop_ids[1],"neutral"):quit(4);return
 if not await _travel(1,line.stop_ids[0],"neutral",true):quit(4);return
 if not await _go_platform(0) or not await _line_gallery("metro:БК"):quit(4);return
 _check(g.money==17 and station.ticket and station.current_stop.id==Hub,"neutral through-trip and return required no extra fare or teleport")
 print("METROPOLIS_FRONTIER checks=",checks," errors=",failures," neutral=0->",hamlets," rail_legs=",rail_legs)
 g.queue_free();await process_frame
 quit(1 if failures else 0)
