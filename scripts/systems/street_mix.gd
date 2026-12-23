extends Node
## A listener-local, bounded city mix. No RNG shared with the simulation.
## One stream per emitter and layer, never one per entity in the world.
const ROOT := "res://assets/audio/street/"
const STATIONS := ["radio_swing","radio_bossa","radio_glitch","radio_rock"]
const RADIUS := 660.0
const STATION_RADIUS := 390.0
const MAX_CARS := 3
const UPDATE_INTERVAL := 1.0/25.0
const SILENCE := -70.0
const BUS_CUE_RADIUS:=210.0
# Police voice only: nearer calls cut through engines without extending
# hearing range or changing ambience, car, or Master gain.
const SIREN_NEAR_GAIN_DB:=3.0
const SIREN_FAR_GAIN_DB:=-14.0
const SIREN_RADIUS:=840.0
const SIREN_ATTACK:=.31
const SIREN_RELEASE:=.27
# Timed before the doors close, leaving a short, usable exit window.
const BUS_CUE_NAMES:=["bus_door_open","bus_depart","bus_door_close"]

class Motor:
 var token:=""
 var speed:=0.0
 var distance:=0.0
 var rpm:=0.0
 var doppler:=1.0
 var load:=0.0
 var volume:=0.0
 var pos:=Vector2.ZERO
 var cabin:=0.0
 var engine:AudioStreamPlayer2D
 var tyres:AudioStreamPlayer2D

var game
var motors:Array[Motor]=[]
var radio:AudioStreamPlayer2D
var horn:AudioStreamPlayer2D
var alarm:AudioStreamPlayer2D
var siren:AudioStreamPlayer2D
var bus_cue:AudioStreamPlayer2D
var bus_cue_id:=""
var bus_cue_marks:Dictionary={}
var cabin_blend:=0.0
var transit_run:Dictionary={}
var siren_id:=""
var siren_distance:=0.0
var siren_level:=0.0
var inside_only:=false
var siren_target_db:=SILENCE
var station_car:=""
var alarm_timer:=0.0
var horn_timer:=0.0
var mix_timer:=0.0
var emphasis:=0.0
var active:=false
var clips:Dictionary={}
var session_id:=0

func setup(owner)->void:
 game=owner
 for i in MAX_CARS:
  var motor:=Motor.new()
  motor.engine=_source("engine")
  motor.tyres=_source("rolling")
  motors.append(motor)
 radio=_source("")
 # A separate music mute should apply instantly, on top of the SFX mute.
 radio.bus=&"Music"
 horn=_source("horn")
 alarm=_source("alarm")
 siren=_source("siren")
 siren.max_distance=SIREN_RADIUS*1.35
 bus_cue=_source("")
 for cue in BUS_CUE_NAMES:_stream(cue)

func _stream(cue:String)->AudioStream:
 if cue not in clips:
  var sound:=load(ROOT+cue+".ogg") as AudioStreamOggVorbis
  if sound==null:return null
  var copy:=sound.duplicate() as AudioStreamOggVorbis
  copy.loop=cue not in ["horn","alarm"] and cue not in BUS_CUE_NAMES
  clips[cue]=copy
 return clips[cue]

func _source(cue:String)->AudioStreamPlayer2D:
 var player:=AudioStreamPlayer2D.new()
 player.bus=&"Ambience"
 player.max_distance=RADIUS*1.35
 player.attenuation=.42
 player.panning_strength=1.72
 player.volume_db=SILENCE
 if not cue.is_empty():player.stream=_stream(cue)
 add_child(player)
 return player

func stop_radio()->void:
 radio.stop()
 station_car=""

func stop_street()->void:
 if not active:return
 active=false;inside_only=false
 for m in motors:
  m.token="";m.engine.stop();m.tyres.stop()
 horn.stop();alarm.stop();_stop_siren();stop_radio()
 bus_cue.stop();bus_cue_id="";transit_run={};cabin_blend=0.0
 horn_timer=0.;alarm_timer=0.;mix_timer=0.;emphasis=0.

