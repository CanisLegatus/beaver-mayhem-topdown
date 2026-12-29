extends SceneTree
## Opt-in headless subsystem microbenchmark, not displayed Android frame time.
## Copy this script to an unchanged baseline and run with --script for A/B.
## The test uses all voices to measure the maximum finite bank, not a typical route.
const Hall = preload("res://scripts/transit/metro_authored_hall.gd")
const Mixer = preload("res://scripts/transit/metro_audio.gd")
const PA = preload("res://scripts/transit/metro_pa.gd")
const Names = preload("res://scripts/transit/metro_names.gd")
const CUES=["approach","brake","departure","door_open","door_close","annex_open","annex_close","electric_brake"]
var errors:=0
func check(ok:bool,msg:String)->void:
 if not ok:errors+=1;printerr("FAIL "+msg)
func stats(x:Array)->String:
 x.sort();var n=x.size()
 return "%d/%d/%d/%d/%d over=%d/%d/%d"%[x[n/2],x[mini(n-1,floori(.95*n))],x[mini(n-1,floori(.99*n))],x[mini(n-1,floori(.999*n))],x.back(),x.filter(func(v):return v>16667).size(),x.filter(func(v):return v>33333).size(),x.filter(func(v):return v>50000).size()]
func _initialize()->void:_run.call_deferred()
func _run()->void:
 var timings=[];var digest=0;var samples=0
 for family in Hall.FAMILIES:
  var h:=Hall.new()
  root.add_child(h);h.family=family;h._finish_family()
  for i in 1800:
   var p:=Vector3(sin(i*.037)*20,cos(i*.013)*4-2,sin(i*.023)*32+18)
   var at:=Time.get_ticks_usec()
   h._lights(p);timings.append(Time.get_ticks_usec()-at)
   for id in h.lamp_ids:digest=(digest*31+id+1)%2147483647
   samples+=1
  h.free()
 print("R27 metro lamp decisions=",samples," slot signature=",digest," us p50/95/99/99.9/max ",stats(timings))
 var m=Mixer.new();root.add_child(m);var pa=PA.new();var t=Node3D.new();root.add_child(t)
 var stops:Array=[];for k in Names.NAMES:stops.append({"mode":"metro","pa_key":k,"name":Names.NAMES[k]})
 var r0:=Performance.get_monitor(Performance.MEMORY_STATIC)
 var at=Time.get_ticks_usec()
 if m.has_method("warm_station_cues"):
  m.call("warm_station_cues");pa.call("setup",t,stops)
 else:pa.setup(t)
 var r1:=Performance.get_monitor(Performance.MEMORY_STATIC)
 print("R27 metro load stage us: ",Time.get_ticks_usec()-at," static_delta_B=",r1-r0)
 var at_list=[];var sha=0
 for c in CUES:
  at=Time.get_ticks_usec();var n=m.play_at(c,Vector3.ZERO);at_list.append(Time.get_ticks_usec()-at)
  check(n.stream!=null and not n.stream.loop,"sample "+c)
  sha+=roundi(n.stream.get_length()*1000);n.free()
 print("R27 first SFX n=",at_list.size()," sample lengths ms ",sha," timings ",stats(at_list))
 at_list=[];sha=0
 for k in ["arrival","next","close","frontier_terminal"]:
  for stop in (stops if k in ["arrival","next"] else [stops[0]]):
   at=Time.get_ticks_usec();pa._play(k,stop);at_list.append(Time.get_ticks_usec()-at)
   check(pa.speaker.stream!=null and pa.speaker.playing,"playing "+k)
   sha+=roundi(pa.speaker.stream.get_length()*1000)
 print("R27 first PA n=",at_list.size()," sum lengths ms ",sha," timings ",stats(at_list)," errors=",errors)
 pa.stop();m.free();t.free();quit(1 if errors else 0)
