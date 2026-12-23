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
 for dist:float in [200.,550.]:
  # Park same physical responder and listener at exact test offsets to compare identical mix gains.
  g.player.position=real.position+Vector2(0,dist);g.camera.reset_smoothing();g.camera.force_update_scroll()
  mixer._stop_siren();await create_timer(.65).timeout
  var active=0
  for x in mixer.get_children():
   if x==mixer.siren and x.playing:active+=1
  check(active==1 and mixer.siren_id==row.id,"one real siren at "+str(dist))
  solo.clear_buffer();master.clear_buffer()
  var t:=Time.get_ticks_msec();var shots:=0;var stamps=[]
  while Time.get_ticks_msec()-t<2800:
   await process_frame
   if DisplayServer.get_name()!="headless" and Time.get_ticks_msec()-t>=shots*135:
    await RenderingServer.frame_post_draw
    var im=root.get_texture().get_image()
    var name:="%s-%02d.png"%[str(int(dist)),shots]
    im.save_png(root_dir+"/"+name)
    stamps.append([name,(Time.get_ticks_msec()-t)/1000.]);shots+=1
  sample(solo,"solo-"+str(int(dist)))
  sample(master,"master-"+str(int(dist)))
  var file=FileAccess.open(root_dir+"/frames-"+str(int(dist))+".json",FileAccess.WRITE);file.store_string(JSON.stringify(stamps));file.close()
 g.sound.muted=true
 await create_timer(.2).timeout
 check(not mixer.siren.playing,"SFX mute stops native siren")
 print("POLICE ",bad," failures")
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
