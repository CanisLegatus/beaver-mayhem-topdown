extends Control
## The station, passenger, car and camera share one continuous 3D space.
## Only the platform outside the windows changes when the car is underground.
signal metro_exited(stop:Dictionary)
signal closed
const FARE:=8
const MetroPA=preload("res://scripts/transit/metro_pa.gd")
const MetroMap=preload("res://scripts/transit/metro_map.gd")
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const PLATFORM_Y:=-6.4
const is_bus:=false
const BOARD_X:=0.0
const MARKS:=[-5.0,0.0,5.0]
const PALE:=Color("#e4d8bd")
const ICONS:=[preload("res://assets/civilian_beaver.png"),preload("res://assets/district_frontier/beaver_resident.png"),preload("res://assets/civilian_cook.png")]
var game
var station_name:=""
var current_stop:Dictionary={}
var next_stop:Dictionary={}
var services:Array[Dictionary]=[]
var line:Dictionary={}
var direction:=1
var departure_number:=0
var leg_seconds:=0.0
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
var root_3d:Node3D
var train:Node3D
var headlights:Array[OmniLight3D]=[]
var doors:Array[Node3D]=[]
var steps:Array[MeshInstance3D]=[]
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
var status:Label
var action:Button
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
 _collect_lines()
 # Arrivals run during the ticket purchase and descent, not when triggered
 # by crossing a particular spot on the platform.
 var clock:float=game.strategy.state.time
 departure_number=floori(clock/48.)
 wait_left=fposmod(28.-clock,48.)
 _select_service()

func _collect_lines()->void:
 services.clear()
 for row in game.transit_network.lines:
  if row.mode=="metro" and current_stop.id in row.stop_ids:services.append(row)

func _select_service()->void:
 if services.is_empty():
  line={};next_stop={}
  return
 var service:=_service_option(departure_number)
 line=service.row
 direction=service.dir
 _next_leg()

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

func _next_leg()->void:
 var ids:Array=line.stop_ids
 var i:=ids.find(current_stop.id)
 if i==0:direction=1
 if i==ids.size()-1:direction=-1
 next_stop=game.transit_network.stop(ids[i+direction])
 var route:Dictionary=game.transit_network.itinerary(current_stop.id,next_stop.id)
 leg_seconds=maxf(34.,route.get("seconds",34.))

func _cue(key:String)->void:
 if is_instance_valid(audio) and not game.sound.muted:
  # Cues move with this very carriage; keep the recording through the door
  # crossing, never restart an "inside" copy of it.
  one_shots=one_shots.filter(func(voice):return is_instance_valid(voice))
  var db:float=-10. if key in ["door_open","door_close","departure"] else -12.
  var voice:AudioStreamPlayer3D=audio.play_at(key,Vector3(0,.95,-1.7),db,31.,train)
  if is_instance_valid(voice):one_shots.append(voice)

func _arrive()->void:
 if moving:
  current_stop=next_stop
  station_name=str(current_stop.name)
  for label in station_signs:label.text=station_name
  _collect_lines()
  _next_leg()
 moving=false;travel=0.;ride_speed=0.
 reached_train=true;train_open=true;dwell_left=14.0
 wait_left=0.;train.position.x=0.
 _cue("door_open")

