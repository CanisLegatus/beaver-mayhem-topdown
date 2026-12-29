extends "res://tests/metro_map_transfer.gd"
## Enter from the actual street touch button. Verify cached compressed recordings,
## corpus bound, light-slot parity (including ties), and release on station exit.
const Mixer=preload("res://scripts/transit/metro_audio.gd")
const Names=preload("res://scripts/transit/metro_names.gd")
const Hall=preload("res://scripts/transit/metro_authored_hall.gd")

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game);await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=false
 var stops:Array=game.transit_network.stops.filter(func(a):return a.mode=="metro")
 var pick:Dictionary=stops[0]
 game.player.position=pick.position;game.level.stream_at(pick.position,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll();game.external_action_age=0.
 await _frames()
 await _tap(game.view.hud.transit_button,"ordinary street entrance")
 await _frames()
 station=game.separated
 if not is_instance_valid(station) or game.mode!="station":_check(false,"real entrance starts metro");quit(1);return
 var mix=station.audio
 var pa=station.announcer
 var expected:Dictionary={"close":true,"frontier_terminal":true}
 for stop:Dictionary in stops:
  var key:=str(stop.get("pa_key",""))
  if Names.NAMES.has(key):
   expected["arrival_"+key]=true
   expected["next_"+key]=true
 _check(expected.size()==pa._recordings.size(),"bank contains only real route announcements")
 for clip:String in expected:
  _check(pa._recordings.get(clip) is AudioStreamOggVorbis and not pa._recordings[clip].loop,"warm PA "+clip)
 var spoken:WeakRef=weakref(pa._recordings["close"])
 for cue:String in ["approach","brake","departure","door_open","door_close","annex_open","annex_close","electric_brake"]:
  var id:="%s/false"%cue
  _check(mix._loaded.get(id) is AudioStreamOggVorbis,"one-shot already resident "+cue)
  var player:AudioStreamPlayer3D=mix.play_at(cue,Vector3.ZERO)
  _check(player.stream==mix._loaded[id] and not player.stream.loop,"same single-shot recorded resource "+cue)
  player.free()
 pa._play("arrival",pick)
 _check(pa.speaker.stream==pa._recordings["arrival_"+str(pick.pa_key)] and pa.speaker.playing,"real PA starts original route audio")
 pa._play("close",{})
 _check(pa.speaker.stream==spoken.get_ref() and pa.speaker.playing,"real doors warning without new load")
 var effects:WeakRef=weakref(mix._loaded["approach/false"])
 # _lights retains the same six point sources, assigned to the same hardware
 # slots even at equal distances. Reference comparator is pre-R27 rendering.
 for family in Hall.FAMILIES:
  var hall:=Hall.new();root.add_child(hall);hall.family=family;hall._finish_family()
  var ids0:Array[int]=[];ids0.resize(hall.lamps.size());ids0.fill(-1)
  for j in 128:
   var p:=Vector3(sin(j*.13)*15.,cos(j*.043)*4.-2.,sin(j*.091)*25.+21.)
   var pts=hall.light_marks
   var order:=range(pts.size())
   order.sort_custom(func(i,k):
    var a:Array=pts[i][0];var b:Array=pts[k][0]
    return p.distance_squared_to(Vector3(a[0],a[1],a[2]))<p.distance_squared_to(Vector3(b[0],b[1],b[2])))
   var next:=order.slice(0,ids0.size());var free:Array[int]=[]
   for i in ids0.size():
    if ids0[i] in next:next.erase(ids0[i])
    else:free.append(i)
   for i in free.size():ids0[free[i]]=next[i]
   hall._lights(p)
   _check(hall.lamp_ids==ids0,"same six lamp slots "+family+" "+str(j))
  hall.free()
 mix=null;pa=null
 station.cancel();await _frames(4);station=null
 # The native mixer may still own the last decoder until its next update.
 await create_timer(.30).timeout
 _check(game.mode=="playing","leave station normally")
 _check(spoken.get_ref()==null and effects.get_ref()==null,"visit-scoped banks released on exit")
 print("METRO WARM AND LIGHTS ",checks-failures,"/",checks)
 game.queue_free();await _frames();quit(1 if failures>0 else 0)
