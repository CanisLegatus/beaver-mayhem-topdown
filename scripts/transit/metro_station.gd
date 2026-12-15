extends Control
## A single walkable concourse, platform and stationary carriage. The train
## journey swaps in only after the passenger has walked through open doors.
signal destination_selected(index:int)
signal closed
const FARE:=8
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const PLATFORM_Y:=-6.4
const is_bus:=false
const BOARD_X:=0.0
const MARKS:=[-5.0,0.0,5.0]
const PALE:=Color("#e4d8bd")
const ICONS:=[preload("res://assets/civilian_beaver.png"),preload("res://assets/district_frontier/beaver_resident.png"),preload("res://assets/civilian_cook.png")]
var game
var station_name:=""
var entries:Array=[]
var arriving:=false
var ticket:=false
var gate_used:=false
var came_for_train:=false
var reached_train:=false
var paid_exit:=false
var wait_left:=0.0
var dwell_left:=0.0
var destination:=-1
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
var occupants:Array[Sprite3D]=[]
var commuters:Array[Sprite3D]=[]
var audio
var offer_cue:=false
var brake_cue:=false
var approach_voice:AudioStreamPlayer3D
var brake_voice:AudioStreamPlayer3D
var escalator_audio:AudioStreamPlayer3D
var platform_audio:AudioStreamPlayer3D
var chatter_audio:AudioStreamPlayer3D
var mats:Dictionary={}
var hud_title:Label
var status:Label
var action:Button
var chooser:OptionButton
var stick_id:=-1
var look_id:=-1
var stick_start:=Vector2.ZERO
var stick:=Vector2.ZERO
var mouse_look:=false

func setup(owner,stop:Dictionary,options:Array,returning:=false)->void:
 game=owner
 station_name=str(stop.get("name","Метро"))
 entries=options
 arriving=returning
 ticket=returning
 gate_used=returning
 came_for_train=returning
 reached_train=returning
 train_open=returning
 door_slide=1.0 if returning else 0.0
 if arriving:
  pose=Vector2(0,29.3)
  yaw=0.0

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
 camera=Camera3D.new();camera.fov=71.0;camera.near=.04;camera.far=108
 root_3d.add_child(camera);camera.current=true
 var script:=load("res://scripts/transit/metro_audio.gd") as GDScript if ResourceLoader.exists("res://scripts/transit/metro_audio.gd") else null
 if script!=null and script.can_instantiate():
  audio=script.new();root_3d.add_child(audio)
  if audio.has_method("loop_at"):
   escalator_audio=audio.call("loop_at","escalator",Vector3(0,-2.0,10),-20.0,11.0)
   platform_audio=audio.call("loop_at","platform",Vector3(0,-4.8,23),-14.0,23.0)
   chatter_audio=audio.call("loop_at","crowd",Vector3(1,-5.1,21),-14.0,11.0)
 _hud();_advance(0.0)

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
 for x in [-3.34,3.34]:
  _box(Vector3(x,.60,2.32),Vector3(3.31,1.20,.30),"535956")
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
 for i in range(7):
  commuters.append(_beaver(Vector3(-10.0+3.17*i,PLATFORM_Y+.72,20.3+float(i%3)*1.62),i))
 _build_train()

func _build_train()->void:
 train=Node3D.new();root_3d.add_child(train)
 train.position=Vector3(0,PLATFORM_Y,29.32)
 _box(Vector3(0,-.075,0),Vector3(16.0,.15,4.55),"374d4d",0,train)
 _box(Vector3(0,2.65,0),Vector3(16.0,.2,4.55),"667775",0,train)
 for x in [-8.0,8.0]:
  _box(Vector3(x,1.25,0),Vector3(.16,2.60,4.55),"36494c",0,train)
 _box(Vector3(0,1.26,2.24),Vector3(16.0,2.62,.13),"456063",0,train)
 _box(Vector3(0,2.48,-2.24),Vector3(16.0,.36,.15),"437071",0,train)
 _box(Vector3(0,.13,-2.24),Vector3(16.0,.26,.15),"3b6469",0,train)
 for x in [-6.9,-2.5,2.5,6.9]:
  var width:=2.5 if absf(x)>6.0 else 3.13
  _box(Vector3(x,.64,-2.23),Vector3(width,.79,.18),"407379",0,train)
  _box(Vector3(x,1.39,-2.23),Vector3(width,.72,.10),"243840",0,train)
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
  occupants.append(_beaver(Vector3(x+.69,.88,1.30),doors.size(),train))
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
  if not train_open or door_slide<.78 or absf(p.x)>7.67:return false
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
 if _can_buy():
  if entries.is_empty():return
  if game.money<FARE:return
  game.money-=FARE;game.update_hud()
  ticket=true;destination=chooser.selected
 elif _top_exit() and not boarding:
  closed.emit()

func cancel()->void:
 # Escape restores a way out on both sides; a rider is never ejected in-tunnel.
 if not arriving and not boarding and not ticket:closed.emit()
 elif _top_exit() and not boarding:closed.emit()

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
 chooser=OptionButton.new();chooser.custom_minimum_size=Vector2(0,49)
 for entry:Dictionary in entries:chooser.add_item(str(entry.get("name","Станция")))
 if not entries.is_empty():chooser.select(0)
 dock.add_child(chooser)
 action=Button.new();action.custom_minimum_size=Vector2(0,51)
 action.pressed.connect(_interact);dock.add_child(action)
 var center:=Label.new();add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 center.offset_left=-8;center.offset_top=-14;center.text="·";center.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _process(dt:float)->void:
 if active and not boarding:_advance(dt)