func _service(dt:float)->void:
 if line.is_empty():train.hide();return
 var offset:=0.
 if train_open:
  dwell_left-=dt
  # The train must never leave with someone trapped between the leaves.
  if dwell_left<=0. and (pose.y<=26.18 or pose.y>=27.5) and not gallery.riders.doorway_busy():
   train_open=false;closing=true;_cue("door_close")
 elif closing:
  if door_slide<=.001:
   closing=false;reached_train=false;_cue("departure")
   if boarding:
    moving=true;travel=0.;brake_cue=false
   else:
    leaving=6.;wait_left=27.;offer_cue=false;brake_cue=false
 elif moving:
  travel=minf(leg_seconds,travel+dt)
  var t:=travel/leg_seconds
  ride_speed=sin(t*PI)
  if leg_seconds-travel<5.4 and not brake_cue:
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
  if wait_left<=5.4 and not brake_cue:
   brake_cue=true;_cue("brake")
  if wait_left<=0.:_arrive()
 train.visible=boarding or closing or train_open or leaving>0. or wait_left<8.
 train.position.x=offset
 gallery.position_train()

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 var wrap:=SubViewportContainer.new()
 wrap.stretch=true;wrap.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(wrap);wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var vp:=SubViewport.new()
 vp.own_world_3d=true;vp.audio_listener_enable_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 vp.msaa_3d=Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
 wrap.add_child(vp)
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
  if audio.has_method("loop_at"):
   rolling=audio.loop_at("rolling",Vector3(1,.22,0),-10.,21.,train)
   motor=audio.loop_at("traction",Vector3(1,.26,0),-14.,19.,train)
   curves=audio.loop_at("curve",Vector3(0,.22,-.8),-17.,16.,train)
   passengers=audio.loop_at("crowd",Vector3(1,1.3,1.6),-18.,11.,train)
   escalator_audio=audio.call("loop_at","escalator",Vector3(0,-2.0,10),-20.0,11.0)
   platform_audio=audio.call("loop_at","platform",Vector3(0,-4.8,23),-14.0,23.0)
   chatter_audio=audio.call("loop_at","crowd",Vector3(1,-5.1,21),-14.0,11.0)
 gallery.install(self,env)
 announcer.setup(train)
 _hud()
 if not line.is_empty():
  metro_map.install_sign(game.transit_network,gallery.platform,Vector3(-6.0,PLATFORM_Y+2.01,17.92),0.,3.35)
  metro_map.install_sign(game.transit_network,train,Vector3(-2.5,1.98,2.067),PI,1.49)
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

func _sign(words:String,p:Vector3,size:float,heading:float=PI,parent:Node3D=null)->void:
 var l:=Label3D.new()
 l.text=words;l.font=FONT;l.font_size=56;l.pixel_size=size;l.modulate=PALE
 l.outline_size=5;l.outline_modulate=Color("#172022")
 (root_3d if parent==null else parent).add_child(l)
 l.position=p;l.rotation.y=heading

func _light(p:Vector3,tint:String,energy:float,radius:float,parent:Node3D=null)->OmniLight3D:
 var l:=OmniLight3D.new()
 l.light_color=Color(tint);l.light_energy=energy;l.omni_range=radius
 l.omni_attenuation=1.35
 (root_3d if parent==null else parent).add_child(l);l.position=p
 return l

func _beaver(p:Vector3,index:int,parent:Node3D=null)->Sprite3D:
 var n:=Sprite3D.new()
 n.texture=ICONS[index%ICONS.size()];n.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
 n.pixel_size=1.40/maxf(1.0,n.texture.get_height());n.shaded=true;n.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
 n.modulate=[Color("#dac9ab"),Color("#c1d9c7"),Color("#daba9c")][index%3]
 (root_3d if parent==null else parent).add_child(n);n.position=p
 return n

