extends Control
## One bounded presentation viewport per trip. It never advances the outdoor sim.
signal arrived
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const CREAM:=Color("#f6dfb4")
const TEAL:=Color("#9fded7")
const PITCH_LIMIT:=.43
const YAW_LIMIT:=1.00
var game
var itinerary:Dictionary={}
var mode:="metro"
var total:=1.0
var elapsed:=0.0
var finished:=false
var active:=true
var viewport:SubViewport
var rig:Node3D
var camera:Camera3D
var window_feed:Node3D
var cabin:Node3D
var track:Array[Node3D]=[]
var stations:Array[Node3D]=[]
var materials:Dictionary={}
var meshes:Dictionary={}
var yaw:=0.0
var pitch:=0.0
var nudged:=false
var finger:=-1
var transit_name:Label
var details:Label
var progress:ProgressBar
var motion:=0.0
var rail_stream:AudioStreamPlayer
var display_stops:Array[String]=[]
var viewport_wrap:SubViewportContainer

func setup(owner,journey:Dictionary)->void:
 game=owner
 itinerary=journey.duplicate(true)
 mode="bus" if str(journey.get("mode",journey.get("kind","metro"))).to_lower() in ["bus","автобус"] else "metro"
 total=maxf(.1,float(journey.get("seconds",8.0)))
 for value in journey.get("stops",[]):
  var name_:=_stop_name(value,"")
  if not name_.is_empty():display_stops.append(name_)
 var source_name:=_stop_name(journey.get("from"),"")
 if not display_stops.is_empty() and display_stops.front()==source_name:display_stops.pop_front()
 var destination_name:=_stop_name(journey.get("to"),"")
 if not destination_name.is_empty() and (display_stops.is_empty() or display_stops.back()!=destination_name):display_stops.append(destination_name)

func _stop_name(value,fallback:String)->String:
 if value is Dictionary:return str(value.get("name",value.get("title",fallback)))
 if value==null or str(value).is_empty():return fallback
 return str(value)

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 viewport_wrap=SubViewportContainer.new();viewport_wrap.stretch=true
 viewport_wrap.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(viewport_wrap);viewport_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 viewport=SubViewport.new();viewport.own_world_3d=true
 viewport.msaa_3d=Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
 viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 viewport_wrap.add_child(viewport)
 rig=Node3D.new();viewport.add_child(rig)
 window_feed=Node3D.new();rig.add_child(window_feed)
 cabin=Node3D.new();rig.add_child(cabin)
 _light()
 if mode=="bus":_bus()
 else:_subway()
 camera=Camera3D.new();camera.fov=65.0;camera.near=.04;cabin.add_child(camera)
 camera.current=true
 _hud()
 _mount_audio()
 _step(0.0)

func _mat(c:String,emission:=0.0,rough:=.68)->StandardMaterial3D:
 var key:="%s/%s/%s"%[c,emission,rough]
 if not materials.has(key):
  var m:=StandardMaterial3D.new();m.albedo_color=Color(c);m.roughness=rough
  if emission>0.0:m.emission_enabled=true;m.emission=Color(c);m.emission_energy_multiplier=emission
  materials[key]=m
 return materials[key]

func _box(parent:Node3D,p:Vector3,s:Vector3,c:String,emission:=.0,rough:=.68)->MeshInstance3D:
 var mesh:BoxMesh=meshes.get(s)
 if mesh==null:mesh=BoxMesh.new();mesh.size=s;meshes[s]=mesh
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=_mat(c,emission,rough)
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n);n.position=p
 return n

func _bar(parent:Node3D,p:Vector3,size_:float,long_:float,c:String)->MeshInstance3D:
 var n:=MeshInstance3D.new();var mesh:=CylinderMesh.new()
 mesh.radial_segments=12;mesh.height=long_;mesh.top_radius=size_;mesh.bottom_radius=size_
 n.mesh=mesh;n.material_override=_mat(c,0.,.38)
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n);n.position=p
 return n

