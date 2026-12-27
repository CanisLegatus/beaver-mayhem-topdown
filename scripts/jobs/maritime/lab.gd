extends Control
signal closed
signal voyage_returned(result:Dictionary)
const Voyage=preload("res://scripts/jobs/maritime/voyage.gd")
const Touch=preload("res://scripts/systems/first_person_touch.gd")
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
var helm_alignment:Tween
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
var touch:=Touch.new()
var view_previous:=walker
var view_current:=walker
var input_paused:=false
var berth_cleared:=false
var landed:=false
var mooring:Button
var abandon:ConfirmationDialog
var full_frame:=Rect2(Vector2.ZERO,Vector2(960,540))
var ui_tick:=0.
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
 touch.install(self)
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
  sky=load(sky_path).new();space.add_child(sky)
  # At the fixed .16s weather cadence, the previous .18s cache interval
  # submitted four quarter-atlas jobs every second tick. Eight smaller
  # jobs at each tick complete the same sweep with half the work per frame.
  sky.cache_columns=8;sky.cache_refresh=.15
  sky.setup(low_quality)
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

# Two immutable authored water resolutions at most. Use the actual indexed
# lattice directly, rather than building 38,400 temporary triangle
# vertices and asking SurfaceTool to deduplicate them on every boarding.
static var _water_meshes:Dictionary={}
static func _water_mesh(port:bool)->ArrayMesh:
 if _water_meshes.has(port):return _water_meshes[port]
 const N:=81
 var span:=380. if port else 150.
 var exponent:=2.05 if port else 1.85
 var grid:=PackedFloat32Array();grid.resize(N)
 for i in N:
  var u:=2.*i/(N-1)-1.
  grid[i]=signf(u)*pow(absf(u),exponent)*span
 var points:=PackedVector3Array();points.resize(N*N)
 var normals:=PackedVector3Array();normals.resize(N*N);normals.fill(Vector3.UP)
 var indices:=PackedInt32Array();indices.resize((N-1)*(N-1)*6)
 for z in N:
  for x in N:points[z*N+x]=Vector3(grid[x],0.,grid[z])
 var cursor:=0
 for z in range(N-1):
  for x in range(N-1):
   var i:=z*N+x
   indices[cursor]=i;indices[cursor+1]=i+1;indices[cursor+2]=i+N+1
   indices[cursor+3]=i;indices[cursor+4]=i+N+1;indices[cursor+5]=i+N
   cursor+=6
 var channels:Array=[];channels.resize(Mesh.ARRAY_MAX)
 channels[Mesh.ARRAY_VERTEX]=points;channels[Mesh.ARRAY_NORMAL]=normals;channels[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,channels)
 _water_meshes[port]=mesh
 return mesh

func make_water()->void:
 var ocean:=MeshInstance3D.new();ocean.mesh=_water_mesh(actual_port);ocean.extra_cull_margin=6.
 ocean.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sea=ShaderMaterial.new();sea.shader=Water
 sea.set_shader_parameter("outer_range",380. if actual_port else 150.)
 ocean.material_override=sea;space.add_child(ocean)

func make_harbor()->void:
 # Small functional standalone berth/lighthouse staging only. Campaign
 # harbor architecture/accepted ImageGen materials are supplied separately.
 harbor=Node3D.new();space.add_child(harbor)
 var geo=Ship.new();harbor.add_child(geo)
 var waterfront_path:="res://scripts/jobs/port_hub/waterfront.gd"
 if voyage.port_id=="north-harbor-authority" and ResourceLoader.exists(waterfront_path):
  var waterfront:Variant=load(waterfront_path)
  actual_port=true
  var origin:Vector3=waterfront.nav_origin()
  waterfront.mount_quay(harbor,origin)
  waterfront.mount_terminal(harbor,origin,true)
  voyage.berth_obstacles.append_array(waterfront.nav_obstacles())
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

func _build_instrument_atlas()->void:
 var v:=SubViewport.new();v.size=Vector2i(Gauges.PANEL_W*3,Gauges.PANEL_H)
 v.disable_3d=true;v.render_target_update_mode=SubViewport.UPDATE_ONCE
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
 port_btn=button("На причал",Vector2(778,10),Vector2(163,48),_request_close)
 mooring=button("Швартоваться",Vector2(546,461),Vector2(183,57),_moor_here)
 mooring.hide()
 abandon=ConfirmationDialog.new()
 abandon.title="Рейс ещё не закончен"
 abandon.dialog_text="Прервать рейс и вернуться без улова?"
 abandon.ok_button_text="Прервать рейс"
 abandon.cancel_button_text="Остаться"
 abandon.confirmed.connect(_close)
 add_child(abandon)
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
 touch.reset()
 if kind=="hide":
  if chart_frame.visible:audio.cue("close_chart")
  chart_frame.hide();return
 audio.cue("map" if kind in ["chart","local"] else "instrument")
 chart.mode=kind;chart_frame.show()

