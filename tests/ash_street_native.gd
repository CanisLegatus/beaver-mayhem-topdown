extends SceneTree
const Game=preload("res://scripts/game.gd")
const Site=preload("res://tests/ash_street_data.gd")
const Baked=preload("res://tests/ash_street_pack.gd")
const Loader=preload("res://scripts/world/experiment_loader.gd")
const Car=preload("res://scripts/transit/personal_car.gd")
const STAND=Vector2(33296,126734)
var issue:=0
var trial:=false
class AuditGame extends Game:
 var use_pilot:=false
 var pilot_ok:=true
 func _boot_fixed_world()->void:
  var r=Loader.new().prepare_fixed(true,"",use_pilot)
  if not r.has("model"):
   printerr(r);pilot_ok=false;return
  if use_pilot and not r.model.chunks[Site.Page].has("street_access_pilot"):
   pilot_ok=false;return
  start_level(60,12,false,{},r)
  resume()

func _initialize()->void:_test.call_deferred()

func _count_pilot_fronts(m)->Array:
 var result:=[]
 for door:Array in Site.DOORS:
  var p:Vector2=door[1]
  var d:=INF
  for e:Dictionary in m.country.segments.values():
   var nearest:=Geometry2D.get_closest_point_to_segment(p,e.a,e.b).distance_to(p)-float(e.width)*.5
   d=minf(d,nearest)
  result.append(d)
 return result

func _walk_clear(level,a:Vector2,b:Vector2,r:float)->bool:
 var n:=maxi(1,ceili(a.distance_to(b)/9.))
 for i in range(-1,n+1):
  if level.blocked(a.lerp(b,clampf(float(i)/n,0.,1.)),r):return false
 return true

