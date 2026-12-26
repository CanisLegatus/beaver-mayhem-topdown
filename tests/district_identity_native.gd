extends SceneTree
const Scene=preload("res://scenes/main.tscn")
const V=preload("res://scripts/world/district_identity.gd")
const I=preload("res://scripts/world/inner_district_pack.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const Civil=preload("res://scripts/strategy/civilian_life.gd")
const ZONES=["zone-0-4","zone-1-4","zone-0-1","zone-5-5","zone-0-3","zone-4-6"]

func _initialize():run.call_deferred()
func shot(g,at:Vector2,zoom:float,path:String)->void:
 var center:=at
 if zoom<.9:
  var c:=I.cell(at)
  var half:Vector2=g.get_viewport_rect().size/(zoom*2.)
  center=at.clamp(Vector2(c-Vector2i.ONE)*800.+half+Vector2.ONE*10.,Vector2(c+Vector2i.ONE*2)*800.-half-Vector2.ONE*10.)
 g.player.position=center;g.player.velocity=Vector2.ZERO
 g.camera.position_smoothing_enabled=false;g.camera.zoom=Vector2.ONE*zoom;g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.level.stream_at(center,true)
 for i in 12:await process_frame
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img.save_jpg(path,.90)!=OK:push_error("Cannot save "+path)

func run()->void:
 root.size=Vector2i(1280,720)
 root.content_scale_size=Vector2i(960,540)
 var out:=OS.get_environment("DISTRICT_V7_OUTPUT")
 var trial=preload("res://scripts/game.gd").metropolis_expected_layout()==V.ID
 var g=Scene.instantiate();root.add_child(g)
 var deadline=Time.get_ticks_msec()+120000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if g.level==null or g.mode=="loading" or g.level.model.world_pack.layout_id!=(V.ID if trial else I.V6_ID):quit(2);return
 g.resume();g.set_immortal(true);g.sound.muted=true
 var m=g.level.model
 var d=V.read()
 var n=I.read_pack(I.V6_PATH)
 var okay=true
 var actual:=0
 for zone:String in ZONES:
  g.strategy.state.time=95.
  var hits=d.sites.filter(func(s):return s.zone==zone)
  if hits.is_empty():quit(3);return
  hits.sort_custom(func(a,b):return a.lots.size()>b.lots.size())
  var site:Dictionary=hits[0]
  var center:Vector2=site.pad.get_center()
  var street:Vector2=center
  if site.road.size()>1:
   center=(center+Vector2(site.road[-1]))*.5
   street=center
  else:
   var near=n.neighborhoods.filter(func(s):return m.province(I.cell(s.center))==zone)
   if not near.is_empty():
    var score:=INF
    var best:Dictionary={}
    var pick:Dictionary={}
    for s:Dictionary in hits:
     for row:Dictionary in near:
      var cost:float=row.center.distance_squared_to(s.pad.get_center())
      if cost<score:score=cost;best=row;pick=s
    if score<980.*980.:center=Vector2(pick.pad.get_center()).lerp(best.center,.44);street=pick.pad.get_center()
    else:center=best.center;street=center+Vector2(45.,95.)
  if not site.lots.is_empty():street=(Vector2(site.lots[0].door)+site.pad.get_center())*.5
  var label:="%s-%s"%["v7" if trial else "v6",zone]
  await shot(g,center,.58,out.path_join(label+"-overhead.jpg"))
  await shot(g,street,1.04,out.path_join(label+"-street.jpg"))
  var calls:=int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
  if trial:
   if site.road.size()>1:
    var p:Vector2=site.road[site.road.size()-2];var q:Vector2=site.road[-1]
    var dir:=p.direction_to(q)
    g.player.position=p+dir*27.;g.player.velocity=Vector2.ZERO
    g.level.stream_at(g.player.position,true)
    var start:Vector2=g.player.position
    g.controls.left_id=77;g.controls.movement=dir
    for frame in 27:await physics_frame
    g.controls.left_id=-1;g.controls.movement=Vector2.ZERO
    var marched:=float(Vector2(g.player.position-start).dot(dir))
    if marched<45. or g.level.blocked(g.player.position,17.):okay=false
    print("V7_WALK %s marched=%.1f"%[zone,marched])
    actual+=1
    for i in range(1,site.road.size()):
     var a:Vector2=site.road[i-1];var b:Vector2=site.road[i]
     g.level.stream_at(a.lerp(b,.5),true)
     for k in range(9):okay=okay and not g.level.blocked(a.lerp(b,float(k)/8.),17.)
   for lot:Dictionary in site.lots:
    var b:Dictionary=m.civilians.buildings[lot.id]
    var near:Vector2=m.civilians.door(b)
    g.level.stream_at(near,true)
    var portal:Dictionary=g.building_portals.resolve(g.level,lot.id,near)
    var clear=not g.level.blocked(near,13.)
    print("V7_FACTORY_DOOR ",lot.id," portal=",not portal.is_empty()," physical_clear=",clear)
    okay=okay and clear and not portal.is_empty()
   if site.kind in V.FIELD:
    var homes=d.rehomes.values().filter(func(id):return m.province(I.cell(m.civilians.buildings[id].rect.position))==zone)
    homes.sort_custom(func(a,b):return m.civilians.door(m.civilians.buildings[a]).distance_squared_to(street)<m.civilians.door(m.civilians.buildings[b]).distance_squared_to(street))
    var id:String=homes[0]
    var house:Dictionary=m.civilians.buildings[id]
    var door:Vector2=m.civilians.door(house)
    var people=m.investigation.people.values().filter(func(p):return p.get("home_building","")==id)
    for p:Dictionary in people:
     var sched:Dictionary={}
     var state=g.strategy.state
     var phase:float=state.time
     state.time=Civil.DAY-Civil.OPEN-int(p.schedule_offset)+2.
     var goal:Vector2=m.civilians.goal(p,state,sched)
     state.time=phase
     var route:Dictionary=m.civilians.doorway_route(door+Vector2(2.,2.),goal)
     if route.entry.size()!=3 or goal!=m.civilians.home_point(p):
      printerr("NATIVE_HOME_ROUTE ",p.id," ",route," goal=",goal)
      okay=false
    g.level.stream_at(door,true)
    var portal:Dictionary=g.building_portals.resolve(g.level,id,door)
    okay=okay and not g.level.blocked(door,14.) and not portal.is_empty()
    print("V7_REAL_HOUSE ",zone," ",id," people=",people.size()," portal=",not portal.is_empty())
  print("V7_FRAME ",zone," calls=",calls," cached=",m.world_pack.cache.size()," active=",g.level.loaded.size()," capture=",center)
 if trial:
  var save=Save.new()
  var slot=save.fixed_path_for(g.level.model)
  var wrote=save.save_game(g)
  for p:Dictionary in m.investigation.people.values():
   if not d.rehomes.values().has(p.get("home_building","")):continue
   p["name"]="Deliberate in-memory test noise"
   break
  var reloaded=save.load_game(g,slot) if wrote==OK else ERR_UNAVAILABLE
  okay=okay and slot==Save.WORLD_30X_DISTRICT_IDENTITY_PATH and wrote==OK and reloaded==OK and g.level.model.world_pack.layout_id==V.ID and actual>=4
  print("V7_NATIVE_SAVE ",slot," wrote=",wrote," reloaded=",reloaded," walks=",actual," pass=",okay)
 g.queue_free()
 await process_frame
 quit(0 if okay else 1)