func _throttle(amount:float)->void:
 if not helm:return
 if voyage.docked:
  _note("Сначала отдай швартовы.");return
 var old:float=voyage.throttle
 voyage.throttle=clampf(old+amount,-.5,1.)
 audio.cue("throttle" if not is_equal_approx(voyage.throttle,old) else "blocked")
 _ui()

func _sort_first(keep:bool)->void:
 if _focus()=="sort" and not voyage.pending.is_empty():
  if voyage.sort_catch(voyage.pending.keys()[0],keep):
   audio.cue("sort" if keep else "release",Vector3(-1.37,1.30,2.50))

func _request_close()->void:
 touch.reset()
 if voyage.docked:_close()
 else:abandon.popup_centered()

func _close()->void:
 ready_play=false;touch.reset()
 if is_instance_valid(audio):audio.stop_all()
 closed.emit()
 queue_free()

func fit_full_frame(rect:Rect2)->void:
 if not is_instance_valid(surface) or full_frame.is_equal_approx(rect):return
 full_frame=rect;touch.reset()
 surface.set_anchors_preset(Control.PRESET_TOP_LEFT)
 surface.position=rect.position;surface.size=rect.size
 if is_instance_valid(cross):cross.position=rect.get_center()-cross.size*.5

func _surface_input(e:InputEvent)->void:
 if not ready_play or input_paused or (is_instance_valid(abandon) and abandon.visible):return
 if touch.event(e,surface.size,surface.position,not helm,_look):accept_event()

func _look(delta:Vector2)->void:
 if is_instance_valid(helm_alignment):helm_alignment.kill();helm_alignment=null
 yaw=wrapf(yaw-delta.x*.005,-PI,PI)
 pitch=clampf(pitch-delta.y*.0048,-1.24,1.10)
 if is_instance_valid(camera):camera.rotation=Vector3(pitch,yaw,0.)

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  touch.reset();input_paused=true
  voyage.rudder=0.
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  input_paused=false

func _input(e:InputEvent)->void:
 if e is InputEventScreenTouch and (not e.pressed or e.canceled):touch.release(e.index)
 if not ready_play or input_paused or (is_instance_valid(abandon) and abandon.visible):return
 if e is InputEventKey and e.pressed and not e.echo:
  match e.physical_keycode:
   KEY_E:perform_action()
   KEY_M:_instrument("hide" if chart_frame.visible else "chart")
   KEY_Z:_throttle(-.25)
   KEY_X:_throttle(.25)
   KEY_ESCAPE:
    if chart_frame.visible:_instrument("hide")
    elif helm:_leave_helm()
    else:_request_close()

func _process(_dt:float)->void:
 if ready_play:_camera_pose(Touch.eye_between(view_previous,view_current))

func _physics_process(dt:float)->void:
 if not ready_play:return
 view_previous=walker
 if helm:
  var k:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
  if input_paused:k=0.
  if k!=0. and not voyage.docked:voyage.rudder=k
  elif not steer_l.is_pressed() and not steer_r.is_pressed():voyage.rudder=0.
 elif not input_paused:walk_local(Touch.direction(touch.axis),dt)
 view_current=walker
 voyage.advance(dt)
 if not voyage.docked and voyage.p.distance_to(voyage.berth)>Voyage.BERTH_RADIUS:berth_cleared=true
 audio.observe(voyage,last_weather,walker.z<-.57 and absf(walker.x)<1.50 and walker.z>-3.90,dt)
 world_tick+=dt
 if world_tick>=.16:_weather(world_tick);world_tick=0.
 _render()
 ui_tick+=dt
 if ui_tick>=.08:ui_tick=0.;_ui()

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
 if helm:
  if voyage.docked and not landed:return "cast_off"
  return "helm_exit"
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

func _take_helm()->void:
 touch.reset();helm=true;audio.cue("helm")
 # Taking the helm is a view change, not a teleport: orient toward the bow
 # and water, rather than leaving the eye aimed down into the console.
 helm_alignment=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
 var start:=Vector2(yaw,pitch)
 var forward:=Vector2(yaw+wrapf(-yaw,-PI,PI),-.05)
 helm_alignment.tween_method(func(t:float):
  var value:=start.lerp(forward,t)
  yaw=wrapf(value.x,-PI,PI);pitch=value.y
  camera.rotation=Vector3(pitch,yaw,0.)
 ,0.,1.,.24)
 _render();_ui()

