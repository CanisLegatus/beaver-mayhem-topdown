extends "res://tests/district_pilot_walk.gd"
## Fixed production pack → real HUD → gallery → next-station exit, one ticket.
const Belt=preload("res://scripts/transit/metro_belt.gd")
const Bus=preload("res://scripts/transit/bus_service.gd")
func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var deadline:=Time.get_ticks_msec()+180000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if g.level==null:_check(false,"world30 did not load");quit(1);return
 var model=g.level.model
 var net=g.transit_network
 _check(model.generation==12 and model.chunk_count==257,"running fixed x30 world")
 var belt:Dictionary=net._line_index.get(Belt.ID,{})
 _check(belt.get("circular",false) and belt.get("stop_ids",[]).size()==8,"eight-station outer ring")
 if belt.is_empty():quit(1);return
 var hubs:=0
 var boundary:=0
 var S=preload("res://scripts/transit/metro_services.gd").new()
 S.snapshot(g)
 for id:String in belt.stop_ids:
  var s:Dictionary=net.stop(id)
  if s.transfer_lines.size()>=2:hubs+=1
  var key:String=s.get("pa_key","")
  _check(ResourceLoader.exists("res://assets/audio/metro/pa_ru/next_"+key+".ogg") and ResourceLoader.exists("res://assets/audio/metro/pa_ru/arrival_"+key+".ogg"),"recordings "+s.name)
  for dir in [-1,1]:
   var next:String=S.neighbour(belt,id,dir)
   _check(S.neighbour(belt,next,-dir)==id and not S.options(belt,id,dir).is_empty(),"reverse/forward available at "+id)
   if S.owners[id]!=S.owners[next]:
    var end:Dictionary=S.endpoint(belt,id,dir,S.owners[id])
    _check(end.reason=="frontier" and end.terminal_id==next,"foreign train turns at boundary")
    boundary+=1
 _check(hubs>=4 and boundary>=2,"four walkable transfer stations plus operator handoffs")
 var arcs:=0
 for line:Dictionary in net.lines:
  if not line.has("belt_side"):continue
  arcs+=1
  _check(line.stop_ids.size()==7 and net._line_index.has(line.id),"all seven settled stops on "+line.name)
  var side:int=line.belt_side
  for i in range(1,line.stop_ids.size()):
   var a:String=line.stop_ids[i-1];var b:String=line.stop_ids[i]
   var f:PackedVector2Array=net._bus_legs.get(a+">"+b,PackedVector2Array())
   var rev:PackedVector2Array=net._bus_legs.get(b+">"+a,PackedVector2Array())
   rev=rev.duplicate();rev.reverse()
   _check(not f.is_empty() and f==rev,"road route exists both directions "+a)
   var stays:=true
   for point:Vector2 in f:
    var cell:=Vector2i((point/800.).floor())
    var coord:int=cell.y if side<2 else cell.x
    stays=stays and (coord>=model.province_offset+6*model.province_cells if side%2 else coord<model.province_offset+model.province_cells)
   _check(stays,"road never cuts through an interior province")
 _check(arcs==4,"connected perimeter bus arcs in four directions")
 g.resume();g.money=25
 var origin:Dictionary=net.stop(belt.stop_ids.front())
 var door:Vector2=origin.street_entrance
 g.player.position=door;g.level.stream_at(door,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames()
 await _tap(g.view.hud.transit_button,"outer interchange street entrance")
 await _frames();station=g.separated
 if not is_instance_valid(station):_check(false,"cannot enter actual metro station");quit(1);return
 camera_id=station.camera.get_instance_id();consist_id=station.train.get_instance_id()
 _check(station.metro_map.line_info(Belt.ID).color==Belt.TINT,"outer ring distinguishable on metro map")
 _check(_walk(Vector2(0.,0.)) and _walk(Vector2(-3.55,-1.23)),"walked to staffed ticket booth")
 await _tap(station.action,"ticket")
 _check(_walk(Vector2(0.,.1)) and _walk(Vector2(0.,18.3)),"physical gate and escalator")
 var previous:int=station.handover_count
 var paid:bool=await _walk_to_service_hall(Belt.ID)
 _check(paid and station.handover_count==previous+1,"walked from trunk hall into outer ring")
 route_under_test=Belt.ID
 if not paid:quit(1);return
 _check(await _go_platform(0),"walked to clockwise platform")
 if not await _train_on(0):quit(1);return
 if not await _ride_one(0):_check(false,"cannot finish actual outer train ride");quit(1);return
 var arrived:Dictionary=station.current_stop
 _check(arrived.id!=origin.id and arrived.id in belt.stop_ids,"alighted at actual next station")
 _check(_walk(Vector2(0.,16.95)) and _walk(Vector2(0.,2.7)) and _walk(Vector2(0.,-6.)),"walked back up to exit")
 await _frames();await _tap(station.action,"street exit")
 _check(g.mode=="playing" and g.money==17 and g.player.position.distance_to(arrived.street_entrance)<90.,"next street entrance; only one fare")
 g.queue_free();await process_frame
 print("WORLD30_TRANSIT checks=",checks," failures=",failures," outer_hubs=",hubs," bus_arcs=",arcs)
 quit(1 if failures else 0)