func _test()->void:
 root.size=Vector2i(1280,576)
 trial="variant" in OS.get_cmdline_user_args()
 var g:=AuditGame.new();g.use_pilot=trial
 if "bench-low" in OS.get_cmdline_user_args():g.low_quality=true
 root.add_child(g)
 if not g.pilot_ok or g.level==null:
  quit(2);return
 var m=g.level.model
 if not trial:
  var count:int=m.country.segments.size()
  var stamp:int=m.world_pack.root_stamp
  var layout:String=m.world_pack.layout_id
  m.world_pack.root_stamp=stamp+1
  if Baked.install(m):issue+=1
  m.world_pack.root_stamp=stamp
  m.world_pack.layout_id="wrong-layout"
  if Baked.install(m):issue+=1
  m.world_pack.layout_id=layout
  var bad:="user://ash-negative-test.bmr"
  var file:=FileAccess.open(bad,FileAccess.WRITE)
  file.store_buffer(FileAccess.get_file_as_bytes(Baked.FILE_NAME).slice(0,20))
  file.close()
  if Baked.install(m,bad):issue+=1
  DirAccess.remove_absolute(bad)
  if m.country.segments.size()!=count or m.chunks[Site.Page].has("street_access_pilot"):issue+=1
 seed(60)
 g.player.position=STAND
 g.player.velocity=Vector2.ZERO
 # Keep the actual game camera, collision, lighting, background and renderer.
 g.camera.position_smoothing_enabled=false
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.level.stream_at(STAND,true)
 for i in 12:await process_frame
 var distances:=_count_pilot_fronts(m)
 var actual_walk:=0
 var max_lane_rays:=0
 var slots_clear:=0
 var route_end:=0
 var checked_chunks:={}
 if trial:
  for j in Site.DOORS.size():
   var row:Array=Site.DOORS[j]
   var p:Vector2=row[1]
   var verge:=Vector2(p.x,126766.)
   g.player.position=p
   g.level.stream_at(p,true)
   await process_frame
   var resolved:Dictionary=g.building_portals.resolve(g.level,row[0],p)
   var connects:=_walk_clear(g.level,p,verge,19.) and not resolved.is_empty()
   actual_walk+=int(connects)
  for e:Dictionary in Site.prototypes():
   var mid:=Vector2(e.a).lerp(e.b,.5)
   g.player.position=mid
   g.level.stream_at(mid,true)
   await process_frame
   checked_chunks[Vector2i((mid/800.).floor())]=true
   max_lane_rays+=int(_walk_clear(g.level,e.a,e.b,Car.BODY_WIDTH*.5-1.))
  var at:=Site.PARK.get_center()
  g.player.position=at
  g.level.stream_at(at,true)
  await process_frame
  var hull:=Rect2(at-Vector2(Car.BODY_LENGTH,Car.BODY_WIDTH)*.5,Vector2(Car.BODY_LENGTH,Car.BODY_WIDTH))
  if Site.PARK.encloses(hull) and _walk_clear(g.level,at-Vector2(Car.BODY_LENGTH*.28,0),at+Vector2(Car.BODY_LENGTH*.28,0),Car.BODY_WIDTH*.5):slots_clear+=1
  var end:int=m.country.preview_point_ids.get(m.country._preview_key(Vector2(32855,126808)),-1)
  route_end=m.country.graph.get_point_path(Site.Trunk,end).size()
  if actual_walk!=Site.DOORS.size() or max_lane_rays!=Site.prototypes().size() or slots_clear!=1 or checked_chunks.size()!=6 or route_end<8:issue+=1
  g.player.position=STAND
  g.level.stream_at(STAND,true)
  g.camera.reset_smoothing();g.camera.force_update_scroll()
  for i in 6:await process_frame
 var draw_mesh:=0
 var total_indices:=0
 var road_props:=0
 for cell:Vector2i in g.level.loaded:
  var chunk=g.level.loaded[cell]
  draw_mesh+=chunk.road_meshes.size()
  for mesh:ArrayMesh in chunk.road_meshes:
   var a:=mesh.surface_get_arrays(0)
   total_indices+=a[Mesh.ARRAY_INDEX].size()
  if cell in Site.PAGES:road_props+=chunk.props.size()
 if "bench-low" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
  # Camera-replay even in baseline with no road; identical pose/order, no AI
  # stopwatch or physics path dependence. No frame cap in the launcher.
  var frame_time:=PackedFloat64Array()
  var draws:=PackedInt32Array()
  var pages:=PackedInt32Array()
  var row_y:=126808.
  for i in 420:
   var u:=float(i%210)/209.
   if i>=210:u=1.-u
   var eye:=Vector2(lerpf(32855.,37450.,u),row_y)
   var before:=Time.get_ticks_usec()
   g.player.position=eye
   g.camera.reset_smoothing();g.camera.force_update_scroll()
   g.level.stream_at(eye,false)
   await process_frame
   await RenderingServer.frame_post_draw
   if i<60:continue
   frame_time.append(float(Time.get_ticks_usec()-before)/1000.)
   draws.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
   pages.append(g.level.loaded.size())
  frame_time.sort();draws.sort();pages.sort()
  print("ASH_MATCHED_REPLAY pilot=",trial," samples=",frame_time.size()," p95/p99/worst_ms=",
   frame_time[ceili(.95*frame_time.size())-1],"/",frame_time[ceili(.99*frame_time.size())-1],"/",frame_time[-1],
   " draw_p95=",draws[ceili(.95*draws.size())-1]," pages_range=",pages[0],"..",pages[-1])
 var proc:=PackedFloat64Array()
 var capture_dir:=OS.get_environment("BEAVER_STREET_PROOF")
 if not capture_dir.is_empty() and DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  var name:="B-Ash-Creek-pilot" if trial else "A-Ash-Creek-exact-V4"
  var e:=root.get_texture().get_image().save_png(capture_dir.path_join(name+".png"))
  if e!=OK:issue+=1
 var render_cmd:=PackedInt32Array()
 for i in (15 if DisplayServer.get_name()=="headless" else 72):
  await process_frame
  if i<12:continue
  proc.append(1000.*Performance.get_monitor(Performance.TIME_PROCESS))
  render_cmd.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
 proc.sort();render_cmd.sort()
 print("NATIVE application=",g.mode," pilot=",trial," camera=",g.camera.get_screen_center_position()," zoom=",g.camera.zoom,
   " people=",m.investigation.people.size()," edges=",m.country.segments.size()," chunks=",g.level.loaded.size(),
   " porch edge gaps=",distances," clean connected porches=",actual_walk," clean vehicle segments=",max_lane_rays,
   " clean offstreet places=",slots_clear," road tested chunks=",checked_chunks.size()," route end nodes=",route_end," patch props=",road_props," road+terrain mesh surfaces=",draw_mesh,
   " terrain/road triangles=",total_indices/3," commands p50=",render_cmd[render_cmd.size()/2],
   " process p50/p95_ms=",proc[proc.size()/2],"/",proc[int(proc.size()*.95)]," topo stamp=",m.world_pack.root_stamp," errors=",issue)
 m.investigation.model=null
 quit(int(issue>0))