func _text(parent:Node3D, words:String,p:Vector3,px:float,font_size:=52,turn:=0.0,tint:=CREAM)->Label3D:
 var label:=Label3D.new();label.font=FONT;label.font_size=font_size;label.pixel_size=px
 label.outline_size=5;label.outline_modulate=Color("#16232b");label.modulate=tint
 label.text=words;label.no_depth_test=false;parent.add_child(label);label.position=p;label.rotation.y=turn
 return label

func _light()->void:
 var world:=WorldEnvironment.new();var env:=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("#8cb9c7" if mode=="bus" else "#091118")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#e9ebd9" if mode=="bus" else "#b3c9cc")
 env.ambient_light_energy=.75
 world.environment=env;rig.add_child(world)
 for z in [-3.6,.4,4.0]:
  var lamp:=OmniLight3D.new();cabin.add_child(lamp);lamp.position=Vector3(0,2.14,z)
  lamp.omni_range=4.2;lamp.light_color=Color("#fbe6b7" if mode=="bus" else "#bbece6")
  lamp.light_energy=.78 if mode=="bus" else .67
 if mode=="bus":
  var sun:=DirectionalLight3D.new();rig.add_child(sun);sun.rotation_degrees=Vector3(-43,-47,0)
  sun.light_color=Color("#fff1c6");sun.light_energy=.62

func _subway()->void:
 _box(cabin,Vector3(0,-.055,0),Vector3(2.94,.11,11.50),"425b60")
 _box(cabin,Vector3(0,2.45,0),Vector3(2.94,.18,11.50),"293941")
 _box(cabin,Vector3(0,1.20,-5.75),Vector3(2.94,2.40,.11),"476266")
 _box(cabin,Vector3(0,1.20,5.75),Vector3(2.94,2.40,.11),"476266")
 _box(cabin,Vector3(0,1.103,-5.675),Vector3(.80,1.84,.050),"263d42")
 _box(cabin,Vector3(0,1.45,-5.641),Vector3(.39,.45,.025),"12272c")
 _box(cabin,Vector3(.30,1.15,-5.637),Vector3(.026,.085,.035),"efc380")
 _box(cabin,Vector3(0,2.18,-5.654),Vector3(1.38,.22,.036),"1d2b2f")
 _text(cabin,"МЕТРО  •  ПЕРЕГОН",Vector3(0,2.18,-5.626),.0025,54)
 for i in 12:_box(cabin,Vector3(0,.006,-5.4+i*.99),Vector3(2.84,.013,.024),"607377")
 for side in [-1,1]:
  var x:=1.44*float(side)
  for at:Vector2 in [Vector2(.40,.81),Vector2(2.19,.41)]:
   _box(cabin,Vector3(x,at.x,0),Vector3(.14,at.y,11.44),"557777" if at.x>1 else "345058")
  for z in [-5.62,-3.49,-1.69,1.69,3.49,5.62]:
   _box(cabin,Vector3(x,1.33,z),Vector3(.15,1.13,.14),"547279")
  for z in [-4.62,-2.61,2.61,4.62]:
   _box(cabin,Vector3(x-.034*side,.794,z),Vector3(.16,.047,1.72),"a4aba0")
   _box(cabin,Vector3(x-.034*side,1.951,z),Vector3(.16,.047,1.72),"a4aba0")
   for width in [-.84,.84]:_box(cabin,Vector3(x-.034*side,1.37,z+width),Vector3(.16,1.12,.048),"9caba8")
  for z in [-3.51,3.51]:
   _box(cabin,Vector3(x-.14*side,.325,z),Vector3(.49,.55,2.73),"34494e")
   _box(cabin,Vector3(x-.26*side,.595,z),Vector3(.66,.121,2.76),"844c53")
   _box(cabin,Vector3(x-.095*side,.865,z),Vector3(.18,.48,2.74),"9a5960")
   for j in 4:
    _box(cabin,Vector3(x-.25*side,.66,z+float(j-1.5)*.64),Vector3(.61,.025,.02),"60343d")
   for end in [-1,1]:
    _bar(cabin,Vector3(x-.48*side,1.17,z+1.41*end),.020,2.34,"c7d7cd")
  # Double doors with real portal windows and textured threshold.
  for door_side in [-1,1]:
   var z:=.43*float(door_side)
   _box(cabin,Vector3(x-.010*side,.40,z),Vector3(.14,.81,.82),"607f80")
   _box(cabin,Vector3(x-.010*side,1.91,z),Vector3(.14,.32,.82),"789499")
   for edge in [-.385,.385]:_box(cabin,Vector3(x-.014*side,1.27,z+edge),Vector3(.14,.96,.043),"acbab3")
   _box(cabin,Vector3(x-.11*side,1.07,z-.28*door_side),Vector3(.028,.102,.056),"e5bc7b")
  _box(cabin,Vector3(x-.13*side,.018,0),Vector3(.11,.024,1.8),"c8a05b")
  _box(cabin,Vector3(x-.063*side,2.12,0),Vector3(.10,.14,1.90),"1e363e")
  _text(cabin,"БОБРОВСКОЕ МЕТРО  •  ВАГОН",Vector3(x-.121*side,2.12,0),.0014,52,-PI*.5*side,TEAL)
 for rail in [-.67,.67]:
  _box(cabin,Vector3(rail,2.34,0),Vector3(.13,.05,10.45),"b6f0dc",.78)
  for j in 8:
   var bar:=_bar(cabin,Vector3(rail,2.17,-4.7+j*1.35),.014,.29,"829e9d");bar.rotation.x=PI*.5
   var loop:=_bar(cabin,Vector3(rail,2.11,-4.7+j*1.35),.010,.20,"b48f63");loop.rotation.z=PI*.5
 for i in 9:_tunnel_chunk(i)
 for i in 2:_platform(i)

