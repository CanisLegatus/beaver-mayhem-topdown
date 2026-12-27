extends Control
signal closed
signal voyage_returned(result:Dictionary)
const Voyage=preload("res://scripts/jobs/maritime/voyage.gd")
const Ship=preload("res://scripts/jobs/maritime/trawler.gd")
const Water=preload("res://scripts/jobs/maritime/ocean.gdshader")
const BedMesh=preload("res://scripts/jobs/maritime/seabed.gd")
const Chart=preload("res://scripts/jobs/maritime/chart.gd")
const Gauges=preload("res://scripts/jobs/maritime/instruments.gd")
const Recording=preload("res://scripts/jobs/maritime/recorded_sound.gd")
const COLORS:={&"crab":"Краб",&"cod":"Треска",&"haddock":"Пикша"}
var voyage=Voyage.new()
var entry:Dictionary={}
var space:Node3D
var viewport:SubViewport
var surface:TextureRect
var camera:Camera3D
var ship
var sea:ShaderMaterial
var bed
var sky
var harbor:Node3D
var actual_port:=false
var bus:WorldEnvironment
var sun:DirectionalLight3D
var markers:Dictionary={}
var walker:=Vector3(-.06,0.,2.85)
var yaw:=0.
var pitch:=-.045
var helm:=false
var chart:Control
var chart_frame:Control
var context:Label
var status:Label
var feedback:Label
var action:Button
var port_btn:Button
var widget_l:Button
var widget_r:Button
var steer_l:Button
var steer_r:Button
var more:Button
var less:Button
var cross:Label
var axis:=Vector2.ZERO
var press_id:=-1
var look_id:=-1
var stick_start:=Vector2.ZERO
var mouse_look:=false
var weather_mode:=-1
var world_tick:=0.
var mode_note:=""
var note_until:=0.
var ready_play:=false
var low_quality:=false
var forecast:Dictionary={}
var audio
var last_weather:=Vector4(0.,0.,0.,-1.)
var weather_script
var feet_distance:=0.
var rain_fx:CPUParticles3D
var last_water:=Vector2(INF,INF)

func set_voyage(data:Dictionary)->void:entry=data.duplicate(true)

func begin(owner:Node,host:Control,_job:="maritime")->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 if size.x<2.:size=Vector2(960,540)
 low_quality=bool(owner.get("low_quality")) if owner!=null else false
 build()

func build()->void:
 voyage.setup(entry)
 viewport=SubViewport.new();viewport.own_world_3d=true;viewport.gui_disable_input=true;viewport.audio_listener_enable_3d=true
 viewport.msaa_3d=Viewport.MSAA_2X;viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 add_child(viewport)
 surface=TextureRect.new();surface.texture=viewport.get_texture();surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 add_child(surface);surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 surface.gui_input.connect(_surface_input)
 var resolution_path:="res://scripts/systems/scene_resolution.gd"
 if ResourceLoader.exists(resolution_path):load(resolution_path).watch(surface,viewport,false,Viewport.MSAA_2X)
 else:
  viewport.size=Vector2i(size).max(Vector2i.ONE)
  resized.connect(func():viewport.size=Vector2i(size).max(Vector2i.ONE))
 space=Node3D.new();viewport.add_child(space)
 bus=WorldEnvironment.new();bus.environment=Environment.new();space.add_child(bus)
 var env:=bus.environment
 env.background_mode=Environment.BG_COLOR;env.background_color=Color("#92b0b4")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#accad1");env.ambient_light_energy=.60
 env.fog_enabled=true;env.fog_light_color=Color("#91afb0");env.fog_density=.008
 var sky_path:="res://scripts/atmosphere/renderer.gd"
 if ResourceLoader.exists(sky_path):
  sky=load(sky_path).new();space.add_child(sky);sky.setup(low_quality)
 var weather_path:="res://scripts/jobs/guard_weather.gd"
 if ResourceLoader.exists(weather_path):
  weather_script=load(weather_path)
  forecast=weather_script.forecast(voyage.weather_seed)
 sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-41,-40,0)
 sun.light_color=Color("#ffe6bb");sun.light_energy=1.12;sun.shadow_enabled=not low_quality
 sun.directional_shadow_max_distance=23.
 sun.light_angular_distance=2.2
 sun.shadow_blur=1.5
 sun.shadow_opacity=.66
 space.add_child(sun)
 bed=BedMesh.new();space.add_child(bed);bed.update_origin(Vector2.ZERO)
 make_harbor()
 if actual_port and is_instance_valid(sky):sky.scale=Vector3.ONE*4.8
 make_water()
 ship=Ship.new();space.add_child(ship);ship.build()
 _build_instrument_atlas()
 audio=Recording.new();add_child(audio);audio.setup(ship)
 camera=Camera3D.new();camera.near=.04;camera.far=890. if actual_port else 290.;camera.fov=66.;camera.current=true
 ship.add_child(camera)
 add_helm_light()
 _rain()
 _make_ui()
 _weather(.0)
 _render()
 ready_play=true

