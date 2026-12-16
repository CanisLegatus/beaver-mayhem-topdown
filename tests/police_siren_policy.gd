extends SceneTree
## Deterministic control checks; independent real-drive PCM still exercises
## real vehicles, felony dispatch, movement, dismounting and native mixing.
const Street=preload("res://scripts/systems/street_mix.gd")
const Mix=preload("res://scripts/audio.gd")
const DT:=.04
var n:=0
var bad:=0

class Car extends Node2D:
 var dead:=false
 var drive_speed:=0.
 var vehicle_id:=""

class DispatchStub extends Node:
 var vehicle_nodes:Dictionary={}
 var state:Dictionary={"fleet":{"vehicles":{}}}

class Fixture extends Node2D:
 var player:=Node2D.new()
 var world:=Node2D.new()
 var strategy:=DispatchStub.new()
 var sound:=Mix.new()
 var mode:="playing"
 var surface_bus
 var pursuit
 var street_traffic
 var world_seed:=42
 var low_quality:=false
 func build():
  for child in [player,world,strategy,sound]:add_child(child)
  sound.attach_street(self);sound.street.set_process(false)
  sound.muted=false;sound.music_player.stop()
 func add_car(id:String,at:Vector2,task:String)->Car:
  var car:=Car.new();car.vehicle_id=id;car.position=at;world.add_child(car)
  strategy.vehicle_nodes[id]=car
  strategy.state.fleet.vehicles[id]={"status":"Traveling","task":task,"passengers":["officer"]}
  return car

func _initialize():run.call_deferred()

func _check(ok:bool,label:String)->void:
 n+=1
 if not ok:bad+=1;printerr("FAIL siren policy: ",label)

func _level(mix:Node)->void:
 mix._process(DT)

func _run_steps(mix:Node,count:int)->void:
 for i in count:_level(mix)

func run()->void:
 var f:=Fixture.new();root.add_child(f);f.build()
 var speaker=f.sound.street
 var fleet=f.strategy.state.fleet.vehicles
 var ordinary:=f.add_car("freight",Vector2(70.,0.),"supply")
 var p:=f.add_car("police-old",Vector2(276.,0.),"police:district-1")
 var second:=f.add_car("police-new",Vector2(680.,0.),"police:district-2")
 fleet[p.vehicle_id].passengers=[]
 _run_steps(speaker,12)
 _check(not speaker.siren.playing and speaker.siren_id=="","ordinary vehicle, empty dispatch and out-of-range car make no siren")
 fleet[p.vehicle_id].passengers=["officer"]
 _level(speaker)
 _check(speaker.siren.playing and speaker.siren_id==p.vehicle_id and speaker.siren.volume_db==Street.SILENCE,"actual arrival starts sound at the silence floor")
 var previous_db:float=speaker.siren.volume_db
 for i in 8:
  _level(speaker)
  _check(speaker.siren.volume_db>=previous_db and (i>=2 or speaker.siren.volume_db<Street.siren_level_db(276.,0.)-7.),"envelope rises rather than jumps")
  previous_db=speaker.siren.volume_db
 _check(is_equal_approx(speaker.siren.volume_db,Street.siren_level_db(276.,0.)) and speaker.siren.global_position==p.global_position,"near steady gain stays positional")
 _check(Street.siren_level_db(276.,0.)-(-8.-30.*276./Street.RADIUS)>8.4,"city near boost exceeds 8.4 dB")
 _check(Street.siren_level_db(510.,0.)-Street.siren_level_db(276.,0.)<-10.,"same voice still attenuates at distance")
 _check(is_equal_approx(Street.siren_level_db(510.,0.)-Street.siren_level_db(510.,1.),15.),"keeps cabin attenuation")
 _check(Street.siren_level_db(0.,0.)<=.5,"loudest possible gain capped")
 p.position+=Vector2(80.,35.)
 _level(speaker)
 _check(speaker.siren.global_position==p.global_position and speaker.siren.pitch_scale<1.,"follows the moving vehicle with the original Doppler behavior")
 second.position=Vector2(180.,0.)
 _level(speaker)
 _check(speaker.siren_id==p.vehicle_id and speaker.siren.global_position==p.global_position,"nearest handoff fades before emitter jumps")
 _run_steps(speaker,12)
 _check(speaker.siren_id==second.vehicle_id and speaker.siren.global_position==second.global_position,"single loop relocates to the new physical car")
 var loop_count:int=speaker.get_children().filter(func(node):return node is AudioStreamPlayer2D and node.stream==speaker.siren.stream).size()
 _check(loop_count==1 and speaker.siren.bus=="Ambience","one existing spatial Ambience voice")
 f.sound.muted=true
 _check(not speaker.siren.playing and speaker.siren_id=="" and speaker.siren_level==0.,"native mute resets/silences immediately")
 f.sound.muted=false;_run_steps(speaker,10)
 _check(speaker.siren.playing,"unmute can hear the same presently eligible car")
 f.mode="building";_level(speaker)
 _check(not speaker.siren.playing and speaker.siren_id=="","entering native indoor mode stops streets")
 f.mode="playing";_run_steps(speaker,10)
 second.dead=true;p.dead=true
 _run_steps(speaker,10)
 _check(not speaker.siren.playing and speaker.siren_id=="","destroyed/disappeared car expires one tail")
 var alarm_point:=Vector2(130.,0.)
 speaker.alarm_at(alarm_point)
 _check(speaker.alarm.playing and is_equal_approx(speaker.alarm.volume_db,-7.-22.*130./Street.RADIUS),"parked-car alarm gain unchanged")
 speaker._horn_at(ordinary.position)
 _check(speaker.horn.playing and speaker.horn.volume_db==-8.,"horn gain unchanged")
 var step_ok:bool=f.sound.play_sfx("step_stone")
 var feet:Array=f.sound.voices.slice(0,Mix.FOOT_VOICES)
 _check(step_ok and feet.any(func(slot):return slot.flat.playing and slot.flat.volume_db==Mix.STEP_DB.step_stone),"steps preserve their independent SFX slots and gain")
 for bus:String in ["Master","Music","SFX","Ambience"]:
  _check(is_zero_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))),"untouched "+bus+" gain")
 f.sound.muted=true
 for slot:Dictionary in f.sound.voices:
  slot.flat.stop();slot.spatial.stop()
 await create_timer(.14).timeout
 f.queue_free()
 for i in 5:await process_frame
 print("Police siren policy ",n," checks, ",bad," failures.")
 quit(1 if bad else 0)
