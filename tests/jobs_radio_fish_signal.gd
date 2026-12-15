extends "res://tests/jobs_test.gd"
const Services=preload("res://scripts/jobs/services.gd")
const R=preload("res://scripts/jobs/radio_model.gd")
const F=preload("res://scripts/jobs/fishing_shift.gd")
var mic:=AudioEffectCapture.new()
var samples:=PackedByteArray()

func _at_action(id:int)->void:
 var button:Button
 for node in b.screen.content.get_children():
  if node is Button and node.get_meta("shift_action",-1)==id:button=node
 check(is_instance_valid(button) and not button.disabled,"expected accessible action "+str(id))
 if not is_instance_valid(button) or button.disabled:return
 var where=button.get_global_rect()
 check(where.size.y>=46 and root.get_visible_rect().encloses(where),"onscreen tap target "+str(id))
 await tap(where.get_center())

func _wait(sec:float)->void:
 await create_timer(sec).timeout

func _read(which:String,keep:=true)->float:
 var data:=mic.get_buffer(mic.get_frames_available())
 var peak:=0.
 var energy:=0.
 var pcm:=PackedByteArray()
 if keep:pcm.resize(data.size()*4)
 for i in data.size():
  var pt:Vector2=data[i]
  peak=maxf(peak,maxf(absf(pt.x),absf(pt.y)))
  energy+=pt.length_squared()
  if keep:
   pcm.encode_s16(i*4,roundi(clampf(pt.x,-1.,1.)*32767.))
   pcm.encode_s16(i*4+2,roundi(clampf(pt.y,-1.,1.)*32767.))
 if keep:samples.append_array(pcm)
 print("JOB PCM ",which," frames=",data.size()," RMS=",snappedf(linear_to_db(sqrt(energy/maxi(2,data.size()*2))),.1),"dB peak=",peak)
 check(data.size()>0 and peak<.97,"valid unclipped master "+which)
 return peak

func _sample(sec:float,which:String,keep:=true)->float:
 mic.clear_buffer()
 await _wait(sec)
 return _read(which,keep)

func _dial(s:Dictionary,row:Dictionary)->void:
 for i in 50:
  var target:=roundi(R.center(row,s.clock,s.level))
  var gap:int=target-s.dial
  if gap==0:break
  await _at_action(0 if gap<=-6 else 3 if gap>=6 else 1 if gap<0 else 2)

func _radio_live()->bool:
 await start("radio")
 if b.contract.get("id","")!="radio":return false
 var s:Dictionary=b.contract.shift
 var wanted:Dictionary=s.carriers.filter(func(row):return row.code==s.goal)[0]
 await _wait(.34)
 check(await _sample(.51,"search hiss")>.004,"carrier hunt has a live background signal")
 var scope=b.screen.get_meta("radio_scope")
 var voice=scope.player
 check(voice.playing,"receiver running inside shift")
 await _at_action(4)
 await _dial(s,wanted)
 check(b.screen.get_meta("radio_scope").player==voice,"turning dial continues the same receiver, not repeated one-shots")
 var time_limit:=Time.get_ticks_msec()+9000
 while not R._can_record(s,R.sense(s)) and Time.get_ticks_msec()<time_limit:await process_frame
 if not R._can_record(s,R.sense(s)):return false
 mic.clear_buffer()
 await _at_action(5)
 while s.capture>=0:await process_frame
 check(await _sample(.26,"tail",false)>=0,"normal buffer")
 # Take the audible coded packet in a second real reception; it must not be
 # an identical generic one-shot independent of the carrier.
 await _dial(s,wanted)
 time_limit=Time.get_ticks_msec()+8000
 while not R._can_record(s,R.sense(s)) and Time.get_ticks_msec()<time_limit:await process_frame
 mic.clear_buffer()
 await _at_action(5)
 while s.capture>=0:await process_frame
 check(_read("tuned packet")>.035 and s.tape>=0,"actual narrow tuned radio has distinct pulses")
 if s.tape<0:return false
 g.sound.muted=true
 await _wait(.20)
 check(await _sample(.42,"mute at radio",false)<.00001,"dead silence with same still-visible packet")
 check(not voice.playing,"muting stops generator decode work")
 await _at_action(6+wanted.data[0])
 var checkpoint:Dictionary=b.snapshot()
 await press("К смене")
 var clock:float=s.clock
 await _wait(.36)
 check(not is_instance_valid(voice) and is_equal_approx(clock,s.clock),"summary stops audio and radio simulation")
 b.back()
 await process_frame
 var store:=Save.new()
 var path:="user://jobs-radio-audio-qa.dat"
 check(store.save_game(g,path)==OK,"save a live, unfinished radio shift from the street")
 var before:int=g.money
 g.work_board.contract={}
 check(store.load_game(g,path)==OK,"load unfinished shift without replacing soundtrack/config")
 DirAccess.remove_absolute(path)
 check(g.work_board.snapshot().active.shift.entry==checkpoint.active.shift.entry,"written symbol and packet survive")
 b=g.work_board
 b.hiring=C.LIST.keys() # Internal catalogue fixture, not a launch menu.
 b.open();await process_frame
 if b.screen.page!="shift":return false
 s=b.contract.shift
 for i in range(1,3):await _at_action(6+wanted.data[i])
 await _at_action(9)
 check(b.contract.is_empty() and g.money>before,"visual-only decode confirms and pays once through board")
 if not b.contract.is_empty():return false
 await press("На улицу")
 return true

