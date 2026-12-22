extends "res://tests/district_pilot_walk.gd"
# Isolated acceptance harness. Never writes to commuter AI/positions; ordinary stick and camera.
var captures:=""
var paused_observer:=false
var scored:=0
var rows:Array=[]
var benchmark_file:=""
const STEP:=1.0/30.
func w_player()->Vector2:
 return station.pose+Vector2(station.hall_origin,0.)
func w_rider(r:Dictionary)->Vector2:
 return Vector2(r.p)+Vector2(station.gallery.origin,0.)
func near_hub(id:String)->Dictionary:
 for stop in g.transit_network.stops:
  if stop.id==id:return stop
 return {}
func clip(i:int):
 if captures.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var im=root.get_texture().get_image()
 if im!=null:im.save_jpg(captures.path_join("%04d.jpg"%i),.90)
func follow(start_index:int,finish:int,shoot:bool):
 if int(station.services_plan.hall)!=start_index:
  _check(false,"wrong live hall for trial: "+str(start_index));return false
 var direction:=signi(finish-start_index)
 var start_id:String=station.services_plan.hall_id()
 var to_id:String=station.services_plan.halls[finish].id
 var from_origin:float=station.hall_origin
 var station_id:String=station.current_stop.id
 if not _walk(Vector2(0.,20.05)) or not _walk(Vector2(direction*15.,20.05)):
  _check(false,"natural walking position at entrance "+start_id);return false
 var f=station.gallery.riders.flow
 var r:Dictionary={}
 for i in 24000:
  station._advance(STEP)
  for a in f.residents:
   if a.state=="transfer" and a.other_hall==station_id+":"+to_id and a.p.x*direction>16.5 and a.p.x*direction<18.5 and absf(a.p.y-20.05)<.6:
    r=a;break
  if not r.is_empty():break
 if r.is_empty():
  _check(false,"actual transfer from "+start_id+" to "+to_id);return false
 var id:int=r.id;var look:String=r.look;var prev:Vector2=w_rider(r);var cam_prev=w_player()
 var track:Array[Vector2]=[];var biggest:=0.;var cam_big:=0.;var path:=0.;var visible_frames:=0;var frames:=0;var held_frames:=0;var was_held:=false
 var passed_mid:=false;var crossed_from:=false;var crossed_to:=false;var changed:=0;var hall_before=start_id;var okay:=true;var last_draw:=Vector3.ZERO
 var anchor:Vector2=station.get_global_rect().size*Vector2(.16,.47)
 _touch(anchor,true)
 for i in 2600:
  var live:Array=f.residents.filter(func(x):return x.id==id)
  if live.size()!=1:
   print("DISCONTINUITY ",i," id ",id," present ",live.size()," previous=",prev," camera=",w_player()," in=",station.services_plan.hall_id());okay=false;break
  r=live[0]
  if r.look!=look or r.layer!=0 or r.ix<0:okay=false;break
  var point:=w_rider(r)
  var d:=point.distance_to(prev);path+=d;biggest=maxf(biggest,d);prev=point
  var batch:Dictionary=f.batches[r.draw_key]
  if not is_instance_valid(batch.node) or not batch.node.is_visible_in_tree() or int(r.ix)>=batch.mesh.visible_instance_count:okay=false;break
  var draw:Vector3=batch.node.global_transform*Transform3D(r.xform).origin
  if Vector2(draw.x,draw.z).distance_to(point)>.25:
   print("RENDER/WORLD mismatch ",i," ",draw," vs ",point);okay=false;break
  if i>0 and draw.distance_to(last_draw)>.36:
   print("RENDER jumped ",i," ",draw.distance_to(last_draw));okay=false;break
  last_draw=draw
  var x_local:float=(point.x-from_origin)*direction
  if point.y<14. and x_local<23.:crossed_from=true
  if x_local>=30.:passed_mid=true
  if passed_mid and x_local>37. and point.y>16.:crossed_to=true
  var live_hall:String=station.services_plan.hall_id()
  if live_hall!=hall_before:changed+=1;hall_before=live_hall
  track.append(point)
  var me:=w_player()
  var aim=track[maxi(0,track.size()-30)]
  var look_dir=point-me
  if look_dir.length()>.05:station.yaw=atan2(-look_dir.x,-look_dir.y)
  station.pitch=-.11
  # Only the observing player pauses, not station, AI, camera or world time.
  if paused_observer and not was_held and (me.x-from_origin)*direction>25.0 and (me.x-from_origin)*direction<30.:
   held_frames+=1;aim=me
   if held_frames>=155:was_held=true
  var drag:=InputEventScreenDrag.new();drag.index=3;drag.position=anchor+(aim-me).limit_length(1.).rotated(station.yaw)*54.;root.push_input(drag,true)
  station._advance(STEP)
  var cam_now:=w_player();cam_big=maxf(cam_big,cam_now.distance_to(cam_prev));cam_prev=cam_now
  var body:Vector3=draw
  if station.camera.is_position_in_frustum(body):visible_frames+=1
  if shoot and i%2==0:await clip(i/2)
  frames+=1
  if crossed_to and station.services_plan.hall_id()==to_id and point.y>19.90 and x_local>36.:break
 _touch(anchor,false)
 var report={"station":station_id,"from":start_id,"to":to_id,"id":id,"frames":frames,"max_rider_step":biggest,"max_player_step":cam_big,"distance":path,"approach":crossed_from,"seam":passed_mid,"exit":crossed_to,"hall_changes":changed,"in_frustum":visible_frames,"same_id_all_frames":okay,"observer_paused_frames":held_frames}
 print("CONTINUOUS_TRANSFER ",JSON.stringify(report));rows.append(report)
 var passed:bool=okay and crossed_from and crossed_to and passed_mid and changed==1 and station.services_plan.hall_id()==to_id and frames>250 and biggest<.16 and cam_big<.18 and path>34. and visible_frames>frames*.78
 _check(passed,"observed uninterrupted walking through both elbows, across the mid-seam and out onto the named line: "+start_id+" → "+to_id)
 if paused_observer:passed=passed and held_frames==155
 if passed:scored+=1
 return passed
