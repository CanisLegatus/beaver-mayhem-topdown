extends "res://tests/metro_map_transfer.gd"
## On desktop use --headless --fixed-fps 60 for deterministic scene-loop
## sampling. Without --headless also logs Godot's viewport submission info.
## No phone compatibility or frame-rate assertion is made by this script.
const LowSamples:=10800
var both:=false
var viewport3d:SubViewport
var all_steps:Array[int]=[]
var peak_steps:Array[int]=[]
var full_frames:Array[int]=[]
var busy_frames:Array[int]=[]
var high_draws:=0
var peak_workload:=0
var samples_drawn:=0
var peak_with_voice:Array[int]=[]
var whole_with_voice:Array[int]=[]
var forced_announcement:=false
var use_stress_pa:=false

func _numbers(values:Array[int])->String:
 if values.is_empty():return "n=0"
 values.sort()
 var n:=values.size()
 return "n=%d p50=%dus p95=%dus max=%dus"%[n,values[n/2],values[mini(n-1,floori(n*.95))],values.back()]

func _workload()->int:
 var doors:bool=station.train_open
 var crowd:bool=station.gallery.riders.doorway_busy()
 var far:bool=false
 if both:
  var clock=station.rail_clocks[1-station.track_side]
  far=station.gallery.other.visible and (clock.stage==1 or clock.stage==2)
  if use_stress_pa and far and crowd and not forced_announcement:
   # One genuine existing clip at a reproducible worst-case overlap,
   # injected only by this harness, never by the timetable.
   station.announcer._play("arrival",station.current_stop)
   forced_announcement=true
 var speech:bool=station.announcer.speaker.playing
 return int(doors)|int(crowd)<<1|int(speech)<<2|int(far)<<3

func _run()->void:
 Input.emulate_mouse_from_touch=true
 use_stress_pa="--stress-pa" in OS.get_cmdline_user_args()
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game);await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=false;game.sound.music_muted=true;game.money=25
 var rows:Array=game.transit_network.lines.filter(func(x):return x.mode=="metro")
 var hub:Dictionary={}
 for id:String in rows[0].stop_ids:
  if id in rows[1].stop_ids:hub=game.transit_network.stop(id)
 game.player.position=hub.position
 game.level.stream_at(hub.position,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.
 await _frames()
 await _tap(game.view.hud.transit_button,"station entrance")
 await _frames()
 station=game.separated
 if not is_instance_valid(station):quit(1);return
 both=station.gallery.has_method("show_other")
 viewport3d=station.get_child(0).get_child(0)
 viewport3d.msaa_3d=Viewport.MSAA_2X
 _check(_walk(Vector2(0.,0.)) and _walk(Vector2(-3.55,-1.23)),"ticket approach")
 await _tap(station.action,"ticket")
 _check(station.ticket and _walk(Vector2(0.,.1)) and _walk(Vector2(0.,18.9)) and _walk(Vector2(0.,24.44)),"same location on the near side of the interchange")
 _check(_open_doors() and _walk(Vector2(0.,26.79)) and not station.boarding,"hold this train by standing in its actual doorway")
 if failures>0:quit(1);return
 # Instrument station update directly while progressing through ordinary
 # timetable cycles. All rendering counters below remain unavailable on dummy.
 for n in LowSamples:
  var flags:=_workload()
  var before:=Time.get_ticks_usec()
  station._advance(1./60.)
  var took:=Time.get_ticks_usec()-before
  all_steps.append(took)
  if ((flags&10)==10 if both else (flags&3)==3):peak_steps.append(took)
  if both and (flags&14)==14:peak_with_voice.append(took)
  peak_workload=maxi(peak_workload,flags)
  if n%180==0:await process_frame
 # Same full SceneTree root (input, game scheduler, 3D, audio and renderer)
 # in its ordinary application loop. Includes native renderer only if real.
 forced_announcement=false
 for n in 3300:
  var flags:=_workload()
  var before:=Time.get_ticks_usec()
  await process_frame
  var took:=Time.get_ticks_usec()-before
  full_frames.append(took)
  if ((flags&10)==10 if both else (flags&3)==3):busy_frames.append(took)
  if both and (flags&14)==14:whole_with_voice.append(took)
  peak_workload=maxi(peak_workload,flags)
  if DisplayServer.get_name()!="headless" and n%4==0:
   samples_drawn+=1
   high_draws=maxi(high_draws,viewport3d.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
 print("Metro Perf routes=",1+int(both)," seed=42 size=",root.size," MSAA=",viewport3d.msaa_3d," display=",DisplayServer.get_name()," peak state bitmask=",peak_workload," deliberate PA concurrency=",use_stress_pa)
 print("Metro Perf update all ",_numbers(all_steps)," busy ",_numbers(peak_steps))
 print("Metro Perf door+crowd+PA update ",_numbers(peak_with_voice)," whole ",_numbers(whole_with_voice))
 print("Metro Perf whole host loop all ",_numbers(full_frames)," busy ",_numbers(busy_frames)," render samples ",samples_drawn," draw-call max ",high_draws)
 _check(not peak_steps.is_empty() and not full_frames.is_empty(),"doors and crowd produce nonempty measured workload")
 game.queue_free();await process_frame
 quit(1 if failures>0 else 0)