func _tunnel_chunk(i:int)->void:
 var node:=Node3D.new();window_feed.add_child(node);track.append(node)
 var band:="1f313b" if i%2==0 else "253943"
 for side in [-1,1]:
  var x:=2.46*float(side)
  _box(node,Vector3(x,1.0,0),Vector3(.24,4.0,4.98),band)
  _box(node,Vector3(x-.155*side,1.40,0),Vector3(.19,3.8,.29),"3d535a")
  _box(node,Vector3(x-.18*side,1.50,-.88),Vector3(.07,.063,.17),"519289",.78)
  _box(node,Vector3(x-.13*side,.77,0),Vector3(.043,.029,4.99),"7c6150")
  _box(node,Vector3(x-.13*side,.88,0),Vector3(.043,.029,4.99),"444f55")
  if i%3==0:_box(node,Vector3(x-.173*side,1.95,2.01),Vector3(.095,.065,.63),"fbc574",.85)
 _box(node,Vector3(0,-.26,0),Vector3(4.7,.16,5.0),"212c34")

func _platform(index:int)->void:
 var station:=Node3D.new();window_feed.add_child(station);stations.append(station)
 # Platform occupies the opposite side to the windowed passenger's nearest seat.
 _box(station,Vector3(2.12,.14,0),Vector3(1.05,.29,10.2),"6a7774")
 _box(station,Vector3(1.65,.296,0),Vector3(.07,.016,10.06),"deb95f",.25)
 _box(station,Vector3(2.19,1.29,0),Vector3(.15,2.50,10.04),"657b7a")
 for i in 10:
  _box(station,Vector3(2.106,.84,-4.51+i),Vector3(.040,.102,.98),"3c6d6c")
  _box(station,Vector3(2.083,1.98,-4.51+i),Vector3(.053,.081,.98),"d0e7c7",.42)
 for z0 in [-3.3,0,3.3]:
  _box(station,Vector3(2.059,1.60,z0),Vector3(.06,.31,2.42),"183c44")
  var name_:=_stop_name(itinerary.get("from") if index==0 else itinerary.get("to"),"ПЕРРОН")
  _text(station,name_.to_upper().substr(0,31),Vector3(2.017,1.60,z0),.0033,48,-PI*.5,TEAL)

