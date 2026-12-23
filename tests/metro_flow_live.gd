extends "res://tests/district_pilot_walk.gd"
## Fixed atlas → street HUD → buy fare → platform. Observe actual passengers,
## not stand-ins. Movie mode captures only real frames from the live scene.
var film:=false
var frame_idx:=0
var movie_dir:=""
var traced_ids:Dictionary={}
var snapshots:Dictionary={}
var snaps:=0
var invs:Array[Transform3D]=[]
var portal_only:=false
var requested_style:=""
func _collect_part(n:Node)->void:
 # Capture instantiated render meshes BEFORE the normal static batcher frees
 # source instances. Dummy RenderingServer cannot read back MultiMesh matrices.
 if n is MeshInstance3D and n.mesh is BoxMesh and n.get_parent()!=null and n.get_parent().name=="StationShellClearance" and n.position.z< -7.3:
  var tf:Transform3D=n.transform;tf.basis=tf.basis.scaled_local(n.mesh.size)
  invs.append(tf.affine_inverse())
# Native proof uses the actual modeled geometry installed in the live station,
# never the suppressed legacy shell, collision proxy or a model-name shortcut.
func _native_triangles(node:Node,root:Node3D,groups:Array)->void:
 if node is MeshInstance3D and node.mesh is ArrayMesh and node.layers!=0:
  var mesh:=node.mesh as ArrayMesh
  var xf:Transform3D=root.global_transform.affine_inverse()*node.global_transform
  for surface in mesh.get_surface_count():
   if mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES:continue
   var mat:Material=node.get_active_material(surface)
   # Transparent glass, alpha foliage and shaders are not credible opaque screens.
   if not mat is BaseMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
   var arrays:Array=mesh.surface_get_arrays(surface)
   var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   var indexes:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   var world:=PackedVector3Array();world.resize(vertices.size())
   for i in vertices.size():world[i]=xf*vertices[i]
   var faces:=PackedVector3Array()
   var bounds:=AABB()
   var count:=indexes.size() if not indexes.is_empty() else vertices.size()
   for i in range(0,count-2,3):
    var a:Vector3=world[indexes[i] if not indexes.is_empty() else i]
    var b:Vector3=world[indexes[i+1] if not indexes.is_empty() else i+1]
    var c:Vector3=world[indexes[i+2] if not indexes.is_empty() else i+2]
    if (b-a).cross(c-a).length_squared()<.000000000001:continue
    var box:=AABB(a,Vector3.ZERO).expand(b).expand(c)
    # The complete observer-to-pocket/positive-control segment is in this box.
    # Keep any triangle that can intersect a ray: it need not be fully inside.
    if box.end.z< -10.0 or box.position.z> .81 or box.end.y< .19 or box.position.y>1.75:continue
    if faces.is_empty():bounds=box
    else:bounds=bounds.merge(box)
    faces.append_array(PackedVector3Array([a,b,c]))
   if not faces.is_empty():groups.append({"bounds":bounds.grow(.0001),"faces":faces})
 for child:Node in node.get_children():_native_triangles(child,root,groups)

func _triangle_hit(groups:Array,eye:Vector3,target:Vector3)->bool:
 for group:Dictionary in groups:
  var bounds:AABB=group.bounds
  if bounds.intersects_segment(eye,target)==null:continue
  var faces:PackedVector3Array=group.faces
  for i in range(0,faces.size(),3):
   if Geometry3D.segment_intersects_triangle(eye,target,faces[i],faces[i+1],faces[i+2])!=null:return true
 return false

