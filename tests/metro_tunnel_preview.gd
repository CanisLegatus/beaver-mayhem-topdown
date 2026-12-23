extends "res://tests/district_pilot_walk.gd"
var style:="spacex"
var movie:=""
var frames_out:=0
var still_only:=false
func snap(tag:String):
 if movie.is_empty():return
 await process_frame;await RenderingServer.frame_post_draw
 var img=root.get_texture().get_image()
 if img!=null and not img.is_empty():img.save_png(movie.path_join(tag+".png"))
func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 for arg in OS.get_cmdline_user_args():
  if arg=="still":still_only=true
  if arg.begins_with("style="):style=arg.trim_prefix("style=")
  if arg.begins_with("frames="):movie=arg.trim_prefix("frames=");DirAccess.make_dir_recursive_absolute(movie)
 g=Game.new();game=g;root.add_child(g);await process_frame
 while g.level==null or g.mode=="loading":await process_frame
 var pick:Dictionary={}
 for row in g.transit_network.stops:
  if row.mode!="metro":continue
  var owner:=str(row.get("faction",""))
  if owner.is_empty() and row.has("cell"):owner=str(g.level.model.owner_at(row.cell))
  if owner==style and not row.get("street_entrance",row.position)==Vector2.ZERO:
   var lines:Array=g.transit_network.lines.filter(func(l):return l.mode=="metro" and row.id in l.stop_ids and l.stop_ids.size()>2)
   if not lines.is_empty():pick=row;break
 if pick.is_empty() and style=="outcast":
  for row in g.transit_network.stops:
   if row.mode=="metro" and str(row.get("faction",""))=="redneck":pick=row;break
  if not pick.is_empty():g.strategy.state.change_owner(str(pick.get("province",pick.zone)),"outcast",true)
 if pick.is_empty():_check(false,"station exists");quit(1);return
 g.resume();g.money=400;g.sound.muted=true;g.strategy.state.time=690.
 var street:Vector2=pick.get("street_entrance",pick.position)
 g.player.position=street;g.level.stream_at(street,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames();await _tap(g.view.hud.transit_button,"real street HUD");await _frames();station=g.separated
 if not station:_check(false,"station entered");quit(1);return
 camera_id=station.camera.get_instance_id();station.set_process(false)
 _check(station.gallery.tunnel_batches.size()==6,"five modeled tunnel styles and rail batch")
 _check(_walk(Vector2(0.,.1)) and _walk(Vector2(-3.55,-1.23)),"walk to cashier")
 await _tap(station.action,"fare")
 _check(station.ticket and _walk(Vector2(0.,.1)) and _walk(Vector2(0.,4.7)) and _walk(Vector2(0.,20.1)),"physical paid descent")
 # Exercise ordinary commuter conversation at the real platform (only visible live instances), before boarding.
 var found:=false
 var talk_side:=0
 if not station.gallery.riders.flow.residents.any(func(r):return not r.aboard and r.ix>=0 and r.state=="wait" and r.side==0):talk_side=1
 if talk_side!=0:_check(await _go_platform(talk_side),"walk to occupied departure platform before speaking")
 for r in station.gallery.riders.flow.residents:
  if r.aboard or r.ix<0 or r.state!="wait" or r.side!=talk_side:continue
  var p:Vector2=r.p
  for offset in [Vector2(0.,-.8),Vector2(.8,0.),Vector2(-.8,0.)]:
   if not _walk(p+offset):continue
   station.yaw=atan2(offset.x,offset.y);station._advance(.01)
   if station.station_resident.near(station) and station.action.visible and str(station.action.text).begins_with("Поговорить"):
    found=true;break
  if found:break
 _check(found,"ordinary physical passenger offers conversation")
 if found:
  await _tap(station.action,"talk to ordinary passenger")
  _check(station.station_resident.opened(),"full passenger dialogue opens")
  if station.station_resident.opened():
   var panel=station.station_resident.sheet
   _check(panel.current_topics.size()>=2,"passenger has multiple topics")
   await snap("passenger-dialogue")
   station.station_resident.close()
 var side:=0
 if not station.rail_clocks[0].entries.any(func(row):return not row.get("alight_only",false)):side=1
 _check(await _go_platform(side),"signed platform")
 _check(_walk(Deck.surface(Vector2(0.,24.6),side)),"physical approach")
 var ready:=false
 for j in 4500:
  station._advance(1./30.)
  if station.track_side==side and station.train_open and station.door_slide>.91 and station.dwell_left>3.0 and not station.rail_clocks[side].current.get("alight_only",false) and station._can_move(Deck.surface(Vector2(0.,27.04),side)):ready=true;break
 if not ready:_check(false,"open eligible train");quit(1);return
 var dest:String=station.next_stop.id
 _check(_walk(Deck.surface(Vector2(0.,28.72),side)) and station.boarding,"board real train")
 # In-cabin view towards side window and slightly forward. Keep one camera through departure and cruise.
 _check(_walk(Deck.surface(Vector2(2.0,28.72),side)),"approach window inside same car")
 station.yaw=Deck.heading(side)+.45;station.pitch=-.04;station._advance(.01)
 await snap("before-departure")
 var max_speed:=0.;var prev:=Vector3.INF;var max_delta:=0.;var travel_started:=false;var motion_frames:=0;var initial_secs:float=station.leg_seconds;var duration:float=0.;var style_seen:=false
 for j in 18000:
  station._advance(1./30.)
  if station.moving:
   travel_started=true;duration=station.travel
   var shown=station.gallery.tunnel_batches.get(style)
   if is_instance_valid(shown) and shown.multimesh.visible_instance_count>2 and station.travel>initial_secs*.15:style_seen=true
   max_speed=maxf(max_speed,station.gallery.speed)
   if prev.is_finite():max_delta=maxf(max_delta,prev.distance_to(station.train.position))
   prev=station.train.position
   if not still_only and not movie.is_empty() and (station.travel>6.0 and station.travel<15.0 or station.travel>initial_secs*.38 and station.travel<initial_secs*.38+5.):
    if motion_frames%2==0:
     await process_frame;await RenderingServer.frame_post_draw
     var im=root.get_texture().get_image();im.save_jpg(movie.path_join("frame-%04d.jpg"%frames_out),.88);frames_out+=1
    motion_frames+=1
   if absf(station.travel-initial_secs*.4)<.02:await snap("cruise")
  elif travel_started:break
 _check(travel_started and station.current_stop.id==dest and station.camera.get_instance_id()==camera_id,"real next station; same camera")
 _check(absf(duration-initial_secs)<.10,"timetable not changed by visual speed")
 _check(max_speed>15. and max_delta<4.2,"smooth accelerated visual travel")
 _check(style_seen,"correct faction-specific tunnel modules actually visible in travel")
 print("TUNNEL actual max speed=",max_speed," max frame distance=",max_delta," duration=",duration," scheduled=",initial_secs," frames=",frames_out," checks=",checks," failures=",failures)
 quit(failures)