func _audible()->bool:
 if game.sound.muted or not is_instance_valid(game.player) or not is_instance_valid(game.world):return false
 if game.mode=="transit":
  var service=game.get("surface_bus")
  return is_instance_valid(service) and not service.rider.is_empty() and is_instance_valid(service.rider.get("node"))
 return game.mode=="playing" and game.world.can_process()

func alarm_at(point:Vector2)->void:
 # Real parked-vehicle damage only. Never retrigger on every hit.
 if not _audible() or alarm_timer>0.0:return
 var distance:=point.distance_to(game.player.position)
 if distance>RADIUS:return
 active=true
 alarm_timer=4.5
 alarm.global_position=point
 alarm.volume_db=-7.-22.*distance/RADIUS
 alarm.play()

func _horn_at(point:Vector2)->void:
 horn_timer=4.0
 horn.global_position=point
 horn.volume_db=-8.-14.*cabin_blend
 horn.play()

func _interior_listener()->Vector2:
 if game.sound.muted or not is_instance_valid(game.strategy) or not game.mode in ["building","home","station"]:return Vector2.INF
 var entrance:Dictionary=game.get("indoor_entrance")
 if entrance.is_empty():return Vector2.INF
 var ride=game.get("station_pursuit") if "station_pursuit" in game else null
 if game.mode=="station" and ride!=null and ride.visited_other:return Vector2.INF
 var door:Vector2=game.strategy.state.response_door
 return entrance.get("approach",Vector2.INF) if door.is_finite() else Vector2.INF

func _process(dt:float)->void:
 var inside:=_interior_listener()
 if not _audible():
  if not inside.is_finite():stop_street();return
  # The street world stays dormant; only the real dispatched patrol voice
  # survives behind the active doorway, without radios or traffic loops.
  if not inside_only:stop_street();inside_only=true
  active=true
  mix_timer+=dt
  if mix_timer<UPDATE_INTERVAL:return
  var step:=minf(mix_timer,.14);mix_timer=0.
  var source:=_nearest_police(inside)
  _dispatch(source.point,source.id,source.distance,step,10.)
  return
 inside_only=false
 var current:int=game.world.get_instance_id()
 if current!=session_id:
  stop_street();bus_cue_marks.clear();session_id=current
 active=true
 mix_timer+=dt
 if mix_timer<UPDATE_INTERVAL:return
 var step:=minf(mix_timer,.14)
 mix_timer=0.
 horn_timer=maxf(0.,horn_timer-step)
 alarm_timer=maxf(0.,alarm_timer-step)
 emphasis=maxf(0.,emphasis-step)
 var listener:Vector2=game.player.position
 transit_run=game.surface_bus.rider if game.mode=="transit" else {}
 if not transit_run.is_empty():listener=transit_run.node.position
 var cabin_target:=0.0 if transit_run.is_empty() else .72 if transit_run.open else 1.0
 cabin_blend=move_toward(cabin_blend,cabin_target,step*3.2)
 var nearby:=_local(listener,step)
 var audible_count:=2 if game.low_quality else MAX_CARS
 if nearby.size()>audible_count:nearby.resize(audible_count)
 if not transit_run.is_empty():
  var token:String="bus:"+transit_run.id
  var assigned:=false
  for m in motors:
   if m.token==token or m.token.is_empty():assigned=true;break
  if not assigned:
   var weakest:Motor=motors[0]
   for m in motors:
    if m.engine.volume_db<weakest.engine.volume_db:weakest=m
   weakest.token="";weakest.engine.stop();weakest.tyres.stop()
 var desired:Dictionary={}
 for row:Dictionary in nearby:desired[row.id]=row
 var target:Dictionary={}
 for m in motors:
  if m.token.is_empty():continue
  if not desired.has(m.token):
   m.volume=move_toward(m.volume,0.,step*8.)
   if m.volume<=.001:
    m.engine.stop();m.tyres.stop();m.token=""
   else:
    m.engine.volume_db-=6.;m.tyres.volume_db-=6.
   continue
  var row:Dictionary=desired[m.token]
  _drive(m,row,step,false)
  desired.erase(m.token)
 for row:Dictionary in desired.values():
  for m in motors:
   if not m.token.is_empty():continue
   _drive(m,row,step,true)
   break
 if not game.sound.music_muted and game.sound.radio_level>0 and cabin_blend<.14:
  for row:Dictionary in nearby:
   if row.station<0 or row.distance>=STATION_RADIUS:continue
   if target.is_empty() or row.id==station_car:target=row
 _mix_radio(target,step)