func make_water()->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var points:=PackedVector3Array()
 const N:=81
 var span:=380. if actual_port else 150.
 var exponent:=2.05 if actual_port else 1.85
 for z in N:
  for x in N:
   var a:=2.*x/(N-1)-1.;var b:=2.*z/(N-1)-1.
   points.append(Vector3(signf(a)*pow(absf(a),exponent)*span,0.,signf(b)*pow(absf(b),exponent)*span))
 for z in range(N-1):
  for x in range(N-1):
   var i:=z*N+x
   for k:int in [i,i+1,i+N+1,i,i+N+1,i+N]:st.add_vertex(points[k])
 st.generate_normals();st.index()
 var ocean:=MeshInstance3D.new();ocean.mesh=st.commit();ocean.extra_cull_margin=6.
 ocean.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sea=ShaderMaterial.new();sea.shader=Water
 sea.set_shader_parameter("outer_range",span)
 ocean.material_override=sea;space.add_child(ocean)

func make_harbor()->void:
 # Small functional standalone berth/lighthouse staging only. Campaign
 # harbor architecture/accepted ImageGen materials are supplied separately.
 harbor=Node3D.new();space.add_child(harbor)
 var geo=Ship.new();harbor.add_child(geo)
 var terminal:="res://assets/jobs/port_hub/terminal-exterior.glb"
 var jetty:="res://assets/jobs/port_hub/pier.glb"
 var main:bool=voyage.port_id=="north-harbor-authority"
 if main and ResourceLoader.exists(terminal) and ResourceLoader.exists(jetty):
  actual_port=true
  var dock:Node3D=load(jetty).instantiate()
  dock.position=Vector3(6.5,.96,21.5);harbor.add_child(dock)
  voyage.berth_obstacles.append_array([Rect2(3.64,-11.4,5.72,13.2),Rect2(3.87,-120.,5.26,107.)])
  var yard_path:="res://assets/jobs/port_hub/harbor-yard.glb"
  if ResourceLoader.exists(yard_path):
   var yard:Node3D=load(yard_path).instantiate()
   yard.position=Vector3(0.,dock.position.y,dock.position.z);harbor.add_child(yard)
   voyage.berth_obstacles.append_array([Rect2(-12.4,-12.,5.8,31.),Rect2(6.6,-12.,5.8,31.),
    Rect2(-7.20,-.10,3.55,9.7),Rect2(3.90,9.6,3.10,8.2)])
  var frame:Node3D=load(terminal).instantiate()
  var world_terminal:Variant=entry.get("campaign_terminal",Vector2(103200.,-914.))
  if not world_terminal is Vector2:world_terminal=Vector2(103200.,-914.)
  var offset:Vector2=world_terminal-voyage.campaign_berth
  frame.position=Vector3(offset.x,3.8,offset.y);frame.rotation.y=PI
  frame.scale=Vector3(2.6,1.55,2.4);harbor.add_child(frame)
  _build_quay(geo)
 var timber:=Color("#6f6650");var rock:=Color("#827c69")
 for i in (0 if actual_port else 28):
  geo.panel(Vector3(5.1,.97,-10.+i*.72),Vector3(3.38,.22,.71),timber.lightened(float((i*3)%11)*.013),.07)
  if i%2==0:
   for x in [3.8,6.35]:geo.tube(Vector3(x,-2.,-10.+i*.72),Vector3(x,1.05,-10.+i*.72),.16,Color("#4a4b41"),10)
  if i%4==0:
   var z:=-10.+i*.72
   geo.cleat(Vector3(3.63,1.09,z))
   geo.tube(Vector3(6.56,1.07,z),Vector3(6.56,2.14,z),.023,Color("#526362"),9)
   if i<24:
    geo.tube(Vector3(6.56,2.11,z),Vector3(6.56,2.11,z+2.88),.026,Color("#526362"),9)
    geo.tube(Vector3(6.56,1.71,z),Vector3(6.56,1.71,z+2.88),.014,Color("#526362"),8)
   geo.torus(Vector3(3.34,.51,z),.27,.086,Vector3.RIGHT,Color("#364242"),16,7)
   geo.tube(Vector3(3.39,.67,z),Vector3(3.62,1.08,z),.017,Color("#6f6960"),7)
  for s in [3.77,6.37]:
   geo.tube(Vector3(s,1.077,-10.+i*.72),Vector3(s,1.092,-10.+i*.72),.012,Color("#737875"),6)
 for z in ([] if actual_port else [-6.,7.]):
  geo.tube(Vector3(6.38,1.07,z),Vector3(6.38,4.62,z),.052,Color("#526362"),11)
  geo.tube(Vector3(6.38,4.62,z),Vector3(5.77,4.48,z),.049,Color("#526362"),10)
  geo.panel(Vector3(5.76,4.43,z),Vector3(.32,.13,.24),Color("#909b88"),.043)
 if not actual_port:
  geo.panel(Vector3(6.12,1.49,-2.62),Vector3(.53,.85,.77),Color("#588072"),.041)
  geo.panel(Vector3(5.84,1.50,-2.62),Vector3(.029,.76,.69),Color("#709487"),.012)
  geo.tube(Vector3(5.81,1.45,-2.83),Vector3(5.81,1.58,-2.83),.016,Color("#b2ac98"),8)
  geo.rope_coil(Vector3(5.16,1.10,2.96),.28,5)
  for n in range(3):
   geo.basin(Vector3(5.87,1.10+n*.312,5.25),.42,.34,.30,Color("#717f67"))
 for s in [-1,1]:
  var x:=float(s)*31.
  for i in 9:
   var c:=Vector3(x+float(s*i)*2.1,.45,-94.+i*.24)
   geo.panel(c,Vector3(2.4,1.82- i*.035,4.07),rock.darkened(i*.021),.44)
  geo.tube(Vector3(x,.2,-94),Vector3(x,3.8,-94),.23,Color("#ddd5b1"),14)
  geo.panel(Vector3(x,3.0,-94),Vector3(.66,.36,.78),Color("#c44835") if s>0 else Color("#58a47d"),.18)
  var lamp:=OmniLight3D.new();lamp.position=Vector3(x,3.45,-94.);lamp.omni_range=9.
  lamp.light_color=Color("#ff6447") if s>0 else Color("#5dffb0");lamp.light_energy=1.
  harbor.add_child(lamp)
 geo._finish(geo)

