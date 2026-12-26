extends SceneTree
const Scene=preload("res://scenes/main.tscn")
const Data=preload("res://scripts/world/inner_district_pack.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
func _initialize():run.call_deferred()
func shot(g,at:Vector2,zoom:float,path:String)->void:
 var center:=at
 if zoom<.9:
  var c:=Data.cell(at)
  var half:Vector2=g.get_viewport_rect().size/(zoom*2.)
  center=at.clamp(Vector2(c-Vector2i.ONE)*800.+half+Vector2.ONE*10.,Vector2(c+Vector2i.ONE*2)*800.-half-Vector2.ONE*10.)
 g.player.position=center;g.player.velocity=Vector2.ZERO
 g.camera.position_smoothing_enabled=false
 g.camera.zoom=Vector2.ONE*zoom;g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.level.stream_at(center,true)
 for i in 12:await process_frame
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img.save_png(path)!=OK:push_error("Cannot save "+path)

func run()->void:
 root.size=Vector2i(1280,720)
 root.content_scale_size=Vector2i(960,540)
 var out=OS.get_environment("DISTRICT_V4_OUTPUT")
 var trial="--inner-districts-v5" in OS.get_cmdline_user_args()
 var g=Scene.instantiate();root.add_child(g)
 var deadline=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if g.level==null or g.mode=="loading" or g.level.model.world_pack.layout_id!=(Data.V5_ID if trial else Data.ID):quit(1);return
 g.resume()
 g.set_immortal(true);g.sound.muted=true
 g.strategy.state.time=95.
 var d=Data.read_pack(Data.V5_PATH)
 var selected={}
 var rows=d.neighborhoods.filter(func(n):return n.has("through") and n.lots>0)
 rows.sort_custom(func(a,b):return a.lots>b.lots)
 for p in rows:
  if p.zone==Vector2i(0,3) and not selected.has("0-3"):selected["0-3"]=p
  if p.zone==Vector2i(3,6) and not selected.has("3-6"):selected["3-6"]=p
  if not p.zone in [Vector2i(0,3),Vector2i(3,6)] and not selected.has("interior") and p.get("connections",0)==2:selected["interior"]=p
 if not selected.has("interior"):
  for p in rows:
   if not p.zone in [Vector2i(0,3),Vector2i(3,6)]:
    selected["interior"]=p;break
 var added=d.lots.values().filter(func(lot):return lot.get("infill",false))
 var best_n=0
 var best={}
 for lot in added:
  var zone:Vector2i=g.level.model.topology.zone(Data.cell(lot.pos))
  if zone not in [Vector2i(3,6),Vector2i(6,6),Vector2i(6,5),Vector2i(1,4)]:continue
  var rect=Rect2(lot.pos-Vector2(470.,405.),Vector2(940.,810.))
  var nearby=added.filter(func(other):return rect.has_point(other.pos))
  if nearby.size()>best_n:
   best_n=nearby.size()
   best={"zone":zone,"lots":best_n,"center":rect.get_center(),"bounds":rect}
 if not best.is_empty():selected["dense-row"]=best
 var okay:=selected.size()>=4
 for style in selected:
  var p:Dictionary=selected[style]
  print("NATIVE_SITE ",style," ",p.zone," lots=",p.lots," center=",p.center," bounds=",p.bounds)
  await shot(g,p.center,.62,out.path_join(("%s-%s-overview.png"%["v5" if trial else "v4",style])))
  var lots=d.lots.values().filter(func(lot):return p.bounds.has_point(lot.pos))
  lots.sort_custom(func(a,b):return a.pos.distance_squared_to(p.center)<b.pos.distance_squared_to(p.center))
  if lots.is_empty():okay=false;continue
  var lot=lots[0]
  var door:Vector2=lot.path[0];var join:Vector2=lot.path[1]
  var target:=door.lerp(join,.82)
  await shot(g,target,1.05,out.path_join(("%s-%s-street.png"%["v5" if trial else "v4",style])))
  if trial:
   var graph:AStar2D=g.level.model.country.graph
   var route=PackedVector2Array()
   if p.has("endpoints"):route=graph.get_point_path(graph.get_closest_point(p.anchor),graph.get_closest_point(p.endpoints[-1]))
   var clear:=route.size()>=2 or not p.has("endpoints")
   for i in range(1,route.size()):
    var a:Vector2=route[i-1];var b:Vector2=route[i]
    var middle:=a.lerp(b,.5)
    g.level.stream_at(middle,true)
    for k in range(7):
     if g.level.blocked(a.lerp(b,float(k)/6.),21.):clear=false
   okay=okay and clear
   print("NATIVE_ROAD ",style," physical_sections=",route.size()-1," clear=",clear)
   g.level.stream_at(target,true)
   var inside:Dictionary=g.building_portals.resolve(g.level,lot.id,door+lot.normal*31.)
   var route_clear:bool=not g.level.blocked(join,12.) and not inside.is_empty()
   print("NATIVE_ACCESS ",style," lot=",lot.id," portal=",not inside.is_empty()," walkway=",not g.level.blocked(join,12.)," active_chunks=",g.level.loaded.size())
   okay=okay and route_clear
  var draw_count:=int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
  print("NATIVE_DRAW ",style," calls=",draw_count," cache=",g.level.model.world_pack.cache.size())
 if trial:
  var save=Save.new()
  var slot=save.fixed_path_for(g.level.model)
  var save_error=save.save_game(g)
  var load_error=save.load_game(g,slot) if save_error==OK else ERR_UNAVAILABLE
  print("NATIVE_SAVE slot=",slot," save=",save_error," load=",load_error)
  okay=okay and slot==Save.WORLD_30X_INNER_THROUGH_STREETS_PATH and save_error==OK and load_error==OK
 g.queue_free()
 await process_frame
 quit(0 if okay else 1)
