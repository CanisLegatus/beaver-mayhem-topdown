extends Control
## One bounded presentation viewport per trip. It never advances the outdoor sim.
signal arrived
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const CREAM:=Color("#f6dfb4")
const TEAL:=Color("#9fded7")
var game
var itinerary:Dictionary={}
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
var display_stops:Array[String]=[]
var viewport_wrap:SubViewportContainer
const METRO_AUDIO_PATH:="res://scripts/transit/metro_audio.gd"
const PASSENGERS:=[preload("res://assets/family/portraits/01.png"),preload("res://assets/family/portraits/04.png"),preload("res://assets/family/portraits/07.png")]
const TRACK_SEGMENT:=5.0
const STATION_DWELL:=7.0
const MAX_TRAIN_SPEED:=18.0
var leg_seconds:Array[float]=[]
var trip_starts:Array[float]=[]
var dwell_seconds:=STATION_DWELL
var current_leg:=0
var in_station:=false
var door_openness:=0.0
var door_leaves:Array[Node3D]=[]
var platform_signs:Array[Array]=[]
var passengers:Array[Sprite3D]=[]
var passenger_bases:Array[Vector3]=[]
var audio3d:Node3D
var rolling:AudioStreamPlayer3D
var chatter:AudioStreamPlayer3D
var traction:AudioStreamPlayer3D
var curve_sound:AudioStreamPlayer3D
var station_ambience:AudioStreamPlayer3D
var tunnel_air:AudioStreamPlayer3D
var cabin_air:AudioStreamPlayer3D
var stage_voice:Dictionary={}
var distance_along:=0.0
var bend:=0.0
var running_speed:=0.0

func setup(owner,journey:Dictionary)->void:
 game=owner
 itinerary=journey.duplicate(true)
 total=maxf(.1,float(journey.get("seconds",8.0)))
 for value in journey.get("stops",[]):
  var name_:=_stop_name(value,"")
  if not name_.is_empty():display_stops.append(name_)
 var source_name:=_stop_name(journey.get("from"),"")
 if not display_stops.is_empty() and display_stops.front()==source_name:display_stops.pop_front()
 var destination_name:=_stop_name(journey.get("to"),"")
 if not destination_name.is_empty() and (display_stops.is_empty() or display_stops.back()!=destination_name):display_stops.append(destination_name)
 _prepare_legs(journey)