func _build_quay(geo:Node3D)->void:
 # Shared coast uses campaign northern boundary exactly -1240 at this
 # frontage; its 3D quay face reaches the -1360 berth at local z=120.
 var stone:=Color("#6d7369");var asphalt:=Color("#4b5255")
 for i in range(-12,13):
  var x:=float(i)*12.
  geo.panel(Vector3(x,.41,120.4),Vector3(11.98,5.4,1.7),stone.lightened(float((i+12)%4)*.025),.24)
  geo.panel(Vector3(x,3.14,121.1),Vector3(12.,.40,2.88),stone,.13)
  geo.panel(Vector3(x,2.78,272.),Vector3(12.,.53,300.),asphalt,.13)
  geo.cleat(Vector3(x+3.4,3.30,120.3))
  if i%2==0:
   geo.tube(Vector3(x+1.4,3.10,123.5),Vector3(x+1.4,9.3,123.5),.09,Color("#5b665e"),10)
   geo.tube(Vector3(x+1.4,9.3,123.5),Vector3(x+1.4,9.05,121.7),.076,Color("#5b665e"),10)
   geo.panel(Vector3(x+1.4,8.93,121.7),Vector3(.45,.24,.52),Color("#d5c490"),.09)
 var tail:=Vector3(6.5,1.1,21.5)
 for i in 14:
  var z:=13.+float(i)*7.58
  geo.panel(Vector3(tail.x,1.10+.014*(z-15.),z),Vector3(5.31,.31,7.44),stone,.10)
  geo.tube(Vector3(tail.x-1.6,-2.20,z),Vector3(tail.x-1.6,1.1+.014*(z-15.),z),.24,Color("#505c58"),11)
  geo.tube(Vector3(tail.x+1.6,-2.20,z),Vector3(tail.x+1.6,1.1+.014*(z-15.),z),.24,Color("#505c58"),11)
  geo.tube(Vector3(tail.x+2.55,1.14+.014*(z-15.),z),Vector3(tail.x+2.55,2.17+.014*(z-15.),z),.045,Color("#626b64"),9)
  if i<13:geo.tube(Vector3(tail.x+2.55,2.17+.014*(z-15.),z),Vector3(tail.x+2.55,2.27+.014*(z-15.),z+7.46),.039,Color("#626b64"),8)