func _bus()->void:
 _box(cabin,Vector3(0,-.06,0),Vector3(2.76,.12,10.8),"4d544c")
 _box(cabin,Vector3(0,2.34,0),Vector3(2.76,.15,10.82),"a6aa8e")
 _box(cabin,Vector3(0,.36,-5.38),Vector3(2.76,.72,.10),"49574e")
 _box(cabin,Vector3(0,2.13,-5.38),Vector3(2.76,.44,.10),"657167")
 _box(cabin,Vector3(0,1.25,-5.38),Vector3(.046,1.32,.08),"879182")
 _box(cabin,Vector3(-.62,.765,-4.93),Vector3(1.01,.16,.71),"2c3b39")
 var wheel:=TorusMesh.new();wheel.inner_radius=.123;wheel.outer_radius=.152;wheel.rings=18;wheel.ring_segments=8
 var rim:=MeshInstance3D.new();rim.mesh=wheel;rim.material_override=_mat("141b1a");cabin.add_child(rim)
 rim.position=Vector3(-.62,1.015,-4.71);rim.rotation.x=-.24
 _text(cabin,"МАРШРУТ  •  БОБРОВСКИЙ АВТОБУС",Vector3(0,2.13,-5.313),.0015,61)
 for side in [-1,1]:
  var x:=1.34*float(side)
  _box(cabin,Vector3(x,.38,0),Vector3(.11,.76,10.8),"6b805b")
  _box(cabin,Vector3(x,2.16,0),Vector3(.11,.24,10.8),"79816b")
  for j in 7:
   var z:=-5.34+j*1.78
   _box(cabin,Vector3(x,1.39,z),Vector3(.11,1.44,.093),"beb49a")
   _box(cabin,Vector3(x-.023*side,.78,z+.87),Vector3(.11,.048,1.68),"c5b293")
  for j in 5:
   var z:=-2.69+j*1.47
   _bar(cabin,Vector3(x-.40*side,1.13,z+.41),.018,2.21,"e4b46c")
   for column in [.36,.86]:
    var seat_x:float=column*side
    _box(cabin,Vector3(seat_x,.32,z),Vector3(.39,.47,.39),"576050")
    _box(cabin,Vector3(seat_x,.55,z),Vector3(.44,.13,.55),"805240")
    _box(cabin,Vector3(seat_x,.89,z+.25),Vector3(.42,.68,.135),"835442")
    _box(cabin,Vector3(seat_x,1.20,z+.278),Vector3(.25,.075,.071),"c2926c")
 _box(cabin,Vector3(0,2.245,0),Vector3(.22,.04,10.15),"ecdeac",.67)
 for i in 12:_road_chunk(i)

func _road_chunk(i:int)->void:
 var node:=Node3D.new();window_feed.add_child(node);track.append(node)
 _box(node,Vector3(0,-.37,0),Vector3(70,.38,9.98),"789262")
 _box(node,Vector3(.85,-.162,0),Vector3(7.7,.062,9.98),"514d42")
 _box(node,Vector3(1.85,-.124,0),Vector3(.075,.018,4.6),"d9c897")
 for side in [-1,1]:
  var x:float=side*(5.2+float(i%3)*1.3)
  _box(node,Vector3(x,.53,1.7),Vector3(.15,1.50,.15),"644c37")
  var family:="4b7351" if i%2==0 else "69865a"
  if i%3==0:
   for level in 3:_crown(node,Vector3(x,1.4+level*.38,1.65),.74-level*.12,.91,family,true)
  else:
   _crown(node,Vector3(x,1.78,1.59),.60,1.34,family)
   _crown(node,Vector3(x+.26,1.89,1.84),.41,.84,family)
  _box(node,Vector3(side*4.86,-.136,0),Vector3(.66,.068,9.98),"a7a28a")
  if (i+side)%3==0:
   var h:float=1.6+float(i%3)*.22
   var at:=Vector3(x+side*2.35,h*.50,-1.9)
   _box(node,at,Vector3(3.43,h,3.41),"bf9775" if i%2==0 else "b0a684")
   var roof:=_box(node,at+Vector3.UP*(h*.5+.42),Vector3(3.69,.13,2.40),"7d5847")
   roof.rotation.x=-.38
   var other:=_box(node,at+Vector3(0,h*.5+.42,1.55),Vector3(3.69,.13,2.40),"865c47")
   other.rotation.x=.38
   _box(node,at+Vector3(-side*1.718,.22,.47),Vector3(.06,.46,.54),"a5d1d1",.11)
  if i%2==0:_box(node,Vector3(x-side*.89,.56,-4),Vector3(.04,1.39,.04),"c29b62")

