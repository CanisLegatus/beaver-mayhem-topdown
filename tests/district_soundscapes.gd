extends "res://tests/metro_pa.gd"
## Integrated Godot audio acceptance; run after the Gen9 terrain delta.
## Optional --proof saves the actual Master passages without normalization.
const District=preload("res://scripts/systems/district_soundscapes.gd")
var mix
var field:=AudioEffectCapture.new()
var all_audio:=PackedByteArray()
var capture_bus:=""
var heads:Array[StringName]=[]

func buses()->Array[StringName]:
 var result:Array[StringName]=[]
 for i in AudioServer.bus_count:result.append(AudioServer.get_bus_name(i))
 return result

func field_monitor()->bool:
 var name:String=mix.bus
 if name.is_empty():return false
 if name!=capture_bus or AudioServer.get_bus_effect_count(AudioServer.get_bus_index(name))==1:
  AudioServer.add_bus_effect(AudioServer.get_bus_index(name),field)
  capture_bus=name
 return true

func capture(label:String,sec:=1.8,proof:=true)->Vector2:
 field_monitor()
 mic.clear_buffer();field.clear_buffer()
 await _wait(sec)
 var low:=float(mic.get_frames_available())/AudioServer.get_mix_rate()
 var band:=measure(field,false)
 var master:=measure(mic,proof)
 print("DISTRICT ",label," master ",master," isolated ",band," sec ",low)
 _check(low>.15 and master.y<.98,"real unclipped Master: "+label)
 return Vector2(band.x,master.y)

func measure(buffer:AudioEffectCapture,keep:bool)->Vector2:
 var x:=buffer.get_buffer(buffer.get_frames_available())
 var peak:=0.0
 var rms:=0.0
 var bytes:=PackedByteArray()
 if keep:bytes.resize(x.size()*4)
 for i in x.size():
  peak=maxf(peak,maxf(absf(x[i].x),absf(x[i].y)))
  rms+=x[i].length_squared()
  if keep:
   bytes.encode_s16(i*4,roundi(clampf(x[i].x,-1.,1.)*32767))
   bytes.encode_s16(i*4+2,roundi(clampf(x[i].y,-1.,1.)*32767))
 if keep:all_audio.append_array(bytes)
 return Vector2(sqrt(rms/maxi(2,x.size()*2)),peak)

func current_role(name:String)->bool:
 for voice in mix.voices:
  if name in voice.id and voice.player.playing:return true
 return false

func _save_proof()->void:
 if "--proof" not in OS.get_cmdline_user_args():return
 var wav:=AudioStreamWAV.new()
 wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=roundi(AudioServer.get_mix_rate())
 wav.stereo=true;wav.data=all_audio
 wav.save_to_wav("user://district-019-master.wav")
 print(ProjectSettings.globalize_path("user://district-019-master.wav"))

