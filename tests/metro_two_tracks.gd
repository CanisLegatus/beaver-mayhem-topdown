extends "res://tests/metro_map_transfer.gd"
const Deck=preload("res://scripts/transit/metro_double_track.gd")
var camera_id:=0
var consist_id:=0
var total_legs:=0
var route_under_test:=""
var station_art:={}
var two_train_audio:=false
var audio_done:=false

func land(z:float)->Vector2:return Vector2(Deck.BRIDGE_X,z)
func _go_platform(side:int)->bool:
 var here:=Deck.side_at(station.pose)
 var a:=Deck.LANDING if here==0 else Deck.MIRROR-Deck.LANDING
 var b:=Deck.LANDING if side==0 else Deck.MIRROR-Deck.LANDING
 var success:=true
 if here!=side:
  success=_walk(Vector2(6.65,a))
  success=_walk(land(a)) and success
  _check(station._floor(station.pose)>Deck.DECK_Y+3.95,"above the first rail bed")
  _check(not station._can_move(Vector2(9.5,Deck.MIRROR*.5)),"no walking on ballast")
  await _screen("track-crossing")
  success=_walk(land(b)) and success
  success=_walk(Vector2(6.65,b)) and success
  _check(station._floor(station.pose)<Deck.DECK_Y+.12,"back on the second platform")
 success=_walk(Deck.surface(Vector2(0.,24.52),side)) and success
 return success

func _train_on(side:int)->bool:
 var before:Vector2=station.pose
 var previous_offer:int=station.departure_number
 var ready:=_wait(func():return station.train_open and station.door_slide>.91 and station.track_side==side and station.line.id==route_under_test,240.)
 _check(station.pose.distance_to(before)<.001,"absent motion input, waiting never moves the player")
 _check(ready,"timetable offers actual carriage on track %d after service %d"%[side+1,previous_offer])
 if ready:
  _check(absf(station.train.position.z-Deck.z(side))<.1,"visible train rests on its physical rails")
  _check(not station._can_move(Deck.surface(Vector2(0.,27.04),1-side)),"the other track cannot board an absent train")
 return ready

func _capture_opposite_doors(voice:AudioStreamPlayer3D)->void:
 # Both trains are visible and the player is still holding the first
 # door; isolate only the actual second-train door via a temporary bus.
 var original:=voice.bus
 AudioServer.add_bus()
 var bus:=AudioServer.bus_count-1
 AudioServer.set_bus_name(bus,&"MetroOtherDoorProof")
 AudioServer.set_bus_send(bus,original)
 var record:=AudioEffectCapture.new()
 record.buffer_length=1.7
 AudioServer.add_bus_effect(bus,record)
 voice.bus=&"MetroOtherDoorProof"
 var at:Vector3=voice.global_position
 await create_timer(.82).timeout
 var data:=record.get_buffer(record.get_frames_available())
 var energy:=0.
 var peak:=0.
 for f:Vector2 in data:
  energy+=f.length_squared()
  peak=maxf(peak,maxf(absf(f.x),absf(f.y)))
 var rms:=sqrt(energy/maxi(data.size()*2,2))
 if is_instance_valid(voice):voice.bus=original
 AudioServer.remove_bus(bus)
 print("Opposite real door at ",at," from player ",station.camera.global_position,": ",data.size()," PCM frames, rms=",rms,", peak=",peak)
 _check(peak>.007 and peak<.95 and data.size()>10000,"real quiet positional second door, recorded while the near door is held")
 if peak<=.007:return
 var file:=AudioStreamWAV.new()
 file.format=AudioStreamWAV.FORMAT_16_BITS;file.stereo=true
 file.mix_rate=roundi(AudioServer.get_mix_rate())
 var pcm:=PackedByteArray()
 pcm.resize(data.size()*4)
 for i in data.size():
  pcm.encode_s16(i*4,roundi(clampf(data[i].x,-1.,1.)*32767.))
  pcm.encode_s16(i*4+2,roundi(clampf(data[i].y,-1.,1.)*32767.))
 file.data=pcm
 file.save_to_wav("user://beaver-other-metro-door.wav")

