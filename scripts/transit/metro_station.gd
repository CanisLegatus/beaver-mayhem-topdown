extends Control
const MenuStyle=preload("res://scripts/systems/service_menu_style.gd")
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
## The station, passenger, car and camera share one continuous 3D space.
## Only the platform outside the windows changes when the car is underground.
signal metro_exited(stop:Dictionary)
signal closed
const FARE:=8
const Plan=preload("res://scripts/transit/metro_services.gd")
const Observed=preload("res://scripts/transit/metro_observation.gd")
const Link=preload("res://scripts/transit/metro_interchange.gd")
var services_plan:=Plan.new()
var hall_clocks:Dictionary={}
var operator_id:=""
var run_id:=""
var terminal_reason:=""
var terminal_id:=""
var terminal_name:=""
var hall_origin:=0.
var handover_count:=0
const Track=preload("res://scripts/transit/metro_double_track.gd")
const Direct=preload("res://scripts/transit/metro_direct_link.gd")
const Express=preload("res://scripts/transit/metro_express_spec.gd")
const RailClock=preload("res://scripts/transit/metro_track_service.gd")
const MetroPA=preload("res://scripts/transit/metro_pa.gd")
const MetroMap=preload("res://scripts/transit/metro_map.gd")
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const PLATFORM_Y:=-6.4
const is_bus:=false
const BOARD_X:=0.0
const MARKS:=[-5.0,0.0,5.0]
const PALE:=Color("#e4d8bd")
const ICONS:=[preload("res://assets/civilian_beaver.png"),preload("res://assets/district_frontier/beaver_resident.png"),preload("res://assets/civilian_cook.png")]
const OctantArt=preload("res://scripts/visual/octant_art.gd")
const StationDirection=preload("res://scripts/interiors/station_actor_view.gd")
const CrowdProfile=preload("res://scripts/strategy/civilian_crowd_profile.gd")
const ICON_KEYS:=["civilian_beaver","district_frontier/beaver_resident","civilian_cook"]
var cashier:Sprite3D
var game
var station_resident=preload("res://scripts/social_dialogue/metro_courier.gd").new()
var station_name:=""
var current_stop:Dictionary={}
var next_stop:Dictionary={}
var services:Array[Dictionary]=[]
var line:Dictionary={}
var direction:=1
var track_side:=0
var leg_side:=0
var rail_clocks:Array=[RailClock.new(),RailClock.new()]
var service_revision:=-1
var hud_context:=-1
var hud_wait:=0.
var clock_epoch:=0.
var neighbouring_roll:AudioStreamPlayer3D
var tunnel_audio:AudioStreamPlayer3D
var cabin_vent:AudioStreamPlayer3D
var tunnel_blend:=0.
var electric_power:AudioStreamPlayer3D
var body_rattle:AudioStreamPlayer3D
const BRAKE_TAIL:=4.0
var idle_scene:=false
var has_direct_link:=false
var in_direct_link:=false
var direct_terminal:=""
var departure_number:=0
var leg_seconds:=0.0
var leg_span:=Express.LOCAL_SCENE_METRES
var service_card:Dictionary={}
var travel:=0.0
var moving:=false
var closing:=false
var rolling:AudioStreamPlayer3D
var motor:AudioStreamPlayer3D
var curves:AudioStreamPlayer3D
var passengers:AudioStreamPlayer3D
var station_signs:Array[Label3D]=[]
var ride_speed:=0.0
var gallery=preload("res://scripts/transit/metro_gallery.gd").new()
var arriving:=false
var ticket:=false
var gate_used:=false
var reached_train:=false
var wait_left:=0.0
var dwell_left:=0.0
var train_open:=false
var door_slide:=0.0
var leaving:=0.0
var boarding:=false
var active:=true
var pose:=Vector2(0,-5.7)
var yaw:=PI
var pitch:=-.045
var phase:=0.0
var camera:Camera3D
var feedback
var root_3d:Node3D
var train:Node3D
var headlights:Array[OmniLight3D]=[]
var doors:Array[Node3D]=[]
var steps:Array[MeshInstance3D]=[]
var legacy_entrance: Node3D
var legacy_platform_trim: Node3D
var track_shell: Node3D
var concourse_hardware: Node3D
var entry_lights: Array[OmniLight3D] = []
var gate_fin:MeshInstance3D
var audio
var offer_cue:=false
var brake_cue:=false
var one_shots:Array[AudioStreamPlayer3D]=[]
var cabin_acoustics:=0.0
var announcer:=MetroPA.new()
var escalator_audio:AudioStreamPlayer3D
var platform_audio:AudioStreamPlayer3D
var chatter_audio:AudioStreamPlayer3D
var mats:Dictionary={}
var hud_title:Label
var route_hint:Label
var status:Label
var action:Button
# A Godot Button normally sees an emulated mouse for the first touch only.
# Capture annex controls natively so a walking finger never swallows a tap.
var door_action_index:=-1
var door_touch_id:=-1
var door_touch_target:=-1
var map_button:Button
var metro_map:Control
var door_notice:Label
var stick_id:=-1
var look_id:=-1
var stick_start:=Vector2.ZERO
var stick:=Vector2.ZERO
var mouse_look:=false

func setup(owner,stop:Dictionary)->void:
 game=owner
 current_stop=stop
 station_name=str(stop.name)
 services_plan.snapshot(game)
 _collect_lines()
 # Arrivals run during the ticket purchase and descent, not when triggered
 # by crossing a particular spot on the platform.
 var clock:float=game.strategy.state.time
 clock_epoch=clock
 departure_number=floori(clock/48.)
 wait_left=fposmod(28.-clock,48.)
 _select_service()
 _reset_local_rails(departure_number,wait_left)
 if services_plan.enabled and game.has_meta(Observed.KEY):
  var projection=game.get_meta(Observed.KEY)
  var same:Dictionary=projection.take_station(game,current_stop.id)
  if not same.is_empty():
   hall_clocks=same;rail_clocks=hall_clocks[services_plan.hall_id()]

func _collect_lines()->void:
 services.clear()
 if services_plan.enabled:
  hall_clocks.clear()
  services_plan.platforms(current_stop.id,str(line.get("id","")))
  services.assign(services_plan.halls)
  direct_terminal=""
  has_direct_link=false
  return
 direct_terminal=""
 for row in game.transit_network.lines:
  if row.mode!="metro" or current_stop.id not in row.stop_ids:continue
  services.append(row)
  if Express.is_express(row):
   var other_id:String=row.stop_ids.front() if current_stop.id==row.stop_ids.back() else row.stop_ids.back()
   direct_terminal=str(game.transit_network.stop(other_id).get("name",""))
 has_direct_link=not direct_terminal.is_empty()

func _select_service()->void:
 if services.is_empty():
  line={};next_stop={}
  return
 if services_plan.enabled:
  line=services_plan.halls[services_plan.hall]
  direction=-1 if Plan.neighbour(line,current_stop.id,1).is_empty() else 1
  operator_id=services_plan.owners[current_stop.id]
  _next_leg()
  track_side=Track.rail(direction)
  leg_side=track_side
  return
 var service:=_service_option(departure_number)
 line=service.row
 direction=service.dir
 _next_leg()
 track_side=Track.rail(direction)
 leg_side=track_side

func _service_option(number:int)->Dictionary:
 if services.is_empty():return {}
 var row:Dictionary=services[posmod(number,services.size())]
 var ids:Array=row.stop_ids
 var index:=ids.find(current_stop.id)
 if index<0 or ids.size()<2:return {}
 var dir:=1 if floori(float(number)/float(services.size()))%2==0 else -1
 if index==0:dir=1
 if index==ids.size()-1:dir=-1
 var terminal:Dictionary=game.transit_network.stop(ids.back() if dir>0 else ids.front())
 return {"row":row,"dir":dir,"terminal":str(terminal.get("name","")),"number":number,"line":str(row.id)}

func _rail_options(side:int)->Array[Dictionary]:
 var output:Array[Dictionary]=[]
 var dir:=1 if side==0 else -1
 if services_plan.enabled:
  return services_plan.options(services_plan.halls[services_plan.hall],current_stop.id,dir)
 for row:Dictionary in services:
  var ids:Array=row.stop_ids
  var index:=ids.find(current_stop.id)
  if index<0 or index+dir<0 or index+dir>=ids.size():continue
  var terminal:Dictionary=game.transit_network.stop(ids.back() if dir>0 else ids.front())
  output.append({"row":row,"dir":dir,"terminal":str(terminal.get("name","")),"line":str(row.id)})
 return output

func _track_offer(side:int)->String:
 var offer:Dictionary=rail_clocks[side].current
 if offer.is_empty():return "ВЫСАДКА"
 if offer.get("alight_only",false):return "КОНЕЧНАЯ · ВЫСАДКА"
 if services_plan.enabled:return "%s · %s → %s"%[offer.row.name,Plan.operator_name(offer.operator_id),offer.terminal]
 return "%s → %s"%[offer.row.name,offer.terminal]

func _reset_local_rails(number:int,wait:float)->void:
 if services_plan.enabled:
  hall_clocks=Observed.clocks_for(services_plan,current_stop.id,clock_epoch,number,wait,phase)
  rail_clocks=hall_clocks[services_plan.hall_id()]
  service_revision=-1
  return
 for side in 2:
  var rows:=_rail_options(side)
  if rows.size()==2 and Express.is_express(rows[0].row)!=Express.is_express(rows[1].row):
   if not Express.is_express(rows[0].row):rows.reverse()
   rail_clocks[side].setup_mix(rows,clock_epoch+phase)
  else:
   var offset:=maxf(.4,wait) if side==0 else fposmod(wait+17.,38.)+.3
   rail_clocks[side].setup(rows,number,offset)
 service_revision=-1