func _advance(dt:float)->void:
 phase+=dt
 var raw:=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S)))
 raw=(raw+Vector2(stick.x,-stick.y)).limit_length(1.0)
 var look:=Vector2(float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_UP)))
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
 if not arriving and gate_used and pose.y>16.2 and not came_for_train:
  came_for_train=true
  wait_left=13.0+float(absi(station_name.hash())%6)
  dwell_left=16.0
 if came_for_train and not arriving:
  if leaving>0.0:leaving=maxf(0.0,leaving-dt)
  else:wait_left=maxf(0.0,wait_left-dt)
  if leaving<=0.0 and 0.0<wait_left and wait_left<=12.0 and not offer_cue:
   offer_cue=true
   if audio!=null and audio.has_method("play_at") and not game.sound.muted:
    approach_voice=audio.call("play_at","approach",Vector3(15,PLATFORM_Y+.6,29),-3.0,58.0)
  if leaving<=0.0 and 0.0<wait_left and wait_left<=5.4 and not brake_cue:
   brake_cue=true
   if audio!=null and audio.has_method("play_at") and not game.sound.muted:
    brake_voice=audio.call("play_at","brake",Vector3(15,PLATFORM_Y+.36,29),-7.0,48.0)
  if wait_left<=0.0 and not reached_train:
   reached_train=true;train_open=true
   if audio!=null and audio.has_method("play_at") and not game.sound.muted:
    audio.call("play_at","door_open",Vector3(0,PLATFORM_Y+1.15,27),-7.0,22.0)
  elif reached_train and train_open:
   dwell_left-=dt
   if dwell_left<=0.0:
    train_open=false;reached_train=false;wait_left=14;dwell_left=16;offer_cue=false;brake_cue=false;leaving=6.0
    if audio!=null and audio.has_method("play_at") and not game.sound.muted:
     audio.call("play_at","door_close",Vector3(0,PLATFORM_Y+1.15,27),-7.0,22.0)
 var offset:=0.0 if arriving else 45.0*smoothstep(0.0,8.0,wait_left)
 if leaving>0.0:offset=-45.0*pow(clampf((5.2-leaving)/5.2,0.0,1.0),2.0)
 train.visible=arriving or leaving>0.0 or (came_for_train and wait_left<8.0)
 train.position.x=offset
 if is_instance_valid(approach_voice):approach_voice.position.x=offset-6.2
 if is_instance_valid(brake_voice):brake_voice.position.x=offset-2.0
 door_slide=move_toward(door_slide,1.0 if train_open else 0.0,dt*1.25)
 for i in doors.size():
  doors[i].position.x=MARKS[floori(i/2.0)]+(-.79 if i%2==0 else .79)*door_slide
 for i in steps.size():
  var z:=4.0+fposmod((phase*(-1.28 if arriving else 1.28))+float(i)*12.0/float(steps.size()),12.0)
  steps[i].position=Vector3(0,_floor(Vector2(0,z))-.084,z)
 for i in commuters.size():
  var base_x:=-10.0+3.17*i
  commuters[i].position.x=base_x+sin(phase*(.34+.02*i)+i)*.37
  commuters[i].position.z=20.3+float(i%3)*1.62+sin(phase*.46+i)*.15
 if not arriving and train_open and pose.y>28.09:
  boarding=true;destination_selected.emit(destination);return
 var bob:=sin(phase*10.0)*.021*raw.length()
 camera.position=Vector3(pose.x,_floor(pose)+1.58+bob,pose.y)
 camera.rotation=Vector3(pitch,yaw,0)
 for source in [escalator_audio,platform_audio,chatter_audio,approach_voice,brake_voice]:
  if is_instance_valid(source):source.stream_paused=game.sound.muted
 _feedback()

func _feedback()->void:
 chooser.visible=_can_buy()
 action.visible=_can_buy() or _top_exit()
 action.disabled=_can_buy() and (entries.is_empty() or game.money<FARE)
 action.text=("Купить билет · %d"%FARE) if _can_buy() else "На улицу"
 if arriving:
  status.text="Выйди из вагона, поднимись к вестибюлю" if not _top_exit() else "Выход в город"
 elif not ticket:
  status.text="Выбери станцию и купи билет" if _can_buy() else "Касса слева · WASD / ходьба слева"
  if _can_buy() and game.money<FARE:status.text="На билет нужно %d. У тебя: %d."%[FARE,game.money]
 elif pose.y<4.0:status.text="Билет куплен · пройди через турникет"
 elif pose.y<16.2:status.text="Эскалатор на платформу"
 elif train_open:status.text="Двери открываются" if door_slide<.78 else "Двери открыты · зайди в вагон"
 elif leaving>0.0:status.text="Поезд отправляется"
 elif wait_left<=8.0:status.text="Поезд прибывает · не заходи за жёлтую линию"
 else:status.text="Следующий поезд через %d с"%ceili(wait_left)

func _look(delta:Vector2)->void:
 yaw=wrapf(yaw-delta.x*.004,-PI,PI)
 pitch=clampf(pitch-delta.y*.0038,-.81,.81)

func _gui_input(event:InputEvent)->void:
 if not active:return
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
 if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E,KEY_ENTER]:
  _interact();get_viewport().set_input_as_handled()

func clear_controls()->void:
 stick_id=-1;look_id=-1;stick=Vector2.ZERO

func set_focused(value:bool)->void:
 active=value;clear_controls()
 for source in [escalator_audio,platform_audio,chatter_audio,approach_voice,brake_voice]:
  if is_instance_valid(source):source.stream_paused=not active or game.sound.muted