func _leave_helm()->void:
 if not helm:return
 if is_instance_valid(helm_alignment):helm_alignment.kill();helm_alignment=null
 helm=false;voyage.rudder=0.;touch.reset()
 audio.cue("helm");_render();_ui()

func _cast_off()->void:
 if not helm or not voyage.docked or landed:return
 if voyage.fuel<=0.:_note("Бак пуст. Возвращайся к выдаче топлива.");return
 if voyage.hull<=0.:_note("Корпус повреждён. Возвращайся на верфь.");return
 if voyage.depart():
  berth_cleared=false
  audio.cue("helm")
  _note("Швартовы отданы. Нажми «Ход +», чтобы начать движение.")
 _ui()

func _moor_here()->void:
 if not helm or not berth_cleared or not voyage.can_moor() or voyage.throttle!=0.:return
 var sale:Dictionary=voyage.moor()
 if sale.is_empty():return
 landed=true
 audio.cue("moor",Vector3(1.70,.96,2.50))
 voyage_returned.emit(sale)
 _note("Швартовка завершена. В трюм поступило %.0f кг."%sale.catch_kg)
 _ui()

func perform_action()->void:
 match _focus():
  "helm":_take_helm()
  "cast_off":_cast_off()
  "helm_exit":_leave_helm()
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

func _camera_pose(at:Vector3)->void:
 var feet_height:=.94
 if at.z< -3.70:feet_height=lerpf(.94,1.16,smoothstep(3.70,5.75,-at.z))
 camera.position=at+Vector3.UP*(feet_height+(1.34 if helm else 1.56))
 camera.rotation=Vector3(pitch,yaw,0)

func _render()->void:
 var en:Vector2=voyage.p-voyage.berth
 var motion:Vector3=voyage.pose()
 ship.position.y=motion.x
 ship.rotation=Vector3(motion.y,-voyage.heading,motion.z)
 _camera_pose(walker)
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
 var summary:="СЕВЕР–12   %.1f уз   %03d°   Топливо %.1f л   Корпус %d%%"%[voyage.speed*1.944,roundi(fposmod(rad_to_deg(voyage.heading),360.)),voyage.fuel,floori(voyage.hull)]
 if status.text!=summary:status.text=summary
 var key:=_focus()
 var caption:String={"helm":"Встать к штурвалу","cast_off":"Отдать швартовы","helm_exit":"Отойти от руля","radar":"Радар","sonar":"Эхолот","gps":"GPS","winch":"Лебёдка","pot":"Поставить ловушку","line":"Опустить снасть","sort":"Сортировка"}.get(key,"")
 action.visible=not caption.is_empty()
 if action.text!=caption:action.text=caption
 var line:="Левый сектор: идти · правый: взгляд · Подойди к штурвалу в рубке"
 if helm:
  line="Судно у причала · Отдай швартовы" if not landed else "Рейс завершён · Можно выйти на причал"
  if not voyage.docked:
   var depth:float=voyage.bathymetry(voyage.p).depth
   line="Ход %+.0f%%  •  Глубина %.1f м  •  До причала %.0f м"%[voyage.throttle*100.,depth,voyage.p.distance_to(voyage.berth)]
 if context.text!=line:context.text=line
 var s:=""
 if voyage.work_id>=0:s="Подъём %.0f%%"%(voyage.work_time/Voyage.WINCH*100.)
 elif voyage.fish_work>0.:s="Снасть в воде %.0f%%"%(voyage.fish_work/7.*100.)
 elif voyage.elapsed<note_until:s=mode_note
 elif not voyage.incident.is_empty() and voyage.hazard_cooldown>0.:s=voyage.incident
 if key=="sort" and not voyage.pending.is_empty():
  var first:StringName=voyage.pending.keys()[0]
  s="%s: %.0f кг"%[COLORS[first],voyage.pending[first]]
 if feedback.text!=s:feedback.text=s
 widget_l.visible=key=="sort" and not voyage.pending.is_empty();widget_r.visible=widget_l.visible
 for w in [steer_l,steer_r,more,less]:w.visible=helm and not voyage.docked
 if is_instance_valid(mooring):mooring.visible=helm and berth_cleared and voyage.throttle==0. and voyage.can_moor()
 var exit_text:="На причал" if voyage.docked else "Прервать рейс"
 if port_btn.text!=exit_text:port_btn.text=exit_text