func _change_hall(sign_x:int)->void:
 # Shift the station-local frame behind two opaque elbows. Neither the
 # camera nor the pedestrian changes world position. Both platform clocks
 # were already running independently during the transfer walk.
 services_plan.hall+=sign_x
 var shift:=float(sign_x)*Link.STEP
 pose.x-=shift
 gallery.origin+=shift
 hall_origin+=shift
 gallery.platform.position.x=gallery.origin
 gallery.vault_index=-10000
 rail_clocks=hall_clocks[services_plan.hall_id()]
 service_revision=-1
 gallery.lane_offer_revision.fill(-1)
 gallery.link.update(services_plan)
 gallery.refresh_portals()
 gallery.riders.change_hall(self,sign_x)
 handover_count+=1
 hud_context=-1

func _express_notice()->String:
 if game.level.model.generation!=Express.GENERATION:return ""
 for side in 2:
  var offer:Dictionary=rail_clocks[side].express_offer()
  if offer.is_empty():continue
  var eta:=ceili(offer.seconds)
  var timing:="у платформы" if eta==0 else "через %d с"%eta
  return "Экспресс · путь %d → %s · %s"%[side+1,offer.terminal,timing]
 return ""

func _adopt_alighting()->void:
 var ids:Array=line.stop_ids
 var alight_only:=Track.rail(direction)!=track_side
 var terminal:=str(game.transit_network.stop(ids.back() if direction>0 else ids.front()).get("name",""))
 var option:={"row":line,"dir":direction,"terminal":terminal,"line":str(line.id),"alight_only":alight_only}
 if services_plan.enabled:
  option=services_plan.offer(line,current_stop.id,direction,operator_id,alight_only)
  option.run_id=run_id
  option.arrival_reason=terminal_reason
 rail_clocks[track_side].adopt_open(option,dwell_left,door_slide)
 service_revision=rail_clocks[track_side].revision

func _step_rail(pair:Array,side:int,dt:float,hold:bool)->String:
 if services_plan.enabled:return Observed.step_pair(pair,side,dt,hold)
 return pair[side].step(dt,hold,not pair[1-side].pocket.is_empty())

func _idle_service(dt:float)->void:
 var side:=track_side if not in_direct_link and Track.gap(pose,track_side) else Track.side_at(pose)
 var focus=rail_clocks[side]
 var far=rail_clocks[1-side]
 var sound_key:String=_step_rail(rail_clocks,side,dt,(not in_direct_link and Track.gap(pose,side)) or gallery.riders.doorway_busy(side))
 var far_cue:String=_step_rail(rail_clocks,1-side,dt,gallery.riders.doorway_busy(1-side))
 var old_side:=track_side
 track_side=side
 var chosen:Dictionary=focus.current
 if old_side!=side or service_revision!=focus.revision:
  service_revision=focus.revision
  if old_side!=side:gallery.riders.switch_service(self,old_side)
  if not chosen.is_empty():
   line=chosen.row;direction=chosen.dir;departure_number=focus.ordinal*2+side
   if services_plan.enabled:
    operator_id=chosen.operator_id
    run_id=chosen.run_id
    terminal_reason=chosen.get("arrival_reason","frontier" if chosen.alight_only else "")
   _next_leg()
  elif services_plan.enabled:
   line=services_plan.halls[services_plan.hall]
   operator_id=services_plan.owners[current_stop.id]
   run_id="";terminal_reason=""
   direction=-1 if side==0 else 1
   _next_leg()
 # Keep the ticket/diagram valid even on a terminal side with no departing
 # train; never render/open an imaginary vehicle there.
 train_open=focus.stage==1 and not chosen.is_empty()
 closing=focus.stage==2 and not chosen.is_empty()
 reached_train=train_open or closing
 wait_left=focus.wait_left
 dwell_left=focus.dwell_left
 leaving=focus.tail
 door_slide=focus.slide
 train.visible=focus.visible()
 train.position.x=focus.offset()
 gallery.position_train()
 gallery.show_other(side,far)
 if gallery.other.visible and not far_cue.is_empty():_cue(far_cue,gallery.other)
 if not sound_key.is_empty():_cue(sound_key)

func _next_leg()->void:
 var ids:Array=line.stop_ids
 var i:=ids.find(current_stop.id)
 if services_plan.enabled:
  if Plan.neighbour(line,current_stop.id,direction).is_empty():direction=-direction
  next_stop=game.transit_network.stop(Plan.neighbour(line,current_stop.id,direction))
  var limit:=services_plan.endpoint(line,current_stop.id,direction,operator_id)
  terminal_id=limit.terminal_id
  terminal_name=limit.terminal
 else:
  if i==0:direction=1
  if i==ids.size()-1:direction=-1
  next_stop=game.transit_network.stop(ids[i+direction])
 service_card=game.transit_network.metro_service_card(current_stop.id,next_stop.id,line.id)
 if not service_card.is_empty():
  leg_span=service_card.scene_metres;leg_seconds=service_card.seconds
 else:
  var route:Dictionary=game.transit_network.itinerary(current_stop.id,next_stop.id)
  leg_span=Express.LOCAL_SCENE_METRES
  leg_seconds=maxf(34.,route.get("seconds",34.))

func _cue(key:String,source:Node3D=null)->void:
 if is_instance_valid(audio) and not game.sound.muted:
  # Cues move with this very carriage; keep the recording through the door
  # crossing, never restart an "inside" copy of it.
  one_shots=one_shots.filter(func(voice):return is_instance_valid(voice))
  var consist:=operator_id
  if source!=null:consist=str(rail_clocks[1-track_side].current.get("operator_id",""))
  var recording:String=audio.service_recording(consist,key)
  var db:float={"brake":-1.6,"approach":-3.5,"departure":-4.8}.get(key,-10.)
  if consist=="spacex" and key in ["approach","departure"]:return # real drive envelope, not a second start cue
  if recording=="electric_brake":db=-9.2
  elif key=="brake" and consist in ["","neutral","outcast"]:db=-.6
  var car:=train if source==null else source
  var rail:=key in ["brake","approach","departure"]
  var lateral:=0.0
  if services_plan.enabled and is_instance_valid(camera) and source==null and boarding:
   lateral=clampf(car.to_local(camera.global_position).x,-20.,20.)
  if source!=null:db-=4.6
  var source_at:=Vector3(lateral,-.28 if rail else .95,-1.7)
  var voice:AudioStreamPlayer3D=audio.play_at(recording,source_at,db,76. if rail else 31.,car)
  if is_instance_valid(voice):
   if rail:
    voice.unit_size=8.5 if source==null else 6.0
    voice.attenuation_filter_cutoff_hz=5300. if key=="brake" else 3600.
   elif source!=null:voice.unit_size=6.5 # a bank of doors, not a point emitter inside the listener
   voice.set_meta("metro_cue",key)
   voice.set_meta("metro_recording",recording)
   voice.set_meta("metro_operator",consist)
   one_shots.append(voice)

func _arrive()->void:
 if moving:
  if track_side!=leg_side:
   if boarding:
    pose=Track.surface(Track.canonical(pose,track_side),leg_side)
    yaw=wrapf(yaw+Track.heading(leg_side)-Track.heading(track_side),-PI,PI)
   var previous_track:=track_side
   track_side=leg_side
   gallery.riders.arriving_track(self,previous_track,track_side)
  current_stop=next_stop
  station_name=str(current_stop.name)
  for label in station_signs:label.text=station_name
  if services_plan.enabled:
   terminal_reason=""
   if services_plan.owners[current_stop.id]!=operator_id:terminal_reason="frontier"
   elif Plan.neighbour(line,current_stop.id,direction).is_empty():terminal_reason="end"
   if not terminal_reason.is_empty():
    direction=-direction
  _collect_lines()
  _next_leg()
  var cadence:=fposmod(28.-(clock_epoch+phase)+posmod(current_stop.id.hash(),23),48.)
  _reset_local_rails(departure_number,cadence)
  if services_plan.enabled:
   gallery.link.update(services_plan)
   var offer:=services_plan.offer(line,current_stop.id,direction,operator_id,not terminal_reason.is_empty())
   offer.run_id=run_id;offer.arrival_reason=terminal_reason
   rail_clocks[track_side].adopt_open(offer,RailClock.DWELL,0.)
   gallery.lane_offer_revision.fill(-1)
  gallery.refresh_portals()
  gallery.riders.flow.refresh_destinations(self)
 moving=false;travel=0.;ride_speed=0.
 reached_train=true;train_open=true;dwell_left=14.0
 wait_left=0.;train.position.x=0.
 _cue("door_open")

