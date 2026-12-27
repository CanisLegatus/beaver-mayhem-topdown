extends SceneTree
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
const V=preload("res://scripts/jobs/maritime/voyage.gd")
const Bed=preload("res://scripts/jobs/maritime/bathymetry.gd")
var checks:=0
var failed:=0
var ticks:=0
var traveled:=0.
var max_tiles:=0
var max_builds:=0
var peak_verts:=0
var last_tile:=Vector2i(-999999,-999999)
var largest_step:=0.
var capture_folder:=""
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:printerr("FAIL ",msg);failed+=1
func _stage(l,target:Vector2,near:float,limit:int,cruise:=.50)->bool:
 var v=l.voyage
 # Pilot only in TEST: same rudder/throttle as real gameplay. Loop advances
 # regular physical dt without elapsed-time shortcuts or position writes.
 for i in limit:
  var prev:Vector2=v.p
  var delta:Vector2=target-v.p
  # Manually pilot a chart course in the QA fixture, estimating drift
  # correction from the simulated current. No runtime autopilot exists.
  var track:=delta.normalized()
  if absf(delta.y)>30. and absf(delta.x)<100.:
   track=Vector2(clampf(delta.x/30.,-.8,.8),signf(delta.y)).normalized()
  var aim:Vector2=track*maxf(1.7,absf(v.speed))-v.current_at(v.p)
  var bearing:=atan2(aim.x,aim.y)
  var error:=wrapf(bearing-v.heading,-PI,PI)
  if delta.length()<near:
   v.throttle=0.;v.rudder=0.
   if absf(v.speed)<1.17:return true
  else:
   v.throttle=cruise if absf(error)<.7 else minf(.58,cruise)
   v.rudder=clampf(error*1.6,-1.,1.)
  v.advance(.10);ticks+=1
  var moved:float=v.p.distance_to(prev)
  traveled+=moved;largest_step=maxf(largest_step,moved)
  if v.fuel<=0. or v.hull<=0.:return false
  var tile:=Vector2i((v.p/96.).floor())
  if i%50==0 or tile!=last_tile:
   last_tile=tile
   l.bed.update_origin(v.p-v.berth)
   max_tiles=maxi(max_tiles,l.bed.tiles.size())
   max_builds=maxi(max_builds,l.bed.last_update_builds)
   var vertices:=0
   for mesh:MeshInstance3D in l.bed.tiles.values():vertices+=mesh.mesh.surface_get_array_len(0)
   peak_verts=maxi(peak_verts,vertices)
 return false
func _native_far_view(l,key:String)->void:
 if DisplayServer.get_name()=="headless" or capture_folder.is_empty():return
 l.helm=true;l.walker=Vector3(-.26,0.,-2.52);l.pitch=-.12;l.yaw=0.
 l.weather_mode=0;l._weather(.16);l._render();l._ui()
 if key=="overview":l._instrument("chart")
 elif key=="local":l._instrument("local")
 elif key=="sonar":l._instrument("sonar")
 else:l._instrument("hide")
 for i in 4:await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(capture_folder.path_join("far-"+key+".jpg"),.93)