func _prepare_legs(journey:Dictionary)->void:
 var provided:Array[float]=[]
 for duration in journey.get("leg_seconds",[]):provided.append(float(duration))
 var legs:=maxi(1,display_stops.size())
 var given:=provided.size()==legs
 var estimate:=total
 dwell_seconds=STATION_DWELL if given else minf(STATION_DWELL,estimate/float(legs)*.24)
 total=0.0
 for i in legs:
  trip_starts.append(total)
  var duration:=maxf(.1,float(provided[i])) if given else maxf(.031,(estimate-dwell_seconds*(legs-1))/legs)
  leg_seconds.append(duration)
  total+=duration
  if i<legs-1:total+=dwell_seconds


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
 viewport=SubViewport.new();viewport.own_world_3d=true;viewport.audio_listener_enable_3d=true
 viewport.msaa_3d=Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
 viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 viewport_wrap.add_child(viewport)
 rig=Node3D.new();viewport.add_child(rig)
 window_feed=Node3D.new();rig.add_child(window_feed)
 cabin=Node3D.new();rig.add_child(cabin)
 _light()
 _subway()
 camera=Camera3D.new();camera.fov=65.0;camera.near=.04;cabin.add_child(camera)
 camera.current=true
 var listener:=AudioListener3D.new();camera.add_child(listener);listener.make_current()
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
 env.background_color=Color("#091118")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#b3c9cc")
 env.ambient_light_energy=.50
 world.environment=env;rig.add_child(world)
 for z in [-3.6,.4,4.0]:
  var lamp:=OmniLight3D.new();cabin.add_child(lamp);lamp.position=Vector3(0,2.14,z)
  lamp.omni_range=4.2;lamp.light_color=Color("#bbece6")
  lamp.light_energy=.67 if z>.0 else .44
  if z>3.:lamp.light_color=Color("#ffe6bd")
  if is_equal_approx(z,.4) and not OS.has_feature("mobile"):
   lamp.shadow_enabled=true;lamp.shadow_blur=1.8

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
  _box(cabin,Vector3(x,2.19,0),Vector3(.14,.41,11.44),"557777")
  # Waist panels stop at the portal instead of crossing the opening.
  for half in [-1,1]:
   _box(cabin,Vector3(x,.40,3.335*half),Vector3(.14,.81,4.76),"345058")
   _box(cabin,Vector3(x-.078*side,.61,3.335*half),Vector3(.020,.036,4.73),"648484",0.,.39)
   _box(cabin,Vector3(x-.084*side,.11,3.335*half),Vector3(.027,.075,4.72),"293943")
  for z in [-5.62,-3.49,-1.69,1.69,3.49,5.62]:
   var frame:=_box(cabin,Vector3(x,1.33,z),Vector3(.15,1.13,.14),"547279")
   if not OS.has_feature("mobile"):frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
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
  # The right-hand doors really open onto the platform; the other side stays closed.
  for door_side in [-1,1]:
   var z:=.43*float(door_side)
   var leaf:=Node3D.new();cabin.add_child(leaf);leaf.position.z=z
   if side==1:door_leaves.append(leaf)
   _box(leaf,Vector3(x-.010*side,.40,0),Vector3(.14,.81,.82),"607f80")
   _box(leaf,Vector3(x-.010*side,1.91,0),Vector3(.14,.32,.82),"789499")
   _box(leaf,Vector3(x-.089*side,.78,0),Vector3(.018,.056,.78),"9ab0a9",0.,.33)
   _box(leaf,Vector3(x-.087*side,.16,0),Vector3(.022,.13,.78),"374d53")
   for edge in [-.385,.385]:_box(leaf,Vector3(x-.014*side,1.27,edge),Vector3(.14,.96,.043),"acbab3")
   _box(leaf,Vector3(x-.11*side,1.07,-.28*door_side),Vector3(.028,.102,.056),"e5bc7b")
  _box(cabin,Vector3(x-.13*side,.018,0),Vector3(.11,.024,1.8),"c8a05b")
  _box(cabin,Vector3(x-.063*side,2.12,0),Vector3(.10,.14,1.90),"1e363e")
  _text(cabin,"БОБРОВСКОЕ МЕТРО  •  ВАГОН",Vector3(x-.121*side,2.12,0),.0014,52,-PI*.5*side,TEAL)
 for rail in [-.67,.67]:
  _box(cabin,Vector3(rail,2.39,0),Vector3(.21,.08,10.51),"31474a")
  _box(cabin,Vector3(rail,2.34,0),Vector3(.095,.038,10.45),"c7eadc",.62)
  for j in 8:
   var bar:=_bar(cabin,Vector3(rail,2.17,-4.7+j*1.35),.014,.29,"829e9d");bar.rotation.x=PI*.5
   var loop:=_bar(cabin,Vector3(rail,2.11,-4.7+j*1.35),.010,.20,"b48f63");loop.rotation.z=PI*.5
 # Sprites use the existing roster; upright passengers and seated ones share the same world lighting.
 _passenger(Vector3(-.89,0,-1.30),0,1.60)
 _passenger(Vector3(.90,.02,-3.39),1,1.28)
 _passenger(Vector3(-.94,.04,2.77),2,1.25)
 for i in 9:_tunnel_chunk(i)
 for i in 2:_platform(i)

func _passenger(at:Vector3,index:int,height:float)->void:
 var sprite:=Sprite3D.new();sprite.texture=PASSENGERS[index%PASSENGERS.size()]
 sprite.pixel_size=height/float(sprite.texture.get_height());sprite.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
 sprite.shaded=true;sprite.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
 sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 cabin.add_child(sprite);sprite.position=at+Vector3.UP*(height*.49)
 passengers.append(sprite);passenger_bases.append(sprite.position)

func _tunnel_chunk(i:int)->void:
 var node:=Node3D.new();window_feed.add_child(node);track.append(node)
 var band:="1f313b" if i%2==0 else "253943"
 for side in [-1,1]:
  var x:=2.46*float(side)
  _box(node,Vector3(x,1.0,0),Vector3(.24,4.0,5.08),band)
  _box(node,Vector3(x-.155*side,1.40,0),Vector3(.19,3.8,.29),"3d535a")
  _box(node,Vector3(x-.18*side,1.50,-.88),Vector3(.07,.063,.17),"519289",.78)
  _box(node,Vector3(x-.13*side,.77,0),Vector3(.043,.029,4.99),"7c6150")
  _box(node,Vector3(x-.13*side,.88,0),Vector3(.043,.029,4.99),"444f55")
  if i%3==0:_box(node,Vector3(x-.173*side,1.95,2.01),Vector3(.095,.065,.63),"fbc574",.85)
 _box(node,Vector3(0,-.26,0),Vector3(4.7,.16,5.08),"212c34")
 _box(node,Vector3(0,2.96,0),Vector3(4.90,.18,5.08),"182531")
 for rail in [-.73,.73]:_box(node,Vector3(rail,-.15,0),Vector3(.06,.064,5.08),"677477",0.,.39)
 for j in 7:_box(node,Vector3(0,-.17,-2.16+j*.72),Vector3(2.05,.05,.13),"414543")

