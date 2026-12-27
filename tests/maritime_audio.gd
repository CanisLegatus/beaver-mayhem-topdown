extends SceneTree
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
var checks:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:printerr("FAIL ",msg);failed+=1
func _test()->void:
 var l:=Lab.new();root.add_child(l);l.begin(null,null);l.set_physics_process(false)
 var a=l.audio
 var v=l.voyage
 var weather:=Vector4(0.,0.,0.,-1.)
 for b in [a.sea,a.quay,a.hull,a.rain,a.thunder,a.gull,a.winch]+a.engines:
  check(is_instance_valid(b.stream),"actual recorded stream is imported: "+b.name)
 for k in a.library:
  check(is_instance_valid(a.library[k]),"actual input Foley "+String(k))
 check(a.engines.size()==3 and a.engines[0].stream.loop and a.sea.stream.get_length()>60.,"three distinct recorded loops and longer offshore bed")
 for i in 200:
  v.advance(.05);a.observe(v,weather,false,.05)
 check(a.engine_power<.001 and a.engines[0].volume_db<-60.,"docked inactive and no audible motor")
 var idle_quay:float=a.quay.volume_db
 v.depart();l.helm=true
 for i in 60:
  v.advance(.05);a.observe(v,weather,true,.05)
 check(a.engine_power>.98 and a.engine_load<.06 and a.engines[0].volume_db> a.engines[2].volume_db+25.,"real idle layer, smooth motor fade")
 var before:float=a.engines[2].pitch_scale
 l._throttle(.75)
 a.observe(v,weather,true,.016)
 check(absf(a.engines[2].pitch_scale-before)<.02 and a.engine_load<.10,"no jump in pitch or gain from throttle")
 for i in 120:
  v.advance(.05);a.observe(v,weather,true,.05)
 check(a.engine_load>.65 and a.engines[2].volume_db>a.engines[0].volume_db+9. and a.engines[2].pitch_scale>before+.10,"real acceleration changes load recording crossfade and RPM")
 l._throttle(-.75)
 for i in 150:
  v.advance(.05);a.observe(v,weather,false,.05)
 check(a.engine_power>.98 and a.engine_load<.15 and a.engines[0].volume_db>a.engines[2].volume_db+20.,"deceleration returns to idle, engine remains running")
 v.p=Vector2(0.,450.)
 for i in 120:a.observe(v,weather,false,.05)
 check(a.quay.volume_db<idle_quay-28. and a.sea.volume_db>-20.,"offshore loses harbor voices, sea retains audible bed")
 var sea_open:float=a.sea.volume_db
 var hull_open:float=a.hull.volume_db
 for i in 120:a.observe(v,weather,true,.05)
 check(a.sea.volume_db<sea_open-6. and a.hull.volume_db>hull_open+8.,"wheelhouse occludes sea and brings recorded hull sound forward")
 weather=Vector4(.9,0.,0.,-1.)
 for i in 120:a.observe(v,weather,false,.05)
 check(a.rain.volume_db>-25.,"rain follows actual forecast")
 var prior_thunder:int=a.cue_counts.get("thunder",0)
 weather=Vector4(.9,0.,.9,1.)
 a.observe(v,weather,false,.05)
 check(a.thunder_at>v.elapsed and a.cue_counts.get("thunder",0)==prior_thunder,"lightning schedules delayed real thunder")
 for i in 90:
  v.advance(.05);a.observe(v,Vector4(.9,0.,0.,-1.),false,.05)
 check(a.cue_counts.get("thunder",0)==prior_thunder+1,"one delayed thunder event")
 l._instrument("chart");l._instrument("sonar");l._instrument("radar");l._instrument("gps");l._instrument("hide")
 check(a.cue_counts.get("map",0)==1 and a.cue_counts.get("instrument",0)==3 and a.cue_counts.get("close_chart",0)==1,"actual chart and instrument controls each produce Foley")
 l.helm=false;l.yaw=0.;l.walker=Vector3(-.06,0.,2.85)
 for i in 150:l.walk_local(Vector2(0,-1),.0166667)
 check(int(a.cue_counts.get("step_deck",0))>0 and int(a.cue_counts.get("step_bridge",0))>0,"walking physical distance on deck and cabin produces recorded steps")
 v.p=Vector2(-67.,250.);v.speed=0.;v.throttle=0.
 v.set_pot()
 var planted:Vector2=v.p
 for i in 630:v.advance(.05)
 v.p=planted;v.speed=0.
 check(v.start_haul(),"real legal soaked pot can be hauled")
 a.observe(v,weather,false,.05)
 check(a.cue_counts.get("winch_start",0)==1,"actual winch start emits only once")
 for i in 95:
  v.advance(.05);a.observe(v,weather,false,.05)
 check(a.cue_counts.get("winch_stop",0)==1 and a.cue_counts.get("haul_done",0)==1,"completed lift emits physical unload cue, no looping motor")
 v.docked=true
 for i in 180:a.observe(v,weather,true,.05)
 check(not a.engine_started and a.engine_power<.003 and a.cue_counts.get("engine_stop",0)==1,"mooring stops motor after tail, no abrupt mute")
 print("MARITIME_AUDIO ",checks-failed,"/",checks," events ",a.cue_counts)
 l.queue_free();await process_frame
 quit(int(failed>0))