func _native_portal_shadow()->void:
 var hall=station.gallery.authored
 # Prove both visible LOD combinations independently, without turning on the
 # hidden stock shell or relying on opaque chunks culled by the current camera.
 for lod:String in ["near","far"]:
  var groups:Array=[];var missing:Array=[];var triangles:=0
  var sections:Array[String]=["entry","city"]
  if hall.parts.has("city_jamb"):sections.append("city_jamb")
  for id:String in sections:
   if not hall.parts.has(id) or hall.parts[id].get(lod)==null:
    missing.append(id);continue
   _native_triangles(hall.parts[id][lod],hall,groups)
  for group:Dictionary in groups:triangles+=group.faces.size()/3
  if not missing.is_empty() or triangles==0:
   _check(false,"native city-portal "+lod+" has missing modeled geometry "+str(missing));continue
  var misses:=0;var controls:=0;var rays:=0
  var worst:Array=[]
  for ix in 25:
   var x:float=-4.76+.397*ix
   for z:float in [-7.08,-6.5,-5.7,-4.0,-2.5,-.9,.8]:
    if not station._can_move(Vector2(x,z)):continue
    var eye:=Vector3(x,1.56,z)
    var portal:Vector2=station.gallery.riders.flow.CITY
    # Shared atlas plus detailed layer's jittered physical city spawn positions.
    for pocket:Vector2 in [portal,portal+Vector2(.32,.12)]:
     for dx:float in [-1.10,0.,1.10]:
      for y:float in [.20,.90,1.65]:
       var target:=Vector3(pocket.x+dx,y,pocket.y)
       if not _triangle_hit(groups,eye,target):
        misses+=1
        if worst.size()<8:worst.append([str(eye),str(target)])
       rays+=1
    if x<0 and z> -6. and not _triangle_hit(groups,eye,Vector3(2.45,.8,-4.88)):controls+=1
  print("NATIVE PORTAL ",hall.family," ",lod," triangles=",triangles," rays=",rays," missed=",misses," positive control visible=",controls," examples=",worst)
  _check(rays>2000 and misses==0 and controls>0,"native modeled city ingress occludes entire passenger silhouettes at "+lod+" LOD; old exposed position remains visible")

func _legacy_portal_shadow()->void:
 var unit:=AABB(-Vector3.ONE*.5,Vector3.ONE)
 var misses:=0;var controls:=0;var rays:=0
 for ix in 25:
  var x:float=-4.76+.397*ix
  for z:float in [-7.08,-6.5,-5.7,-4.0,-2.5,-.9,.8]:
   if not station._can_move(Vector2(x,z)):continue
   var eye:=Vector3(x,1.56,z)
   for dx:float in [-1.10,0.,1.10]:
    for y:float in [.20,.90,1.65]:
     var portal:Vector2=station.gallery.riders.flow.CITY
     var target:=Vector3(portal.x+dx,y,portal.y)
     var covered:=false
     for inv in invs:
      if unit.intersects_segment(inv*eye,inv*target)!=null:covered=true;break
     misses+=int(not covered);rays+=1
   # Old reported open-floor spawn is not shielded by the pocket walls.
   if x<0 and z> -6.:
    var covered:=false
    for inv in invs:
     if unit.intersects_segment(inv*eye,inv*Vector3(2.45,.8,-4.88))!=null:covered=true
    controls+=int(not covered)
 print("LEGACY BASELINE PORTAL shadow shapes=",invs.size()," rays=",rays," missed=",misses," negative control=",controls)
 _check(rays>1000 and misses==0 and controls>0,"camera-facing city ingress is physically occluded including whole sprite silhouette; baseline exposed")