func _platform(index:int)->void:
 var station:=Node3D.new();window_feed.add_child(station);stations.append(station)
 platform_signs.append([])
 _box(station,Vector3(3.42,-.07,0),Vector3(3.66,.14,26.8),"788881")
 _box(station,Vector3(1.70,.022,0),Vector3(.29,.023,26.7),"e8bb59",.15)
 _box(station,Vector3(5.24,1.37,0),Vector3(.18,2.91,26.9),"708b89")
 _box(station,Vector3(2.78,2.94,0),Vector3(5.1,.10,26.8),"435963")
 for i in 14:
  var z:=-12.5+i*1.94
  _box(station,Vector3(5.13,1.08,z),Vector3(.054,.09,1.92),"34565b")
  if i%2==0:
   _box(station,Vector3(3.42,2.83,z),Vector3(.14,.08,1.32),"dedab2",.83)
   _box(station,Vector3(5.11,1.25,z),Vector3(.09,2.58,.13),"4c6369")
 for z0 in [-8.0,0.0,8.0]:
  _box(station,Vector3(5.11,1.79,z0),Vector3(.064,.41,3.98),"13323d")
  platform_signs[index].append(_text(station,"ПЕРРОН",Vector3(5.063,1.79,z0),.005,48,-PI*.5,TEAL))
 for i in 3:
  var sprite:=Sprite3D.new();sprite.texture=PASSENGERS[(index+i)%PASSENGERS.size()]
  sprite.pixel_size=1.5/float(sprite.texture.get_height());sprite.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
  sprite.shaded=true;sprite.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD;station.add_child(sprite)
  sprite.position=Vector3(3.05+float(i%2)*.49,.74,-5.7+i*5.25)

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
 var kind:=_label("МЕТРО",16,TEAL)
 kind.custom_minimum_size.x=83;kind.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;line.add_child(kind)
 var footer:=PanelContainer.new();footer.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(footer)
 footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);footer.grow_vertical=Control.GROW_DIRECTION_BEGIN
 footer.offset_left=18;footer.offset_right=-18;footer.offset_bottom=-17
 footer.add_theme_stylebox_override("panel",_panel_style())
 var info:=VBoxContainer.new();info.mouse_filter=Control.MOUSE_FILTER_IGNORE;footer.add_child(info)
 details=_label("",15,TEAL);info.add_child(details)
 progress=ProgressBar.new();progress.mouse_filter=Control.MOUSE_FILTER_IGNORE;progress.show_percentage=false;progress.custom_minimum_size.y=7;progress.max_value=1.0
 progress.add_theme_stylebox_override("background",_panel_style(Color("#253a3a")))
 progress.add_theme_stylebox_override("fill",_panel_style(Color("#64c1ad")))
 info.add_child(progress)
 var hint:=_label("Свайп: оглядеться" if OS.has_feature("mobile") else "Мышь с зажатой кнопкой / стрелки: оглядеться   ·   R: вернуть взгляд",13,Color("#d2d7ca"))
 info.add_child(hint)

func _mount_audio()->void:
 if not ResourceLoader.exists(METRO_AUDIO_PATH):return
 var script:=load(METRO_AUDIO_PATH) as GDScript
 if script==null or not script.can_instantiate():return
 audio3d=script.new();cabin.add_child(audio3d)

func _smooth_integral(x:float)->float:
 return x*x*x*(1.0-x*.5)

func _run_distance(t:float,duration:float)->float:
 var ramp:=minf(duration*.25,7.0)
 if t<ramp:return MAX_TRAIN_SPEED*ramp*_smooth_integral(t/ramp)
 if t>duration-ramp:return MAX_TRAIN_SPEED*(duration-ramp-ramp*_smooth_integral((duration-t)/ramp))
 return MAX_TRAIN_SPEED*(t-ramp*.5)

func _path(s:float,span:float,phase:float)->float:
 # Long straight approaches ease into the two curves. Endpoints and tangents are zero.
 var edge:=smoothstep(8.,minf(56.,span*.47),s)*(1.0-smoothstep(span-minf(56.,span*.47),span-8.,s))
 return edge*(2.15*sin(s*.041+phase)+1.85*sin(s*.075+phase*.47))

