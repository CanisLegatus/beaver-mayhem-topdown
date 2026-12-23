extends SceneTree
const Game=preload("res://scripts/game.gd")
var g
var real
var mixer
var solo:AudioEffectCapture
var master:AudioEffectCapture
var root_dir:String
var bad:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 print("PASS " if ok else "FAIL ",label)
 if not ok:bad+=1
func run():
 root.size=Vector2i(640,360)
 root_dir=OS.get_environment("SIREN_PROOF")
 g=Game.new();root.add_child(g);await process_frame
 while not is_instance_valid(g.level) or g.mode=="loading":await process_frame
 g.mode="residence";g._confirm_residence("beaver-bank-127");g._close_home()
 for i in 5:await physics_frame
 g.sound.muted=false;g.sound.music_muted=true;g.sound.music_player.stop()
 var rt=g.strategy;var s=rt.state
 var row:Dictionary={};var d:=INF
 for v in s.fleet.vehicles.values():
  if v.has("station") and s.territories[v.home].militia.size()>=4 and v.faction=="beaver" and g.player.position.distance_to(v.position)<d:row=v;d=g.player.position.distance_to(v.position)
 var site=s.civic_sites[row.home].police
 g.player.position=site.road_entry+Vector2(0,200);g.level.stream_at(g.player.position,true);g.camera.reset_smoothing();g.camera.force_update_scroll();rt.update_transport()
 # Existing crime dispatcher; actual patrol crew and route.
 var inc=s.record_player_crime(row.home,"theft",true,true,row.faction,"proof-siren",g.player.position)
 for i in 350:
  await physics_frame
  if row.has("officers") and row.status=="Traveling" and rt.vehicle_nodes.has(row.id):break
 check(not inc.is_empty() and row.has("officers") and row.status=="Traveling" and rt.vehicle_nodes.has(row.id),"real dispatched police crew")
 if bad:quit(1);return
 real=rt.vehicle_nodes[row.id]
 real.set_physics_process(false);g.set_physics_process(false);g.set_process(false);rt.set_process(false);rt.set_physics_process(false)
 mixer=g.sound.street
 var idx:=AudioServer.get_bus_count();AudioServer.add_bus()
 AudioServer.set_bus_name(idx,"PoliceProbe");AudioServer.set_bus_send(idx,"Ambience")
 solo=AudioEffectCapture.new();solo.buffer_length=9.
 master=AudioEffectCapture.new();master.buffer_length=9.
 AudioServer.add_bus_effect(idx,solo);AudioServer.add_bus_effect(0,master);mixer.siren.bus="PoliceProbe"
 # Branch test uses the real responding fleet row, but controlled doorway
 # and metro state rather than a full room playthrough.
 var door:Vector2=real.position+Vector2(0,200.)
 g.indoor_entrance={"id":"test-door","approach":door};s.response_door=door
 g.mode="building"
 for i in 45:await process_frame
 check(mixer.inside_only and mixer.siren.playing and mixer.siren_id==row.id,"real nearby responder audible through active doorway")
 check(mixer.siren_target_db<mixer.siren_level_db(200.,0.),"muffled but preserved interior gain")
 check(mixer.motors.all(func(x):return not x.engine.playing and not x.tyres.playing),"no duplicate traffic voices in indoor mode")
 g.mode="transit"
 for i in 18:await process_frame
 check(not mixer.siren.playing,"departing metro silences former doorway")
 g.mode="station";g.indoor_entrance={};s.response_door=Vector2.INF
 for i in 18:await process_frame
 check(not mixer.siren.playing,"no stale doorway source")
 g.sound.muted=true
 check(not mixer.siren.playing,"mute clears siren")
 print("INDOOR ",bad," failures")
 quit(0 if bad==0 else 1)
func sample(mic:AudioEffectCapture,label:String):
 var data:=mic.get_buffer(mic.get_frames_available())
 var energy:=0.;var peak:=0.;var clips:=0
 var bytes:=PackedByteArray();bytes.resize(data.size()*4)
 for i in data.size():
  var v:Vector2=data[i];energy+=v.length_squared();peak=maxf(peak,maxf(absf(v.x),absf(v.y)));clips+=int(absf(v.x)>=.999)+int(absf(v.y)>=.999)
  bytes.encode_s16(i*4,roundi(clampf(v.x,-1,1)*32767));bytes.encode_s16(i*4+2,roundi(clampf(v.y,-1,1)*32767))
 print("PCM ",label," frames=",data.size()," RMS=",linear_to_db(sqrt(energy/maxi(2,2*data.size())))," peak=",linear_to_db(peak)," clipped=",clips)
 var wav:=AudioStreamWAV.new();wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.stereo=true;wav.mix_rate=int(AudioServer.get_mix_rate());wav.data=bytes
 wav.save_to_wav(root_dir+"/"+label+".wav")
