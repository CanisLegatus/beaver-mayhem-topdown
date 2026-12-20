extends "res://tests/district_pilot_walk.gd"
## Fixed atlas and normal street HUD → working ticket gate → dry descent →
## platform and transfer. Optional rendered evidence from actual game frames.
const Art = preload("res://scripts/transit/metro_station_art.gd")
const DistrictLink = preload("res://scripts/transit/metro_interchange.gd")
const Families := ["beaver", "redneck", "spacex", "neutral", "outcast"]
var capture_root := ""

func _photo(file: String, point: Vector3) -> void:
 if capture_root.is_empty():return
 var from: Vector3 = station.camera.global_position
 var offset: Vector3 = point - from
 station.yaw = atan2(-offset.x, -offset.z)
 station.pitch = atan2(offset.y, Vector2(offset.x, offset.z).length())
 station._advance(0.)
 await process_frame
 await RenderingServer.frame_post_draw
 var picture := root.get_texture().get_image()
 _check(picture != null and picture.get_width() > 0 and picture.save_png(capture_root + "/" + file + ".png") == OK, "native frame " + file)

func _finished_scopes(family:String)->void:
 var gallery=station.gallery
 var shader:Shader=gallery.shell_finish.shader
 var expected:Texture2D=gallery.FINISH_ATLASES[family]
 for surface:ShaderMaterial in [gallery.shell_finish,gallery.fare_finish,gallery.ballast_finish]:
  _check(surface.shader==shader and surface.get_shader_parameter("finish_atlas")==expected,
   "owner-specific continuous architecture atlas: "+family)
 _check(expected.get_width()==1024 and expected.get_height()==256 and expected.get_image().has_mipmaps(),
  "four antialiased repeating architectural finishes")
 var arch_count:=0;var trench_count:=0
 for part:Node in station.track_shell.get_children():
  arch_count+=int(part.get_meta("station_surface","")=="architecture")
  trench_count+=int(part.get_meta("station_surface","")=="ballast")
 _check(arch_count==1 and trench_count==1,"both station decks and both trenches use two bounded finish batches")
 var backdrop:Node3D=gallery.platform.get_node_or_null("FinishedTracksideBackdrop")
 _check(backdrop!=null and backdrop.get_child_count()==2 and backdrop.get_child(0) is MultiMeshInstance3D,
  "unbroken decorated trackside cap, kick, and runs remain batched")
 _check(station.steps[0].material_override==gallery.fare_finish,"working incline steps are clad")
 if is_instance_valid(gallery.direct_kit):
  _check(gallery.terminal_cover.material_override==gallery.shell_finish and
   gallery.express_landing_infill.visible!=gallery.direct_kit.visible,
   "express passage excludes its landing cover")
 for connection:Dictionary in gallery.link.links:
  for key in ["node","shutter"]:
   var coated:=false
   for node:Node in connection[key].get_children():
    coated=coated or node.get_meta("station_surface","")=="architecture"
   _check(coated,"interchange walkable shell and full portal finish")
 var path_y:=Deck.LANDING
 _check(_walk(Vector2(6.6,path_y)) and _walk(Vector2(Deck.BRIDGE_X,path_y)) and
  _walk(Vector2(Deck.BRIDGE_X,Deck.MIRROR-path_y)) and
  _walk(Vector2(Deck.BRIDGE_X,path_y)) and _walk(Vector2(6.6,path_y)),
  "full-height tracks retain raised passage clearance")