func _crown(parent:Node3D,p:Vector3,r:float,h:float,ink:String,cone:=false)->void:
 var n:=MeshInstance3D.new();n.material_override=_mat(ink)
 if cone:
  var tip:=CylinderMesh.new();tip.top_radius=.025;tip.bottom_radius=r;tip.height=h;tip.radial_segments=9;tip.rings=0;n.mesh=tip
 else:
  var leaves:=SphereMesh.new();leaves.radius=r;leaves.height=h;leaves.radial_segments=11;leaves.rings=5;n.mesh=leaves
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n);n.position=p

func _panel_style(ink:=Color("#162326e9"))->StyleBoxFlat:
 var skin:=StyleBoxFlat.new();skin.bg_color=ink;skin.border_color=Color("#526b67")
 skin.set_border_width_all(1);skin.set_corner_radius_all(10)
 skin.content_margin_left=15;skin.content_margin_right=15;skin.content_margin_top=10;skin.content_margin_bottom=10
 return skin

func _label(words:String,px:int,tint:=CREAM)->Label:
 var l:=Label.new();l.text=words;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_override("font",FONT);l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",tint)
 l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 return l

func _hud()->void:
 var banner:=PanelContainer.new();banner.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(banner)
 banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE);banner.offset_left=18;banner.offset_right=-18;banner.offset_top=17
 banner.add_theme_stylebox_override("panel",_panel_style())
 var line:=HBoxContainer.new();line.mouse_filter=Control.MOUSE_FILTER_IGNORE;banner.add_child(line)
 transit_name=_label("",24);transit_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(transit_name)
 var kind:=_label("АВТОБУС" if mode=="bus" else "МЕТРО  /  ПЕРЕГОН",16,TEAL)
 kind.custom_minimum_size.x=152;kind.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;line.add_child(kind)
 var footer:=PanelContainer.new();footer.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(footer)
 footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);footer.grow_vertical=Control.GROW_DIRECTION_BEGIN
 footer.offset_left=18;footer.offset_right=-18;footer.offset_bottom=-17
 footer.add_theme_stylebox_override("panel",_panel_style())
 var info:=VBoxContainer.new();info.mouse_filter=Control.MOUSE_FILTER_IGNORE;footer.add_child(info)
 details=_label("",15,TEAL);info.add_child(details)
 progress=ProgressBar.new();progress.mouse_filter=Control.MOUSE_FILTER_IGNORE;progress.show_percentage=false;progress.custom_minimum_size.y=7;progress.max_value=1.0
 progress.add_theme_stylebox_override("background",_panel_style(Color("#253a3a")))
 progress.add_theme_stylebox_override("fill",_panel_style(Color("#acbe92" if mode=="bus" else "#64c1ad")))
 info.add_child(progress)
 var hint:=_label("Свайп: оглядеться" if OS.has_feature("mobile") else "Мышь с зажатой кнопкой / стрелки: оглядеться   ·   R: вернуть взгляд",13,Color("#d2d7ca"))
 info.add_child(hint)

func _mount_audio()->void:
 var samples:=PackedByteArray();var rate:=22050;var seconds:=2.0
 samples.resize(int(rate*seconds)*2)
 for i in int(rate*seconds):
  var t:=float(i)/rate
  var harmonic:=sin(TAU*t*(41.0 if mode=="bus" else 55.0))
  var rumble:=harmonic*.46+sin(TAU*t*(82.0 if mode=="bus" else 110.0))*.16+sin(TAU*t*174.0)*.05
  var groove:=pow(maxf(0.0,cos(TAU*t*(5.0 if mode=="bus" else 7.5))),14.0)*sin(TAU*t*_resonance(t))*.13
  samples.encode_s16(i*2,roundi(clampf(rumble+groove,-1,1)*20000))
 var loop:=AudioStreamWAV.new();loop.format=AudioStreamWAV.FORMAT_16_BITS;loop.mix_rate=rate
 loop.data=samples;loop.loop_mode=AudioStreamWAV.LOOP_FORWARD;loop.loop_end=int(rate*seconds)
 rail_stream=AudioStreamPlayer.new();rail_stream.stream=loop;rail_stream.volume_db=-17.0
 rail_stream.bus=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
 add_child(rail_stream)