func _build_instrument_atlas()->void:
 var v:=SubViewport.new();v.size=Vector2i(Gauges.PANEL_W*3,Gauges.PANEL_H)
 v.disable_3d=true;v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(v)
 var gauges:=Gauges.new();gauges.voyage=voyage;gauges.size=Vector2(v.size);v.add_child(gauges)
 var mat:=StandardMaterial3D.new();mat.albedo_texture=v.get_texture()
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 mat.disable_receive_shadows=true
 for i in 3:
  var id:String=["radar","sonar","gps"][i]
  var at:Vector3=ship.instruments[id]+Vector3(0.,-.017,.025)
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(mat)
  var vertices:=[Vector3(-.208,-.139,0.),Vector3(.208,-.139,0.),Vector3(.208,.139,-.016),Vector3(-.208,.139,-.016)]
  var a:=float(i)/3.;var b:=float(i+1)/3.
  var uvs:=[Vector2(a,1.),Vector2(b,1.),Vector2(b,0.),Vector2(a,0.)]
  for k:int in [0,2,1,0,3,2]:
   st.set_uv(uvs[k]);st.add_vertex(at+vertices[k])
  st.generate_normals()
  var mesh:=MeshInstance3D.new();mesh.mesh=st.commit();ship.add_child(mesh)
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func add_helm_light()->void:
 var light:=OmniLight3D.new();light.position=Vector3(.0,2.7,-2.36)
 light.light_color=Color("#c8e8d2");light.light_energy=.45;light.omni_range=4.8
 ship.add_child(light)
 var aft:=SpotLight3D.new();aft.position=Vector3(0,3.42,1.30)
 aft.rotation_degrees=Vector3(-58,180,0);aft.spot_range=9.;aft.spot_angle=40.;aft.light_energy=.7
 aft.light_color=Color("#ffd7a3");ship.add_child(aft)

func _rain()->void:
 rain_fx=CPUParticles3D.new();rain_fx.amount=260 if low_quality else 560
 rain_fx.lifetime=.65;rain_fx.preprocess=.65;rain_fx.local_coords=false
 rain_fx.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
 rain_fx.emission_box_extents=Vector3(10.,.15,10.)
 rain_fx.direction=Vector3(.34,-1.,.18).normalized()
 rain_fx.spread=3.0;rain_fx.gravity=Vector3(.6,-9.81,0.)
 rain_fx.initial_velocity_min=10.;rain_fx.initial_velocity_max=15.
 rain_fx.position=Vector3(0,8.5,0)
 var streak:=QuadMesh.new();streak.size=Vector2(.016,.43)
 var tint:=StandardMaterial3D.new();tint.albedo_color=Color(.73,.84,.88,.29)
 tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 tint.billboard_mode=BaseMaterial3D.BILLBOARD_FIXED_Y
 streak.material=tint;rain_fx.mesh=streak;space.add_child(rain_fx);rain_fx.emitting=false

func button(text_value:String,p:Vector2,s:Vector2,fn:Callable)->Button:
 var b:=Button.new();b.text=text_value;b.position=p;b.size=s
 b.add_theme_font_size_override("font_size",15)
 b.pressed.connect(fn);add_child(b);return b