func _add(out:Array,listener:Vector2,id:String,p:Vector2,speed:float,heavy:bool,station:=-1)->void:
 var d2:=p.distance_squared_to(listener)
 if d2>RADIUS*RADIUS:return
 var distance:=sqrt(d2)
 var rank:=distance
 for m in motors:
  if m.token==id:rank-=58.;break
 out.append({"id":id,"pos":p,"distance":distance,"rank":rank,"speed":speed,"heavy":heavy,"station":station})

static func siren_level_db(distance:float,cabin:float)->float:
 var d:=clampf(distance,0.,SIREN_RADIUS)
 # The source peaks at -8.7 dBFS. The +3 dB maximum leaves >5 dB
 # standalone channel headroom; limiter is unchanged.
 var gain:=lerpf(SIREN_NEAR_GAIN_DB,SIREN_FAR_GAIN_DB,smoothstep(0.,SIREN_RADIUS,d))
 return gain+linear_to_db(maxf(.001,1.-smoothstep(SIREN_RADIUS-75.,SIREN_RADIUS,d)))-12.*clampf(cabin,0.,1.)

func _stop_siren()->void:
 siren.stop()
 siren.volume_db=SILENCE
 siren_id="";siren_level=0.;siren_target_db=SILENCE

func _apply_siren_envelope()->void:
 var amplitude:=smoothstep(0.,1.,siren_level)
 siren.volume_db=maxf(SILENCE,siren_target_db+linear_to_db(maxf(.0001,amplitude)))

func _dispatch(point:Vector2,id:String,distance:float,step:float,occlusion:=0.)->void:
 # Exactly one siren, attached to a real response vehicle. Fade the old
 # voice before repositioning if the nearest car changes; no overlap/pop.
 if id!=siren_id and not siren_id.is_empty():
  if is_instance_valid(game.strategy):
   var previous=game.strategy.vehicle_nodes.get(siren_id)
   if is_instance_valid(previous):siren.global_position=previous.global_position
  siren_level=move_toward(siren_level,0.,step/SIREN_RELEASE)
  _apply_siren_envelope()
  if siren_level>0.:return
  _stop_siren()
 if id.is_empty():return
 if occlusion>0.:point=game.camera.get_screen_center_position()
 var nominal:=siren_level_db(distance+0.,cabin_blend)-occlusion
 if siren_id!=id or not siren.playing:
  siren_id=id;siren_distance=distance;siren.pitch_scale=1.
  siren_level=0.;siren_target_db=nominal;siren.volume_db=SILENCE
  siren.global_position=point;siren.play()
  return
 siren.global_position=point
 siren.pitch_scale=lerpf(siren.pitch_scale,clampf(1.+(siren_distance-distance)/(maxf(.001,step)*3800.),.92,1.08),minf(1.,step*11.))
 siren_distance=distance
 siren_target_db=move_toward(siren_target_db,nominal,step*110.)
 siren_level=move_toward(siren_level,1.,step/SIREN_ATTACK)
 _apply_siren_envelope()

func _nearest_police(listener:Vector2)->Dictionary:
 var nearest:=SIREN_RADIUS;var point:=Vector2.ZERO;var id:=""
 if is_instance_valid(game.strategy):
  for vehicle in game.strategy.vehicle_nodes.values():
   if not is_instance_valid(vehicle) or vehicle.dead:continue
   var record:Dictionary=game.strategy.state.fleet.vehicles.get(vehicle.vehicle_id,{})
   if record.get("status","")!="Traveling" or not str(record.get("task","")).begins_with("police:") or record.get("passengers",[]).is_empty():continue
   var d:=listener.distance_to(vehicle.position)
   if d<nearest:nearest=d;point=vehicle.position;id=vehicle.vehicle_id
 return {"point":point,"id":id,"distance":nearest}