func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("frames="):movie_dir=arg.trim_prefix("frames=")
  if arg.begins_with("style="):requested_style=arg.trim_prefix("style=")
  if arg=="portal-only":portal_only=true
 film=not movie_dir.is_empty() and DisplayServer.get_name()!="headless"
 if film:DirAccess.make_dir_recursive_absolute(movie_dir)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":_check(false,"missing fixed world");quit(1);return
 var hs:Array=g.transit_network.stops.filter(func(a):return a.mode=="metro")
 var pick:Dictionary={}
 var hub_index:=-1;var hubs:Array=[]
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("hub-index="):hub_index=int(arg.trim_prefix("hub-index="))
 for row in hs:
  var lines:Array=g.transit_network.lines.filter(func(l):return l.mode=="metro" and l.get("service_class","")!="express" and row.id in l.stop_ids)
  if lines.size()>1:
   hubs.append(row)
   if pick.is_empty() or row.get("faction","")=="beaver":pick=row
 if hub_index>=0:pick=hubs[hub_index] if hub_index<hubs.size() else {}
 if not requested_style.is_empty():
  pick={}
  for row in hs:
   var owner:=str(row.get("faction",""))
   if owner.is_empty() and row.has("cell"):owner=str(g.level.model.owner_at(row.cell))
   if (owner==requested_style or requested_style=="neutral" and owner not in ["beaver","redneck","spacex","outcast"]) and row.get("street_entrance",row.position)!=Vector2.ZERO:
    pick=row;break
  # The fixed initial atlas has no founding outcast city. Exercise the live
  # capture path in this test profile before entering the first held station.
  if pick.is_empty() and requested_style=="outcast":
   for row in hs:
    if str(row.get("faction",""))=="redneck":pick=row;break
   if not pick.is_empty():
    var id:=str(pick.get("province",pick.zone))
    if g.strategy.state.territories.has(id):g.strategy.state.change_owner(id,"outcast",true)
    else:_check(false,"outcast isolated capture fixture has no province "+id)
 if pick.is_empty():_check(false,"fixed interchange required");quit(1);return
 g.resume();g.money=400;g.sound.muted=true
 var street:Vector2=pick.get("street_entrance",pick.position)
 g.player.position=street;g.level.stream_at(street,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 node_removed.connect(_collect_part)
 await _frames();await _tap(g.view.hud.transit_button,"station via real street HUD");await _frames();station=g.separated
 if not station:_check(false,"entry");quit(1);return
 camera_id=station.camera.get_instance_id()
 station.set_process(false) # proof advances one and only one simulation frame per recorded image
 node_removed.disconnect(_collect_part)
 if station.gallery.authored_enabled:
  if not requested_style.is_empty():_check(station.gallery.authored.family==requested_style,"production style loaded by normal entry/ownership")
  _native_portal_shadow()
 else:
  print("WARNING: legacy geometry fallback, not production-art evidence")
  _legacy_portal_shadow()
  if not requested_style.is_empty():_check(false,"requested modeled style did not load")
 if portal_only:
  print("PORTAL RESULT ",pick.name,": ",checks," checks, ",failures," failures");quit(failures);return
 var flow=station.gallery.riders.flow
 print("FLOW STOP ",pick.id," ",pick.name," ",station.services_plan.halls.map(func(r):return r.id))
 _check(_walk(Vector2(0.,.1)) and _walk(Vector2(-3.55,-1.23)),"walk to cashier")
 await _tap(station.action,"fare")
 _check(station.ticket and _walk(Vector2(0.,.1)) and _walk(Vector2(0.,4.7)) and _walk(Vector2(0.,20.1)),"physical paid descent")
 _check(_walk(Vector2(-3.8,23.7)),"near-platform viewpoint")
 station.yaw=-2.56;station.pitch=-.035;station._advance(0.)
 var seen_board:=0;var seen_off:=0;var closed:=0;var duplicates:=0;var max_delta:=0.;var count_at_peak:=0;var transfer_paths:=0;var side_counts:=[0,0]
 var filmed:=0;var filming_now:=false
 for i in 6200:
  var prev:Dictionary={}
  for r in flow.residents:prev[r.id]=[r.aboard,r.p,r.ride_side]
  station._advance(1./30.)
  var present:Dictionary={}
  for r in flow.residents:
   if present.has(r.id):duplicates+=1
   present[r.id]=true
   if prev.has(r.id):
    var last:Array=prev[r.id];max_delta=maxf(max_delta,Vector2(last[1]).distance_to(r.p))
    if r.aboard!=last[0]:
     var c=station.rail_clocks[r.side]
     if c.stage!=1 or c.slide<.78:closed+=1
     if r.aboard:seen_board+=1;side_counts[r.side]+=1
     else:seen_off+=1
   if r.state=="transfer" and not traced_ids.has(r.id):traced_ids[r.id]=r.p;transfer_paths+=1
  count_at_peak=maxi(count_at_peak,flow.residents.size())
  if film and filmed<360:
   if not filming_now and station.rail_clocks[0].stage==0 and station.rail_clocks[0].wait_left<.5 and not station.rail_clocks[0].current.get("alight_only",false):filming_now=true
   if filming_now:
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    if image!=null and not image.is_empty():image.save_jpg(movie_dir.path_join("%04d.jpg"%filmed),.89)
    filmed+=1
  if flow.boarded>=8 and flow.exited>2 and flow.transferred>0 and seen_off>3 and flow.entered>1 and (not film or filmed>=360):break
 print("FLOW live board=",seen_board," alight=",seen_off," complete=",flow.boarded,"/",flow.alighted," sides=",side_counts," city exits=",flow.exited," entries=",flow.entered," transfer=",flow.transferred," routes=",transfer_paths," peak=",count_at_peak," discontinuities=",max_delta," bad doors=",closed," duplicate IDs=",duplicates," frames=",filmed)
 _check(seen_board>0 and seen_off>0 and flow.exited>0 and flow.entered>0 and flow.transferred>0,"observed walking across the real train thresholds, street entrance and interchange turnaround")
 _check(duplicates==0 and closed==0 and flow.wrong_train==0 and flow.closed_crossings==0 and count_at_peak<=flow.CAP,"no duplicates, wrong route, or closed door crossings; hard cap")
 var resume_id:=-1;var resume_look:=""
 var next_hall:=""
 for key in flow.hall_trips:
  var trips:Array=flow.hall_trips[key]
  if not trips.is_empty():
   resume_id=trips[0].id;resume_look=trips[0].look;next_hall=str(key).trim_prefix(str(pick.id)+":");break
 if resume_id>=0:
  _check(await _walk_to_service_hall(next_hall),"follow the physical interchange on foot")
  var arrived:=false
  for i in 3000:
   for r in flow.residents:
    if r.id==resume_id and r.look==resume_look:arrived=true;break
   if arrived:break
   station._advance(1./30.)
  _check(arrived,"same resident and visual identity in the next hall")
  print("TRANSFER ID ",resume_id," to ",next_hall," restored=",arrived)
  if film:
   # Observational camera stands at the mouth, looking into the connector;
   # the actual rider walks the complete turn. No NPC transforms are set.
   var who:Dictionary={}
   for r in flow.residents:
    if r.id==resume_id:who=r;break
   if not who.is_empty():
    var side:int=who.portal_sign
    _walk(Vector2(0.,20.05));_walk(Vector2(side*17.4,20.05))
    for j in 240:
     var pos:=Vector2(who.get("p",Vector2(side*20,16.3)))-Vector2(station.pose)
     station.yaw=atan2(-pos.x,-pos.y);station.pitch=0.;station._advance(1./30.)
     await RenderingServer.frame_post_draw
     var frame:=root.get_texture().get_image()
     if frame!=null and not frame.is_empty():frame.save_jpg(movie_dir.path_join("%04d.jpg"%(filmed+j)),.89)
 else:_check(false,"buffered transfer to follow")
 if not film:
  # Ride in the SAME physically moving carriage as a previously waiting ID
  # all the way to the next signed station and see it step down onto the deck.
  var ready:=false;var tracked:Dictionary={};var tracked_id:=-1
  var test_side:=0
  if not station.rail_clocks[0].entries.any(func(row):return not row.get("alight_only",false)):test_side=1
  var bad_queue:int=flow.residents.filter(func(row):return row.state in ["wait","enter"] and str(row.line).is_empty()).size()
  _check(bad_queue==0,"no residents assigned to a berth with no departures")
  _check(await _go_platform(test_side),"player walks to a signed departure platform")
  var walked:=_walk(Deck.surface(Vector2(0.,24.6),test_side))
  if not walked:print("Approach to queue failed ",station.pose," side ",test_side)

  for j in 4500:
   station._advance(1./30.)
   if station.track_side!=test_side or not station.train_open or station.door_slide<.91 or station.dwell_left<2.8 or station.rail_clocks[test_side].current.get("alight_only",false):continue
   if not station._can_move(Deck.surface(Vector2(0.,27.04),test_side)):continue
   for r in flow.residents:
    if r.aboard and r.state in ["board","ride"] and r.run!="" and r.run==str(station.rail_clocks[test_side].current.get("run_id","")) and r.side==test_side and int(r.id)%3!=2:
     tracked=r;tracked_id=r.id;ready=true;break
   if ready:break
  _check(ready,"wait on an eligible track for a non-terminal service accepting a one-stop rider")
  if ready:
   var dest:String=station.next_stop.id
   var entered_train:bool=_walk(Deck.surface(Vector2(0.,28.72),test_side)) and station.boarding
   var left:=_in_motion();var rode:bool=tracked.aboard and tracked.state in ["board","ride"]
   var same_id_on_train:bool=rode;var disembarked:=false
   for j in 8000:
    station._advance(1./30.)
    if station.moving:same_id_on_train=same_id_on_train and tracked.aboard and tracked.id==tracked_id and tracked.layer==1+tracked.ride_side and flow.homes[tracked.layer]==station.train
    if not station.moving and station.current_stop.id==dest and tracked.state in ["exit","transfer"] and not tracked.aboard:disembarked=true;break
   print("THROUGH TRIP resident=",tracked_id," paid_board=",entered_train," moved=",left," rode=",rode," same=",same_id_on_train," arrived=",disembarked," station=",station.current_stop.id," wanted=",dest)
   _check(entered_train and left and same_id_on_train and disembarked,"rider and player share one moving consist; the same ID alights at the next signed station")
 print("RESULT ",checks," checks, ",failures," failures")
 quit(failures)