func label(text_value:String,p:Vector2,sz:int)->Label:
 var l:=Label.new();l.text=text_value;l.position=p;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_color_override("font_color",Color("#edf3db"));l.add_theme_color_override("font_outline_color",Color("#10232b"))
 l.add_theme_constant_override("outline_size",5);l.add_theme_font_size_override("font_size",sz)
 add_child(l);return l

func _make_ui()->void:
 status=label("",Vector2(16,10),17)
 context=label("",Vector2(16,39),15)
 feedback=label("",Vector2(16,65),15)
 cross=label("+",Vector2(473,253),21)
 action=button("Действие",Vector2(744,461),Vector2(197,57),perform_action)
 port_btn=button("Закрыть превью",Vector2(788,10),Vector2(153,45),_close)
 widget_l=button("Взять",Vector2(226,461),Vector2(113,57),_sort_first.bind(true))
 widget_r=button("Вернуть",Vector2(344,461),Vector2(113,57),_sort_first.bind(false))
 steer_l=button("Лево",Vector2(21,463),Vector2(84,54),func():voyage.rudder=-.8)
 steer_r=button("Право",Vector2(110,463),Vector2(84,54),func():voyage.rudder=.8)
 for b in [steer_l,steer_r]:
  b.button_down.connect(func():
   voyage.rudder=-.8 if b==steer_l else .8
   audio.cue("rudder");audio.previous_rudder=voyage.rudder)
  b.button_up.connect(func():
   voyage.rudder=0.
   audio.cue("rudder_release");audio.previous_rudder=0.
   voyage.heading=fposmod(voyage.heading+(-.025 if b==steer_l else .025),TAU) if absf(voyage.speed)>1. else voyage.heading)
  b.pressed.disconnect(b.pressed.get_connections()[0].callable)
 less=button("Ход −",Vector2(208,463),Vector2(85,54),_throttle.bind(-.25))
 more=button("Ход +",Vector2(298,463),Vector2(85,54),_throttle.bind(.25))
 chart_frame=Control.new();chart_frame.position=Vector2(490,76);chart_frame.size=Vector2(456,365);add_child(chart_frame)
 chart=Chart.new();chart.voyage=voyage;chart.size=Vector2(456,326);chart.position=Vector2(0,39);chart_frame.add_child(chart)
 for i in 6:
  var key:String=["chart","local","gps","sonar","radar","hide"][i]
  var b:=Button.new();b.text=["Море","Район","GPS","Эхолот","Радар","×"][i]
  b.add_theme_font_size_override("font_size",13)
  b.size=Vector2(72,38);b.position=Vector2(i*76.,0.);chart_frame.add_child(b)
  b.pressed.connect(_instrument.bind(key))
 chart_frame.hide()
 _ui()

func _instrument(kind:String)->void:
 if kind=="hide":
  if chart_frame.visible:audio.cue("close_chart")
  chart_frame.hide();return
 audio.cue("map" if kind in ["chart","local"] else "instrument")
 chart.mode=kind;chart_frame.show()

func _throttle(amount:float)->void:
 if helm and not voyage.docked:
  var old:float=voyage.throttle
  voyage.throttle=clampf(old+amount,-.5,1.)
  audio.cue("throttle" if not is_equal_approx(voyage.throttle,old) else "blocked")

func _sort_first(keep:bool)->void:
 if _focus()=="sort" and not voyage.pending.is_empty():
  if voyage.sort_catch(voyage.pending.keys()[0],keep):
   audio.cue("sort" if keep else "release",Vector3(-1.37,1.30,2.50))

func _close()->void:
 ready_play=false
 if is_instance_valid(audio):audio.stop_all()
 closed.emit()
 queue_free()

func _surface_input(e:InputEvent)->void:
 if not ready_play:return
 if e is InputEventScreenTouch:
  if e.pressed:
   if not helm and e.position.x<size.x*.45 and press_id<0:press_id=e.index;stick_start=e.position
   elif look_id<0:look_id=e.index
  else:
   if e.index==press_id:press_id=-1;axis=Vector2.ZERO
   if e.index==look_id:look_id=-1
  accept_event()
 elif e is InputEventScreenDrag:
  if e.index==press_id:axis=((e.position-stick_start)/54.).limit_length()
  elif e.index==look_id:_look(e.relative)
  accept_event()
 elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT:
  mouse_look=e.pressed;accept_event()
 elif e is InputEventMouseMotion and mouse_look:
  _look(e.relative);accept_event()