func _run():
 root.size=Vector2i(960,540);Input.emulate_mouse_from_touch=true
 for arg in OS.get_cmdline_user_args():
  if arg=="pause-observer":paused_observer=true
  if arg.begins_with("frames="):captures=arg.trim_prefix("frames=")
  if arg.begins_with("json="):benchmark_file=arg.trim_prefix("json=")
 if not captures.is_empty():DirAccess.make_dir_recursive_absolute(captures)
 g=Game.new();game=g;root.add_child(g);await process_frame
 while g.level==null or g.mode=="loading":await process_frame
 var hub=near_hub("metro:zone-3-0");if hub.is_empty():_check(false,"real hub missing");quit(1);return
 var st:Vector2=hub.get("street_entrance",hub.position);g.resume();g.money=400;g.sound.muted=true
 g.player.position=st;g.level.stream_at(st,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames();await _tap(g.view.hud.transit_button,"enter through street");await _frames();station=g.separated
 if not station:_check(false,"no station");quit(1);return
 station.set_process(false);camera_id=station.camera.get_instance_id()
 if not _walk(Vector2(0.,.1)) or not _walk(Vector2(-3.55,-1.23)):_check(false,"cannot reach cashier");quit(1);return
 await _tap(station.action,"fare")
 if not station.ticket or not _walk(Vector2(0.,.1)) or not _walk(Vector2(0.,4.7)) or not _walk(Vector2(0.,20.1)):_check(false,"paid entrance failed");quit(1);return
 print("ACTUAL HUB ",hub.name," ",station.services_plan.halls.map(func(x):return x.id))
 if station.services_plan.hall!=0 or station.services_plan.halls.size()<3:_check(false,"requires three actual halls");quit(1);return
 for a in [[0,1],[1,2],[2,1],[1,0]]:
  if not await follow(a[0],a[1],a[0]==0 and a[1]==1 and not captures.is_empty()):break
 print("FOLLOW_RESULT ",scored,"/4 transferred IDs tracked continuously")
 if not benchmark_file.is_empty():var log=FileAccess.open(benchmark_file,FileAccess.WRITE);log.store_string(JSON.stringify(rows,"  "));log.close()
 quit(int(scored!=4))