func _run() -> void:
 Input.emulate_mouse_from_touch = true
 root.size = Vector2i(1280,720)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until := Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":_check(false,"fixed world unavailable");quit(1);return
 var selected := ""
 var strict_wings := "--require-wings" in OS.get_cmdline_user_args()
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_root=arg.trim_prefix("capture=")
  if arg.begins_with("art="):selected=arg.trim_prefix("art=")
 if not capture_root.is_empty() and (DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(capture_root)!=OK):
  _check(false,"capture needs real graphics and a writable path");quit(1);return
 var stops:Array=g.transit_network.stops.filter(func(a):return a.mode=="metro")
 _check(stops.size()==33,"complete 33-stop fixed atlas")
 var by_family:Dictionary={}
 for row:Dictionary in stops:
  var builder:=str(row.get("faction",""))
  if builder.is_empty() and row.has("cell"):builder=g.level.model.owner_at(row.cell)
  if builder.is_empty():builder=g.level.model.owner_at(Vector2i((row.position/800.).floor()))
  if not by_family.has(builder):by_family[builder]=[]
  by_family[builder].append(row)
 g.resume();g.money=400;g.sound.muted=true
 var fake_style_stop:Dictionary=by_family.beaver[0]
 var total_art:=0
 var total_labels:=0
 for family:String in Families:
  if not selected.is_empty() and selected!=family:continue
  var selection:Array=by_family.get(family,[fake_style_stop])
  var stop:Dictionary=selection[0]
  if family=="neutral":stop=selection[3]
  var province=stop.get("province",stop.zone)
  var territory:Dictionary=g.strategy.state.territories.get(province,{})
  var saved:=str(territory.get("owner",""))
  if family=="outcast":territory.owner="outcast"
  var door:Vector2=stop.get("street_entrance",stop.position)
  g.player.position=door;g.level.stream_at(door,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
  await _frames();await _tap(g.view.hud.transit_button,"station entrance");await _frames();station=g.separated
  if not is_instance_valid(station):_check(false,"station wasn't opened through HUD: "+family);quit(1);return
  var art = station.gallery.station_art
  var state_id: int = station.get_instance_id()
  var crowd_links: int = station.gallery.riders.people.size()
  _check(art.active_style==family,"territory's art at the actual street entrance: "+family)
  if family=="outcast":territory.owner=saved
  for row:Dictionary in selection:
   station.gallery._theme(row)
   var exact: String = Art.source(family,str(row.pa_key)+"_landmark")
   var expected: bool = family=="outcast" and not art.landmark_source.is_empty() or art.landmark_source == exact
   var wing_expected: bool = not art.wing_source.is_empty()
   var pieces := 3 if wing_expected else 2
   _check(expected and art.near.get_child_count()==pieces and art.far.get_child_count()==pieces,"mounted base + landmark and available wings twice: "+row.name+" / "+family)
   if strict_wings:_check(wing_expected,"authored route wing: "+row.name+" / "+family)
   _check(station.gallery.station_atelier.glyphs[0].text==str(row.name).to_upper(),"physical native name: "+row.name)
   total_art+=int(expected)
   total_labels+=int(station.gallery.station_atelier.glyphs[0].text==str(row.name).to_upper())
  station.gallery._theme(stop)
  _check(not station.gallery.station_atelier.batch_nodes[0].visible and station.gallery.station_atelier.glyphs[0].visible,"authored kit hides only redundant atelier art")
  _check(station.get_instance_id()==state_id and station.gallery.riders.people.size()==crowd_links,"art switching keeps station + existing commuters")
  _check(art.near.position==Art.NEAR and art.far.position==Art.FAR and is_equal_approx(art.far.rotation.y,PI),"paired models align to the near and far deck")
  if family=="outcast":
   _check(art.active_style=="outcast","controlling family snapshot holds for active visit after flag changes")
  await _photo(family+"-concourse",Vector3(-1.6,1.66,-1.7))
  _check(_walk(Vector2(0.,1.2)) and not station._can_move(Vector2(0.,2.34)),"walked to gate; fare still enforced")
  _check(_walk(Vector2(0.,.1)) and _walk(Vector2(-3.55,-1.23)),"walked to unchanged actual cashier")
  await _tap(station.action,"ticket")
  _check(station.ticket and _walk(Vector2(0.,.1)) and _walk(Vector2(0.,4.7)),"pay and cross the functional gate")
  if family=="beaver":
   _check(art.entrance_style=="beaver" and not station.legacy_entrance.visible and not station.steps[0].visible,"Beaver switches escalator visuals to dry stair and creek")
   _check(_walk(Vector2(0.,8.15)),"walk continuous dry mid-descent")
   await _photo("beaver-creek",Vector3(.80,-2.62,13.4))
   _check(station.escalator_audio.get_meta(&"metro_descent_cue", "")=="creek","same scoped ambience source plays flowing water")
  if family!="beaver" and not capture_root.is_empty() and _walk(Vector2(0.,8.15)):
   await _photo(family+"-incline",Vector3(.34,-2.62,13.4))
  _check(_walk(Vector2(0.,18.3)),"continuous descent terminates on main platform")
  _finished_scopes(family)
  if not art.wing_source.is_empty():
   var existing: Array[OmniLight3D] = station.gallery.wing_lights
   var bounded: bool = existing.size()==4 and station.gallery.exhibit_lights.size()==2
   for lamp: OmniLight3D in existing:bounded = bounded and not lamp.shadow_enabled and lamp.omni_range<=9.4
   _check(bounded,"four reused shadowless wing fills, two original exhibit lights")
   _check(station._can_move(Vector2(DistrictLink.X,16.3)),"Sculta outer trim does not obstruct the actual transfer portal")
  _check(not station._can_move(Vector2(-8.,16.45)) and station._can_move(Vector2(-10.,19.15)), "new rear trim has real clearance and removed furniture is not a ghost obstacle")
  if not capture_root.is_empty() and _walk(Vector2(-8.1,22.0)):
   await _photo(family+"-platform",Vector3(-8.7,-4.58,15.95))
   if _walk(Vector2(-2.2,24.4)):
    await _photo(family+"-walkway",Vector3(-14.6,-4.65,19.5))
    await _photo(family+"-track-wall",Vector3(-13.6,-5.1,34.3))
   if not art.wing_source.is_empty():
    if _walk(Vector2(-13.8,20.75)) and _walk(Vector2(-19.1,22.0)):
     await _photo(family+"-outer-wing",Vector3(-25.8,-4.6,17.1))
     _check(_walk(Vector2(-13.8,20.75)),"left outer wing remains traversable")
  _check(_walk(Vector2(0.,21.0)) and _walk(Vector2(6.6,Deck.LANDING)) and _walk(Vector2(Deck.BRIDGE_X,Deck.LANDING)) and _walk(Vector2(Deck.BRIDGE_X,Deck.MIRROR-Deck.LANDING)) and _walk(Vector2(6.6,Deck.MIRROR-Deck.LANDING)),"unblocked physical route across both platforms")
  if not capture_root.is_empty():await _photo(family+"-far-platform",Vector3(8.7,-4.6,52.8))
  _check(_walk(Vector2(Deck.BRIDGE_X,Deck.MIRROR-Deck.LANDING)) and _walk(Vector2(Deck.BRIDGE_X,Deck.LANDING)) and _walk(Vector2(6.6,Deck.LANDING)),"walked the real bridge back")
  _check(_walk(Vector2(0.,20.0)) and _walk(Vector2(0.,-6.0)),"return via stair and fare line")
  await _frames();await _tap(station.action,"exit metro");await _frames()
  _check(g.mode=="playing","returns to street using normal exit")
 print("SCULTA_STATION_ART: ", checks, " checks, ", failures," failures; ",total_art," authored station variants / ",total_labels," correct labels")
 quit(0 if failures==0 else 1)