func _build()->void:
 # Street-level concourse with visible entrance, cashier and fare line.
 _box(Vector3(0,-.12,-2.0),Vector3(10.2,.24,12.0),"5b5650")
 _box(Vector3(0,3.8,-2.0),Vector3(10.2,.24,12.0),"242724")
 for x in [-5.0,5.0]:
  _box(Vector3(x,1.8,-2),Vector3(.32,3.7,12.0),"686559")
  _box(Vector3(x*.97,.45,-2),Vector3(.12,.9,12.0),"373d3b")
 _box(Vector3(0,1.8,-7.65),Vector3(10.0,3.8,.22),"3b403d")
 _box(Vector3(0,1.1,-7.49),Vector3(2.4,2.38,.10),"293439")
 _sign("↑  ВЫХОД В ГОРОД",Vector3(0,2.64,-7.44),.004,0)
 for z in range(-6,4,3):
  _box(Vector3(0,3.60,z),Vector3(3.2,.13,.24),"b6c8c0",.78)
  _light(Vector3(0,3.35,z),"d0ddd1",1.17,6.0)
 for z in range(-7,4):
  _box(Vector3(0,.004,z),Vector3(9.75,.008,.024),"352f2d")
 for x in range(-4,5):
  _box(Vector3(x,.004,-2),Vector3(.022,.008,11.0),"352f2d")
 _box(Vector3(-3.55,.53,-2.45),Vector3(2.35,1.05,1.27),"3d5a5a")
 _box(Vector3(-3.55,1.08,-1.92),Vector3(2.46,.12,.43),"eee0b0")
 _box(Vector3(-3.55,2.21,-2.44),Vector3(2.45,.31,1.37),"334a47")
 _box(Vector3(-4.65,1.56,-2.44),Vector3(.11,1.12,1.27),"334a47")
 _box(Vector3(-2.44,1.56,-2.44),Vector3(.11,1.12,1.27),"334a47")
 _sign("КАССА",Vector3(-3.55,2.22,-1.69),.0035,0)
 _beaver(Vector3(-3.55,1.48,-2.56),2)
 _light(Vector3(-3.55,1.93,-2.40),"ffd59a",.78,2.5)
 for x in [-4.16,4.16]:
  _box(Vector3(x,.60,2.32),Vector3(1.47,1.20,.30),"535956")
 for x in [-1.52,1.52]:
  _box(Vector3(x,.68,2.32),Vector3(.63,1.35,1.03),"324249")
  _box(Vector3(x,1.38,1.96),Vector3(.25,.035,.23),"748d82",.56)
 gate_fin=_box(Vector3(0,.91,2.38),Vector3(2.55,.55,.09),"77938c",.15)
 _sign("ПЛАТФОРМА  ↓",Vector3(0,2.66,3.26),.004)
 _sign("↑  ВЫХОД",Vector3(0,2.44,2.41),.003,0)
 # Continuous inclined shaft: visible moving steps and fixed handrails.
 var shaft_len:=sqrt(pow(12.0,2)+pow(6.4,2))
 for x in [-2.32,2.32]:
  var wall:=_box(Vector3(x,-1.55,10),Vector3(.30,3.7,shaft_len+.3),"71776c")
  wall.rotation.x=atan2(6.4,12.0)
  var rail:=_box(Vector3(x*.67,-2.36,10),Vector3(.16,.16,shaft_len+.2),"1e2c31")
  rail.rotation.x=atan2(6.4,12.0)
 for i in range(31):
  steps.append(_box(Vector3.ZERO,Vector3(3.00,.17,.374),"474d4d" if i%2==0 else "555b59"))
 for z in [4.5,7.8,11.1,14.4]:
  var y:=_floor(Vector2(0,z))
  _box(Vector3(0,y+3.46,z),Vector3(2.75,.09,.19),"c6d9cd",.9)
  _light(Vector3(0,y+3.19,z),"d9ddd1",1.17,5.1)
 # Long underground station with tiled dado, platform strip and recessed track.
 _box(Vector3(0,PLATFORM_Y-.13,20.72),Vector3(29,.26,11.32),"67665e")
 _box(Vector3(0,PLATFORM_Y-1.11,29.5),Vector3(68,.27,5.6),"22292c")
 _box(Vector3(0,PLATFORM_Y+4.1,23.5),Vector3(39,.32,19),"252a2a")
 for x in [-15.0,15.0]:
  _box(Vector3(x,PLATFORM_Y+1.85,19.65),Vector3(.37,4.0,9.3),"6f776b")
 _box(Vector3(0,PLATFORM_Y+1.87,32.1),Vector3(36,4.1,.29),"666b61")
 _box(Vector3(0,PLATFORM_Y+.62,31.89),Vector3(36,1.34,.12),"415a59")
 _box(Vector3(0,PLATFORM_Y+2.92,31.79),Vector3(35,.025,.17),"b5a776",.34)
 for panel_x in range(-16,17,4):
  _box(Vector3(panel_x,PLATFORM_Y+1.81,31.87),Vector3(3.92,.025,.10),"424b46")
  _box(Vector3(panel_x,PLATFORM_Y+2.42,31.80),Vector3(2.28,.42,.09),"263d3f")
  _sign(station_name,Vector3(panel_x,PLATFORM_Y+2.42,31.75),.0025)
  _box(Vector3(panel_x,PLATFORM_Y+3.45,30.52),Vector3(1.38,.13,.20),"c9d4c3",.88)
  _light(Vector3(panel_x,PLATFORM_Y+3.24,30.52),"e2e7ce",1.15,5.5)
 _box(Vector3(0,PLATFORM_Y+.02,26.23),Vector3(29,.04,.32),"d6ab52",.14)
 for x in range(-14,15):
  _box(Vector3(x+.25,PLATFORM_Y+.028,26.19),Vector3(.13,.01,.23),"f3c964",.16)
 for z in [28.85,30.05]:
  _box(Vector3(0,PLATFORM_Y-1.0,z),Vector3(69,.13,.13),"576166")
 for x in range(-34,35):
  _box(Vector3(x,PLATFORM_Y-1.0,29.45),Vector3(.25,.13,2.32),"3c3934")
 for x in [-12.0,-8.0,-4.0,4.0,8.0,12.0]:
  _box(Vector3(x,PLATFORM_Y+1.74,17.1),Vector3(.65,3.54,.65),"838270")
  _box(Vector3(x,PLATFORM_Y+3.38,17.1),Vector3(.88,.31,.89),"514f45")
  _box(Vector3(x,PLATFORM_Y+3.77,22),Vector3(2.96,.14,.18),"c3d7d2",.74)
  _light(Vector3(x,PLATFORM_Y+3.56,22),"c5d5c7",1.2,6)
 for z in range(16,26):
  _box(Vector3(0,PLATFORM_Y+.004,z),Vector3(28,.008,.016),"454541")
 for x in range(-14,15):
  _box(Vector3(x,PLATFORM_Y+.004,20.65),Vector3(.016,.008,10.0),"454541")
 for x in [-10.0,9.0]:
  _box(Vector3(x,PLATFORM_Y+.50,19.15),Vector3(2.8,.20,.53),"5b493d")
  _box(Vector3(x,PLATFORM_Y+.81,18.86),Vector3(2.8,.51,.13),"6d5542")
 _box(Vector3(0,PLATFORM_Y+2.60,17.43),Vector3(5.15,.42,.18),"203b40")
 _sign(station_name,Vector3(0,PLATFORM_Y+2.60,17.54),.005,0)
 _sign("↑  ВЫХОД В ГОРОД",Vector3(0,PLATFORM_Y+2.65,15.92),.0035,0)
 _build_train()

