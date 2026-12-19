extends "res://tests/district_pilot_walk.gd"
## Run normally on the fixed map. -- --capture writes actual app frames.
## Render verification is deliberately unavailable in --headless mode.
class GeometryRecorder extends "res://scripts/transit/metro_station_atelier.gd":
 var actual:=PackedByteArray()
 func _add(k:int,p:Vector3,d:Vector3,c:int,b:=Basis.IDENTITY)->void:
  # Some dummy backends return identity from MultiMesh readback. Hash the
  # actual submitted transforms *before* uploading them, in this QA class only.
  super._add(k,p,d,c,b)
  actual.append(k)
  actual.append_array(var_to_bytes(pools[k].back()[0]))

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1280,720)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null:_check(false,"fixed world unavailable");quit(1);return
 var stops:Array=g.transit_network.stops.filter(func(a):return a.mode=="metro")
 var seen:Dictionary={};var representatives:Dictionary={};var geometries:Dictionary={}
 g.resume();g.money=400
 var capture:bool="--capture" in OS.get_cmdline_user_args()
 var path:=OS.get_environment("BEAVER_STATION_CAPTURE")
 if path.is_empty():path="user://station-proofs"
 if capture and DisplayServer.get_name()=="headless":printerr("Capture requires a graphical Godot display");quit(1);return
 if capture:DirAccess.make_dir_recursive_absolute(path)
 for stop:Dictionary in stops:
  var builder:=str(stop.get("faction",""))
  if builder.is_empty() and stop.has("cell"):builder=g.level.model.owner_at(stop.cell)
  if builder.is_empty():builder=g.level.model.owner_at(Vector2i((stop.position/800.).floor()))
  if not representatives.has(builder):representatives[builder]=[]
  representatives[builder].append(stop)
 # One entrance from the actual street activates a complete two-track station.
 var origin:Dictionary=stops[0];var door:Vector2=origin.get("street_entrance",origin.position)
 g.player.position=door;g.level.stream_at(door,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames();await _tap(g.view.hud.transit_button,"station entrance");await _frames();station=g.separated
 if not is_instance_valid(station):_check(false,"actual app's metro did not open");quit(1);return
 var kit=station.gallery.station_atelier
 var rec:=GeometryRecorder.new()
 rec.install(Node3D.new(),station.FONT,stops)
 var peak:=0
 for family in representatives:
  for stop:Dictionary in representatives[family]:
   station.gallery._theme(stop)
   rec.actual.clear();rec.apply(stop,kit.family)
   var fp:=hash(rec.actual)
   _check(rec.pieces==kit.pieces,"verified submitted geometry count")
   _check(not seen.has(fp),"real geometry unique for "+str(stop.name));seen[fp]=true
   _check(kit.glyphs[0].text==str(stop.name).to_upper(),"physical name is current")
   peak=maxi(peak,kit.pieces)
   print("ATELIER ",stop.id," / ",stop.name," / ",family," / ",kit.plan.feature," / ",fp)
  geometries[family]=representatives[family].size()
 if station.services_plan.enabled:
  var plan=station.services_plan
  var approved:String=plan.owners[origin.id]
  var province=origin.get("province",origin.zone)
  var territory:Dictionary=g.strategy.state.territories.get(province,{})
  if not territory.is_empty():
   var saved=territory.get("owner","neutral")
   territory.owner="outcast"
   station.gallery._theme(origin)
   _check(kit.family==approved,"capture cannot repaint the visible hall during an existing visit")
   plan.snapshot(g)
   station.gallery._theme(origin)
   _check(kit.family=="outcast","on new visit Outcast gallery matches the controlling operator")
   territory.owner=saved;plan.snapshot(g)
 rec.holder.get_parent().free()
 station.gallery._theme(origin)
 _check(_walk(Vector2(0,0)) and _walk(Vector2(-3.55,-1.23)),"walked to ticket booth")
 await _tap(station.action,"ticket")
 _check(_walk(Vector2(0,.1)) and _walk(Vector2(0,18.3)),"passed gate + escalator")
 # For screenshots, enter each real station through its own exterior HUD.
 if capture:
  var n_shots:=0
  var demo:Dictionary=representatives.duplicate(true)
  # If an initial atlas has no Outcast-owned stop, simulate a real capture
  # in this temporary QA game, then use a new visit's ownership snapshot.
  for requested in ["beaver","redneck","spacex","outcast","neutral"]:
   if not demo.has(requested):demo[requested]=[origin]
  for family in demo:
   var stops_for:Array=demo[family]
   var previous_feature:=-1
   for stop:Dictionary in stops_for:
    var cfg:Dictionary=kit.recipe(stop,kit.tags[stop.id])
    if previous_feature==int(cfg.feature):continue
    _check(_walk(Vector2(0,16.9)) and _walk(Vector2(0,2.7)) and _walk(Vector2(0,-6.0)),"return to street")
    await _frames();await _tap(station.action,"street exit");await _frames()
    var province=stop.get("province",stop.zone)
    var territory:Dictionary=g.strategy.state.territories.get(province,{})
    var prev=territory.get("owner","")
    if not territory.is_empty():territory.owner=family
    var next_door:Vector2=stop.get("street_entrance",stop.position)
    g.player.position=next_door;g.level.stream_at(next_door,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
    await _frames();await _tap(g.view.hud.transit_button,"new station");await _frames();station=g.separated
    if not is_instance_valid(station):_check(false,"could not enter");quit(1);return
    kit=station.gallery.station_atelier
    if not territory.is_empty():territory.owner=prev
    _check(kit.family==family,"selected station-style capture reflects real operator snapshot")
    _check(_walk(Vector2(0,0)) and _walk(Vector2(-3.55,-1.23)),"booth")
    await _tap(station.action,"ticket");_check(_walk(Vector2(0,.1)) and _walk(Vector2(0,18.3)),"enter hall")
    _check(_walk(Vector2(-9.45,21.64)),"camera inside public floor")
    station.yaw=.14;station.pitch=.015;station._advance(.01)
    await process_frame;await RenderingServer.frame_post_draw
    var frame:=root.get_texture().get_image()
    _check(frame!=null and frame.save_png(path+"/%s-%02d.png"%[family,int(kit.plan.ledger)])==OK,"saved rendered gameplay")
    n_shots+=1
    if previous_feature!=-1:break
    previous_feature=cfg.feature
  print("ATELIER_CAPTURES ",n_shots," ",path)
 print("ATELIER_SUMMARY ",seen.size()," unique actual geometry hashes / ",stops.size()," stops; family inventory=",geometries," max solids=",peak," 5 geometry submissions max per station, no additional lights")
 g.queue_free();await process_frame;quit(1 if failures else 0)