func _service(dt:float)->void:
 idle_scene=not boarding and not moving
 if not moving and hall_clocks.size()>1:
  for hall in hall_clocks:
   if hall==services_plan.hall_id():continue
   for side in 2:_step_rail(hall_clocks[hall],side,dt,false)
 if idle_scene:
  _idle_service(dt)
  return
 if line.is_empty():train.hide();return
 # The other local service keeps going until the player actually leaves.
 if not moving:
  var other=rail_clocks[1-track_side]
  var other_cue:String=_step_rail(rail_clocks,1-track_side,dt,gallery.riders.doorway_busy(1-track_side))
  gallery.show_other(track_side,other)
  if gallery.other.visible and not other_cue.is_empty():_cue(other_cue,gallery.other)
 else:gallery.hide_other()
 var offset:=0.
 if train_open:
  dwell_left-=dt
  # The train must never leave with someone trapped between the leaves.
  if dwell_left<=0. and not Track.gap(pose,track_side) and not gallery.riders.doorway_busy(track_side):
   train_open=false;closing=true;_cue("door_close")
 elif closing:
  if door_slide<=.001:
   closing=false;reached_train=false;_cue("departure")
   if boarding:
    leg_side=Track.rail(direction)
    if leg_side!=track_side:leg_seconds+=32. if services_plan.enabled else 16.
    moving=true;travel=0.;brake_cue=false
    terminal_reason=""
   else:
    leaving=6.;wait_left=27.;offer_cue=false;brake_cue=false
 elif moving:
  travel=minf(leg_seconds,travel+dt)
  var t:=travel/leg_seconds
  ride_speed=sin(t*PI)
  if t>.5 and leg_seconds-travel<=BRAKE_TAIL and not brake_cue:
   brake_cue=true;_cue("brake")
  if travel>=leg_seconds:_arrive();offset=0.
 elif leaving>0.:
  leaving=maxf(0.,leaving-dt)
  offset=-45.*pow((6.-leaving)/6.,2.)
  if leaving<=0.:
   departure_number+=1;_select_service()
 else:
  wait_left=maxf(0.,wait_left-dt)
  offset=45.*smoothstep(0.,8.,wait_left)
  if wait_left<=12. and not offer_cue:
   offer_cue=true;_cue("approach")
  if wait_left<=BRAKE_TAIL and not brake_cue:
   brake_cue=true;_cue("brake")
  if wait_left<=0.:_arrive()
 train.visible=boarding or closing or train_open or leaving>0. or wait_left<8.
 train.position.x=offset
 gallery.position_train()

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 var vp:=SubViewport.new()
 vp.own_world_3d=true;vp.audio_listener_enable_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 vp.msaa_3d=Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
 add_child(vp)
 var wrap:=SceneResolution.texture_surface(self,vp)
 wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 root_3d=Node3D.new();vp.add_child(root_3d)
 var world:=WorldEnvironment.new()
 var env:=Environment.new()
 env.background_mode=Environment.BG_COLOR;env.background_color=Color("#101313")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#cfcbba");env.ambient_light_energy=.39
 world.environment=env;root_3d.add_child(world)
 _build()
 for node in root_3d.get_children():
  if node is Label3D and node.text==station_name:station_signs.append(node)
 camera=Camera3D.new();camera.fov=71.0;camera.near=.04;camera.far=108
 root_3d.add_child(camera);camera.current=true
 var script:=load("res://scripts/transit/metro_audio.gd") as GDScript if ResourceLoader.exists("res://scripts/transit/metro_audio.gd") else null
 if script!=null and script.can_instantiate():
  audio=script.new();root_3d.add_child(audio)
  audio.warm_station_cues()
  if audio.has_method("loop_at"):
   rolling=audio.loop_at("rolling",Vector3(1,-.28,0),-2.5,50.,train)
   motor=audio.loop_at("traction",Vector3(1,-.24,0),-6.5,38.,train)
   curves=audio.loop_at("curve",Vector3(0,-.28,-.8),-12.5,31.,train)
   passengers=audio.loop_at("crowd",Vector3(1,1.3,1.6),-16.,17.,train)
   tunnel_audio=audio.loop_at("tunnel_air",Vector3(3.,.22,2.7),-13.,26.,train)
   cabin_vent=audio.loop_at("cabin_air",Vector3(-1.,2.15,1.55),-18.,16.,train)
   electric_power=audio.loop_at("electric_power",Vector3(.0,-.24,-.80),-9.0,52.,train)
   body_rattle=audio.loop_at("body_rattle",Vector3(.3,1.28,-1.62),-5.0,23.,train)
   body_rattle.unit_size=3.0
   electric_power.unit_size=4.8
   rolling.unit_size=5.0
   motor.unit_size=4.2
   curves.unit_size=3.8
   escalator_audio=audio.call("loop_at","escalator",Vector3(0,-2.0,10),-20.0,11.0)
   platform_audio=audio.call("loop_at","platform",Vector3(0,-4.8,23),-14.0,23.0)
   chatter_audio=audio.call("loop_at","crowd",Vector3(1,-5.1,21),-14.0,11.0)
 gallery.install(self,env)
 if is_instance_valid(audio) and audio.has_method("loop_at"):
  neighbouring_roll=audio.loop_at("rolling",Vector3(0,-.24,0),-14.,58.,gallery.other)
  neighbouring_roll.unit_size=5.
 announcer.setup(train,game.transit_network.stops)
 _hud()
 feedback=preload("res://scripts/interiors/metro_feedback.gd").new();feedback.mount(self)
 station_resident.mount(self)
 if not line.is_empty():
  metro_map.install_sign(game.transit_network,gallery.platform,Vector3(-4.42,PLATFORM_Y+2.01,17.92),0.,3.35)
  metro_map.install_sign(game.transit_network,gallery.platform,Vector3(4.42,PLATFORM_Y+2.01,Track.MIRROR-17.92),PI,3.35)
  metro_map.install_sign(game.transit_network,train,Vector3(-2.5,1.925,1.775) if services_plan.enabled else Vector3(-2.5,1.98,2.067),PI,1.49)
 _advance(0.0)

func _mat(c:String,emission:float=0.0)->StandardMaterial3D:
 var k:="%s/%s"%[c,emission]
 if not mats.has(k):
  var m:=StandardMaterial3D.new()
  m.albedo_color=Color(c);m.roughness=.66
  if emission>0.0:m.emission_enabled=true;m.emission=Color(c);m.emission_energy_multiplier=emission
  mats[k]=m
 return mats[k]

func _box(p:Vector3,s:Vector3,c:String,emission:float=0.0,parent:Node3D=null)->MeshInstance3D:
 var n:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=s
 n.mesh=mesh;n.material_override=_mat(c,emission)
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 (root_3d if parent==null else parent).add_child(n)
 n.position=p
 return n

func _sign(words:String,p:Vector3,size:float,heading:float=PI,parent:Node3D=null)->Label3D:
 var l:=Label3D.new()
 l.text=words;l.font=FONT;l.font_size=56;l.pixel_size=size;l.modulate=PALE
 l.outline_size=5;l.outline_modulate=Color("#172022")
 (root_3d if parent==null else parent).add_child(l)
 l.position=p;l.rotation.y=heading
 return l

func _light(p:Vector3,tint:String,energy:float,radius:float,parent:Node3D=null)->OmniLight3D:
 var l:=OmniLight3D.new()
 l.light_color=Color(tint);l.light_energy=energy;l.omni_range=radius
 l.omni_attenuation=1.35
 (root_3d if parent==null else parent).add_child(l);l.position=p
 return l

func _beaver(p:Vector3,index:int,parent:Node3D=null)->Sprite3D:
 var n:=Sprite3D.new()
 var key:String=ICON_KEYS[index%ICON_KEYS.size()]
 n.texture=OctantArt.texture(key,0,0) if OctantArt.animated(key) else ICONS[index%ICONS.size()];n.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
 n.pixel_size=1.40/(OctantArt.CONTENT if OctantArt.animated(key) else maxf(1.0,n.texture.get_height()));n.shaded=true;n.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
 n.modulate=[Color("#dac9ab"),Color("#c1d9c7"),Color("#daba9c")][index%3]
 (root_3d if parent==null else parent).add_child(n);n.position=p
 return n

func static_actor_view(n:Sprite3D,key:String,heading:=Vector3(0.,0.,1.))->void:
 if not is_instance_valid(n) or not is_instance_valid(camera) or not OctantArt.animated(key):return
 var dir:=StationDirection.sector(heading,camera.global_position-n.global_position,int(n.get_meta("octant_sector",-1)))
 if int(n.get_meta("octant_sector",-1))==dir and str(n.get_meta("octant_key",""))==key:return
 n.texture=OctantArt.texture(key,dir,0);n.pixel_size=1.40/OctantArt.CONTENT
 n.flip_h=dir>4;n.modulate=Color.WHITE
 n.set_meta("octant_sector",dir);n.set_meta("octant_key",key)