func _look(delta:Vector2)->void:
 yaw=wrapf(yaw-delta.x*.004,-PI,PI)
 pitch=clampf(pitch-delta.y*.004,-1.24,1.10)

func _input(e:InputEvent)->void:
 if not ready_play:return
 if e is InputEventKey and e.pressed and not e.echo:
  match e.physical_keycode:
   KEY_E:perform_action()
   KEY_M:_instrument("hide" if chart_frame.visible else "chart")
   KEY_Z:_throttle(-.25)
   KEY_X:_throttle(.25)
   KEY_ESCAPE:
    if chart_frame.visible:_instrument("hide")
    elif helm:perform_action()
    else:_close()

func _physics_process(dt:float)->void:
 if not ready_play:return
 if helm:
  var k:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
  if k!=0.:voyage.rudder=k
  elif not steer_l.is_pressed() and not steer_r.is_pressed():voyage.rudder=0.
 else:
  var walk:=axis+Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
  walk_local(walk.limit_length(),dt)
 voyage.advance(dt)
 audio.observe(voyage,last_weather,walker.z<-.57 and absf(walker.x)<1.50 and walker.z>-3.90,dt)
 world_tick+=dt
 if world_tick>=.16:_weather(world_tick);world_tick=0.
 _render()
 _ui()

func _walkable(at:Vector3)->bool:
 if at.z< -5.73 or at.z>4.65 or absf(at.x)>ship.rail_x(at.z)-.23:return false
 # Collision rectangles represent model glazing, lower bulkheads, doorway
 # jambs and consoles in ship coordinates. The player inherits the hull
 # transform instead of sliding on an externally teleported rigid body.
 var rad:=.19
 var p:=Vector2(at.x,at.z)
 for wall:Rect2 in [Rect2(-1.68,-3.93,.155,3.50),Rect2(1.525,-3.93,.155,3.50),Rect2(-1.67,-3.94,3.34,.64),Rect2(-1.65,-.50,1.18,.16),Rect2(.47,-.50,1.18,.16),Rect2(.71,-2.35,.72,.75),Rect2(.18,1.26,.99,.65),Rect2(-1.77,1.87,.78,1.37),Rect2(.65,2.76,1.02,1.70)]:
  if wall.grow(rad).has_point(p):return false
 return true

func walk_local(move:Vector2,dt:float)->void:
 var before:=walker
 var v:=Basis(Vector3.UP,yaw)*Vector3(move.x,0,move.y)*dt*2.35
 var proposed:=walker+Vector3(v.x,0,0)
 if _walkable(proposed):walker=proposed
 proposed=walker+Vector3(0,0,v.z)
 if _walkable(proposed):walker=proposed
 feet_distance+=walker.distance_to(before)
 if feet_distance>=.49:
  feet_distance-=.49
  var cabin:=walker.z<-.57 and absf(walker.x)<1.50 and walker.z>-3.90
  audio.cue("step_bridge" if cabin else "step_deck",walker+Vector3.UP*.94)

func _focus()->String:
 if helm:return "helm_exit"
 var aim:=(-camera.transform.basis.z).normalized()
 var expert:Dictionary={"helm":Vector3(.28,1.66,-3.20),"radar":ship.instruments.radar,"sonar":ship.instruments.sonar,"gps":ship.instruments.gps,
 "winch":Vector3(.65,1.40,1.59),"pot":Vector3(1.12,1.23,3.82),"sort":Vector3(-1.38,1.56,2.55),"line":Vector3(-1.62,1.14,4.20)}
 var chosen:=""
 var best:=.74
 for id:String in expert:
  var toward:Vector3=expert[id]-camera.position
  var distance:=toward.length()
  if distance>2.65:continue
  # Don't interact through the side of the wheelhouse.
  if id in ["helm","radar","sonar","gps"] and (walker.z>-.53 or absf(walker.x)>1.56):continue
  var score:=toward.normalized().dot(aim)-distance*.059
  if score>best:best=score;chosen=id
 return chosen