func _local(listener:Vector2,step:float)->Array:
 var out:Array=[]
 if is_instance_valid(game.street_traffic):
  for car in game.street_traffic.cars:
   if car.pos.distance_squared_to(listener)>RADIUS*RADIUS:continue
   var channel:=posmod(hash(str(game.world_seed)+":"+str(car.token)),12)
   _add(out,listener,"car:"+str(car.token),car.pos,car.speed,car.skin==4,channel if channel<4 else -1)
   # A short complaint only after a genuine stop with the player in the lane.
   if horn_timer<=0. and car.stuck>.65 and car.stuck<1.6:
    var offset:Vector2=listener-car.pos
    var along:=offset.dot(car.direction)
    if along>0. and along<155. and absf(offset.cross(car.direction))<car.width*.5+22.:
     _horn_at(car.pos)
 if is_instance_valid(game.strategy):
  for vehicle in game.strategy.vehicle_nodes.values():
   if not is_instance_valid(vehicle) or vehicle.dead:continue
   var record:Dictionary=game.strategy.state.fleet.vehicles.get(vehicle.vehicle_id,{})
   if record.get("status","") in ["Traveling","Returning"]:
    _add(out,listener,"fleet:"+vehicle.vehicle_id,vehicle.position,vehicle.drive_speed,true)
 var police:=_nearest_police(listener)
 _dispatch(police.point,police.id,police.distance,step)
 if is_instance_valid(game.pursuit):
  for car in game.pursuit.vehicles:
   if not is_instance_valid(car) or car.dead or car.is_queued_for_deletion():continue
   _add(out,listener,"pursuit:"+str(car.get_instance_id()),car.position,-1.,true)
 # Prior saves/builds can lack the continuously running bus service.
 var service=game.get("surface_bus")
 if is_instance_valid(service):
  var audible_bus:Dictionary={}
  var nearest_door:=BUS_CUE_RADIUS
  for run:Dictionary in service.routes:
   if not is_instance_valid(run.node) or run.phase.is_empty():continue
   var point:Vector2=run.node.position
   if point.distance_squared_to(listener)>RADIUS*RADIUS:continue
   var aboard:=is_same(run,transit_run)
   # Different legs have different lengths and some have a minimum duration.
   # The derivative of the same travel curve gives actual speed, including idle.
   var ramp:float=service.Route.RAMP
   var fraction:=clampf((run.phase_clock-service.DWELL)/run.phase.seconds,0.,1.)
   var velocity:=minf(clampf(fraction/ramp,0.,1.),clampf((1.-fraction)/ramp,0.,1.))
   var speed:float=velocity*run.phase.length/(run.phase.seconds*(1.0-ramp))
   _add(out,listener,"bus:"+run.id,point,speed,true)
   var last:Dictionary=out[-1]
   last["cabin"]=cabin_blend if aboard else 0.0
   if aboard:last.rank=-1000.0
   var door_distance:=listener.distance_to(run.door)
   if (aboard or transit_run.is_empty()) and door_distance<nearest_door:
    nearest_door=door_distance;audible_bus=run
  _bus_doors(service,audible_bus,nearest_door)
 out.sort_custom(func(a,b):return a.rank<b.rank)
 return out

func _bus_doors(service,run:Dictionary,distance:float)->void:
 if run.is_empty():return
 var same_run:bool=bus_cue_id==run.id
 var position:Vector2=Vector2(run.door).lerp(game.camera.get_screen_center_position(),cabin_blend)
 if same_run and bus_cue.playing:bus_cue.global_position=position
 var clock:float=run.phase_clock
 var thresholds:=[.55,service.DWELL-1.6,service.DWELL-.55]
 for i in thresholds.size():
  if clock<float(thresholds[i]) or clock>=float(thresholds[i])+.18:continue
  # The same dwell survives exiting, boarding, skipping a stop, and muting.
  var cycle:=floori((service.clock+run.spread)/run.total)
  var stamp_key:=[cycle,run.phase.start,i]
  if bus_cue_marks.get(run.id,[])==stamp_key:return
  bus_cue_marks[run.id]=stamp_key
  bus_cue_id=run.id
  bus_cue.global_position=position
  bus_cue.stream=_stream(BUS_CUE_NAMES[i])
  bus_cue.pitch_scale=1.0
  bus_cue.volume_db=lerpf(-9.-12.*distance/BUS_CUE_RADIUS,-11.0,cabin_blend)
  bus_cue.play()
  return