func _platform_state(index:int, shown:bool, z:float, stop_name:String)->void:
 var node:=stations[index];node.visible=shown
 if not shown:return
 node.position.z=z
 for label:Label3D in platform_signs[index]:
  if label.text!=stop_name:label.text=stop_name

func _metro_step(dt:float)->void:
 var old_leg:=current_leg
 while current_leg<leg_seconds.size()-1 and elapsed>=trip_starts[current_leg+1]:current_leg+=1
 var duration:=leg_seconds[current_leg]
 var local_time:=elapsed-trip_starts[current_leg]
 var travel:=minf(local_time,duration)
 var remaining:=maxf(0.0,duration-travel)
 var ramp:=minf(duration*.25,7.0)
 var norm_speed:=smoothstep(0.,ramp,travel)*smoothstep(0.,ramp,remaining)
 running_speed=norm_speed*MAX_TRAIN_SPEED
 var span:=_run_distance(duration,duration)
 distance_along=_run_distance(travel,duration)
 var source:=_stop_name(itinerary.get("from"),"Отправление") if current_leg==0 else display_stops[current_leg-1]
 var next:=display_stops[current_leg] if current_leg<display_stops.size() else _stop_name(itinerary.get("to"),"Прибытие")
 var dwell_age:=maxf(0.0,local_time-duration)
 in_station=local_time>=duration and current_leg<leg_seconds.size()-1
 door_openness=0.0
 if in_station:door_openness=smoothstep(.15,.80,dwell_age)*(1.0-smoothstep(dwell_seconds-1.10,dwell_seconds-.16,dwell_age))
 elif current_leg==leg_seconds.size()-1 and local_time>=duration:
  door_openness=smoothstep(.12,.77,local_time-duration)
 for i in door_leaves.size():door_leaves[i].position.z=(-1.0 if i==0 else 1.0)*(.43+door_openness*.72)
 _platform_state(0,distance_along<30.0,distance_along,source)
 _platform_state(1,span-distance_along<35.0 and distance_along>span*.1,distance_along-span,next)
 if span<12.0 and travel>=duration:
  _platform_state(0,false,0.,source)
  _platform_state(1,true,0.,next)
 var phase:=float(current_leg)*1.422+float(source.hash()%101)*.048
 var lateral:=_path(distance_along,span,phase)
 var tangent:=(_path(distance_along+.45,span,phase)-_path(distance_along-.45,span,phase))/.90
 var curvature:=_path(distance_along+2.0,span,phase)+_path(distance_along-2.0,span,phase)-2.0*lateral
 bend=curvature*norm_speed
 var base_rail:=floori(distance_along/TRACK_SEGMENT)
 for i in track.size():
  var segment:=base_rail-5+i
  var sample:=float(segment)*TRACK_SEGMENT
  var difference:=sample-distance_along
  var world:=track[posmod(segment,track.size())]
  world.position=Vector3(_path(sample,span,phase)-lateral-tangent*difference,0.,-difference)
  var slope:=(_path(sample+TRACK_SEGMENT*.5,span,phase)-_path(sample-TRACK_SEGMENT*.5,span,phase))/TRACK_SEGMENT
  world.rotation.y=atan(tangent-slope)
  world.visible=absf(sample)>13.0 and absf(span-sample)>13.0
 var tremor:=norm_speed*.011
 cabin.position=Vector3(sin(elapsed*8.0)*tremor,cos(elapsed*15.0)*tremor*.34,0.)
 cabin.rotation.z=lerpf(cabin.rotation.z,clampf(bend*.45,-.08,.08),minf(1.0,dt*2.7))
 for i in passengers.size():
  passengers[i].position=passenger_bases[i]+Vector3(sin(elapsed*2.1+i)*.017*norm_speed,sin(elapsed*1.7+i*.44)*.01,0.)
 camera.position=Vector3(.03,1.57,3.66);camera.rotation=Vector3(-.055+pitch,-.33+yaw,0.0)
 var destination:=_stop_name(itinerary.get("to"),next)
 transit_name.text=_stop_name(itinerary.get("from"),"Отправление")+"  →  "+destination
 if in_station:details.text=next+"  ·  Стоянка"
 elif remaining<.2:details.text=next+"  ·  Открываем двери"
 elif local_time<ramp:details.text="Отправление  ·  "+next
 elif remaining<ramp:details.text="Прибываем  ·  "+next
 else:details.text="Следующая: "+next
 progress.value=minf(1.,elapsed/total)
 _metro_audio_step(local_time,remaining,dwell_age,norm_speed,old_leg!=current_leg,ramp)