func perform_action()->void:
 match _focus():
  "helm":
   helm=true;audio.cue("helm")
   if voyage.docked and not voyage.depart():_note("Судно не готово к выходу.")
  "helm_exit":
   if voyage.can_moor() and voyage.throttle==0.:
    var sale:Dictionary=voyage.moor()
    if not sale.is_empty():
     audio.cue("moor",Vector3(1.70,.96,2.50))
     voyage_returned.emit(sale);_note("Причал. Улов %.0f кг записан в трюм."%sale.catch_kg)
   else:audio.cue("helm")
   helm=false;voyage.rudder=0.
  "radar","sonar","gps":_instrument(_focus())
  "pot":
   var worked:bool=voyage.set_pot()
   _note("Ловушка смочена. Координаты буя в GPS." if worked else "Ловушке нужна глубина 12–65 м, малый ход и свободное место.")
   audio.cue("pot" if worked else "blocked",Vector3(1.90,.85,3.8))
  "winch":
   var worked:bool=voyage.start_haul()
   _note("Лебёдка поднимает ловушку." if worked else "Малый ход; подойдите на 10 м к выдержанному бую.")
   # The actual motor begins from the work-state event, not repeated presses.
   audio.cue("button" if worked else "blocked")
  "line":
   var worked:bool=voyage.start_line()
   _note("Снасть опущена." if worked else "Рыбалка возможна на малом ходу, глубже 19 м.")
   audio.cue("line" if worked else "blocked",Vector3(-1.62,.75,4.20))
  "sort":
   audio.cue("button")
   if not voyage.pending.is_empty():_note("Выберите, взять этот вид в трюм или вернуть в воду.")
 _ui()

func _note(msg:String)->void:
 mode_note=msg;note_until=voyage.elapsed+4.4

func _weather(_dt:float)->void:
 var we:=Vector4(0.,0.,0.,-1.)
 if weather_script!=null:we=weather_script.snapshot(forecast,fposmod(voyage.elapsed,720.))
 if weather_mode>=0:
  we.x=[0.,.54,1.,.32][weather_mode]
  we.z=.62 if weather_mode==2 and fposmod(voyage.elapsed,17.)<.1 else 0.
 last_weather=we
 var r:=we.x
 if is_instance_valid(rain_fx):
  var desired:=int(lerpf(80.,260. if low_quality else 560.,r))/40*40
  if rain_fx.amount!=desired:rain_fx.amount=desired
  rain_fx.emitting=r>.05
 voyage.sea_target=clampf(.20+r*.79,0.,1.)
 var air:=Color("#89aeb2").lerp(Color("#536775"),r)
 var fog:=lerpf(.002,.0219,r) if weather_mode!=3 else .028
 sea.set_shader_parameter("fog_color",air);sea.set_shader_parameter("fog_density",fog)
 bus.environment.fog_light_color=air;bus.environment.fog_density=fog
 var direction:=Vector3(-.68,.67,.40).normalized()
 if is_instance_valid(sky):
  direction=sky.update_reference(clampf(float(entry.get("sky_fraction",.91))+voyage.elapsed*0.000035,0.,1.),voyage.elapsed)
  var formation:=0. if r<.02 else 2. if r<.76 else 3.
  sky.apply_atmosphere(r,we.z,formation,float(voyage.weather_seed))
  sun.light_color=sky.surface_light
  sun.light_energy=.20+.82*sky.direct_transmittance(formation,r)+we.z*.78
 sea.set_shader_parameter("sun_direction",direction)
 if direction.length_squared()>.8:sun.look_at_from_position(direction,Vector3.ZERO,Vector3.UP)