func _build_train()->void:
 train=Node3D.new();root_3d.add_child(train)
 train.position=Vector3(0,PLATFORM_Y,29.32)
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
 return lerpf(0.0,PLATFORM_Y,clampf((p.y-4.0)/12.0,0.0,1.0))

func _can_move(p:Vector2)->bool:
 if p.y< -7.10 or p.y>31.28:return false
 if p.y<4.2:
  if absf(p.x)>4.8:return false
  if Rect2(-4.86,-3.22,2.56,1.55).grow(.19).has_point(p):return false
  if absf(p.y-2.33)<.38 and (not (ticket or arriving) or absf(p.x)>1.05):return false
 elif p.y<16.18:
  if absf(p.x)>1.40:return false
 elif p.y<=26.18:
  if absf(p.x)>14.2:return false
  for x in [-12.0,-8.0,-4.0,4.0,8.0,12.0]:
   if absf(p.x-x)<.48 and absf(p.y-17.1)<.48:return false
  for x in [-10.0,9.0]:
   if absf(p.x-x)<1.55 and absf(p.y-19.15)<.42:return false
 else:
  if absf(p.x)>7.67:return false
  if p.y>=27.49 and not gallery.cabin_clear(p):return false
  if (not train_open or door_slide<.78) and (not boarding or p.y<27.5):return false
  if p.y<27.49 and not _at_door(p.x):return false
 return true

func _at_door(x:float)->bool:
 for mark:float in MARKS:
  if absf(x-mark)<.65:return true
 return false

func _can_buy()->bool:
 return not arriving and not ticket and pose.distance_to(Vector2(-3.55,-1.23))<1.38

func _top_exit()->bool:
 return pose.y< -5.70 and absf(pose.x)<1.70

func _interact()->void:
 if is_instance_valid(metro_map) and metro_map.visible:return
 if _can_buy():
  if line.is_empty():return
  if game.money<FARE:return
  game.money-=FARE;game.update_hud()
  ticket=true
 elif _top_exit() and not boarding:
  metro_exited.emit(current_stop)

func cancel()->void:
 if is_instance_valid(metro_map) and metro_map.visible:
  _toggle_map()
  return
 # Escape restores a way out on both sides; a rider is never ejected in-tunnel.
 if not arriving and not boarding and not ticket:closed.emit()
 elif _top_exit() and not boarding:metro_exited.emit(current_stop)