func materials(model)->Vector2:
 for cell in model.chunks:
  if model.owner_at(cell)!="beaver":continue
  for b in model.chunks[cell].buildings:
   if b.get("campaign_role")=="sawmill":return b.rect.get_center()
  for prop in model.chunks[cell].props:
   if prop.type=="logs":return prop.position
 return Vector2.INF

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game);await process_frame
 game.start_level(42,8);game.resume()
 game.sound.muted=false;game.sound.music_muted=true;game.low_quality=true;game.immortal=true
 heads=buses()
 mix=District.install(game,game.sound)
 await _wait(.25)
 _check(mix.voices.size()==2 and mix.bus==&"" and buses()==heads,"legacy generation retains unchanged mix; two voice slots only")
 game.start_level(42,9);game.resume()
 var model=game.level.model
 if not model.get("district_plans") is Dictionary or model.district_plans.size()!=3:
  _check(false,"actual Gen9 plan is required");quit(1);return
 mic.buffer_length=6.;speech.buffer_length=8.;field.buffer_length=6.
 AudioServer.add_bus_effect(0,mic)
 var center:Dictionary=model.district_pilot.plaza
 var suburb:Dictionary=model.district_pilot.origin_station
 game.strategy.state.time=64.0
 await _approach(center.footprint.get_center());await _wait(.80)
 _check(current_role(":plaza:"),"authored timber square footprint resolves to plaza (no fixture provider)")
 var open:=await capture("01 centre / actual plaza",4.2)
 _check(open.x>.004 and mix.bus!=&"","square ambience reaches Master with a backed source")
 await _approach(suburb.approach);await _wait(1.15)
 _check(current_role(":suburb:") and not current_role(":plaza:"),"native residential station parcel has a separate ambience")
 var quiet:=await capture("02 actual pine suburb",4.2)
 _check(quiet.x>.001,"suburb positively audible")
 var city_bus:StringName=mix.bus
 game.sound.muted=true;await _wait(.33)
 var hidden:=await capture("03 global SFX mute",.60,false)
 _check(hidden.y<.00001 and AudioServer.get_bus_index(city_bus)<0 and buses()==heads,"mute: zero Master, scoped bus released")
 game.sound.muted=false;await _wait(.50)
 _check(current_role(":suburb:"),"unmute restores real active location")
 var location:=materials(model)
 if location.is_finite():
  await _approach(location);await _wait(.90)
  _check(current_role(":logs:"),"authored live sawmill/log pile carries timber layer")
  await capture("04 beaver timber",3.80)
 else:print("SKIP actual district slice has no authentic timber location")
 var river_at:=Vector2.INF
 for p in model.river_points:
  if model.owner_at(Vector2i(p/800.0))=="beaver":river_at=p;break
 if river_at.is_finite():
  await _approach(river_at);await _wait(.90)
  _check(current_role("beaver:river"),"game's own mapped river is an audible source")
  await capture("05 beaver river",4.20)
 else:print("SKIP no generated beaver water in this seed")
 # Core home mechanics are real. For the wall proof, pin the outdoor field
 # to the home's actual exterior doorstep even when the house happens to be
 # located far from the first vertical-slice districts.
 var home_door:Vector2=game.level.home_site.door
 mix.provider=func(_where:Vector2,when:String):
  return [District.source_identity("beaver","water",when,home_door)]
 await _approach(home_door);await _wait(.92)
 var outside:=await capture("06 at home doorstep / fixture acoustic source",1.22)
 game.interact();await _wait(.76)
 if game.mode=="home" and is_instance_valid(game.home_room):
  var inside:=await capture("07 quiet behind wall",1.12)
  _check(mix.wall>.95 and mix.filter.cutoff_hz<4500. and inside.x<outside.x*.78 and inside.x>.00012,"actual home threshold colors the field without replacing steps")
  var previous:Vector2=game.home_room.avatar
  var bound:int=game.sound.stamp
  game.home_room.walking_to=game.home_room.cell_center(Vector2i(10,4))
  var foley:=await capture("08 authentic home contact on slate and wood",2.0)
  _check(game.home_room.avatar.distance_to(previous)>.45 and game.sound.stamp>bound and foley.y>.016,"walking plays the existing indoor Foley over occlusion")
  game._close_home()
 else:_check(false,"actual home transition")
 mix.provider=Callable()
 await _approach(center.footprint.get_center());await _wait(.9)
 _check(is_instance_valid(mix) and mix.voices.size()==2,"exactly two district decoders after live mode transition")
 game.show_screen("paused");await _wait(.3)
 _check(buses()==heads,"pause removes custom district bus and its DSP tail")
 game.resume();await _wait(.35)
 # Run an existing real native metro PA leg without changing its logic.
 AudioServer.add_bus();booth=AudioServer.bus_count-1
 AudioServer.set_bus_name(booth,&"TestMetroSpeech")
 AudioServer.set_bus_send(booth,&"SFX")
 AudioServer.add_bus_effect(booth,speech)
 var horizontal:Array=game.transit_network.lines.filter(func(row):return row.mode=="metro" and str(row.id).begins_with("metro:Г"))
 if not horizontal.is_empty():
  var line:Dictionary=horizontal[0]
  var first:Dictionary=game.transit_network.stop(line.stop_ids[0])
  var rode:=await _ride(line,first,false)
  _check(rode,"native PA unchanged across a real metro leg")
 else:_check(false,"metro network for PA regression")
 AudioServer.remove_bus(AudioServer.get_bus_index(&"TestMetroSpeech"))
 _save_proof()
 game.queue_free();await process_frame;await process_frame
 _check(buses()==heads,"game teardown leaves no district bus")
 AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
 print("DISTRICT AUDIO GATE ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