func _fish_live()->bool:
 g.sound.muted=false
 await start("fish")
 if b.contract.get("id","")!="fish":return false
 var s:Dictionary=b.contract.shift
 var foley=b.screen.get_meta("fish_foley")
 var tap_bus:=AudioServer.bus_count
 AudioServer.add_bus()
 AudioServer.set_bus_name(tap_bus,&"TestFishShift")
 AudioServer.set_bus_send(tap_bus,&"SFX")
 var foley_capture:=AudioEffectCapture.new()
 AudioServer.add_bus_effect(tap_bus,foley_capture)
 foley.transient.bus=&"TestFishShift"
 foley.line.bus=&"TestFishShift"
 await _at_action(6+F.depth_for(s.species,s.level))
 await _at_action(9+s.species)
 mic.clear_buffer()
 await _at_action(0)
 check(s.phase=="wait","actual cast")
 var limit:=Time.get_ticks_msec()+8000
 while s.phase=="wait" and Time.get_ticks_msec()<limit:await process_frame
 if s.phase!="bite":return false
 await _wait(.35)
 check(_read("cast → nibbles → bite")>.06,"water contact and bite made it to the real output")
 mic.clear_buffer()
 await _at_action(1)
 limit=Time.get_ticks_msec()+17000
 while s.phase=="hook" and Time.get_ticks_msec()<limit:
  if s.distance<=1.45 and s.strain>=.18 and s.strain<=.84:
   await _at_action(5);break
  var command:=4 if s.strain>.86 else 3 if s.beat==2 and s.force>.53 and s.strain>.20 else 2
  if s.fight!=["reel","neutral","release"][command-2]:await _at_action(command)
  await process_frame
 await _wait(.52)
 check(_read("hook → changing tension → net")>.035,"reel and line are rendered in fight")
 check(s.fish==1 and s.phase=="idle","net takes only during safe tension")
 await _at_action(6+F.depth_for(s.species,s.level))
 await _at_action(9+s.species)
 await _at_action(0)
 await press("К смене")
 var t:float=s.time
 await _wait(.40)
 foley_capture.clear_buffer()
 await _sample(.45,"paused fishing master",false)
 var zero:=true
 for sample in foley_capture.get_buffer(foley_capture.get_frames_available()):
  if sample.length_squared()>1.0e-10:zero=false;break
 print("paused fish dedicated bus zero=",zero," time=",t," -> ",s.time)
 check(not is_instance_valid(foley) and zero and t==s.time,"no foley, lingering sound player or bite timer while pausing fishing")
 AudioServer.remove_bus(tap_bus)
 b.back();await process_frame
 return g.mode=="playing"

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=false;g.sound.music_muted=true;g.set_immortal(true)
 b=g.work_board
 b.hiring=C.LIST.keys() # Internal catalogue fixture, not a launch menu.
 if is_instance_valid(g.street_traffic):g.street_traffic.set_process(false);g.street_traffic.cars.clear()
 mic.buffer_length=24.
 AudioServer.add_bus_effect(0,mic)
 var success:=await _radio_live()
 check(success,"completed physical receiver task")
 if success:check(await _fish_live(),"completed physical fishing sound exercise")
 if "--audio-proof" in OS.get_cmdline_user_args() and not samples.is_empty():
  var wav=AudioStreamWAV.new()
  wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=roundi(AudioServer.get_mix_rate())
  wav.stereo=true;wav.data=samples
  wav.save_to_wav("user://jobs-radio-fish.wav")
 AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
 g.queue_free();await process_frame;await process_frame
 print("JOBS SIGNAL ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