func _drive(m:Motor,row:Dictionary,dt:float,fresh:bool)->void:
 var speed:float=row.speed
 if speed<0.:speed=0. if fresh else minf(340.,m.pos.distance_to(row.pos)/dt)
 var moving:=clampf(speed/215.,0.,1.45)
 if fresh:
  m.token=row.id;m.speed=speed;m.distance=row.distance
  m.rpm=moving;m.doppler=1.;m.load=0.;m.volume=0.;m.cabin=0.
 var cabin:float=row.get("cabin",0.)
 m.cabin=move_toward(m.cabin,cabin,dt*4.5)
 var closing:=clampf((m.distance-float(row.distance))/dt,-360.,360.)*(1.-m.cabin)
 m.doppler=lerpf(m.doppler,clampf(1.+closing/3800.,.92,1.08),minf(1.,dt*11.))
 var throttle:=clampf((speed-m.speed)/(dt*100.),-.60,1.)
 m.load=lerpf(m.load,throttle,minf(1.,dt*5.))
 m.rpm=lerpf(m.rpm,moving,minf(1.,dt*6.))
 m.pos=row.pos;m.distance=row.distance;m.speed=speed
 m.volume=move_toward(m.volume,1.,dt*6.)
 var tone:=.87 if row.heavy else 1.+(posmod(m.token.hash(),11)-5)*.021
 var falloff:=linear_to_db(maxf(.0003,m.volume*pow(1.-m.distance/RADIUS,1.5)))
 var level:=lerpf(falloff-14.*cabin_blend,0.0,m.cabin)-(3.5 if emphasis>0. else 0.)
 # Do not replace the street loop with a cabin loop or seek on boarding.
 # Bring the same assigned motor towards the head and soften the tones.
 var source_pos:=m.pos
 if m.cabin>0.0:source_pos=m.pos.lerp(game.camera.get_screen_center_position(),m.cabin)
 m.engine.global_position=source_pos
 m.engine.pitch_scale=clampf((.89+m.rpm*.66+m.load*.25)*tone*m.doppler*(1.-.055*m.cabin),.67,2.24)
 m.engine.volume_db=-14.+level+moving*3.0+m.load*3.2
 if not m.engine.playing:m.engine.play(fposmod(float(m.token.hash())*.013,m.engine.stream.get_length()))
 m.tyres.global_position=source_pos
 if moving>.035:
  m.tyres.pitch_scale=(.77+.34*moving)*m.doppler
  m.tyres.volume_db=-14.+level+linear_to_db(moving)-5.*m.cabin
  if not m.tyres.playing:m.tyres.play()
 elif m.tyres.playing:m.tyres.stop()

func _mix_radio(target:Dictionary,dt:float)->void:
 if game.sound.music_muted or game.sound.radio_level==0:
  if not station_car.is_empty():stop_radio()
  return
 if not station_car.is_empty() and target.get("id","")!=station_car:
  radio.volume_db=move_toward(radio.volume_db,SILENCE,dt*240.)
  if radio.volume_db<=-56.:radio.stop();station_car=""
 elif not target.is_empty():
  for m in motors:
   if m.token!=target.id:continue
   radio.global_position=m.pos
   radio.pitch_scale=m.doppler
   if station_car!=m.token:
    station_car=m.token
    radio.stream=_stream(STATIONS[target.station])
    radio.volume_db=SILENCE
    radio.play(fposmod(float(m.token.hash())*.37+game.elapsed,radio.stream.get_length()))
   var nearness:=1.-smoothstep(34.,STATION_RADIUS,m.distance)
   var level:float=nearness*game.sound.radio_level*.01
   var db:float=-5.0+linear_to_db(maxf(.0001,level))-(6.0 if emphasis>0. or horn.playing or alarm.playing or siren.playing else 0.)
   radio.volume_db=move_toward(radio.volume_db,db,dt*175.)
   break
