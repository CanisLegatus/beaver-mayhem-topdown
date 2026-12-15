extends SceneTree
const World=preload("res://scripts/world/world_data.gd")
const Civic=preload("res://scripts/world/civic_buildings.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const Portals=preload("res://scripts/interiors/portals.gd")
const Layout=preload("res://scripts/interiors/layout.gd")
const Geometry=preload("res://scripts/world/building_geometry.gd")
const Network=preload("res://scripts/transit/network.gd")
var checks:=0
var failures:=0
var game
const INTERIORS:={
 "police":["police_desk","dispatch","armory","jail"],
 "hospital":["hospital_reception","ward","treatment","pharmacy"],
 "civil_admin":["civil_registry","council","records","office"],
}

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL civic buildings: ",label)

func _run()->void:
 var capture:=OS.get_cmdline_user_args().has("--capture")
 if not capture:
  var old:=World.new()
  old.generate(42,1)
  _check(old.civic_sites.is_empty(),"legacy world keeps its original layout and independent headquarters")
  for sample in [[42,6],[42,7],[1,8],[18,8],[42,8],[77,8],[149,8]]:
   _check_world(sample[0],sample[1])
 await _live(capture)
 print("Civic buildings integration: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)

func _check_world(seed_:int,generation:int)->void:
 var world:=World.new()
 world.generate(seed_,generation)
 var index:=Portals.new()
 index.setup(world)
 var transit:=Network.new();transit.setup(world)
 var sites:=0
 _check(world.civic_sites.size()==world.bases.size(),"a civic registry for every inhabited sector; no frontier registry")
 for zone:String in world.bases:
  var rows:Dictionary=world.civic_sites.get(zone,{})
  for kind:String in Civic.KINDS:
   var site:Dictionary=rows.get(kind,{})
   _check(not site.is_empty(),"world %d gen %d %s has %s"%[seed_,generation,zone,kind])
   if site.is_empty():continue
   sites+=1
   _check(site.province==zone and world.province(site.cell)==zone and site.kind==kind,"facility belongs to its real sector")
   var portal:=index.at(site.id)
   _check(not portal.is_empty() and portal.kind==kind and Vector2(portal.door).is_equal_approx(site.door),"metadata and actual entry agree")
   if not site.get("shared_hq",false):
    var geometry:=Geometry.new();geometry.setup(portal.building)
    _check((Vector2(site.rect.position)+geometry.door_position).is_equal_approx(site.door),"exact exterior wall geometry uses the civic door")
    _check(not geometry.blocked(site.approach,18.0),"the actual shell does not block its own entrance")
    _check(not world.flooded(site.rect) and not world.flooded(site.frontage),"parcel and walk/drive frontage stay dry")
    for road:Dictionary in world.country.nearby_segments(site.cell):
     _check(not District.collision_with_route(site.rect,road,float(road.width)*.5+11.99),"parcel clears full roadway")
     if kind=="police":_check(not District.collision_with_route(site.parking,road,float(road.width)*.5+5.99),"police parking stays out of through traffic")
    for stop:Dictionary in transit.stops:
     _check(not Rect2(site.rect).has_point(stop.position),"civic parcel does not consume an actual transit entrance")
   if kind=="police":_check(site.parking.has_area() and site.vehicle_access.size()==2 and site.road_width>=66.0,"police dispatch has a vehicle apron connected to a driveable street")
   var plan:=Layout.generate(seed_,site.id,kind)
   var use_rooms:Array=plan.rooms.map(func(room):return room.kind)
   for expected:String in INTERIORS[kind]:_check(expected in use_rooms,"correct functional interior %s/%s"%[kind,expected])
   var solid:Dictionary={}
   for item:Dictionary in plan.props:
    if item.get("solid",true):
     for cell:Vector2i in item.cells:solid[cell]=true
   var accessible:=Layout.reachable(plan.floors,Vector2i(plan.width,plan.height),plan.entry,solid)
   for room:Dictionary in plan.rooms:
    _check(accessible.keys().any(func(cell):return room.rect.has_point(cell)),"every functional room reachable around furniture")
 print("World %d gen%d: %d civic facilities in %d sectors"%[seed_,generation,sites,world.bases.size()])

func _live(capture:bool)->void:
 var script:=load("res://scripts/game.gd") as GDScript
 if script==null or not script.can_instantiate():_check(false,"load the real game");return
 root.size=Vector2i(960,540)
 game=script.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var current:Dictionary=game.level.model.civic_sites.get("zone-2-2",{})
 if current.is_empty():current=game.level.model.civic_sites.values().front()
 for kind:String in Civic.KINDS:
  var site:Dictionary=current.get(kind,{})
  _check(not site.is_empty(),"real world has a "+kind)
  if site.is_empty():continue
  var pos:Vector2=site.approach
  game.strategy.state.security.record(str(site.province)).permit_until=game.strategy.state.time+180.0
  game.player.position=pos;game.player.velocity=Vector2.ZERO
  game.level.stream_at(pos,true)
  game.external_action_age=0.0
  game.camera.reset_smoothing();game.camera.force_update_scroll()
  await physics_frame;await physics_frame
  await process_frame;await process_frame
  var visible:Dictionary=game.nearby_building()
  _check(visible.get("id","")==site.id,"standard outdoor interaction resolves "+kind)
  if visible.get("id","")!=site.id:continue
  if capture and DisplayServer.get_name()!="headless":
   var old_alpha:float=game.view.hud.modulate.a
   game.view.hud.modulate.a=0.0
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("/tmp/beaver_civic_"+kind+"_street.png")
   game.view.hud.modulate.a=old_alpha
  var key:=InputEventKey.new();key.keycode=KEY_G;key.physical_keycode=KEY_G;key.pressed=true
  game._input(key)
  await process_frame
  _check(game.mode=="building" and game.active_portal.id==site.id and game.separated!=null,"real G door opens separated civic room")
  if game.mode!="building" or game.separated==null:continue
  var room:Control=game.separated
  _check(not room.at_service() and room.field_action_text()=="Выйти на улицу" and not room.service_button.visible,"service is not available at the outside threshold")
  var target:=Vector2i(-1,-1)
  for zone:Dictionary in room.plan.rooms:
   if zone.kind!=room.plan.service_room:continue
   for y in range(zone.rect.position.y,zone.rect.end.y):
    for x in range(zone.rect.position.x,zone.rect.end.x):
     if room._free(Vector2i(x,y)):target=Vector2i(x,y);break
    if target.x>=0:break
  _check(target.x>=0,"service floor reachable")
  if target.x>=0:
   var tap:=InputEventMouseButton.new()
   tap.position=room.frame_origin+room._centre(target)*room.frame_scale
   tap.button_index=MOUSE_BUTTON_LEFT;tap.pressed=true
   room._gui_input(tap)
   for i in 420:
    room._physics_process(1./60.)
    if room.at_service() and room.field_action_text()==room.CUES[kind]:break
   await process_frame
   _check(room.at_service() and game.view.hud.interact.visible and room.CUES[kind] in game.view.hud.interact.text and not room.service_button.visible,"walk to correct actual service desk/office via floor path")
   if capture and DisplayServer.get_name()!="headless":
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("/tmp/beaver_civic_"+kind+"_inside.png")
  game._close_separate()
  await process_frame
  _check(game.mode=="playing" and pos.distance_to(game.player.position)<56.,"same civic exit lands on the reserved pedestrian approach")
 game.queue_free();await process_frame