func _metro_audio_step(local_time:float,remaining:float,dwell_age:float,normalized_speed:float,changed:bool,ramp:float)->void:
 if not is_instance_valid(audio3d):return
 if changed:stage_voice.clear()
 var muted:bool=game!=null and is_instance_valid(game) and game.get("sound")!=null and bool(game.sound.muted)
 if muted or not active:
  _stop_metro_audio()
  return
 if not is_instance_valid(rolling):
  rolling=audio3d.loop_at("rolling",Vector3(.0,-.20,-.75),-27.,12.)
 if not is_instance_valid(chatter):
  chatter=audio3d.loop_at("crowd",Vector3(-.78,1.07,-1.2),-17.,12.)
 if not is_instance_valid(traction):
  traction=audio3d.loop_at("traction",Vector3(-.50,-.22,.1),-44.,10.)
 if not is_instance_valid(curve_sound):
  curve_sound=audio3d.loop_at("curve",Vector3(.50,-.20,-2.),-55.,10.)
 if not is_instance_valid(tunnel_air):tunnel_air=audio3d.loop_at("tunnel_air",Vector3(.58,.14,-1.12),-13.,15.)
 if not is_instance_valid(cabin_air):cabin_air=audio3d.loop_at("cabin_air",Vector3(-.2,1.95,1.05),-20.,11.)
 var chamber:=smoothstep(5.,18.,minf(local_time*3.,remaining*3.))
 audio3d.zone(tunnel_air,camera.global_position,chamber,true)
 audio3d.zone(cabin_air,camera.global_position,lerpf(.88,.4,door_openness),true)
 if is_instance_valid(rolling):
  audio3d.motion(rolling,normalized_speed)
  rolling.volume_db=lerpf(-65.,-3.0,pow(normalized_speed,.44))
 if is_instance_valid(chatter):chatter.stream_paused=false
 if is_instance_valid(traction):
  var thrust:=smoothstep(.15,1.0,local_time)*(1.-smoothstep(4.8,11.,local_time))
  traction.volume_db=lerpf(-65.,-7.5,thrust)
  traction.stream_paused=thrust<=.002
 if is_instance_valid(curve_sound):
  var curve_gain:=smoothstep(.018,.19,absf(bend))
  curve_sound.volume_db=lerpf(-65.,-14.,curve_gain)
  curve_sound.stream_paused=curve_gain<=.002
 if door_openness>.02 and (not is_instance_valid(station_ambience)):
  station_ambience=audio3d.loop_at("platform",Vector3(3.40,1.10,0.),-28.,12.)
 if is_instance_valid(station_ambience):audio3d.zone(station_ambience,camera.global_position,door_openness,true)
 if total<3.0:return # Extremely short automated fixtures only exercise ambience.
 if local_time<1.5 and not stage_voice.has("departure"):
  stage_voice.departure=audio3d.play_at("departure",Vector3(-.53,-.20,-.78),-17.,14.)
 if remaining<=minf(ramp,4.) and remaining>.02 and not stage_voice.has("brake"):
  stage_voice.brake=audio3d.play_at("brake",Vector3(.48,-.36,1.9),-1.6,42.)
 if remaining<=.01 and dwell_age>.22 and not stage_voice.has("open"):
  stage_voice.open=audio3d.play_at("door_open",Vector3(1.44,.95,0),-12.,11.)
 if in_station and dwell_age>dwell_seconds-1.10 and not stage_voice.has("close"):
  stage_voice.close=audio3d.play_at("door_close",Vector3(1.44,.95,0),-12.,11.)

func _stop_metro_audio()->void:
 for stream in [rolling,chatter,traction,curve_sound,station_ambience,tunnel_air,cabin_air]:
  if is_instance_valid(stream):
   stream.stop();stream.queue_free()
 rolling=null;chatter=null;traction=null;curve_sound=null;station_ambience=null;tunnel_air=null;cabin_air=null
 for stream in stage_voice.values():
  if is_instance_valid(stream):
   stream.stop();stream.queue_free()

func _step(dt:float)->void:
 _metro_step(dt)

func _process(dt:float)->void:
 if finished or not active:return
 var look:=Vector2(float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_UP)))
 if not look.is_zero_approx():_look(look*dt*240.0)
 var arrival_tail:=1.6 if total>3.0 else 0.0
 elapsed=minf(total+arrival_tail,elapsed+dt)
 _step(dt)
 if elapsed>=total+arrival_tail:
  finished=true
  _stop_metro_audio()
  arrived.emit()

func _look(delta:Vector2)->void:
 yaw=wrapf(yaw-delta.x*.0039,-PI,PI)
 pitch=clampf(pitch-delta.y*.0038,-.78,.78)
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
 if not value:_stop_metro_audio()
