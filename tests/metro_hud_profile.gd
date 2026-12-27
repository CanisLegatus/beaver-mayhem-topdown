extends "res://tests/metropolis_frontier_transit.gd"
var frames_data:Array=[]
var feedback_data:Array=[]
var changes:=0
var s0:=""
var s1:=""
func stat(a:Array)->String:
 a.sort();return "n=%d p95=%dus p99=%dus max=%dus"%[a.size(),a[ceili(.95*a.size())-1],a[ceili(.99*a.size())-1],a[-1]]
func _run():
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(1280,800)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+120000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null:quit(1);return
 var s=g.strategy.state
 var line:Dictionary=g.transit_network._line_index[LINE]
 var origin:Dictionary=g.transit_network.stop(line.stop_ids[0])
 var door:Vector2=origin.street_entrance
 g.resume();g.money=25;g.sound.muted=false;g.sound.music_muted=true
 g.player.position=door;g.level.stream_at(door,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames();await _tap(g.view.hud.transit_button,"city station")
 await _frames();station=g.separated
 if not station:quit(1);return
 camera_id=station.camera.get_instance_id()
 if not (_walk(Vector2(0.,0.)) and _walk(Vector2(-3.55,-1.23))):quit(3);return
 await _tap(station.action,"fare")
 if not (_walk(Vector2(0.,.1)) and _walk(Vector2(0.,18.3)) and await _line_gallery(LINE)):quit(4);return
 station.set_process(false)
 # Player walks into a branch, waits through ordinary service frames, then
 # real train departure/recycle and return route. Capture the precise
 # synchronous HUD callback separately from the whole station update.
 for i in 1800:
  var begin:=Time.get_ticks_usec()
  station._advance(1./30.)
  frames_data.append(Time.get_ticks_usec()-begin)
  begin=Time.get_ticks_usec();station._feedback()
  feedback_data.append(Time.get_ticks_usec()-begin)
  var title:String=station.hud_title.text
  var status:String=station.status.text
  if title!=s0 or status!=s1:changes+=1;s0=title;s1=status
  if i%60==0:await process_frame
 print("METRO HUD ",stat(feedback_data)," changes=",changes," final=",s0," | ",s1)
 print("METRO STATION tick ",stat(frames_data))
 if not await _travel(0,line.stop_ids[1],s.territories[origin.zone].owner,true):quit(5);return
 _check(g.money==17 and station.ticket,"real trip remains paid once")
 var hall=station.gallery.authored
 _check(station.gallery.prepared_swaps==1 and station.gallery.prepared_hall==null,"physically travelled to one complete prepared destination")
 _check(hall.family=="neutral" and hall.annex.leaves.size()==5 and hall.lamps.size()==6 and hall.parts.size()>10,"complete authored station and doors/lights retained")
 for row in hall.parts.values():_check(is_instance_valid(row.holder) and is_instance_valid(row.near),"original authored section mounted")
 for i in 45:station._advance(.035)
 _check(not is_instance_valid(station.gallery.retired_hall),"old station sections retired across frames")
 print("METRO_PREP swaps=",station.gallery.prepared_swaps," max_slice_us=",station.gallery.prepare_slice_max_us," theme_us=",station.gallery.last_theme_us," active_parts=",hall.parts.size()," doors=",hall.annex.leaves.size())
 # Continue on neutral line, reverse and return to the original city,
 # exercising no-op same-family legs as well as a second prepared theme.
 if not await _travel(0,line.stop_ids[2],"neutral"):quit(6);return
 _check(station.gallery.prepared_swaps==1 and station.gallery.prepared_hall==null,"same-family route never allocates a second station hall")
 if not await _travel(1,line.stop_ids[1],"neutral"):quit(7);return
 if not await _travel(1,line.stop_ids[0],"neutral",true):quit(8);return
 for i in 45:station._advance(.035)
 _check(station.gallery.prepared_swaps==2 and station.gallery.authored.family==str(s.territories[origin.zone].owner),"reversing actual public service prepares original city again")
 _check(station.gallery.prepared_hall==null and not is_instance_valid(station.gallery.retired_hall),"prepared and retired resources bounded/released on repeated route")
 print("METRO_PREP_RETURN swaps=",station.gallery.prepared_swaps," max_slice_us=",station.gallery.prepare_slice_max_us," theme_us=",station.gallery.last_theme_us)

 # Exercise failure and scene-exit cancellation with real loaded authored
 # scene requests. Failure flag simulates loader failure deterministically.
 var gallery=station.gallery
 var active=gallery.authored
 var pending=gallery.AuthoredHall.new();gallery.platform.add_child(pending);pending.hide()
 pending.begin_prepare("neutral");pending.pump_prepare();pending.prepare_failed=true
 var deadline:=Time.get_ticks_msec()+10000
 while pending.prepare_active and Time.get_ticks_msec()<deadline:
  pending.pump_prepare();await process_frame
 _check(not pending.prepare_ready and pending.prepare_requests.is_empty(),"failed prefetch never published and pending requests drained")
 gallery.prepared_hall=pending;gallery._theme(station.current_stop)
 await process_frame
 _check(gallery.authored==active and gallery.prepared_swaps==2 and not is_instance_valid(pending),"failed destination falls back without replacing active art")
 var canceled=gallery.AuthoredHall.new();gallery.platform.add_child(canceled);canceled.hide()
 canceled.begin_prepare("neutral");canceled.pump_prepare()
 _check(canceled.prepare_requests.size()==1,"cancellation starts actual threaded resource")
 gallery.prepared_hall=canceled
 print("METRO_HUD_PROFILE ",checks-failures,"/",checks)
 g.queue_free();await process_frame;await process_frame
 _check(not is_instance_valid(canceled),"scene exit cancels/releases pending authored resource")
 print("METRO_CANCEL ",checks-failures,"/",checks)
 quit(failures)