func _build()->void:
 legacy_entrance = Node3D.new()
 legacy_entrance.name = "LegacyConcourseTrim"
 root_3d.add_child(legacy_entrance)
 legacy_platform_trim = Node3D.new()
 legacy_platform_trim.name = "LegacyPlatformTrim"
 root_3d.add_child(legacy_platform_trim)
 track_shell = Node3D.new()
 track_shell.name = "StationShellClearance"
 root_3d.add_child(track_shell)
 concourse_hardware=Node3D.new()
 concourse_hardware.name="TicketAndFareCasings"
 root_3d.add_child(concourse_hardware)
 # Street-level concourse with visible entrance, cashier and fare line.
 _box(Vector3(0,-.12,-2.0),Vector3(10.2,.24,12.0),"5b5650",0.,track_shell)
 _box(Vector3(0,3.8,-2.0),Vector3(10.2,.24,12.0),"242724",0.,legacy_entrance)
 for x in [-5.0,5.0]:
  _box(Vector3(x,1.8,-2),Vector3(.32,3.7,12.0),"686559",0.,legacy_entrance)
  _box(Vector3(x*.97,.45,-2),Vector3(.12,.9,12.0),"373d3b",0.,legacy_entrance)
 # Retain the native finish. Recess the existing street exit into a blind
 # return: a resident walks out of sight before the outside-world boundary.
 for x in [-3.11,3.11]:_box(Vector3(x,1.8,-7.65),Vector3(3.78,3.8,.22),"3b403d",0.,track_shell)
 _box(Vector3(0,3.17,-7.65),Vector3(2.44,1.06,.22),"3b403d",0.,track_shell)
 _box(Vector3(1.70,-.12,-9.13),Vector3(5.84,.24,3.14),"5b5650",0.,track_shell)
 _box(Vector3(1.70,2.74,-9.13),Vector3(5.84,.22,3.14),"242724",0.,track_shell)
 _box(Vector3(-1.28,1.32,-9.1),Vector3(.14,2.64,3.10),"686559",0.,track_shell)
 _box(Vector3(1.28,1.32,-8.36),Vector3(.14,2.64,1.56),"686559",0.,track_shell)
 _box(Vector3(2.99,1.32,-9.08),Vector3(3.4,2.64,.13),"686559",0.,track_shell)
 _box(Vector3(1.70,1.32,-10.65),Vector3(5.84,2.64,.14),"686559",0.,track_shell)
 _box(Vector3(4.60,1.32,-9.85),Vector3(.14,2.64,1.63),"373d3b",0.,track_shell)
 _sign("↑  ВЫХОД В ГОРОД",Vector3(0,2.64,-7.44),.004,0)
 for z in range(-6,4,3):
  _box(Vector3(0,3.60,z),Vector3(3.2,.13,.24),"b6c8c0",.78,legacy_entrance)
  entry_lights.append(_light(Vector3(0,3.35,z),"d0ddd1",1.17,6.0))
 for z in range(-7,4):
  _box(Vector3(0,.004,z),Vector3(9.75,.008,.024),"352f2d",0.,legacy_entrance)
 for x in range(-4,5):
  _box(Vector3(x,.004,-2),Vector3(.022,.008,11.0),"352f2d",0.,legacy_entrance)
 _box(Vector3(-3.55,.53,-2.45),Vector3(2.35,1.05,1.27),"3d5a5a",0.,concourse_hardware)
 _box(Vector3(-3.55,1.08,-1.92),Vector3(2.46,.12,.43),"eee0b0",0.,concourse_hardware)
 _box(Vector3(-3.55,2.21,-2.44),Vector3(2.45,.31,1.37),"334a47",0.,concourse_hardware)
 _box(Vector3(-4.65,1.56,-2.44),Vector3(.11,1.12,1.27),"334a47",0.,concourse_hardware)
 _box(Vector3(-2.44,1.56,-2.44),Vector3(.11,1.12,1.27),"334a47",0.,concourse_hardware)
 var cash_sign:=_sign("КАССА",Vector3(-3.55,2.22,-1.69),.0035,0)
 cash_sign.double_sided=false
 cashier=_beaver(Vector3(-3.55,1.48,-2.56),2)
 _light(Vector3(-3.55,1.93,-2.40),"ffd59a",.78,2.5)
 for x in [-4.16,4.16]:
  _box(Vector3(x,.60,2.32),Vector3(1.47,1.20,.30),"535956",0.,concourse_hardware)
 for x in [-1.52,1.52]:
  _box(Vector3(x,.68,2.32),Vector3(.63,1.35,1.03),"324249",0.,concourse_hardware)
  _box(Vector3(x,1.38,1.96),Vector3(.25,.035,.23),"748d82",.56)
 gate_fin=_box(Vector3(0,.91,2.38),Vector3(2.55,.55,.09),"77938c",.15)
 var down_sign:=_sign("ПЛАТФОРМА  ↓",Vector3(0,2.66,3.26),.004)
 var up_sign:=_sign("↑  ВЫХОД",Vector3(0,2.44,2.41),.003,0)
 down_sign.double_sided=false;up_sign.double_sided=false
 # Continuous inclined shaft: visible moving steps and fixed handrails.
 var shaft_len:=sqrt(pow(12.0,2)+pow(6.4,2))
 var covering:=_box(Vector3(0,.52,10),Vector3(4.87,.17,shaft_len+.26),"344144",0.,legacy_entrance)
 covering.rotation.x=atan2(6.4,12.0)
 var backing:=_box(Vector3(0,-3.48,10),Vector3(4.48,.13,shaft_len+.23),"535043",0.,legacy_entrance)
 backing.rotation.x=atan2(6.4,12.0)
 for x in [-2.32,2.32]:
  var wall:=_box(Vector3(x,-1.55,10),Vector3(.30,3.7,shaft_len+.3),"71776c",0.,legacy_entrance)
  wall.rotation.x=atan2(6.4,12.0)
  var rail:=_box(Vector3(x*.67,-2.36,10),Vector3(.16,.16,shaft_len+.2),"1e2c31",0.,legacy_entrance)
  rail.rotation.x=atan2(6.4,12.0)
 for i in range(31):
  steps.append(_box(Vector3.ZERO,Vector3(3.00,.17,.374),"474d4d" if i%2==0 else "555b59"))
 for z in [4.5,7.8,11.1,14.4]:
  var y:=_floor(Vector2(0,z))
  _box(Vector3(0,y+3.46,z),Vector3(2.75,.09,.19),"c6d9cd",.9,legacy_entrance)
  entry_lights.append(_light(Vector3(0,y+3.19,z),"d9ddd1",1.17,5.1))
 # Long underground station with tiled dado, platform strip and recessed track.
 _box(Vector3(0,PLATFORM_Y-.13,20.72),Vector3(29,.26,11.32),"67665e",0.,track_shell)
 _box(Vector3(0,PLATFORM_Y-1.11,29.5),Vector3(68,.27,5.6),"22292c",0.,track_shell).set_meta("ballast",true)
 _box(Vector3(-5.2,PLATFORM_Y+4.1,23.5),Vector3(23,.32,19),"252a2a",0.,track_shell)
 if not services_plan.enabled:
  for x in [-15.0,15.0]:
   _box(Vector3(x,PLATFORM_Y+1.85,19.65),Vector3(.37,4.0,9.3),"6f776b",0.,track_shell)
 # Between the two running tracks: a segmented barrier and an open
 # visual field. Far-platform luminaires are in the shared gallery.
 for panel_x in range(-16,17,4):
  _box(Vector3(panel_x,PLATFORM_Y+.49,34.5),Vector3(1.86,1.02,.28),"314653",0.,track_shell)
  _box(Vector3(panel_x,PLATFORM_Y+2.42,34.27),Vector3(2.28,.42,.09),"263d3f",0.,track_shell)
  _sign(station_name,Vector3(panel_x,PLATFORM_Y+2.42,34.21),.0025)
 _box(Vector3(0,PLATFORM_Y+.02,26.23),Vector3(29,.04,.32),"d6ab52",.14)
 for x in range(-14,15):
  _box(Vector3(x+.25,PLATFORM_Y+.028,26.19),Vector3(.13,.01,.23),"f3c964",.16)
 for z in [28.85,30.05]:
  _box(Vector3(0,PLATFORM_Y-1.0,z),Vector3(69,.13,.13),"576166")
 for x in range(-34,35):
  _box(Vector3(x,PLATFORM_Y-1.0,29.45),Vector3(.25,.13,2.32),"3c3934")
 for x in [-12.0,-8.0,-4.0,4.0,8.0,12.0]:
  _box(Vector3(x,PLATFORM_Y+1.74,17.1),Vector3(.65,3.54,.65),"838270",0.,legacy_platform_trim)
  _box(Vector3(x,PLATFORM_Y+3.38,17.1),Vector3(.88,.31,.89),"514f45",0.,legacy_platform_trim)
  _box(Vector3(x,PLATFORM_Y+3.77,22),Vector3(2.96,.14,.18),"c3d7d2",.74,legacy_platform_trim)
  _light(Vector3(x,PLATFORM_Y+3.56,22),"c5d5c7",1.2,6)
 for z in range(16,26):
  _box(Vector3(0,PLATFORM_Y+.004,z),Vector3(28,.008,.016),"454541",0.,legacy_platform_trim)
 for x in range(-14,15):
  _box(Vector3(x,PLATFORM_Y+.004,20.65),Vector3(.016,.008,10.0),"454541",0.,legacy_platform_trim)
 for x in [-10.0,9.0]:
  _box(Vector3(x,PLATFORM_Y+.50,19.15),Vector3(2.8,.20,.53),"5b493d",0.,legacy_platform_trim)
  _box(Vector3(x,PLATFORM_Y+.81,18.86),Vector3(2.8,.51,.13),"6d5542",0.,legacy_platform_trim)
 _box(Vector3(0,PLATFORM_Y+2.60,17.43),Vector3(5.15,.42,.18),"203b40",0.,track_shell)
 _sign(station_name,Vector3(0,PLATFORM_Y+2.60,17.54),.005,0)
 _sign("↑  ВЫХОД В ГОРОД",Vector3(0,PLATFORM_Y+2.65,15.92),.0035,0)
 _build_train()

func _build_train()->void:
 train=Node3D.new();root_3d.add_child(train)
 train.position=Vector3(0,PLATFORM_Y,29.32)
 if services_plan.enabled:return
 _box(Vector3(0,-.075,0),Vector3(16.0,.15,4.55),"374d4d",0,train)
 _box(Vector3(0,2.65,0),Vector3(16.0,.2,4.55),"667775",0,train)
 for x in [-8.0,8.0]:
  _box(Vector3(x,1.25,0),Vector3(.16,2.60,4.55),"36494c",0,train)
 _box(Vector3(0,.49,2.24),Vector3(16.,1.02,.13),"456063",0,train)
 _box(Vector3(0,2.21,2.24),Vector3(16.,.78,.13),"456063",0,train)
 for i in range(-7,8,2):_box(Vector3(i,1.40,2.24),Vector3(.13,.88,.13),"456063",0,train)
 _box(Vector3(0,2.48,-2.24),Vector3(16.0,.36,.15),"437071",0,train)
 _box(Vector3(0,.13,-2.24),Vector3(16.0,.26,.15),"3b6469",0,train)
 for x in [-6.9,-2.5,2.5,6.9]:
  var width:=2.5 if absf(x)>6.0 else 3.13
  _box(Vector3(x,.64,-2.23),Vector3(width,.79,.18),"407379",0,train)
  _box(Vector3(x,1.39,-2.23),Vector3(.10,.72,.10),"31454a",0,train)
  _box(Vector3(x,2.02,-2.23),Vector3(width,.54,.18),"b3b3a5",0,train)
 for x in MARKS:
  for sign_value in [-1.0,1.0]:
   var d:=Node3D.new();train.add_child(d);d.position=Vector3(x,0,-2.22);doors.append(d)
   _box(Vector3(sign_value*.437,1.12,0),Vector3(.865,2.20,.15),"a0afa2",0,d)
   _box(Vector3(sign_value*.437,1.55,-.082),Vector3(.47,.64,.035),"293c42",0,d)
  _box(Vector3(x,-.067,-2.62),Vector3(1.43,.13,.95),"3b4645",0,train)
  _box(Vector3(x,2.54,.25),Vector3(1.38,.045,.30),"d5e0d1",.80,train)
  _light(Vector3(x,2.38,.15),"cfe2c9",.70,4.4,train)
  _box(Vector3(x,.54,1.72),Vector3(2.00,.19,.61),"785e4c",0,train)
 for z in [-1.16,1.10]:
  _box(Vector3(-8.08,.71,z),Vector3(.13,.21,.23),"e9dcb6",1.15,train)
  headlights.append(_light(Vector3(-8.32,.81,z),"ffd8a1",1.6,8.2,train))

