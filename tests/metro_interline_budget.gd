extends "res://tests/district_pilot_walk.gd"
## CPU-only comparison; identical street/HUD/paid interchange and fixed
## in-world time. Do not equate the measured interval to an Android frame.
func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":quit(1);return
 var pick:Dictionary=g.transit_network.stop("metro:zone-3-0")
 g.resume();g.money=400;g.sound.muted=true
 var street:Vector2=pick.get("street_entrance",pick.position)
 g.player.position=street;g.level.stream_at(street,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames();await _tap(g.view.hud.transit_button,"station via real street HUD");await _frames();station=g.separated
 if not station:quit(1);return
 station.set_process(false);camera_id=station.camera.get_instance_id()
 if not _walk(Vector2(0.,.1)) or not _walk(Vector2(-3.55,-1.23)):quit(1);return
 await _tap(station.action,"fare")
 if not station.ticket or not _walk(Vector2(0.,.1)) or not _walk(Vector2(0.,4.7)) or not _walk(Vector2(0.,20.1)):quit(1);return
 if not await _walk_to_service_hall("metro:БК") or not _walk(Vector2(18.,20.1)):quit(1);return
 station.yaw=-2.56;station.pitch=-.035
 for i in 300:station._advance(1./30.)
 var samples:=PackedInt32Array();samples.resize(7200)
 var peak_flow:=-1;var peak_link:=-1
 var flow=station.gallery.riders.get("flow")
 for i in samples.size():
  var t:=Time.get_ticks_usec()
  station._advance(1./30.)
  samples[i]=Time.get_ticks_usec()-t
  if i%30==0 and flow!=null:
   peak_flow=maxi(peak_flow,flow.residents.size())
   peak_link=maxi(peak_link,flow.walkers.filter(func(r):return r.state=="transfer").size())
 samples.sort()
 print("HUB CPU @30 physics/logic n=",samples.size()," median_us=",samples[samples.size()/2]," p95_us=",samples[floori(samples.size()*.95)]," p99_us=",samples[floori(samples.size()*.99)]," peak managed residents=",peak_flow," peak link walkers=",peak_link)
 quit(0)