func _concurrent_trains(side:int)->bool:
 # Stand in a real door threshold: this train must hold; the opposing
 # service should reach, open, close and leave on its own track.
 if not await _train_on(side):return false
 var near=station.rail_clocks[side]
 var far=station.rail_clocks[1-side]
 var departures:int=far.departures
 var mine:int=near.departures
 _check(_walk(Deck.surface(Vector2(0.,26.79),side)) and not station.boarding and Deck.gap(station.pose,side),"actual foot in first door threshold")
 var old:Vector2=station.pose
 var both_frames:=0
 var paired_peak:=0
 var single:int=station.gallery.static_batch_footprint()
 var keep_open:=true
 var physical:=true
 var onboard_other:={}
 for i in 2240:
  station._advance(.075)
  keep_open=keep_open and station.train_open and near.departures==mine
  if station.gallery.other.visible:
   both_frames+=1
   physical=physical and absf(station.gallery.other.position.z-Deck.z(1-side))<.001
   if two_train_audio and not audio_done and far.stage==1 and far.dwell_left>13.95 and absf(station.gallery.other.position.x-station.gallery.origin)<.15:
    var cues:Array=station.one_shots.duplicate();cues.reverse()
    for voice:AudioStreamPlayer3D in cues:
     if is_instance_valid(voice) and voice.get_parent()==station.gallery.other and voice.get_meta("metro_cue","")=="door_open":
      audio_done=true;await _capture_opposite_doors(voice);break
   for person in station.gallery.riders.people:
    if person.on_train and person.carrier==station.gallery.other and person.crossings>0:onboard_other[person.id]=true
   paired_peak=maxi(paired_peak,station.gallery.static_batch_footprint())
  if far.departures>departures and both_frames>45 and station.dwell_left<=0. and not onboard_other.is_empty():break
 if two_train_audio:_check(audio_done,"second mechanical door cue belonged to the other physical consist")
 _check(keep_open and station.pose.distance_to(old)<.001,"blocked door stays open without moving the player")
 _check(far.departures>departures and both_frames>45,"other rail boards, closes and departs while this door is held")
 _check(paired_peak<=single+4 and station.gallery._count_batches(station.gallery.other)<=4,"opposite train: at most 2 shell batches, 1 for doors and 1 for the entire passenger atlas")
 _check(physical,"other service belongs to its own physical rails")
 print("Other line passenger doors IDs: ",onboard_other)
 _check(not onboard_other.is_empty(),"background passengers really take other consist through its visible doors")
 print("Budget at same viewpoint: single ",single," vs two ",paired_peak," batches; ",both_frames," paired clock samples")
 await _screen("simultaneous-trains")
 return _walk(Deck.surface(Vector2(0.,24.52),side))

func _ride_one(side:int)->bool:
 var expected:String=station.next_stop.id
 var expected_at_x:bool=side==0
 var old_x:float=station.train.position.x
 _check(station.direction==(1 if side==0 else -1),"near and far track have opposite directions")
 _check(_walk(Deck.surface(Vector2(0.,28.70),side)) and station.boarding,"walk through actual doors, track %d"%[side+1])
 if not station.boarding:return false
 await _screen("track-%d-boarded"%[side+1])
 _check(_in_motion(),"doors close and consist actually leaves")
 var total:float=station.leg_seconds
 var phase_start:Vector2=station.pose
 _wait(func():return station.travel>=total*.53,total)
 var x:float=station.train.position.x
 _check((x-old_x< -100.) if expected_at_x else (x-old_x>100.),"real opposite movement in 3D")
 _check(station.train.get_instance_id()==consist_id and station.camera.get_instance_id()==camera_id,"no replacement carriage or camera")
 _check(station.pose.distance_to(phase_start)<.001 and station.boarding,"same stationary place in the moving car")
 _check(not station._can_move(Deck.surface(Vector2(0.,27.04),side)),"locked doors in tunnel")
 await _screen("track-%d-tunnel"%[side+1])
 _check(_open_doors() and station.current_stop.id==expected,"arrives on the signed next stop")
 _check(station.gallery.tag==expected,"actual architecture follows the current stop")
 station_art[expected]=station.gallery.architecture_tag
 total_legs+=1
 return _walk(Deck.surface(Vector2(0.,24.57),side)) and not station.boarding