func _test()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_folder=arg.trim_prefix("capture=")
 var l:=Lab.new();root.add_child(l)
 l.set_voyage({"port_id":"north-harbor-authority","campaign_berth":Vector2(103200.,-1360.),"campaign_terminal":Vector2(103200.,-914.),"fuel":60.,"fuel_capacity":60.})
 l.begin(null,null);l.set_physics_process(false)
 var v=l.voyage
 var shore:=Bed.coast_north(0.)
 check(is_equal_approx(shore,-120.) and Bed.depth_at(Vector2(0.,-180.))<0.,"shared coast origin and physical land")
 var coast_path:="res://scripts/world/north_coast.gd"
 if ResourceLoader.exists(coast_path):
  var source=load(coast_path)
  for east:float in [-20000.,-7100.,-1500.,0.,1300.,7095.,20000.]:
   check(is_equal_approx(Bed.coast_north(east),-1360.-float(source.coast_y(103200.+east))),"exact atlas interpolated shore "+str(east))
 else:print("Atlas source unavailable in isolated harness; shared formula reviewed independently")
 var d1:=Bed.depth_at(Vector2(0.,400.));var d2:=Bed.depth_at(Vector2(0.,7000.));var d3:=Bed.depth_at(Vector2(0.,14000.));var d4:=Bed.depth_at(Vector2(0.,20000.))
 print("DEPTH ",d1," ",d2," ",d3," ",d4)
 check(d1>15. and d2>d1 and d3>d2+400. and d4>d3+200.,"physical shelf/slope/basin at 20km")
 check(V.in_domain(Vector2(20000.,20000.)) and not V.in_domain(Vector2(0.,20000.1)),"20km north and ±20km EN domain")
 check(v.depart(),"boat physically leaves dock")
 var out:=_stage(l,Vector2(0.,19998.),7.0,72000)
 print("OUTBOUND ",v.p," fuel ",v.fuel," hull ",v.hull," clock ",v.elapsed," ticks ",ticks," world ",v.world_position())
 check(out and v.p.y>19988. and v.p.y<=20000.,"real 20km outbound no teleport")
 check(v.world_position().y< -21348. and v.world_position().x>103100. and v.world_position().x<103300.,"true EN to global atlas conversion")
 check(v.fuel>31. and v.hull>90.,"starter fuel reserve remains for safe return")
 check(l.bed.tiles.size()==9 and l.bed.max_live_tiles==9,"bounded 9 tile cache at actual far position")
 var east:=Vector2(v.p.x,v.p.y)
 var tile:=Vector2i((east/96.).floor())
 var mesh:MeshInstance3D=l.bed.tiles[tile]
 var vertices:Array=mesh.mesh.surface_get_arrays(0)
 var at:Vector3=vertices[Mesh.ARRAY_VERTEX][0]
 var sample:=Vector2(tile)*96.+Vector2(at.x,-at.z)
 check(absf(at.x)<=96. and absf(at.z)<=96. and is_equal_approx(at.y,-Bed.depth_at(sample)),"deep tile vertices relative to tile, correct measured full depth")
 check(mesh.position.length()<140.,"floating origin keeps far chunk physically local")
 var trace:=Bed.sonar_transect(east,v.bow())
 check(absf(trace[16]-Bed.depth_at(east))<.001,"far sonar still same scientific field")
 l.chart._rebuild("chart",east)
 check(l.chart.field_bounds.has_point(east) and l.chart.bathy_texture.get_size()==Vector2(101.,53.),"bounded whole-sea chart covers far ship")
 l.chart._rebuild("local",east)
 check(l.chart.field_bounds.has_point(east) and l.chart.bathy_texture.get_size()==Vector2(85.,43.),"local chart detail follows real EN at far point")
 var chart_builds:int=l.chart.builds
 l.chart._rebuild("local",east)
 check(chart_builds==l.chart.builds,"no local map regeneration every frame")
 for mode:String in ["bridge","overview","local","sonar"]:await _native_far_view(l,mode)
 # At chart edge, back away under the actual reverse gear before turning.
 v.throttle=-.50;v.rudder=0.
 for reverse_step in 320:
  var previous:Vector2=v.p
  v.advance(.10);ticks+=1;traveled+=v.p.distance_to(previous)
  if v.p.y<19971.:break
 v.throttle=0.
 var turn:=_stage(l,Vector2(0,78),9.0,72000)
 print("RETURN_APPROACH ",v.p," fuel ",v.fuel," hull ",v.hull," clock ",v.elapsed)
 check(turn,"manual-rudder test route traverses back, without shortcut")
 var dock:=_stage(l,Vector2(0,0),8.0,6000,.22)
 print("RETURN ",v.p," fuel ",v.fuel," hull ",v.hull," clock ",v.elapsed," max step ",largest_step," distance ",traveled)
 check(dock and v.can_moor() and v.fuel>=8. and v.hull>=99.9,"safe actual near-berth stop with fuel reserve")
 check(largest_step<1.1 and traveled>=39900. and ticks>83000,"normal 0.1s physical steps; no route warp")
 check(max_tiles<=9 and peak_verts<=2601 and max_builds<=9,"bounded mesh vertices/tiles/builds across entire route")
 var receipt:Dictionary=v.moor()
 check(not receipt.is_empty() and v.docked,"normal mooring closes voyage after real return")
 print("OFFSHORE_CAPACITY tiles=",max_tiles," max vertices=",peak_verts," tile builds=",l.bed.built_count," maximum tile rebuild per sample=",max_builds," max build_us=",l.bed.max_build_usec," mean build_us=",float(l.bed.total_build_usec)/maxi(1,l.bed.build_waves))
 print("STREAMING_WARM initial_us=",l.bed.initial_usec," max_us=",l.bed.warm_max_usec," mean_us=",float(l.bed.warm_total_usec)/maxi(1,l.bed.warm_waves)," updates=",l.bed.warm_waves)
 l.audio.stop_all();l.queue_free();await process_frame
 print("MARITIME_OFFSHORE ",checks-failed,"/",checks)
 quit(int(failed>0))