func _floor(p:Vector2)->float:
 if services_plan.enabled:
  if p.y<16.18 and absf(p.x)>17.:return PLATFORM_Y
  if p.x>14.25:return PLATFORM_Y
 return Track.floor_at(p)

func _rider_floor(p:Vector2)->float:
 # Deck and bridge project onto the same XZ plane. A passenger cannot
 # acquire four metres of elevation by walking through the aisle.
 return PLATFORM_Y if services_plan.enabled and boarding else _floor(p)

func _walk_step(next:Vector2)->void:
 var direct:=in_direct_link
 if has_direct_link and not boarding:
  if direct and Direct.off(next):direct=false
  elif not direct and (ticket or arriving) and Direct.enters(next,pose):direct=true
 if direct and not Direct.in_x(next.x):return
 if not direct and not _can_move(next):return
 var from_floor:=Direct.elevation(pose.y) if in_direct_link else _rider_floor(pose)
 var next_floor:=Direct.elevation(next.y) if direct else _rider_floor(next)
 if absf(next_floor-from_floor)>=.54:return
 pose=next;in_direct_link=direct
 if services_plan.enabled and not boarding:
  var crossing:=Link.crossing(pose)
  if crossing!=0:_change_hall(crossing)

func _can_move(p:Vector2)->bool:
 return _walkable_space(p,boarding,in_direct_link,ticket or arriving,services_plan.hall if services_plan.enabled else 0)

func pursuit_walkable(p:Vector2,onboard:bool,hall:int,feet:float)->bool:
 if has_direct_link and p.y>=Direct.TOP and p.y<=Direct.BOTTOM and Direct.in_x(p.x) and absf(Direct.elevation(p.y)-feet)<.40:return true
 return _walkable_space(p,onboard,false,true,hall)

func _walkable_space(p:Vector2,onboard:bool,direct:bool,access:bool,hall:int)->bool:
 if gallery.authored_enabled and not onboard and not direct and p.y<4.04 and p.x>3.64:
  var annex=gallery.authored.annex
  if p.x>4.70:return annex.permits(p)
  if annex.blocks_leaf(p):return false # Outward swings extend into the outer hall.
 if p.y< -7.10 or p.y>Track.MIRROR-16.18:return false
 if services_plan.enabled and not onboard and Link.accepts(p):
  return hall+signi(int(p.x))>=0 and hall+signi(int(p.x))<services_plan.halls.size()
 if p.y<4.2:
  if absf(p.x)>4.8:return false
  if Rect2(-4.86,-3.22,2.56,1.55).grow(.19).has_point(p):return false
  return not (absf(p.y-2.33)<.38 and (not access or absf(p.x)>1.05))
 if p.y<16.18:return absf(p.x)<=1.40
 if not onboard and Track.passage(p):return true
 var side:=Track.side_at(p)
 var q:=Track.canonical(p,side)
 if _on_platform(p,side):
  if gallery.authored_enabled:return not gallery.authored.blocked(p)
  if not gallery.station_art.platform_source.is_empty():return not gallery.station_art.blocks_rear_trim(q)
  for x in [-12.0,-8.0,-4.0,4.0,8.0,12.0]:
   if absf(q.x-x)<.48 and absf(q.y-17.1)<.48:return false
  for x in [-10.0,9.0]:
   if absf(q.x-x)<1.55 and absf(q.y-19.15)<.42:return false
  return true
 if services_plan.enabled and not onboard:
  if not is_instance_valid(gallery.vehicle.body) or not gallery.vehicle.body.visible:return false
  if gallery.vehicle.faction!=operator_id:return false
 if idle_scene and not onboard and rail_clocks[track_side].current.get("alight_only",false):return false
 if side!=track_side or absf(q.x)>(25.26 if services_plan.enabled else 7.67) or q.y<=Track.PLATFORM_END or q.y>31.28:return false
 if q.y>=27.49 and not gallery.cabin_clear(q):return false
 if (not train_open or door_slide<.78) and (not onboard or q.y<27.5):return false
 if q.y<27.49 and not _at_door(q.x):return false
 return true

func _on_platform(p:Vector2,side:int)->bool:
 if not services_plan.enabled:return Track.platform_area(p,side)
 var q:=Track.canonical(p,side)
 return absf(q.x)<=26.8 and q.y>=16.18 and q.y<=Track.PLATFORM_END and Track.side_at(p)==side

func _at_door(x:float)->bool:
 if services_plan.enabled:return gallery.vehicle.at_door(x)
 for mark:float in MARKS:
  if absf(x-mark)<.65:return true
 return false

func _can_buy()->bool:
 return not arriving and not ticket and pose.distance_to(Vector2(-3.55,-1.23))<1.38

func _top_exit()->bool:
 return pose.y< -5.70 and absf(pose.x)<1.70

func _organ_available()->bool:
 return boarding and services_plan.enabled and operator_id=="outcast" and gallery.vehicle.can_play_organ(Track.canonical(pose,track_side))

func _near_door()->int:
 if not gallery.authored_enabled or boarding or in_direct_link or pose.x<3.4 or pose.y>4.04:return -1
 return gallery.authored.annex.eligible(pose)

func _sound_annex(cue:String,at:Vector3)->void:
 if not active or not is_instance_valid(audio) or game.sound.muted:return
 # Same bounded one-shot pool and menu/focus cleanup as the train. Play from
 # the actual moving handle on opening and the latch at the end of closing.
 one_shots=one_shots.filter(func(voice):return is_instance_valid(voice) and not voice.is_queued_for_deletion())
 if one_shots.size()>=12:one_shots.pop_front().queue_free()
 var voice:AudioStreamPlayer3D=audio.play_at(cue,audio.to_local(at),-5.0,12.)
 if is_instance_valid(voice):
  voice.unit_size=2.2
  voice.set_meta(&"metro_cue",cue)
  one_shots.append(voice)

func _operate_annex(index:int)->void:
 if not active or not gallery.authored_enabled or boarding or in_direct_link or station_resident.opened() or metro_map.visible:return
 var annex=gallery.authored.annex
 # Keep the button's named door while the other finger is still walking.
 # A small grace band covers movement during the tap without reaching
 # through walls, operating a different door or opening it remotely.
 if annex.reachable(pose,index,.23):
  if not annex.door_sound.is_connected(_sound_annex):annex.door_sound.connect(_sound_annex)
  annex.toggle(index,pose)
 _feedback()

func field_hud_available()->bool:
 return active and not station_resident.opened() and (not is_instance_valid(metro_map) or not metro_map.visible)

func field_action_text()->String:
 if not field_hud_available() or not is_instance_valid(action) or action.disabled:return ""
 if _can_buy() or _top_exit() or _organ_available() or _near_door()>=0 or station_resident.near(self):return action.text
 return ""

func field_action_token()->String:
 if field_action_text().is_empty():return ""
 if _near_door()>=0:return "metro-door:%d"%_near_door()
 return "metro:"+field_action_text()

func interact()->void:
 if field_hud_available():_action_pressed()

func field_combat_available()->bool:
 return field_hud_available() and game.equipment.uses_classic() and not game.player.dead

func field_combat_press()->bool:
 if not field_combat_available() or not game.equipment.combat:return false
 var pursuit=game.ensure_station_pursuit()
 return pursuit!=null and game.player.commit_player_fire(pursuit._fire)

func _action_pressed()->void:
 if door_action_index>=0:_operate_annex(door_action_index)
 else:_interact()

func _interact()->void:
 if station_resident.opened():return
 if is_instance_valid(metro_map) and metro_map.visible:return
 if _can_buy():
  if line.is_empty():return
  if game.money<FARE:return
  game.money-=FARE;game.update_hud()
  ticket=true
  if game.has_method("social_metro_fare_paid"):game.social_metro_fare_paid()
 elif _near_door()>=0:_operate_annex(_near_door())
 elif _top_exit() and not boarding:
  metro_exited.emit(current_stop)
 elif _organ_available():gallery.vehicle.play_organ(Track.canonical(pose,track_side),game.sound.muted)
 elif station_resident.near(self):station_resident.open(self)

func cancel()->void:
 if station_resident.opened():station_resident.close();return
 if is_instance_valid(metro_map) and metro_map.visible:
  _toggle_map()
  return
 # Escape restores a way out on both sides; a rider is never ejected in-tunnel.
 if not arriving and not boarding and not ticket:closed.emit()
 elif _top_exit() and not boarding:metro_exited.emit(current_stop)