func _resonance(t:float)->float:
 return 73.0+sin(TAU*t*7.0)*5.0

func _step(dt:float)->void:
 var t:=clampf(elapsed/total,0.0,1.0)
 var blend:=smoothstep(0.0,.13,t)*(1.0-smoothstep(.86,1.0,t))
 motion+=dt*(2.3+blend*(13.0 if mode=="metro" else 9.0))
 var span:=5.0 if mode=="metro" else 10.0
 var capacity:=span*track.size()
 for i in track.size():track[i].position.z=fposmod(motion+float(i)*span,capacity)-capacity*.67
 if mode=="metro" and stations.size()==2:
  stations[0].visible=t<.30;stations[0].position.z=-1.5+smoothstep(0.0,.31,t)*18.0
  stations[1].visible=t>.68;stations[1].position.z=lerpf(-20.0,0.0,smoothstep(.66,.99,t))
 var tremor:=blend*(.010 if mode=="metro" else .019)
 cabin.position=Vector3(sin(elapsed*8.0)*tremor,cos(elapsed*15.0)*tremor*.34,0)
 cabin.rotation.z=sin(elapsed*3.1)*tremor*.31
 var view:=Vector3(.10,1.49,3.54) if mode=="metro" else Vector3(.06,1.48,2.28)
 camera.position=view;camera.rotation=Vector3(-.065+pitch,-.095+yaw,0.0)
 var from:=_stop_name(itinerary.get("from"),"Отправление");var to:=_stop_name(itinerary.get("to"),"Прибытие")
 transit_name.text=from+"  →  "+to
 var waypoint:=""
 if not display_stops.is_empty():waypoint="   ·   Следующая: "+display_stops[mini(int(t*display_stops.size()),display_stops.size()-1)]
 details.text=("Прибытие" if t>.985 else "%d с до прибытия"%ceili(total-elapsed))+waypoint
 progress.value=t
 if is_instance_valid(rail_stream):
  var muted:bool=game!=null and is_instance_valid(game) and game.get("sound")!=null and bool(game.sound.muted)
  if muted or finished or not active:
   if rail_stream.playing:rail_stream.stop()
  else:
   rail_stream.pitch_scale=.71+blend*.43
   rail_stream.volume_db=-24.0+blend*9.0
   if not rail_stream.playing:rail_stream.play()

func _process(dt:float)->void:
 if finished or not active:return
 var look:=Vector2(float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_UP)))
 if not look.is_zero_approx():_look(look*dt*240.0)
 elapsed=minf(total,elapsed+dt)
 _step(dt)
 if elapsed>=total:
  finished=true;rail_stream.stop();arrived.emit()

func _look(delta:Vector2)->void:
 yaw=clampf(yaw-delta.x*.0039,-YAW_LIMIT,YAW_LIMIT)
 pitch=clampf(pitch-delta.y*.0038,-PITCH_LIMIT,PITCH_LIMIT)
 nudged=true

func _gui_input(event:InputEvent)->void:
 if not active or finished:return
 if event is InputEventScreenTouch:
  if event.pressed and finger<0:finger=event.index
  elif not event.pressed and finger==event.index:finger=-1
  accept_event()
 elif event is InputEventScreenDrag and event.index==finger:
  _look(event.relative);accept_event()
 elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION:
  if event.button_mask & (MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT):_look(event.relative);accept_event()

func _unhandled_key_input(event:InputEvent)->void:
 if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_R:
  yaw=0.0;pitch=0.0;get_viewport().set_input_as_handled()

func clear_controls()->void:
 finger=-1

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:set_focused(false)
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:set_focused(true)

func set_focused(value:bool)->void:
 active=value;finger=-1
 if is_instance_valid(rail_stream) and not value:rail_stream.stop()