func _hud()->void:
 var header:=MarginContainer.new();add_child(header)
 header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 header.add_theme_constant_override("margin_left",16);header.add_theme_constant_override("margin_top",10)
 header.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var box:=VBoxContainer.new();header.add_child(box);box.mouse_filter=Control.MOUSE_FILTER_IGNORE
 hud_title=Label.new();hud_title.text=station_name;hud_title.add_theme_font_override("font",FONT)
 hud_title.add_theme_font_size_override("font_size",22);box.add_child(hud_title)
 status=Label.new();status.add_theme_font_size_override("font_size",15);box.add_child(status)
 for l in [hud_title,status]:
  l.add_theme_color_override("font_color",PALE);l.add_theme_color_override("font_shadow_color",Color("#111517"))
  l.add_theme_constant_override("shadow_offset_x",2);l.add_theme_constant_override("shadow_offset_y",2)
 var dock:=VBoxContainer.new();add_child(dock);dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
 dock.offset_left=-290;dock.offset_right=-12;dock.offset_top=-128;dock.offset_bottom=-12
 dock.alignment=BoxContainer.ALIGNMENT_END;dock.mouse_filter=Control.MOUSE_FILTER_IGNORE
 action=Button.new();action.custom_minimum_size=Vector2(0,51)
 action.pressed.connect(_interact);dock.add_child(action)
 var center:=Label.new();add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 center.offset_left=-8;center.offset_top=-14;center.text="·";center.mouse_filter=Control.MOUSE_FILTER_IGNORE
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
 MetroMap.decorate(map_button)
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
 var near_counter:=pose.y> -4.5 and pose.y<2.19
 return not line.is_empty() and (near_counter or pose.y>=27.5 and boarding or pose.y>=16.18 and pose.y<=26.18)

func _toggle_map()->void:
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
 phase+=dt
 var raw:=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S)))
 raw=(raw+Vector2(stick.x,-stick.y)).limit_length(1.0)
 var look:=Vector2(float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_UP)))
 if is_instance_valid(metro_map) and metro_map.visible:
  raw=Vector2.ZERO;look=Vector2.ZERO
 _look(look*dt*130.0)
 var movement:=Vector2(raw.x,-raw.y).rotated(-yaw)*dt*3.1
 # The stairs move; the down side carries an idle passenger, the return side
 # carries one up. At each end walking can exit the belt normally.
 if pose.y>4.32 and pose.y<15.68:
  movement.y+=dt*(1.28 if not arriving else -1.28)
 var next:=pose+Vector2(movement.x,0)
 if _can_move(next):pose=next
 next=pose+Vector2(0,movement.y)
 if _can_move(next):pose=next
 if ticket and pose.y>2.75:gate_used=true
 gate_fin.visible=not ticket
 if train_open and pose.y>=27.5:
  boarding=true;arriving=false
 elif boarding and train_open and pose.y<=26.18:
  boarding=false;arriving=true
 _service(dt)
 door_slide=move_toward(door_slide,1.0 if train_open else 0.0,dt*1.25)
 for i in doors.size():
  doors[i].position.x=MARKS[floori(i/2.0)]+(-.79 if i%2==0 else .79)*door_slide
 for i in steps.size():
  var z:=4.0+fposmod((phase*(-1.28 if arriving else 1.28))+float(i)*12.0/float(steps.size()),12.0)
  steps[i].position=Vector3(0,_floor(Vector2(0,z))-.084,z)
 var bob:=sin(phase*10.0)*.021*raw.length()
 # Gallery is the only owner of the moving-car / recycled platform
 # camera transform. This pose remains in the station's local frame.
 camera.position=Vector3(pose.x,_floor(pose)+1.58+bob+.013*ride_speed*sin(phase*11.),pose.y)
 camera.rotation=Vector3(pitch,yaw,.005*ride_speed*sin(travel*.57))
 gallery.step(dt)
 _mix_audio(dt)
 _feedback()