func _hud()->void:
 var header:=MarginContainer.new();add_child(header)
 header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 header.offset_right=-190.
 header.add_theme_constant_override("margin_left",16);header.add_theme_constant_override("margin_top",10)
 header.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var box:=VBoxContainer.new();header.add_child(box);box.mouse_filter=Control.MOUSE_FILTER_IGNORE
 hud_title=Label.new();hud_title.text=station_name;hud_title.add_theme_font_override("font",FONT)
 hud_title.add_theme_font_size_override("font_size",22);box.add_child(hud_title)
 status=Label.new();status.add_theme_font_size_override("font_size",16);box.add_child(status)
 for l in [hud_title,status]:
  l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  l.add_theme_color_override("font_color",PALE);l.add_theme_color_override("font_shadow_color",Color("#111517"))
  l.add_theme_constant_override("shadow_offset_x",2);l.add_theme_constant_override("shadow_offset_y",2)
 route_hint=Label.new();route_hint.name="SharedMetroRouteHint";route_hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
 route_hint.add_theme_font_override("font",FONT);route_hint.add_theme_font_size_override("font_size",14)
 route_hint.add_theme_color_override("font_color",PALE);route_hint.add_theme_color_override("font_shadow_color",Color("#111517"))
 route_hint.add_theme_constant_override("shadow_offset_x",2);route_hint.add_theme_constant_override("shadow_offset_y",2)
 add_child(route_hint);route_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
 route_hint.offset_left=-290;route_hint.offset_right=290;route_hint.offset_top=74;route_hint.offset_bottom=100
 route_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;route_hint.clip_text=true;route_hint.hide()
 var dock:=VBoxContainer.new();add_child(dock);dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
 dock.offset_left=-290;dock.offset_right=-12;dock.offset_top=-128;dock.offset_bottom=-12
 dock.alignment=BoxContainer.ALIGNMENT_END;dock.mouse_filter=Control.MOUSE_FILTER_IGNORE
 action=Button.new();action.custom_minimum_size=Vector2(0,51)
 action.focus_mode=Control.FOCUS_NONE
 MenuStyle.action(action,true)
 action.pressed.connect(_action_pressed);dock.add_child(action)
 var center:=Label.new();center.name="MetroReticle";add_child(center)
 center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 center.offset_left=-8;center.offset_right=8;center.offset_top=-14;center.offset_bottom=14
 center.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;center.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 center.text="·";center.mouse_filter=Control.MOUSE_FILTER_IGNORE
 door_notice=Label.new()
 door_notice.position=Vector2(16,65)
 door_notice.add_theme_color_override("font_color",Color("ffba7d"))
 door_notice.add_theme_color_override("font_shadow_color",Color("201a17"))
 door_notice.add_theme_constant_override("shadow_offset_x",2)
 door_notice.add_theme_constant_override("shadow_offset_y",2)
 door_notice.add_theme_font_override("font",FONT)
 door_notice.add_theme_font_size_override("font_size",19)
 door_notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
 door_notice.hide();add_child(door_notice)
 map_button=Button.new()
 map_button.text="Схема метро"
 map_button.tooltip_text="Сеть и направление поезда (M)"
 MenuStyle.action(map_button)
 map_button.pressed.connect(_toggle_map)
 add_child(map_button)
 map_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
 map_button.offset_left=-174;map_button.offset_right=-14
 map_button.offset_top=10;map_button.offset_bottom=64
 metro_map=MetroMap.new()
 metro_map.setup(game.transit_network)
 add_child(metro_map)
 metro_map.dismissed.connect(_toggle_map)
 metro_map.hide()

func _map_access()->bool:
 return not line.is_empty() and (Track.booth(pose) or in_direct_link or boarding or Track.passage(pose) or _on_platform(pose,Track.side_at(pose)) or services_plan.enabled and Link.accepts(pose))

func _toggle_map()->void:
 if station_resident.opened():return
 if not is_instance_valid(metro_map):return
 if metro_map.visible:
  metro_map.hide()
 elif _map_access():
  metro_map.open_view()
 else:return
 clear_controls()
 _feedback()

func _process(dt:float)->void:
 if active:_advance(minf(dt,.1))

func _advance(dt:float)->void:
 station_resident.tick(self)
 phase+=dt
 var raw:=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S)))
 raw=(raw+Vector2(stick.x,-stick.y)).limit_length(1.0)
 if game.has_method("uses_shared_hud") and game.uses_shared_hud():raw=(raw+Vector2(game.move_input().x,-game.move_input().y)).limit_length(1.0)
 var look:=Vector2(float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_UP)))
 if station_resident.opened() or is_instance_valid(metro_map) and metro_map.visible:
  raw=Vector2.ZERO;look=Vector2.ZERO
 _look(look*dt*130.0)
 var movement:=Vector2(raw.x,-raw.y).rotated(-yaw)*dt*3.1
 # The stairs move; the down side carries an idle passenger, the return side
 # carries one up. At each end walking can exit the belt normally.
 if in_direct_link:
  movement.y+=dt*Direct.assistance(pose.y)*(-1. if arriving else 1.)
 elif pose.y>4.32 and pose.y<15.68 and absf(pose.x)<2.:
  movement.y+=dt*(1.28 if not arriving else -1.28)
 var step_origin:=pose
 _walk_step(pose+Vector2(movement.x,0))
 _walk_step(pose+Vector2(0,movement.y))
 if ticket and pose.y>2.75:gate_used=true
 gate_fin.visible=not ticket and not gallery.riders.passenger_at_gate()
 var q:=Track.canonical(pose,track_side)
 if not in_direct_link and (boarding or not Track.passage(pose)) and train_open and Track.side_at(pose)==track_side and absf(q.x)<(25.26 if services_plan.enabled else 7.67) and q.y>=27.5 and q.y<=31.28:
  boarding=true;arriving=false
 elif boarding and train_open and q.y<=26.18:
  boarding=false;arriving=true
  _adopt_alighting()
 _service(dt)
 if not idle_scene:door_slide=move_toward(door_slide,1.0 if train_open else 0.0,dt*1.25)
 for i in doors.size():
  doors[i].position.x=MARKS[floori(i/2.0)]+(-.79 if i%2==0 else .79)*door_slide
 if legacy_entrance.visible:
  for i in steps.size():
   var z:=4.0+fposmod((phase*(-1.28 if arriving else 1.28))+float(i)*12.0/float(steps.size()),12.0)
   steps[i].position=Vector3(0,_floor(Vector2(0,z))-.084,z)
 var travelled:=minf(step_origin.distance_to(pose),movement.length())
 if feedback!=null:feedback.update(dt,travelled,raw.length()>.12)
 var offset:Vector3=feedback.offset if feedback!=null else Vector3.ZERO
 var roll:float=feedback.roll if feedback!=null else 0.
 var kick:float=feedback.pitch_kick if feedback!=null else 0.
 var strength:float=feedback.motion_scale if feedback!=null else 1.
 # Gallery is the only owner of the moving-car / recycled platform
 # camera transform. This pose remains in the station's local frame.
 var feet:=Direct.elevation(pose.y) if in_direct_link else _rider_floor(pose)
 camera.position=Vector3(pose.x,feet+1.58+.013*ride_speed*sin(phase*11.)*strength,pose.y)+offset.rotated(Vector3.UP,yaw)
 camera.rotation=Vector3(pitch+kick,yaw,roll+.005*ride_speed*sin(travel*.57)*strength)
 gallery.step(dt)
 if is_instance_valid(cashier):
  var owner:=str(services_plan.owners.get(current_stop.id,current_stop.get("faction","beaver")))
  static_actor_view(cashier,CrowdProfile.art(owner,2))
 _mix_audio(dt)
 _hud_clock(dt)

func _mix_audio(dt:float)->void:
 if not is_instance_valid(audio):return
 var enabled:bool=active and not game.sound.muted
 if services_plan.enabled and operator_id=="outcast":gallery.vehicle.mute_organ(not enabled)
 if not enabled and not one_shots.is_empty():_drop_cues()
 var shut:float=1.-door_slide
 # Same camera and same players. Open doors admit the station; distance from
 # the platform along the rails removes it on departure and brings it back.
 cabin_acoustics=move_toward(cabin_acoustics,shut if boarding else 0.,dt*3.2)
 var platform_leak:float=lerpf(1.,.07,cabin_acoustics)
 var station_distance:=absf(train.global_position.x-platform_audio.global_position.x) if moving and is_instance_valid(platform_audio) else 0.0
 var tunnel_target:=smoothstep(6.,23.,station_distance) if enabled and boarding and moving else 0.
 tunnel_blend=move_toward(tunnel_blend,tunnel_target,dt*(3.25 if tunnel_target>tunnel_blend else 2.4))
 if moving:platform_leak*=1.-smoothstep(5.,18.,station_distance)
 var here:Vector3=camera.global_position
 if services_plan.enabled and boarding:
  # Select the closest part of the continuous train, not a center-car
  # speaker 25m away from the player in either end coach. Lateral panning
  # and vertical position remain spatially meaningful.
  var local_x:=clampf(train.to_local(here).x,-20.,20.)
  for source in [rolling,motor,curves,passengers,tunnel_audio,cabin_vent,electric_power,body_rattle]:
   if is_instance_valid(source):source.position.x=move_toward(source.position.x,local_x,dt*22.)
 elif not boarding:
  for source in [rolling,motor,curves,passengers,tunnel_audio,cabin_vent,electric_power,body_rattle]:
   if is_instance_valid(source):source.position.x=move_toward(source.position.x,0.,dt*28.)
 var identity:=run_id if services_plan.enabled else "%s/%d"%[line.get("id",""),departure_number]
 if services_plan.enabled:
  # Simulate a distributed PA with one audible loudspeaker, including
  # the end coaches, rather than playing the same clip three times.
  announcer.speaker.position.x=clampf(train.to_local(here).x,-20.,20.)
 var duck_db:float=announcer.tick(dt,train.visible,here,enabled,identity,train_open,moving,dwell_left,travel,current_stop,next_stop,terminal_reason=="frontier")
 var under_pa:=db_to_linear(-duck_db)
 for voice in one_shots:
  if is_instance_valid(voice):voice.volume_db=float(voice.get_meta(&"metro_base_db",-12.))-duck_db
 platform_leak*=under_pa
 var underground:=lerpf(.14,1.,smoothstep(11.,17.,pose.y))
 var stairs:=smoothstep(3.,7.,pose.y)*(1.-smoothstep(13.,20.,pose.y))
 audio.zone(escalator_audio,here,0. if moving else stairs*(1.-cabin_acoustics)*under_pa,enabled)
 audio.zone(platform_audio,here,platform_leak*underground,enabled)
 audio.zone(chatter_audio,here,platform_leak*underground,enabled)
 var texture:Vector4=audio.operator_texture(operator_id)
 var insulated:=operator_id=="spacex"
 var material_gain:=db_to_linear(texture.w)
 audio.zone(tunnel_audio,here,tunnel_blend*under_pa*material_gain,enabled and train.visible)
 var cabin_gain:=lerpf(.39,.91,cabin_acoustics)*smoothstep(25.3,28.2,Track.canonical(pose,track_side).y) if boarding else 0.
 audio.zone(cabin_vent,here,cabin_gain*under_pa*material_gain,enabled and train.visible)
 var motion:=ride_speed
 if not boarding and leaving>0.:
  motion=(6.-leaving)/6.*.57
 elif not reached_train and not boarding and not closing and wait_left<8.:
  motion=sin(clampf(wait_left/rail_clocks[track_side].approach_window(),0.,1.)*PI)*.73
 var hum:=pow(clampf(motion,0.,1.),.66)*under_pa
 var car_enabled:bool=enabled and train.visible
 var stage_progress:=travel/maxf(1.,leg_seconds)
 audio.zone(rolling,here,hum*db_to_linear(texture.x),car_enabled)
 audio.zone(motor,here,hum*(.86+.14*cabin_acoustics)*(1.-.52*smoothstep(.35,.8,stage_progress))*db_to_linear(texture.y),car_enabled)
 var push:=.38+.57*(1.-smoothstep(.06,.32,stage_progress))
 var electric_release:=smoothstep(BRAKE_TAIL-.55,BRAKE_TAIL+1.25,leg_seconds-travel) if moving else 1.0
 var electric_drive:=under_pa*motion*push*electric_release if insulated else 0.
 audio.zone(electric_power,here,electric_drive,car_enabled)
 if is_instance_valid(electric_power):electric_power.pitch_scale=lerpf(.73,1.31,motion)
 var stressed:=lerpf(.68,1.0,maxf(absf(gallery.bend),smoothstep(.76,1.,stage_progress)))
 var loose_body:=operator_id in ["neutral","outcast"] and boarding
 audio.zone(body_rattle,here,hum*stressed if loose_body else 0.,car_enabled)
 if is_instance_valid(body_rattle):body_rattle.pitch_scale=lerpf(.87,1.09,motion)
 if is_instance_valid(neighbouring_roll):
  var rail=rail_clocks[1-track_side]
  var adjacent_speed:float=(6.-rail.tail)/6. if rail.stage==3 else sin(clampf(rail.wait_left/rail.approach_window(),0.,1.)*PI)
  var adjacent_texture:Vector4=audio.operator_texture(str(rail.current.get("operator_id","")))
  audio.zone(neighbouring_roll,here,clampf(adjacent_speed,.0,1.)*(1.-cabin_acoustics)*under_pa*db_to_linear(adjacent_texture.x*.68),enabled and gallery.other.visible)
  neighbouring_roll.pitch_scale=lerpf(.75,1.08,adjacent_speed)
 var squeal:float=hum*smoothstep(.04,.64,absf(gallery.bend))*.78 if moving else 0.
 audio.zone(curves,here,squeal*db_to_linear(texture.z),car_enabled)
 audio.zone(passengers,here,lerpf(.36,1.,smoothstep(25.3,28.2,Track.canonical(pose,track_side).y))*under_pa*(.52 if insulated else 1.),car_enabled)
 if is_instance_valid(rolling):rolling.pitch_scale=lerpf(.72,1.1,motion)
 if is_instance_valid(motor):motor.pitch_scale=lerpf(.78,1.10,motion)
 if is_instance_valid(curves):curves.pitch_scale=lerpf(.80,1.06,motion)

