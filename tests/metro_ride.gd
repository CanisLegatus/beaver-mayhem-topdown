extends SceneTree
const Ride=preload("res://scripts/transit/ride.gd")

var checked:=0
var failures:=0
var completed:=0

func _initialize()->void:_test.call_deferred()

func _check(condition:bool, description:String)->void:
 checked+=1
 if not condition:failures+=1;printerr("Metro ride: "+description)

func _test()->void:
 var ride=Ride.new()
 var stops:Array=[{"name":"Лесное депо"},{"name":"Кленовая"},{"name":"Гидроузел"}]
 ride.setup(null,{"mode":"metro","from":stops[0],"to":stops[2],"stops":stops,"seconds":2.,"leg_seconds":[40.,64.]})
 root.add_child(ride);root.size=Vector2i(960,540)
 ride.arrived.connect(func():completed+=1)
 await process_frame
 ride.set_process(false)
 ride.elapsed=0.;ride._step(.0)
 _check(is_equal_approx(ride.total,111.) and ride.trip_starts==[0.,47.],"separate 40 + 64 seconds of in-motion time and 7 seconds of dwell")
 _check(ride.viewport.own_world_3d and ride.camera.current and ride.track.size()==9,"bounded real 3D viewport with recycled segments")
 _check(is_instance_valid(ride.rolling) and ride.rolling.stream is AudioStreamOggVorbis and ride.rolling.stream.loop and ride.rolling.playing,"rolling layer is a real looping field recording")
 _check(is_instance_valid(ride.chatter) and ride.chatter.stream is AudioStreamOggVorbis and ride.chatter.playing,"cabin passenger chatter is recorded and spatial")
 _check(ride.passengers.size()==3 and ride.passengers[0].shaded,"live beaver passengers shaded in the actual car")
 _check(ride.running_speed==0. and ride.stations[0].visible and ride.door_openness==0.,"starts at platform with doors closed")
 ride._process(2.)
 _check(ride.distance_along>0 and ride.running_speed>0. and ride.running_speed<ride.MAX_TRAIN_SPEED,"gradual departure")
 var maximum_bend:=0.0
 var max_yaw:=0.0
 for n in range(10,31):
  ride.elapsed=float(n);ride._step(.15)
  maximum_bend=maxf(maximum_bend,absf(ride.bend))
  for chunk in ride.track:
   if chunk.visible:max_yaw=maxf(max_yaw,absf(chunk.rotation.y))
 _check(maximum_bend>.018 and max_yaw>.035,"curve bends in 3D, not a straight tunnel")
 _check(ride.running_speed>17.5,"reaches cruise")
 _check(ride.stations.all(func(node):return not node.visible),"station platforms stay offscreen between actual stops")
 ride.elapsed=39.3;ride._step(.1)
 _check(ride.stations[1].visible and ride.running_speed<5.,"platform appears as train brakes")
 _check(ride.stage_voice.has("brake") and ride.stage_voice.brake.playing,"braking cue plays on approach")
 ride.elapsed=42.2;ride._step(.1)
 _check(ride.in_station and ride.running_speed==0. and ride.door_openness>.98,"intermediate stop is stationary with doors physically open")
 _check(ride.door_leaves[0].position.z < -1.0 and ride.door_leaves[1].position.z>1.0,"both platform-side leaves slide out of doorway")
 _check(ride.details.text.contains("Кленовая") and ride.details.text.contains("Стоянка"),"signs identify intermediate station")
 _check(is_instance_valid(ride.station_ambience) and ride.station_ambience.playing and ride.stage_voice.has("open"),"platform proximity and opening doors have distinct recordings")
 ride.elapsed=46.95;ride._step(.1)
 _check(ride.running_speed==0. and ride.door_openness==0.,"door closes before train departs")
 ride.elapsed=54.1;ride._step(.1)
 _check(ride.current_leg==1 and not ride.in_station and ride.details.text.contains("Гидроузел"),"second leg runs with correct next stop")
 var touch:=InputEventScreenTouch.new();touch.index=2;touch.pressed=true;ride._gui_input(touch)
 var drag:=InputEventScreenDrag.new();drag.index=2;drag.relative=Vector2(45,-25);ride._gui_input(drag)
 _check(ride.yaw<0. and ride.pitch>0.,"Android touch can look around the moving cabin")
 ride.set_focused(false);var old:float=ride.elapsed
 ride._process(3.)
 _check(ride.elapsed==old and not is_instance_valid(ride.rolling),"focus loss pauses all motion and audio loops")
 ride.set_focused(true)
 ride.elapsed=110.8;ride._process(.8)
 _check(completed==0 and ride.stations[1].visible and ride.door_openness>0.,"doors physically open at destination before handoff")
 ride._process(1.7);ride._process(5.0)
 _check(completed==1 and ride.finished and is_equal_approx(ride.progress.value,1.),"arrives exactly once, not ahead of final stop")
 ride.queue_free()
 await create_timer(.18).timeout
 print("Metro ride: %d checks, %d failures."%[checked,failures])
 quit(1 if failures>0 else 0)