func _mix_audio(dt:float)->void:
 if not is_instance_valid(audio):return
 var enabled:bool=active and not game.sound.muted
 if not enabled and not one_shots.is_empty():_drop_cues()
 var shut:float=1.-door_slide
 # Same camera and same players. Open doors admit the station; distance from
 # the platform along the rails removes it on departure and brings it back.
 cabin_acoustics=move_toward(cabin_acoustics,shut if boarding else 0.,dt*3.2)
 var platform_leak:float=1.-.91*cabin_acoustics
 if moving and is_instance_valid(platform_audio):
  platform_leak*=1.-smoothstep(5.,18.,absf(train.global_position.x-platform_audio.global_position.x))
 var here:Vector3=camera.global_position
 var identity:="%s/%d"%[line.get("id",""),departure_number]
 var duck_db:float=announcer.tick(dt,train.visible,here,enabled,identity,train_open,moving,dwell_left,travel,current_stop,next_stop)
 var under_pa:=db_to_linear(-duck_db)
 for voice in one_shots:
  if is_instance_valid(voice):voice.volume_db=float(voice.get_meta(&"metro_base_db",-12.))-duck_db*.82
 platform_leak*=under_pa
 audio.zone(escalator_audio,here,0. if moving else (1.-cabin_acoustics)*under_pa,enabled)
 audio.zone(platform_audio,here,platform_leak,enabled)
 audio.zone(chatter_audio,here,platform_leak,enabled)
 var motion:=ride_speed
 if not boarding and leaving>0.:
  motion=(6.-leaving)/6.*.57
 elif not reached_train and not boarding and not closing and wait_left<8.:
  motion=sin(clampf(wait_left/8.,0.,1.)*PI)*.57
 var hum:=smoothstep(.0,.8,motion)*under_pa
 var car_enabled:bool=enabled and train.visible
 audio.zone(rolling,here,hum,car_enabled)
 audio.zone(motor,here,hum*(.86+.14*cabin_acoustics)*(1.-.52*smoothstep(.35,.8,travel/maxf(1.,leg_seconds))),car_enabled)
 var squeal:float=hum*maxf(0.,sin(travel*.57))*.76 if moving else 0.
 audio.zone(curves,here,squeal,car_enabled)
 audio.zone(passengers,here,lerpf(.36,1.,smoothstep(25.3,28.2,pose.y))*under_pa,car_enabled)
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
 return (boarding or pose.y>=16.18) and (closing or train_open and dwell_left<=MetroPA.DOOR_WARNING)

func _alternate(at:String)->Dictionary:
 if not is_instance_valid(metro_map) or line.is_empty():return {}
 for other:String in metro_map.connections.get(at,[]):
  if other!=line.id:return metro_map.line_info(other)
 return {}

func _map_state()->Dictionary:
 var station:=str(current_stop.get("id",""))
 var route_id:=str(line.get("id",""))
 if route_id.is_empty():return {}
 var ids:Array=line.stop_ids
 var terminal:Dictionary=game.transit_network.stop(ids.back() if direction>0 else ids.front())
 var station_ix:=ids.find(station)
 var name:=str(terminal.get("name",""))
 var label:=" %s → %s"%[line.name,name]
 var here:="Ты здесь · "+station_name
 var now:=""
 var follow:=""
 var transfer:=""
 var next_offer:=_service_option(departure_number+1)
 var transfer_id:String=metro_map.transfer_stop(station,route_id,direction)
 var transfer_name:String=metro_map.name_of(transfer_id)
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
 if _warning():now="Внимание: двери закрываются" if closing else "Двери закроются через %d с"%ceili(maxf(0.,dwell_left))
 if not transfer_id.is_empty():
  var distance:=absi(ids.find(transfer_id)-station_ix)
  if boarding and moving and distance==0:
   # The platform behind the train is not an upcoming interchange.
   transfer_id="";transfer_name=""
  elif transfer_id==station:transfer="Здесь пересадка · выйди на платформу" if boarding else "Пересадка здесь · тот же билет"
  else:transfer="%s · через %d ост."%[transfer_name,distance]
 var alternate:=_alternate(transfer_id)
 if not alternate.is_empty():
  if station==transfer_id:
   transfer="Здесь на %s · %s"%[alternate.name,"выйди из вагона" if boarding else "тот же билет"]
  else:transfer="%s · через %d ост. на %s"%[transfer_name,absi(ids.find(transfer_id)-station_ix),alternate.name]
 if transfer.is_empty():transfer="В этом направлении пересадки нет"
 if boarding:
  if transfer_id==station and not moving:follow="Выйди и дождись состава другой линии."
  else:follow="Остановку не выбирают: выход через двери."
 elif not next_offer.is_empty():
  var next_row:Dictionary=next_offer.row
  if leaving>0.:follow="Следующий: %s → %s"%[next_row.name,next_offer.terminal]
  else:follow="Следом: %s → %s"%[next_row.name,next_offer.terminal]
 return {"station":station,"line":route_id,"next_station":next_stop.get("id",""),"service":departure_number,
  "boarded":boarding,"moving":moving,"progress":snappedf(travel/maxf(.1,leg_seconds),.01),"here_label":here,
  "current_label":label,"now":now,"warning":_warning(),"transfer":transfer_id,"transfer_label":transfer,"follow":follow,
  "upcoming_line":str(next_offer.get("line","")),"terminal":name,"transfer_color":alternate.get("color",MetroMap.INK)}