func _drop_cues()->void:
 for voice in one_shots:
  if is_instance_valid(voice):
   voice.stop()
   voice.queue_free()
 one_shots.clear()

func _warning()->bool:
 return not in_direct_link and (boarding or _on_platform(pose,track_side)) and (closing or train_open and dwell_left<=MetroPA.DOOR_WARNING)

func _alternate(at:String)->Dictionary:
 if not is_instance_valid(metro_map) or line.is_empty():return {}
 for other:String in metro_map.connections.get(at,[]):
  var next:Dictionary=metro_map.line_info(other)
  if not next.is_empty() and next.get("base_line",other)!=line.get("base_line",line.id):return next
 return {}

func _map_state()->Dictionary:
 var station:=str(current_stop.get("id",""))
 var route_id:=str(line.get("id",""))
 if route_id.is_empty():return {}
 var ids:Array=line.stop_ids
 var terminal:Dictionary=game.transit_network.stop(ids.back() if direction>0 else ids.front())
 var station_ix:=ids.find(station)
 var name:=terminal_name if services_plan.enabled else str(terminal.get("name",""))
 var label:=" %s → %s"%[line.name,name]
 if services_plan.enabled:label=" %s · %s → %s"%[line.name,Plan.operator_name(operator_id),name]
 var here:="Ты здесь · "+station_name
 var now:=""
 var follow:=""
 var transfer:=""
 var rail=rail_clocks[track_side]
 var next_offer:Dictionary={} if rail.entries.is_empty() else rail.entries[posmod(rail.ordinal+1,rail.entries.size())]
 if services_plan.enabled and not rail.pocket.is_empty() and not rail.current.get("alight_only",false):
  next_offer=rail.pocket
 var transfer_id:String=metro_map.transfer_stop(station,route_id,direction)
 var transfer_name:String=metro_map.name_of(transfer_id)
 var distance:=absi(ids.find(transfer_id)-station_ix)
 if line.get("circular",false):distance=posmod((ids.find(transfer_id)-station_ix)*direction,ids.size())
 if boarding:
  label="В вагоне ·"+label
  if moving:
   here="В пути · "+station_name
   now="Следующая: %s · %d с"%[next_stop.name,ceili(leg_seconds-travel)]
  elif closing:now="Двери закрываются"
  else:now="Стоянка %d с · далее %s"%[ceili(maxf(0.,dwell_left)),next_stop.name]
 elif leaving>0.:
  label="Уходит ·"+label
  now="Следующий поезд через %d с"%ceili(wait_left+leaving)
 elif train_open:
  label="У платформы ·"+label
  now="Отправление через %d с"%ceili(maxf(0.,dwell_left))
 elif closing:
  label="У платформы ·"+label
  now="Двери закрываются"
 else:
  label="Ближайший ·"+label
  now="Ожидание · %d с"%ceili(wait_left)
 if not boarding and pose.y>=16.18 and (rail.current.is_empty() or rail.current.get("alight_only",false)):
  label="Путь %d · Только высадка"%[track_side+1]
  now="Для посадки перейди на путь %d"%[2-track_side]
 if _warning():now="Внимание: двери закрываются" if closing else "Двери закроются через %d с"%ceili(maxf(0.,dwell_left))
 if not transfer_id.is_empty():
  if boarding and moving and distance==0:
   # The platform behind the train is not an upcoming interchange.
   transfer_id="";transfer_name=""
  elif transfer_id==station:transfer="Здесь пересадка · выйди на платформу" if boarding else "Пересадка здесь · тот же билет"
  else:transfer="%s · через %d ост."%[transfer_name,distance]
 var alternate:=_alternate(transfer_id)
 if not alternate.is_empty():
  if station==transfer_id:
   transfer="Здесь на %s · %s"%[alternate.name,"выйди из вагона" if boarding else "тот же билет"]
  else:transfer="%s · через %d ост. на %s"%[transfer_name,distance,alternate.name]
 if transfer.is_empty():transfer="В этом направлении пересадки нет"
 if boarding:
  if transfer_id==station and not moving:follow="Выйди и дождись состава другой линии."
  else:follow="Остановку не выбирают: выход через двери."
 elif not next_offer.is_empty():
  var next_row:Dictionary=next_offer.row
  if leaving>0.:follow="Следующий: %s → %s"%[next_row.name,next_offer.terminal]
  else:follow="Следом: %s → %s"%[next_row.name,next_offer.terminal]
 var express_notice:=_express_notice() if not boarding else ""
 if not express_notice.is_empty():follow=express_notice
 var to_branch:=0
 if services_plan.enabled:
  if services_plan.halls.size()>1:to_branch=1 if services_plan.hall==0 else -1
  if terminal_reason=="frontier":
   now="Конец территории · поезд вернётся"
   follow="Выйди и дождись следующего состава." if boarding else "Следующий состав · "+Plan.operator_name(services_plan.owners[station])
   if Plan.neighbour(line,station,1 if track_side==0 else -1).is_empty():follow="Конец линии · переход на путь %d"%(2-track_side)
   label="Только высадка · "+Plan.operator_name(operator_id)
  elif to_branch!=0 and not boarding:follow=_interchange_hint(to_branch)
 return {"operator_id":operator_id,"operator_name":Plan.operator_name(operator_id) if services_plan.enabled else "","run_id":run_id,
  "terminal_reason":terminal_reason,"terminal_id":terminal_id,"upcoming_operator":next_offer.get("operator_id",""),
  "hall_id":services_plan.hall_id(),"transfer_direction":to_branch,
  "station":station,"line":route_id,"next_station":next_stop.get("id",""),"service":departure_number,
  "boarded":boarding,"moving":moving,"progress":snappedf(travel/maxf(.1,leg_seconds),.01),"here_label":here,
  "current_label":label,"now":now,"warning":_warning(),"transfer":transfer_id,"transfer_label":transfer,"follow":follow,
  "upcoming_line":str(next_offer.get("line","")),"express":Express.is_express(line),"terminal":name,"track":track_side+1,"transfer_color":alternate.get("color",MetroMap.INK)}

func _interchange_hint(side:int)->String:
 var target:=services_plan.adjacent(side)
 return "Переход на %s · синий зал %s"%[target,"А" if side>0 else "Б"]

func _hud_clock(dt:float)->void:
 # Gates, warnings and state changes are immediate. Rounding a seconds
 # counter and redrawing route overlays don't need the render frequency.
 hud_wait-=dt
 var mode:=int(_can_buy())|int(_top_exit())<<1|int(boarding)<<2|int(moving)<<3|int(train_open)<<4|int(closing)<<5|int(_warning())<<6|int(ticket)<<7|track_side<<8|int(_organ_available())<<9
 if dt>0. and mode==hud_context and hud_wait>0.:return
 hud_context=mode;hud_wait=.058
 _feedback()