func _run()->void:
 Input.emulate_mouse_from_touch=true
 var args:=OS.get_cmdline_user_args()
 for arg:String in args:
  if arg.begins_with("capture=") and DisplayServer.get_name()!="headless":
   capture_dir=arg.trim_prefix("capture=");DirAccess.make_dir_recursive_absolute(capture_dir)
 root.size=Vector2i(1200 if "wide" in args else 960,540)
 game=Game.new();root.add_child(game);await process_frame
 two_train_audio="--audio-proof" in args
 if "--world-10x-experiment" not in args:game.start_level(42,8)
 game.resume();game.sound.muted=not two_train_audio
 game.sound.music_muted=true
 var G=game.transit_network
 var lines:Array=G.lines.filter(func(a):return a.mode=="metro")
 if lines.is_empty():_check(false,"no metro");quit(1);return
 # A non-terminal stop provides both services. Prefer an adjacent pair
 # spanning the original faction boundary in the released geometry.
 var origin:Dictionary={}
 var original_side:=""
 for line:Dictionary in lines:
  for i in range(1,line.stop_ids.size()-1):
   var present:Dictionary=G.stop(line.stop_ids[i])
   var west:Dictionary=G.stop(line.stop_ids[i-1])
   var a:Vector2i=Vector2i((Vector2(present.position)/800.).floor())
   var b:Vector2i=Vector2i((Vector2(west.position)/800.).floor())
   var here:String=game.level.model.owner_at(a)
   var there:String=game.level.model.owner_at(b)
   print("Legacy adjacency ",present.name," ",here," <=> ",west.name," ",there)
   if here=="redneck" and there=="beaver":
    origin=present;route_under_test=line.id;break
   if origin.is_empty():origin=present;route_under_test=line.id
  if not origin.is_empty():
   var coord:Vector2i=Vector2i((Vector2(origin.position)/800.).floor())
   original_side=game.level.model.owner_at(coord)
 if origin.is_empty():quit(1);return
 var street_door:Vector2=origin.get("street_entrance",origin.position)
 game.player.position=street_door
 game.level.stream_at(street_door,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.;game.money=25
 await _frames()
 if "--world-10x-experiment" in args:
  var screen_pos:Vector2=game.world.get_global_transform_with_canvas()*street_door
  _check(game.display.viewport.get_visible_rect().has_point(screen_pos),"camera shows the physical station threshold")
  _check(game.player.position.distance_to(street_door)<85. and not game.level.blocked(game.player.position,17.),"actor stands within usable, collision-free metro approach")
  var button:Button=game.view.hud.transit_button
  var r:=button.get_global_rect()
  var actual:Dictionary=game.nearby_transit()
  print("ENTRY_TRACE ",JSON.stringify({"mode":game.mode,"stop":origin.id,"actor":str(game.player.position),"threshold":str(origin.get("street_entrance",origin.position)),"actor_blocked":game.level.blocked(game.player.position,17.),"choice":actual.get("id",""),"bus_door_open":not game.surface_bus.at_stop().is_empty(),"button_visible":button.is_visible_in_tree(),"button_disabled":button.disabled,"button_bounds":str(r),"root_view":str(root.get_visible_rect())}))
 await _tap(game.view.hud.transit_button,"street entrance")
 await _frames()
 station=game.separated
 if not is_instance_valid(station):quit(1);return
 station_art[origin.id]=station.gallery.architecture_tag
 _check(station.gallery.architecture_tag==original_side and station.gallery.district_kits.redneck.visible,"original geography and lumber truss geometry")
 camera_id=station.camera.get_instance_id();consist_id=station.train.get_instance_id()
 _check(station.gallery.lane_deck.is_inside_tree() and station.gallery.passage_kit.is_inside_tree(),"separate built track, deck and bridge")
 _check(_walk(Vector2(0.,0.)) and _walk(Vector2(-3.55,-1.23)),"actual approach to cashier")
 await _tap(station.map_button,"see directions before fare")
 _check(station.metro_map.visible and game.money==25,"diagram before paying or choosing a train")
 await _tap(station.metro_map.dismiss_button,"close diagram")
 await _tap(station.action,"ticket")
 _check(game.money==17 and station.ticket,"single real ticket")
 _check(_walk(Vector2(0.,.1)) and _walk(Vector2(0.,18.3)),"fare line and escalation")
 _check(await _concurrent_trains(0),"safe return onto first platform")
 _check(await _go_platform(1),"walkable northbound platform from the street")
 if not await _train_on(1):quit(1);return
 var past:String=station.next_stop.id
 if not await _ride_one(1):quit(1);return
 _check(station.current_stop.id==past and game.money==17,"northbound destination without another transaction")
 _check(station.gallery.architecture_tag=="beaver" and station.gallery.district_kits.beaver.visible and not station.gallery.district_kits.redneck.visible,"physical glazed arch kit at beaver destination")
 _check(await _go_platform(0),"return on foot via overhead passage")
 if not await _train_on(0):quit(1);return
 if not await _ride_one(0):quit(1);return
 _check(station.current_stop.id==origin.id and total_legs==2,"two ways through the same route")
 _check(_walk(Vector2(0.,16.95)) and _walk(Vector2(0.,2.7)) and _walk(Vector2(0.,-6.)),"return via original escalator")
 await _frames()
 await _tap(station.action,"street exit")
 _check(game.mode=="playing" and game.player.position.distance_to(street_door)<90. and game.money==17,"physical exit at original entrance")
 game.queue_free();await process_frame;await process_frame
 print("Double track ",root.size," ",checks," checks, ",failures," failures. Art ",station_art)
 quit(1 if failures>0 else 0)