func _feedback()->void:
 hud_title.text=station_name+(" · "+line.name if not line.is_empty() else "")
 var map_open:bool=is_instance_valid(metro_map) and metro_map.visible
 var can_open:=_map_access()
 var live:=_map_state() if is_instance_valid(metro_map) and (map_open or can_open or pose.y>=16.18) else {}
 action.visible=not map_open and (_can_buy() or _top_exit())
 action.disabled=_can_buy() and (line.is_empty() or game.money<FARE)
 action.text=("Купить билет · %d"%FARE) if _can_buy() else "На улицу"
 if boarding:
  status.text=("Следующая · "+next_stop.name) if moving or closing else ("Стоянка · %d с → %s"%[ceili(maxf(0.,dwell_left)),next_stop.name])
 elif pose.y>=16.18 and not live.is_empty():
  status.text=live.current_label+"  ·  "+live.now if not _warning() else live.current_label
 elif arriving and pose.y<16.2:status.text="Выход в город"
 elif not ticket:
  status.text="Билет на поездку с пересадкой" if _can_buy() else "Касса у стойки · движение слева, обзор справа"
  if _can_buy() and game.money<FARE:status.text="На билет нужно %d. У тебя: %d."%[FARE,game.money]
 elif pose.y<4.0:status.text="Билет куплен · пройди через турникет"
 else:status.text="Эскалатор на платформу"
 # Use the existing second line, not a floating control over the warning,
 # exit or diagram. Show the real interchange line and its diagram colour.
 var tint:=PALE
 if boarding and not line.is_empty():
  var actual:=_alternate(current_stop.id) if not moving and not closing else {}
  var change:=actual if not actual.is_empty() else _alternate(next_stop.id)
  if not change.is_empty():
   tint=change.color
   if not actual.is_empty():
    status.text="Здесь пересадка на %s · стоянка %d с"%[change.name,ceili(maxf(0.,dwell_left))]
   else:status.text+=" · Пересадка на "+str(change.name)
 if status.get_theme_color("font_color")!=tint:status.add_theme_color_override("font_color",tint)
 door_notice.visible=not map_open and _warning()
 if door_notice.visible:
  door_notice.text="Осторожно, двери закрываются" if closing else "Двери закроются через %d с"%ceili(maxf(0.,dwell_left))
 map_button.visible=can_open and not map_open
 if is_instance_valid(metro_map) and (map_open or can_open):
  metro_map.set_live(live)

func _look(delta:Vector2)->void:
 yaw=wrapf(yaw-delta.x*.004,-PI,PI)
 pitch=clampf(pitch-delta.y*.0038,-.81,.81)

func _gui_input(event:InputEvent)->void:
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
 if not event is InputEventKey or not event.pressed or event.echo:return
 if event.keycode==KEY_M:
  _toggle_map();get_viewport().set_input_as_handled()
 elif event.keycode in [KEY_E,KEY_ENTER]:
  _interact();get_viewport().set_input_as_handled()

func clear_controls()->void:
 stick_id=-1;look_id=-1;stick=Vector2.ZERO

func set_focused(value:bool)->void:
 active=value;clear_controls()
 if not active:
  _drop_cues()
  announcer.stop()
 if is_instance_valid(camera):_mix_audio(0.0)

func _exit_tree()->void:
 announcer.stop()
