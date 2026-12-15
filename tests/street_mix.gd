extends SceneTree
# Controlled local route in a real seeded campaign. Capture the final stereo
# output, including Godot 2D attenuation, panning, mute and room transitions.
const Game=preload("res://scripts/game.gd")
const Traffic=preload("res://scripts/transit/street_traffic.gd")
var game
var mix
var traffic
var mic:=AudioEffectCapture.new()
var failures:=0
var checks:=0
var samples:=PackedByteArray()
var dt_running:=0.0
var fast:=0.
var slow:=2.
var ch:=0.
var running:=false
var car:Traffic.Car

func _initialize():run.call_deferred()

func check(ok:bool,what:String):
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL: ",what)

func frame():
 if not running:return
 var dt:float=game.get_process_delta_time()
 dt_running+=dt
 traffic._advance(car,car.speed*dt)
 fast=maxf(fast,mix.radio.pitch_scale)
 slow=minf(slow,mix.radio.pitch_scale)
 ch=maxf(ch,mix.radio.volume_linear)

func read_sample(label:String,keep:=true)->float:
 var data:=mic.get_buffer(mic.get_frames_available())
 var peak:=0.0
 var energy:=0.0
 var first:=Vector2.ZERO
 var last:=Vector2.ZERO
 var bytes:=PackedByteArray()
 if keep:bytes.resize(data.size()*4)
 for i in data.size():
  var x:Vector2=data[i]
  peak=maxf(peak,maxf(absf(x.x),absf(x.y)))
  energy+=x.length_squared()
  if i<data.size()*.46:first+=x*x
  if i>data.size()*.54:last+=x*x
  if keep:
   bytes.encode_s16(i*4,roundi(clampf(x.x,-1,1)*32767))
   bytes.encode_s16(i*4+2,roundi(clampf(x.y,-1,1)*32767))
 if keep:samples.append_array(bytes)
 print(label," frames=",data.size()," dB RMS=",snappedf(linear_to_db(sqrt(energy/maxi(2,data.size()*2))),.1)," peak=",snappedf(peak,.00001)," LR=",first," -> ",last)
 check(data.size()>0 and peak<.99,"valid unclipped Master: "+label)
 if "pass" in label:
  check(first.x>first.y and last.y>last.x,"left → right stereo pass-by")
 return peak

func choose(channel:int)->int:
 for i in 200:
  if posmod(hash(str(game.world_seed)+":"+str(i)),12)==channel:return i
 return -1

func run():
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=false
 game.sound.music_player.stop()
 game.immortal=true
 mix=game.sound.street
 traffic=game.street_traffic
 traffic.set_process(false);traffic.cars.clear()
 game.player.position=game.level.home_site.door
 game.camera.reset_smoothing();game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 await create_timer(.48).timeout
 mic.buffer_length=9
 AudioServer.add_bus_effect(0,mic)
 process_frame.connect(frame)
 for genre in [9,0,1,2,3]:
  car=Traffic.Car.new()
  car.pos=game.player.position+Vector2(-515.,82.)
  car.direction=Vector2.RIGHT;car.angle=0.;car.token=choose(genre)
  car.speed=205.;car.cruise=205.;car.limit=205.
  car.trail.append(car.pos+Vector2(2100.,0.))
  traffic.cars.append(car)
  mic.clear_buffer()
  dt_running=0.;running=true;fast=0.;slow=2.;ch=0.
  await create_timer(5.1).timeout
  running=false
  var peak:=read_sample("pass "+(mix.STATIONS[genre] if genre<4 else "engine only"))
  print("travel ",dt_running,"  pitch ",slow," → ",fast," radio_gain ",ch," speaker ",mix.station_car)
  if genre==9:
   check(peak>.01 and not mix.radio.playing,"non-radio vehicle audible")
   traffic.cars.clear()
   await create_timer(.25).timeout
   continue
  check(peak>.02 and ch>.04 and fast>1.015 and slow<.985,"audible music, bounded doppler")
  check(mix.radio.stream==mix.clips[mix.STATIONS[genre]],"correct recording")
  traffic.cars.clear()
  await create_timer(.25).timeout
 car.pos=game.player.position+Vector2(-92,0)
 car.direction=Vector2.RIGHT;car.speed=0.;car.stuck=.8
 traffic.cars.append(car)
 mic.clear_buffer()
 await create_timer(1.).timeout
 check(read_sample("stopped horn")>.02 and mix.horn_timer>0.,"real stopped-car event")
 game.sound.toggle_music()
 await create_timer(.2).timeout
 check(not mix.radio.playing and mix.motors[0].engine.playing and not mix.motors[0].tyres.playing,"music off, idle motor on, wheels stopped")
 var fleet=game.strategy.state.fleet
 var parked
 for row in fleet.vehicles.values():
  if row.status=="Parked":
   parked=row;break
 if parked!=null:
  var node=preload("res://scripts/strategy/vehicle.gd").new()
  node.setup(game.strategy,parked.id)
  game.world.add_child(node)
  node.set_physics_process(false)
  node.position=game.player.position+Vector2(110,15)
  mic.clear_buffer()
  node.damage(1)
  check(mix.alarm.playing,"live parked damage triggers alarm")
  await create_timer(2.42).timeout
  check(read_sample("alarm")>.02,"alarm audible")
  node.queue_free()
 else:check(false,"missing parked car")
 game.sound.toggle_music()
 for i in 7:
  var other:=Traffic.Car.new()
  other.token=200+i
  other.pos=game.player.position+Vector2(52.0+i*13,0.)
  traffic.cars.append(other)
 await create_timer(.32).timeout
 check(mix.get_child_count()==11,"max 3 pairs + 1 music + 2 short cues + siren + 1 bus cue")
 game.low_quality=true
 await create_timer(.35).timeout
 check(mix.motors.filter(func(m):return m.engine.playing).size()<=2,"low quality cap")
 mic.clear_buffer()
 for i in 14:game.sound.play_sfx("home_impact")
 check(game.sound.indoor_step("linen"),"footstep cannot be starved")
 await create_timer(.41).timeout
 var loud=read_sample("overload",false)
 check(loud>.2 and loud<=.895,"-1 dBFS master ceiling")
 game.sound.muted=true
 await create_timer(.32).timeout
 mic.clear_buffer()
 await create_timer(.45).timeout
 check(read_sample("muted",false)<.00001,"SFX mute silences radios and engines")
 game.sound.muted=false
 await create_timer(.32).timeout
 game.interact()
 await create_timer(.55).timeout
 check(game.mode=="home" and not mix.active and not mix.radio.playing,"home entry turns off street sound")
 var active:=0
 for n in mix.get_children():
  if n.playing:active+=1
 check(active==0,"no hidden engine players in home")
 await create_timer(.5).timeout
 mic.clear_buffer();await create_timer(.48).timeout
 check(read_sample("silence in house")<.00001,"no traffic behind door")
 game.home_room.walking_to=game.home_room.cell_center(Vector2i(10,4))
 mic.clear_buffer();await create_timer(2.2).timeout
 check(read_sample("home steps")>.04,"then footsteps")
 AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
 if "--audio-proof" in OS.get_cmdline_user_args():
  var wav=AudioStreamWAV.new()
  wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=roundi(AudioServer.get_mix_rate())
  wav.stereo=true;wav.data=samples
  wav.save_to_wav("user://street.wav")
  print(ProjectSettings.globalize_path("user://street.wav"))
 game.queue_free()
 await process_frame;await process_frame
 print("STREET MIX ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