func _render()->void:
 var en:Vector2=voyage.p-voyage.berth
 var motion:Vector3=voyage.pose()
 ship.position.y=motion.x
 ship.rotation=Vector3(motion.y,-voyage.heading,motion.z)
 var feet_height:=.94
 if walker.z< -3.70:feet_height=lerpf(.94,1.16,smoothstep(3.70,5.75,-walker.z))
 camera.position=walker+Vector3.UP*(feet_height+(1.34 if helm else 1.56))
 camera.rotation=Vector3(pitch,yaw,0)
 var hauling:bool=voyage.work_id>=0
 ship.lift_pot.visible=hauling;ship.rope.visible=hauling;ship.hook.visible=hauling
 if hauling:
  var progress:float=voyage.work_time/Voyage.WINCH
  ship.drum.rotation.x=voyage.work_time*10.
  var height:=lerpf(-1.20,1.14,smoothstep(0.,1.,progress))
  var sway:=.11*sin(voyage.work_time*5.2)*(1.-progress)
  ship.lift_pot.position=Vector3(1.91+sway,height,1.29)
  ship.lift_pot.rotation.z=.14*sin(voyage.work_time*4.)
  ship.hook.position=Vector3(1.91+sway,height+.52,1.29)
  var top:=Vector3(1.38,3.54,1.32)
  var delta:Vector3=ship.hook.position-top
  ship.rope.position=top
  ship.rope.basis=Basis(Quaternion(Vector3.DOWN,delta.normalized())).scaled_local(Vector3(1.,delta.length(),1.))
 for i in ship.rack_pots.size():ship.rack_pots[i].visible=i<Voyage.POT_MAX-voyage.pots.size()
 for id in ship.catch_models:ship.catch_models[id].visible=voyage.pending.has(id)
 sea.set_shader_parameter("en_origin",voyage.p)
 sea.set_shader_parameter("water_time",fmod(voyage.elapsed,100000.))
 sea.set_shader_parameter("state",voyage.sea_state)
 sea.set_shader_parameter("vessel_bow",voyage.bow())
 sea.set_shader_parameter("vessel_speed",voyage.speed)
 harbor.position=Vector3(-en.x,0.,en.y)
 harbor.visible=en.length()<(825. if actual_port else 250.)
 if en.distance_squared_to(last_water)>.11 or not last_water.is_finite() or bed.tiles.size()<9:bed.update_origin(en);last_water=en
 _buoys(en)

func _buoys(en:Vector2)->void:
 var keep:Dictionary={}
 for pot:Dictionary in voyage.pots:
  var id:int=pot.id
  var q:Vector2=pot.position-voyage.berth-en
  if q.length()>148.:continue
  if not markers.has(id):
   var g=Ship.new();space.add_child(g)
   g.tube(Vector3(0,-.17,0),Vector3(0,.29,0),.19,Color("#e99540"),14)
   g.tube(Vector3(0,.28,0),Vector3(0,.65,0),.012,Color("#70494a"),7);g._finish(g)
   markers[id]=g
  markers[id].position=Vector3(q.x,voyage.wave(pot.position,voyage.elapsed),-q.y)
  keep[id]=true
 for id in markers.keys():
  if not keep.has(id):markers[id].queue_free();markers.erase(id)

func _ui()->void:
 if not is_instance_valid(status):return
 status.text="СЕВЕР–12   %.1f уз   %03d°   Топливо %.1f л   Корпус %d%%"%[voyage.speed*1.944,roundi(fposmod(rad_to_deg(voyage.heading),360.)),voyage.fuel,floori(voyage.hull)]
 var key:=_focus()
 var caption:Dictionary={"helm":"У штурвала","helm_exit":"Швартоваться" if voyage.can_moor() and voyage.throttle==0. else "Отойти от руля","radar":"Радар","sonar":"Эхолот","gps":"GPS","winch":"Лебёдка","pot":"Поставить ловушку","line":"Опустить снасть","sort":"Сортировка"}
 action.visible=caption.has(key);action.text=caption.get(key,"")
 var b:Dictionary=voyage.bathymetry(voyage.p)
 context.text=("Ход %+.0f%%  •  Глубина %.1f м  •  До причала %.0f м"%[voyage.throttle*100.,b.depth,voyage.p.distance_to(voyage.berth)]) if helm else "Левый сектор: идти · правый: взгляд · E: действие · M: карта"
 var s:=""
 if voyage.work_id>=0:s="Подъём %.0f%%"%(voyage.work_time/Voyage.WINCH*100.)
 elif voyage.fish_work>0.:s="Снасть в воде %.0f%%"%(voyage.fish_work/7.*100.)
 elif voyage.elapsed<note_until:s=mode_note
 elif not voyage.incident.is_empty() and voyage.hazard_cooldown>0.:s=voyage.incident
 if key=="sort" and not voyage.pending.is_empty():
  var first:StringName=voyage.pending.keys()[0]
  s="%s: %.0f кг"%[COLORS[first],voyage.pending[first]]
 feedback.text=s
 widget_l.visible=key=="sort" and not voyage.pending.is_empty();widget_r.visible=widget_l.visible
 for w in [steer_l,steer_r,more,less]:w.visible=helm