func _feedback()->void:
 var title_text:String=station_name+(" · "+line.name if not line.is_empty() else "")
 var status_text:String=""
 var map_open:bool=is_instance_valid(metro_map) and metro_map.visible
 var can_open:=_map_access()
 var live:=_map_state() if is_instance_valid(metro_map) and (map_open or can_open or pose.y>=16.18) else {}
 var organ_prompt:=_organ_available()
 action.visible=not map_open and (_can_buy() or _top_exit() or organ_prompt)
 action.disabled=_can_buy() and (line.is_empty() or game.money<FARE)
 action.text="Играть на органе" if organ_prompt else ("Купить билет · $%d"%FARE) if _can_buy() else "На улицу"
 door_action_index=_near_door() if not map_open and not station_resident.opened() else -1
 if door_action_index>=0:
  var leaf:Dictionary=gallery.authored.annex.leaves[door_action_index]
  action.visible=true;action.disabled=false
  var verb:="Закрыть" if not is_zero_approx(leaf.goal) else "Открыть"
  if leaf.blocked and is_zero_approx(leaf.goal):verb="Освободи проём"
  action.text=verb+" · "+str(leaf.label)
 elif station_resident.near(self) and not map_open and not station_resident.opened():
  action.visible=true;action.disabled=false;action.text="Поговорить · "+str(station_resident.record.name)
 action.tooltip_text="Играть на органе" if organ_prompt else ""
 if game.has_method("uses_shared_hud") and game.uses_shared_hud():action.hide()
 if boarding:
  status_text=("Следующая · "+next_stop.name) if moving or closing else ("Стоянка · %d с → %s"%[ceili(maxf(0.,dwell_left)),next_stop.name])
 elif in_direct_link:
  status_text="В город · прямой траволатор" if arriving else "Прямой траволатор · путь 2"
 elif pose.y>=16.18 and not live.is_empty():
  var your_side:=Track.side_at(pose)
  status_text="Путь %d · "%[track_side+1]+live.current_label
  if not _warning():status_text+="  ·  "+live.now
  if arriving and your_side==1 and has_direct_link:status_text="Выход в город · за платформой, через прямой траволатор"
  elif rail_clocks[your_side].current.get("alight_only",false):status_text="Конечная · выход на платформу · другой путь для посадки"
  elif rail_clocks[your_side].current.is_empty():status_text="На этом пути нет отправления · переход справа"
  elif Track.passage(pose):status_text="Путь 1  ←  переход  →  Путь 2"
 elif arriving and pose.y<16.2:status_text="Выход в город"
 elif not ticket:
  status_text="Один билет действует при пересадке" if _can_buy() else "Купи билет у кассы"
  var express_notice:=_express_notice()
  if not express_notice.is_empty():status_text=express_notice
  if _can_buy() and game.money<FARE:status_text="Билет $%d · в кошельке $%d"%[FARE,game.money]
 elif pose.y<4.0:
  status_text="Билет куплен · пройди через турникет"
  if has_direct_link and pose.y>2.72:status_text="Путь 1 прямо · Путь 2 налево, через траволатор"
 else:status_text="К платформе · вдоль ручья" if gallery.station_art.entrance_style=="beaver" else "Эскалатор на платформу"
 # Use the existing second line, not a floating control over the warning,
 # exit or diagram. Show the real interchange line and its diagram colour.
 var tint:=PALE
 if boarding and not line.is_empty():
  var actual:=_alternate(current_stop.id) if not moving and not closing else {}
  var change:=actual if not actual.is_empty() else _alternate(next_stop.id)
  if not change.is_empty():
   tint=change.color
   if not actual.is_empty():
    status_text="Здесь пересадка на %s · стоянка %d с"%[change.name,ceili(maxf(0.,dwell_left))]
   else:status_text+=" · Пересадка на "+str(change.name)
 if services_plan.enabled:
  # Platform title describes territory, not whichever foreign service
  # currently happens to be at the berth. Inside a car it describes the train.
  var title_owner:=operator_id if boarding else str(services_plan.owners.get(current_stop.id,operator_id))
  if not title_owner.is_empty():title_text+="  ·  "+Plan.operator_name(title_owner)
  if not boarding and Link.accepts(pose):
   status_text="Переход · зал "+str(line.name)+" · тот же билет"
  elif terminal_reason=="frontier" and (boarding or pose.y>=16.18):
   status_text="Конец территории. Поезд вернётся. "+("Выйди на платформу." if boarding else "Дождись состава: "+Plan.operator_name(services_plan.owners[current_stop.id]))
   if Plan.neighbour(line,current_stop.id,1 if track_side==0 else -1).is_empty():status_text="Граница и конец линии · обратно на пути %d"%(2-track_side)
   tint=Color("ffbf82")
  elif not boarding and services_plan.halls.size()>1 and pose.y>=16.18:
   if track_side==1:status_text+=" · Пересадка через путь 1"
   else:status_text+=" · "+_interchange_hint(1 if services_plan.hall==0 else -1)
  if not boarding and pose.y>=16.18 and not live.is_empty() and terminal_reason!="frontier":
   status_text=status_text.replace(Plan.operator_name(operator_id)+" · ","").replace(" · "+Plan.operator_name(operator_id)+" →"," →")
 if hud_title.text!=title_text:hud_title.text=title_text
 if status.text!=status_text:status.text=status_text
 if status.get_theme_color("font_color")!=tint:status.add_theme_color_override("font_color",tint)
 door_notice.visible=not map_open and _warning()
 if door_notice.visible:
  door_notice.text="Осторожно, двери закрываются" if closing else "Двери закроются через %d с"%ceili(maxf(0.,dwell_left))
 var shared:bool=game.has_method("uses_shared_hud") and game.uses_shared_hud()
 hud_title.visible=not shared;status.visible=not shared
 route_hint.visible=shared and not map_open
 if route_hint.visible:
  if route_hint.text!=status_text:route_hint.text=status_text
  if route_hint.get_theme_color("font_color")!=tint:route_hint.add_theme_color_override("font_color",tint)
 if shared:
  if map_button.offset_left!=-380:
   map_button.offset_left=-380;map_button.offset_right=-249;map_button.offset_top=10;map_button.offset_bottom=54
  if map_button.text!="Схема метро":map_button.text="Схема метро"
  if door_notice.visible:door_notice.position=Vector2(maxf(16.,size.x*.5-155.),104.)
 else:
  if map_button.offset_left!=-174:
   map_button.offset_left=-174;map_button.offset_right=-14;map_button.offset_top=10;map_button.offset_bottom=64
  door_notice.position=Vector2(16,65)
 map_button.visible=can_open and not map_open
 if is_instance_valid(metro_map) and (map_open or can_open):
  metro_map.set_live(live)

func _look(delta:Vector2)->void:
 yaw=wrapf(yaw-delta.x*.004,-PI,PI)
 pitch=clampf(pitch-delta.y*.0038,-.81,.81)

func field_look(delta:Vector2)->void:
 # Keep the shot ray aligned even if the fire tick comes before _advance().
 var old_yaw:=yaw
 var old_pitch:=pitch
 _look(delta)
 if is_instance_valid(camera):camera.rotation+=Vector3(pitch-old_pitch,wrapf(yaw-old_yaw,-PI,PI),0.)

func _annex_action_at(point:Vector2,grow:=0.)->bool:
 if not is_instance_valid(action) or not action.is_visible_in_tree() or action.disabled:return false
 var local:=action.get_global_transform_with_canvas().affine_inverse()*point
 return Rect2(Vector2.ZERO,action.size).grow(grow).has_point(local)

func _input(event:InputEvent)->void:
 if not active or station_resident.opened() or not is_instance_valid(metro_map) or metro_map.visible:return
 if event is InputEventScreenTouch:
  if event.index==door_touch_id and not event.pressed:
   var target:=door_touch_target
   door_touch_id=-1;door_touch_target=-1
   get_viewport().set_input_as_handled()
   if not event.canceled and _annex_action_at(event.position,10.):_operate_annex(target)
  elif event.pressed and door_touch_id<0 and door_action_index>=0 and _annex_action_at(event.position):
   door_touch_id=event.index;door_touch_target=door_action_index
   get_viewport().set_input_as_handled()
 elif event is InputEventScreenDrag and event.index==door_touch_id:
  get_viewport().set_input_as_handled()
 elif event is InputEventMouseButton and event.device==InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT:
  # Prevent the duplicate mouse-button event for the native touch above.
  if door_touch_id>=0 or door_action_index>=0 and _annex_action_at(event.position):
   get_viewport().set_input_as_handled()

func _gui_input(event:InputEvent)->void:
 if station_resident.opened():return
 if not active:return
 if is_instance_valid(metro_map) and metro_map.visible:
  accept_event()
  return
 if event is InputEventScreenTouch:
  if event.pressed and event.position.x<size.x*.45 and stick_id<0:
   stick_id=event.index;stick_start=event.position
  elif event.pressed and look_id<0:look_id=event.index
  elif not event.pressed and event.index==stick_id:
   stick_id=-1;stick=Vector2.ZERO
  elif not event.pressed and event.index==look_id:look_id=-1
  accept_event()
 elif event is InputEventScreenDrag:
  if event.index==stick_id:stick=((event.position-stick_start)/54.0).limit_length()
  elif event.index==look_id:_look(event.relative)
  accept_event()
 elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION:
  if event.button_mask & (MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT):_look(event.relative);accept_event()

func _unhandled_key_input(event:InputEvent)->void:
 if station_resident.opened():
  if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:station_resident.close();get_viewport().set_input_as_handled()
  return
 if not event is InputEventKey or not event.pressed or event.echo:return
 if event.keycode==KEY_M:
  _toggle_map();get_viewport().set_input_as_handled()
 elif event.keycode in [KEY_E,KEY_ENTER]:
  _interact();get_viewport().set_input_as_handled()

func clear_controls()->void:
 stick_id=-1;look_id=-1;stick=Vector2.ZERO
 door_touch_id=-1;door_touch_target=-1

func set_focused(value:bool)->void:
 active=value;clear_controls()
 if not active:
  _drop_cues()
  announcer.stop()
  tunnel_blend=0.
 if is_instance_valid(camera):_mix_audio(0.0)

func _exit_tree()->void:
 announcer.stop()
