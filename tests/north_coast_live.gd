extends SceneTree
# Full V7 runtime: requires the unchanged, release-baked world.bmw.
# godot --headless --path . -s tests/north_coast_live.gd -- --north-coast-preview
const Game=preload("res://scripts/game.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
const Atlas=preload("res://scripts/strategy/live_map.gd")
const Coast=preload("res://scripts/world/north_coast.gd")
const FieldTap=preload("res://tests/field_hud_tap.gd")
var capture:=""
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL north coast: ",label)
func _initialize()->void:_run.call_deferred()
func frames(n:int)->void:
 for i in n:await process_frame
func snap(name:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(capture.path_join(name+".png"))
func move(g,direction:Vector2,n:int)->void:
 var home:Vector2=g.view.hud.get_global_transform_with_canvas()*g.view.hud.stick_home(false)
 var event:=InputEventScreenTouch.new()
 event.index=4;event.position=home;event.pressed=true;root.push_input(event,true)
 var drag:=InputEventScreenDrag.new()
 drag.index=4;drag.position=home+direction*54.;drag.relative=direction*54.;root.push_input(drag,true)
 await frames(n)
 event=InputEventScreenTouch.new();event.index=4;event.position=home;event.pressed=false;root.push_input(event,true)
 await frames(4)
func _run()->void:
 root.size=Vector2i(1280,720);root.content_scale_size=root.size
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
 if not FileAccess.file_exists("res://assets/world30/world.bmw"):
  print("NORTH COAST LIVE BLOCKED: release-baked world.bmw absent")
  quit(2);return
 var g=Game.new();root.add_child(g)
 var deadline:=Time.get_ticks_msec()+120000
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):
  check(false,"actual Game startup with V7 pack");quit(1);return
 g.resume()
 var m=g.level.model
 check(m.north_coast_enabled,"preview enabled")
 check(m.investigation.people.size()==41552 and g.strategy.state.territories.size()==50,"all V7 NPC identities and political zones")
 check(m.world_pack.layout_id=="world30-s60-g12-district-identity-v7","inland archive format unchanged")
 check(Store.fixed_path_for(m)==Store.WORLD_30X_NORTH_COAST_PATH,"preview save not V7 production save")
 var sites=Coast.ports()
 for site:Dictionary in sites:
  var link:Dictionary=m.north_coast_links.get(site.id,{})
  check(link.get("connected",false),site.id+" connects to baked road graph")
  var route:PackedVector2Array=link.get("route",PackedVector2Array())
  if route.size()>1:
   check(m.country.graph.get_closest_point(route[-1])==link.anchor,site.id+" correct anchor")
  g.player.position=site.entry
  g.level.stream_at(g.player.position,true)
  await physics_frame;await physics_frame
  var c:=Vector2i((Vector2(site.entry)/800.).floor())
  check(g.level.loaded.has(c) and g.level.loaded[c].data.coastal,site.id+" native streaming")
  check(not g.level.blocked(site.berth,8.) and g.level.blocked(site.berth+Vector2(220,-50),8.),site.id+" accessible pier and blocked water")
  if site.id==Coast.TERMINAL_ID:
   var chunk:Node=g.level.loaded[Coast.TERMINAL_PAGE]
   check(chunk.has_node("NorthHarborFootprint") and chunk.has_node("NorthHarborAuthority") and chunk.get_node("NorthHarborAuthority").texture.get_size()==Vector2(1254,1254),"native building sprite + physical footprint")
   check(g.level.blocked(Coast.TERMINAL_LOT.get_center()) and not g.level.blocked(site.door,8.),"solid footprint, unobstructed door")
   check(not g.level.blocked(Vector2(102960,-1040),18.),"walkable side approach toward pier")
   g.camera.reset_smoothing();g.camera.force_update_scroll()
   await frames(4)
   await snap("north-coast-live-terminal")
   if not capture.is_empty():
    # Keep the diagnostic overview inside the normal streamed envelope.
    var old_zoom:Vector2=g.camera.zoom
    g.camera.zoom=Vector2.ONE*.85;g.camera.reset_smoothing();g.camera.force_update_scroll()
    await frames(4);await snap("north-coast-live-main-overview")
    g.camera.zoom=old_zoom;g.camera.reset_smoothing()
  elif not capture.is_empty():
   g.camera.reset_smoothing();g.camera.force_update_scroll()
   await frames(4);await snap("north-coast-live-"+String(site.id))
 # Actual touch move crosses the archived V7 / preview seam. Then a side
 # movement from a pier runs into the sea collider, not an invisible world edge.
 g.set_immortal(true);g.sound.muted=true
 var main:=Coast.port("north-harbor-authority")
 var route:PackedVector2Array=m.north_coast_links[main.id].route
 var seam:=Vector2(INF,INF)
 for i in range(1,route.size()):
  var a:=route[i-1];var b:=route[i]
  if a.y<=0. and b.y>=0. and absf(a.y-b.y)>.01:seam=a.lerp(b,absf(a.y)/absf(a.y-b.y));break
 check(seam.is_finite(),"real access road crosses old northern boundary")
 if seam.is_finite():
  g.player.position=seam+Vector2(0,55.);g.level.stream_at(g.player.position,true)
  g.camera.reset_smoothing();g.camera.force_update_scroll()
  Input.emulate_mouse_from_touch=false
  await frames(12);await move(g,Vector2.UP,80)
  check(g.player.position.y< -10.,"native joystick walks into new coastal pages from V7")
 g.player.position=main.berth;g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await frames(10);await snap("north-coast-live-pier")
 await move(g,Vector2.RIGHT,80)
 check(g.player.position.x<main.berth.x+73. and g.player.position.x>main.berth.x+20.,"physical collision stops walking into sea")
 Input.emulate_mouse_from_touch=true
 # Diagnostic only: force a local camera stream to the offshore region while
 # the actual player stays on their berth. Then move the stream asynchronously
 # north one ring. Pass checks are about data/streaming, not a boat voyage.
 var level=g.level
 level.set_process(false)
 var offshore:Vector2=Coast.BERTH_WORLD-Vector2(0,Coast.OFFSHORE_RANGE)
 var at:=Vector2i((offshore/800.).floor())
 check(m.north_row()==-28 and m.world_cells().has_point(at),"actual real V7 map contains the 20km sea envelope")
 check(m.chunk_at(Vector2i(at.x,m.north_row()-1)).is_empty(),"invalid ocean page outside declared atlas rejected")
 var started:=Time.get_ticks_usec()
 level.stream_at(offshore+Vector2(0,1600.),true)
 var initial_us:=Time.get_ticks_usec()-started
 level.stream_at(offshore,false)
 var deadline2:=Time.get_ticks_msec()+8000
 var max_ring:int=level.loaded.size();var max_slice:=0
 while (not level.pending.is_empty() or not level.staging.is_empty()) and Time.get_ticks_msec()<deadline2:
  var begin:=Time.get_ticks_usec()
  level.pump_stream()
  max_slice=maxi(max_slice,Time.get_ticks_usec()-begin)
  max_ring=maxi(max_ring,level.loaded.size()+level.staging.size())
  await process_frame
 check(level.loaded.has(at) and level.pending.is_empty() and max_ring<=9,"on-demand 20km sea ring uses at most nine pages")
 var all_dry_resources:=true;var solid_cells:=0;var colliders:=0
 for node in level.loaded.values():
  all_dry_resources=all_dry_resources and node.data.get("water_only",false) and node.buildings.is_empty() and node.props.is_empty() and node.decorations.is_empty() and node.npcs.is_empty()
  for yy in 20:
   for xx in 20:
    if node.nav.is_point_solid(Vector2i(xx,yy)):solid_cells+=1
  for child in node.get_children():
   if child is StaticBody2D:colliders+=child.get_child_count()
 check(all_dry_resources and solid_cells==400*level.loaded.size() and colliders==level.loaded.size(),"every async page is a single blocking water collider, all nav solid, no land resources")
 print("NORTH SEA STREAM loaded=",level.loaded.size()," max_loaded_staged=",max_ring," colliders=",colliders," solid_cells=",solid_cells," forced_ring_us=",initial_us," max_async_slice_us=",max_slice)
 check(level.blocked(offshore,18.),"top-down pedestrians still cannot walk offshore")
 level.stream_at(g.player.position,true)
 level.set_process(true)
 await frames(3)
 await FieldTap.tap(g.view.hud.map_button)
 await frames(3)
 var found:Array=g.view.panel.get_children().filter(func(n):return n.get_script()==Atlas)
 check(found.size()==1,"real HUD opens live map")
 if found.size()!=1:quit(1);return
 var atlas=found[0]
 check(atlas.offset.y>0. and atlas.MAP_SCALE*m.world_size()+atlas.offset.y<451.,"overview fits both ocean and south edge")
 check(absf(atlas.offset.y+Coast.NORTH*atlas.MAP_SCALE)<.01,"full new offshore atlas strip fits")
 await snap("north-coast-live-atlas")
 atlas.recenter()
 check(atlas.offset.y>0.,"atlas can center on coast at detail zoom")
 print("NORTH COAST LIVE ",checks-failures,"/",checks)
 quit(int(failures>0))
