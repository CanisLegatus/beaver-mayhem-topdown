extends Control
signal closed
const Terrain=preload("res://scripts/jobs/mining/voxel_quarry.gd")
const FieldOps=preload("res://scripts/jobs/mining/field_ops.gd")
const Terminal=preload("res://scripts/jobs/mining/terminal.gd")
const Resolution=preload("res://scripts/systems/scene_resolution.gd")
const RenderWarm=preload("res://scripts/systems/scene_render_warmup.gd")
const Stick=preload("res://scripts/jobs/guard_walk_stick.gd")
const HUT=preload("res://assets/jobs/mining/digger-hut.glb")
const LEGACY_SITE_PATH:="res://assets/jobs/mining/digger-site.glb"
const DOOR=preload("res://assets/jobs/mining/digger-door.glb")
const SHOVEL=preload("res://assets/jobs/mining/digger-shovel.glb")
const AUGER=preload("res://assets/jobs/mining/digger-auger.glb")
const DRILL_MOTOR=preload("res://assets/audio/jobs/mining/drill_motor.ogg")
const DRILL_LOAD=preload("res://assets/audio/jobs/mining/drill_load.ogg")
const STEPS_WOOD=[preload("res://assets/audio/street/step_wood_a.ogg"),preload("res://assets/audio/street/step_wood_b.ogg"),preload("res://assets/audio/street/step_wood_c.ogg")]
const STEPS_DIRT=[preload("res://assets/audio/street/step_grass_a.ogg"),preload("res://assets/audio/street/step_grass_b.ogg"),preload("res://assets/audio/street/step_grass_c.ogg")]
const SOFT=[preload("res://assets/audio/jobs/mining/soft_a.ogg"),preload("res://assets/audio/jobs/mining/soft_b.ogg"),preload("res://assets/audio/jobs/mining/soft_c.ogg")]
const HARD=[preload("res://assets/audio/jobs/mining/hard_a.ogg"),preload("res://assets/audio/jobs/mining/hard_b.ogg"),preload("res://assets/audio/jobs/mining/hard_c.ogg")]
const WIND=preload("res://assets/audio/district/verge.ogg")
const START:=Vector3(.1,.085,2.0)
const RACK:=Vector3(1.70,.86,1.22)
const DRILL_RACK:=Vector3(1.70,1.05,1.95)
const DRILL_REACH:=2.40
const CRT:=Vector3(-1.05,1.18,3.187)
const HINGE:=Vector3(-.49,.08,.04)
const REACH:=2.05
const OAK_C=preload("res://assets/jobs/mining/shared/oak_diff.jpg")
const OAK_N=preload("res://assets/jobs/mining/shared/oak_nor_gl.jpg")
const OAK_R=preload("res://assets/jobs/mining/shared/oak_rough.jpg")
const BRICK_C=preload("res://assets/jobs/guard/supply/rear_yard_extensions_rear_brick_color.png")
const BRICK_N=preload("res://assets/jobs/guard/supply/rear_yard_extensions_rear_brick_normal.png")
const BRICK_R=preload("res://assets/jobs/guard/supply/rear_yard_extensions_rear_brick_rough.png")
const CONCRETE_C=preload("res://assets/jobs/guard/supply/rear_yard_extensions_rear_concrete_color.png")
const CONCRETE_N=preload("res://assets/jobs/guard/supply/rear_yard_extensions_rear_concrete_normal.png")
const CONCRETE_R=preload("res://assets/jobs/guard/supply/rear_yard_extensions_rear_concrete_rough.png")
const EYE:=1.52
const SPEED:=2.4
const BLADE_TIP:=Vector3(0.,-.81,.035)
var shared_materials:Dictionary={}
var screen:Control
var content:Control
var game
var viewport:SubViewport
var surface:TextureRect
var space:Node3D
var terrain
var body:CharacterBody3D
var cam:Camera3D
var hut:Node3D
var site:Node3D
var door:Node3D
var door_shape:CollisionShape3D
var rack:Node3D
var carried:Node3D
var carry_mount:Node3D
var tool_taken:=false
var drill_taken:=false
var drill_rack:Node3D
var drill_carry:Node3D
var drill_bit:Node3D
var drill_tip:Node3D
var drill_motor:AudioStreamPlayer3D
var drill_load:AudioStreamPlayer3D
var drill_held:=false
var drill_contact_error:=0.
var drill_spin:=0.
var drill_cycles:=0
var door_open:=true
var door_tween:Tween
var yaw:=2.82
var pitch:=-.09
var mov_id:=-1
var look_id:=-1
var mouse_look:=false
var stick_origin:=Vector2.ZERO
var axis:=Vector2.ZERO
var joystick:Control
var action:Button
var dig_button:Button
var back_button:Button
var status:Label
var context:Label
var cross:Label
var hint:Label
var terminal_panel:PanelContainer
var terminal_text:RichTextLabel
var terminal_input:LineEdit
var terminal_prompt:Label
var terminal
var crt_text:Label3D
var terminal_open:=false
var closing:=false
var ready_play:=false
var render_warm
var load_us:=0
var load_started_us:=0
var warm_state:Array[Dictionary]=[]
var warm_weather:Dictionary={}
var warm_particles:GPUParticles3D
var input_paused:=false
var step_sound:AudioStreamPlayer3D
var impact_sound:AudioStreamPlayer3D
var ambient:AudioStreamPlayer
var step_distance:=0.
var total_distance:=0.
var stroke:Tween
var striking:=false
var strike_count:=0
var max_contact_error:=0.
var last_contact_error:=0.
var rejected_count:=0
var stroke_contact:Vector3
var last_result:Dictionary={}
var last_ray:Dictionary={}
var action_kind:=""
var action_hits:=0
var active_frames:=0
var raw_collision_meshes:=0
var notice_until:=0.
var dust:GPUParticles3D
var test_last_frame:=0
var ops
var operations
var practice_mode:=true
var seed_value:=2000
var start_button:Button

func _wallet_balance()->int:return int(game.money)
func _wallet_change(delta:int)->bool:
 if closing or game.mode!="jobs" or game.money+delta<0:return false
 game.money+=delta
 game.update_hud()
 return true

func _modal()->bool:
 return terminal_open or (is_instance_valid(ops) and not ops.mode.is_empty())

func _is_working()->bool:return operations!=null and operations.active()


func begin(owner:Node,host:Control,_job:="digger")->void:
 game=owner;screen=self;content=self;size=Vector2(960,540)
 practice_mode=bool(game.lab_front) or bool(game.disposable_job_world) or String(game.view.test_return).begins_with("menu")
 seed_value=randi_range(1,0x7ffffffe)
 # Optional automation fixture only, ignored in export binaries.
 if OS.is_debug_build():
  for arg:String in OS.get_cmdline_user_args():
   if arg.begins_with("digger_seed=") and arg.trim_prefix("digger_seed=").is_valid_int():
    seed_value=int(arg.trim_prefix("digger_seed="))
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 _build_ui()
 # Keep heavy density/geometry off the ordinary main menu. The loading
 # plate is shown before the one-time finite site construction.
 if DisplayServer.get_name()!="headless" and RenderingServer.render_loop_enabled:
  # Let the loading plate draw before the one-time finite mesh build.
  await get_tree().process_frame
  if not closing:await get_tree().process_frame
 if not closing and is_inside_tree():_build.call_deferred()

func _btn(text:String,rect:Rect2,on_press:Callable)->Button:
 var b:=Button.new();b.text=text;b.position=rect.position;b.size=rect.size
 b.add_theme_font_size_override("font_size",19);b.pressed.connect(on_press);add_child(b);return b
func _label(text:String,at:Vector2,font_size:=17)->Label:
 var l:=Label.new();l.text=text;l.position=at;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_color_override("font_color",Color("#eee9c9"));l.add_theme_color_override("font_shadow_color",Color("#1a211b"));l.add_theme_constant_override("shadow_offset_x",1);l.add_theme_constant_override("shadow_offset_y",2)
 l.add_theme_font_size_override("font_size",font_size);add_child(l);return l

func _build_ui()->void:
 status=_label("КОПАТЕЛЬ 2000 • подготовка карьера",Vector2(20,14),22)
 context=_label("",Vector2(20,45),16)
 hint=_label("Готовим объём грунта и физику…",Vector2(20,492.),16)
 back_button=_btn("К тестам",Rect2(817,8,134,48),back)
 action=_btn("Действие",Rect2(756,403,190,58),_context_action);action.hide()
 start_button=action
 dig_button=_btn("Копать",Rect2(756,470,190,58),request_dig);dig_button.hide()
 dig_button.button_down.connect(func():
  if drill_taken and is_instance_valid(ops) and not ops.machine.engaged:
   drill_held=true;request_dig())
 dig_button.button_up.connect(func():drill_held=false)
 joystick=Stick.new();joystick.size=Vector2(120,120);joystick.position=Vector2(18,380);joystick.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(joystick);joystick.hide()
 cross=_label("+",Vector2(470,251),18);cross.hide()
 terminal=Terminal.new();terminal.metrics=_terminal_status
 _terminal_ui()

func _build()->void:
 if closing:return
 load_started_us=Time.get_ticks_usec()
 viewport=SubViewport.new();viewport.own_world_3d=true;viewport.audio_listener_enable_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 viewport.msaa_3d=Viewport.MSAA_2X;viewport.own_world_3d=true;viewport.gui_disable_input=true;add_child(viewport)
 surface=TextureRect.new();surface.texture=viewport.get_texture();surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 surface.size=Vector2(960,540);surface.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(surface);move_child(surface,0)
 surface.gui_input.connect(_surface_input)
 Resolution.watch(surface,viewport,false,Viewport.MSAA_2X)
 space=Node3D.new();viewport.add_child(space)
 var env:=WorldEnvironment.new();env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color("#101923")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color("#c4d2d7");env.environment.ambient_light_energy=.48;space.add_child(env)
 var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-48.,-33.,0.);sun.light_color=Color("#ffddae");sun.light_energy=1.04
 sun.shadow_enabled=not bool(game.low_quality);sun.directional_shadow_max_distance=36.;space.add_child(sun)
 terrain=Terrain.new();space.add_child(terrain);terrain.setup(seed_value,OS.is_debug_build() and OS.get_environment("BEAVER_DIGGER_LEGACY_QA")=="1")
 hut=HUT.instantiate();space.add_child(hut);_finish_model(hut,true);_collision_model(hut)
 if not ResourceLoader.exists("res://assets/jobs/mining/digger-site-upgrade.glb"):
  var legacy_site:=load(LEGACY_SITE_PATH) as PackedScene
  site=legacy_site.instantiate();space.add_child(site);_finish_model(site);_collision_model(site)
 door=DOOR.instantiate();door.position=HINGE;door.rotation.y=1.48;space.add_child(door);_finish_model(door)
 _collision_model(door,true)
 rack=SHOVEL.instantiate();rack.position=RACK;rack.rotation=Vector3(0.,-PI/2.,-.065);space.add_child(rack);_finish_model(rack)
 drill_rack=AUGER.instantiate();drill_rack.position=DRILL_RACK;drill_rack.rotation.x=-PI/2.;space.add_child(drill_rack)
 var bulb:=OmniLight3D.new();bulb.position=Vector3(0,2.32,2.25);bulb.omni_range=4.;bulb.light_energy=.78;bulb.light_color=Color("#ffdeaa");space.add_child(bulb)
 _boundary()
 body=CharacterBody3D.new();body.name="PhysicalDigger";body.collision_layer=2;body.collision_mask=5;body.floor_snap_length=.35;body.floor_max_angle=deg_to_rad(52.)
 body.safe_margin=.015;space.add_child(body);body.position=START
 var shape:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new();capsule.radius=.26;capsule.height=1.62
 shape.shape=capsule;shape.position.y=.81;body.add_child(shape)
 cam=Camera3D.new();cam.near=.04;cam.far=205.;cam.fov=65.;body.add_child(cam);cam.position=Vector3(0,EYE,0);cam.current=true
 var lamp:=SpotLight3D.new();lamp.name="DeepWorkLight";lamp.position=Vector3(.04,.04,0.);lamp.spot_range=9.;lamp.spot_angle=48.;lamp.light_color=Color("#ffe7c0");lamp.light_energy=0.;cam.add_child(lamp)
 _camera()
 carry_mount=Node3D.new();cam.add_child(carry_mount);carried=SHOVEL.instantiate();carry_mount.add_child(carried);_finish_model(carried);carry_mount.hide()
 drill_carry=AUGER.instantiate();carry_mount.add_child(drill_carry);drill_carry.hide()
 drill_bit=drill_carry.find_child("DrillBit",true,false) as Node3D
 drill_tip=drill_carry.find_child("DrillTip",true,false) as Node3D
 drill_motor=AudioStreamPlayer3D.new();drill_motor.stream=DRILL_MOTOR;drill_motor.bus=&"SFX";drill_motor.volume_db=-12.;carry_mount.add_child(drill_motor)
 drill_load=AudioStreamPlayer3D.new();drill_load.stream=DRILL_LOAD;drill_load.bus=&"SFX";drill_load.volume_db=-13.;carry_mount.add_child(drill_load)
 _carry_rest()
 step_sound=AudioStreamPlayer3D.new();step_sound.bus=&"SFX";step_sound.volume_db=-15.;step_sound.unit_size=1.;body.add_child(step_sound)
 impact_sound=AudioStreamPlayer3D.new();impact_sound.bus=&"SFX";impact_sound.volume_db=-4.;impact_sound.unit_size=2.;space.add_child(impact_sound)
 ambient=AudioStreamPlayer.new();ambient.bus=&"SFX";ambient.stream=WIND;ambient.volume_db=-24.;add_child(ambient);ambient.finished.connect(func():if is_instance_valid(ambient):ambient.play());ambient.play()
 _make_dust()
 _screen_text()
 ops=FieldOps.new();ops.name="QuarryOperations";add_child(ops)
 operations=ops.operations
 ops.initialize(self,env.environment,sun,seed_value,_wallet_balance if not practice_mode else Callable(),_wallet_change if not practice_mode else Callable())
 _prepare_render_warmup()
 while not render_warm.step():
  await get_tree().process_frame
  if closing or not is_inside_tree():return
 viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 load_us=Time.get_ticks_usec()-load_started_us
 joystick.show();cross.show()
 ready_play=true
 hint.text="WASD / левый стик · правый свайп — обзор"
 _refresh()

func _prepare_render_warmup()->void:
 var eye:=cam.global_position
 var delivery=ops.delivery
 var porter:Vector3=delivery.to_global(delivery._courier_doorstep())
 var van:Vector3=delivery.to_global(delivery.CAR_STOP)
 var rows:Array[Dictionary]=[
  {"name":"arrive at hut","eye":eye,"toward":eye-cam.global_basis.z},
  {"name":"first turn toward yard","eye":eye,"toward":Vector3(0.,1.4,-3.)},
  {"name":"first look across excavation","eye":Vector3(0.,2.55,-4.),"toward":Vector3(0.,3.1,-19.)},
  {"name":"excavator from cab and yard","eye":Vector3(-1.5,2.1,-.60),"toward":Vector3(-3.3,1.1,-2.05),
   "enter":_warm_cab,"restore":_restore_warm_nodes},
  {"name":"shovel and radar","eye":eye,"toward":eye+Vector3.FORWARD,"enter":_warm_tools.bind(false),"restore":_restore_warm_nodes},
  {"name":"auger, clay chips and ore","eye":Vector3(0.,2.25,-3.4),"toward":Vector3(0.,.1,-6.),
   "enter":_warm_tools.bind(true),"restore":_restore_warm_nodes},
  {"name":"delivery contents and courier","eye":porter+Vector3(.38,1.47,-1.35),"toward":porter+Vector3(0.,.85,-.37),
   "enter":_warm_delivery,"restore":_restore_warm_nodes},
  {"name":"delivery van from side","eye":van+Vector3(3.0,1.45,-3.9),"toward":van+Vector3.UP,
   "enter":_warm_delivery,"restore":_restore_warm_nodes},
  {"name":"yard actors, water and rain","eye":Vector3(2.2,1.7,-.8),"toward":Vector3(5.2,.7,1.40),
   "enter":_warm_yard,"restore":_restore_warm_yard},
  {"name":"first presentation at native resolution","presentation":true},
 ]
 render_warm=RenderWarm.new()
 render_warm.setup(self,viewport,cam,rows)

func _warm_node(node:Node3D,shown:=true)->void:
 if not is_instance_valid(node):return
 warm_state.append({"node":node,"transform":node.transform,"visible":node.visible})
 node.visible=shown

func _warm_tools(auger:bool)->void:
 _warm_node(cam);cam.global_transform=render_warm.eye.global_transform
 _warm_node(carry_mount);_warm_node(carried,not auger);_warm_node(drill_carry,auger)
 _warm_node(ops.hand_radar,not auger);_warm_node(ops.can_mount,auger)
 if auger:
  carry_mount.position=Vector3(.34,-.34,-.36);carry_mount.rotation=Vector3(-.10,-.18,.08)
  warm_particles=dust.duplicate(0) as GPUParticles3D
  space.add_child(warm_particles);warm_particles.global_position=render_warm.eye.global_position-render_warm.eye.global_basis.z*1.6
  warm_particles.preprocess=.16;warm_particles.restart();warm_particles.emitting=true
  _warm_node(ops.loose_ore)
 else:
  carry_mount.position=Vector3(.29,-.25,-.66);carry_mount.rotation=Vector3(1.16,-.11,-.16)

func _warm_delivery()->void:
 var delivery=ops.delivery
 _warm_node(delivery.courier);delivery.courier.position=delivery._courier_doorstep()
 _warm_node(delivery.car);delivery.car.position=delivery.CAR_STOP
 _warm_node(delivery.bag);delivery.bag.position=delivery.CARRY_FRONT
 _warm_node(delivery.bag_lid);delivery.bag_lid.rotation.x=-1.63
 _warm_node(delivery.bag_items)
 _warm_node(delivery.contact_shadow);_warm_node(delivery.vehicle_shadow)

func _warm_cab()->void:
 # Submit the real work beam and instrument light without starting the
 # engine, consuming fuel, or playing the ignition sound in the loader.
 _warm_node(ops.machine.lamp);_warm_node(ops.machine.cab_lamp)

func _warm_yard()->void:
 _warm_node(ops.dog);_warm_node(ops.thief)
 ops.thief.global_position=Vector3(4.44,.05,1.24)
 _warm_node(ops.feed_portion);_warm_node(ops.ore_pile);_warm_node(ops.thief_fuel)
 # Use matching prepared shader parameters, including the first storm light.
 # Sampling a fixed storm time almost always misses the short return stroke.
 warm_weather=ops.weather.begin_render_warmup()

func _restore_warm_yard()->void:
 if is_instance_valid(ops):ops.weather.end_render_warmup(warm_weather)
 warm_weather={}
 _restore_warm_nodes()

func _restore_warm_nodes()->void:
 if is_instance_valid(warm_particles):warm_particles.queue_free()
 warm_particles=null
 for row:Dictionary in warm_state:
  if is_instance_valid(row.node):
   row.node.transform=row.transform
   row.node.visible=row.visible
 warm_state.clear()

func _exit_tree()->void:
 if render_warm!=null:render_warm.close()

func fit_full_frame(rect:Rect2)->void:
 if is_instance_valid(surface):
  surface.position=rect.position;surface.size=rect.size
  cross.position=rect.get_center()-Vector2(7,12)
  if is_instance_valid(ops):ops.fit(rect)

func _collision_model(model:Node3D,dynamic:=false,self_only:=false)->void:
 var parts:Array[Node]=[]
 if self_only:parts.append(model)
 else:parts=model.find_children("*","MeshInstance3D",true,false)
 for mesh:MeshInstance3D in parts:
  if mesh.mesh==null:continue
  # create_trimesh_shape already consumes the mesh faces; no second
  # unpack/allocation just to test whether that buffer would be empty.
  var tri:=mesh.mesh.create_trimesh_shape()
  if tri==null:continue
  var c:=CollisionShape3D.new();tri.backface_collision=true;c.shape=tri
  var solid:PhysicsBody3D=AnimatableBody3D.new() if dynamic else StaticBody3D.new()
  solid.collision_layer=1;solid.collision_mask=0;mesh.add_child(solid);solid.add_child(c)
  raw_collision_meshes+=1

func _wall(at:Vector3,size_:Vector3)->void:
 # Invisible colliders along visible fenced/excluded perimeter, never render
 # as geometry. They back the physical finite density boundary.
 var b:=StaticBody3D.new();b.position=at;b.collision_layer=1;b.collision_mask=0;space.add_child(b)
 var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size_;c.shape=shape;b.add_child(c)
func _boundary()->void:
 _wall(Vector3(-17.8,1.,-14),Vector3(.35,15.,40.))
 _wall(Vector3(17.8,1.,-14),Vector3(.35,15.,40.))
 _wall(Vector3(0,1.,-31.7),Vector3(36.,15.,.35))
 _wall(Vector3(0,1.,5.18),Vector3(36.,15.,.35))

func _make_dust()->void:
 dust=GPUParticles3D.new();dust.amount=21;dust.one_shot=true;dust.lifetime=.55;dust.explosiveness=.83;dust.emitting=false
 var p:=ParticleProcessMaterial.new();p.direction=Vector3.UP;p.spread=72.;p.initial_velocity_min=.55;p.initial_velocity_max=1.9;p.gravity=Vector3(0,-5.7,0);p.scale_min=.45;p.scale_max=1.2
 dust.process_material=p
 # Tiny irregular fragments are actual angular stone geometry; not a
 # floating hole or替 substituted collision; particles are visual-only.
 var chip:=ArrayMesh.new();var v:=PackedVector3Array([Vector3(-.02,0,-.015),Vector3(.023,-.01,-.013),Vector3(.01,-.014,.02),Vector3(-.008,.028,.004)])
 var a:=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,0,1,3,1,2,3,2,0,3])
 chip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 var m:=StandardMaterial3D.new();m.albedo_color=Color("#9c8060");m.roughness=1.;m.cull_mode=BaseMaterial3D.CULL_DISABLED;chip.surface_set_material(0,m)
 dust.draw_pass_1=chip;space.add_child(dust)

func _screen_text()->void:
 crt_text=Label3D.new();crt_text.position=Vector3(CRT.x,CRT.y+.025,CRT.z-.028)
 crt_text.rotation.y=PI;crt_text.pixel_size=.00084;crt_text.font_size=24;crt_text.line_spacing=0
 crt_text.modulate=Color("#8ee9a5");crt_text.outline_size=0;crt_text.no_depth_test=false;space.add_child(crt_text)
 _refresh_terminal_text()

func _terminal_ui()->void:
 terminal_panel=PanelContainer.new();terminal_panel.position=Vector2(125,75);terminal_panel.size=Vector2(700,390);terminal_panel.mouse_filter=Control.MOUSE_FILTER_STOP
 var style:=StyleBoxFlat.new();style.bg_color=Color("#101b14");style.border_color=Color("#879b70");style.set_border_width_all(3);style.set_corner_radius_all(8);style.content_margin_left=22.;style.content_margin_right=22.;style.content_margin_top=12.;style.content_margin_bottom=12.
 terminal_panel.add_theme_stylebox_override("panel",style);add_child(terminal_panel)
 var list:=VBoxContainer.new();terminal_panel.add_child(list)
 var title:=Label.new();title.text="DIGGER OS 2.0  ·  ЛОКАЛЬНЫЙ ТЕРМИНАЛ";title.add_theme_font_size_override("font_size",20);title.add_theme_color_override("font_color",Color("#a7e2ae"));list.add_child(title)
 terminal_text=RichTextLabel.new();terminal_text.custom_minimum_size=Vector2(650,261);terminal_text.fit_content=false;terminal_text.scroll_active=true;terminal_text.scroll_following=true;terminal_text.add_theme_font_size_override("normal_font_size",16);terminal_text.add_theme_color_override("default_color",Color("#91d8a2"));list.add_child(terminal_text)
 var row:=HBoxContainer.new();list.add_child(row)
 terminal_prompt=Label.new();terminal_prompt.add_theme_color_override("font_color",Color("#a7e2ae"));row.add_child(terminal_prompt)
 terminal_input=LineEdit.new();terminal_input.size_flags_horizontal=Control.SIZE_EXPAND_FILL;terminal_input.max_length=256;terminal_input.placeholder_text="help";terminal_input.text_submitted.connect(_command);row.add_child(terminal_input)
 var bottom:=HBoxContainer.new();list.add_child(bottom)
 var enter:=Button.new();enter.text="Выполнить";enter.custom_minimum_size=Vector2(160,43);enter.pressed.connect(func():_command(terminal_input.text));bottom.add_child(enter)
 var exit:=Button.new();exit.text="Отойти";exit.custom_minimum_size=Vector2(140,43);exit.pressed.connect(_close_terminal);bottom.add_child(exit)
 terminal_panel.hide()

func _terminal_status()->String:
 if not is_instance_valid(terrain):return "Карьер загружается…"
 return "Грунт: %.3f м³ извлечено / 100 м³\nУдалено %d ячеек плотности\nУдаров: %d; чанков обновлено: %d\nОстаток выработки: %.3f м³\nИнструмент: %s"%[terrain.volume(),terrain.removed_total,terrain.stroke_count,terrain.last_dirty_count,terrain.remaining_volume(),"бур" if drill_taken else "взята" if tool_taken else "на стойке"]

func _refresh_terminal_text()->void:
 terminal_text.text=terminal.output(30)
 terminal_prompt.text=terminal.prompt()
 if is_instance_valid(crt_text):crt_text.text=terminal.output(5)+"\n"+terminal.prompt()+"_"
func _command(text:String)->void:
 terminal.execute(text);terminal_input.clear();_refresh_terminal_text()
 if terminal_open:terminal_input.grab_focus()
func _open_terminal()->void:
 if striking:return
 terminal_open=true;axis=Vector2.ZERO;mov_id=-1;look_id=-1;terminal_panel.show();joystick.hide();action.hide();dig_button.hide()
 _refresh_terminal_text();terminal_input.grab_focus();_set_notice("Терминал работает только с файлами этой смены.")
func _close_terminal()->void:
 terminal_open=false;terminal_input.release_focus();terminal_panel.hide();joystick.show();_refresh()

func _camera()->void:
 if is_instance_valid(cam):cam.rotation=Vector3(pitch,yaw,0.)

func _look(delta:Vector2)->void:
 if striking or _modal():return
 yaw=wrapf(yaw-delta.x*.005,-PI,PI);pitch=clampf(pitch-delta.y*.0048,-1.54,1.35);_camera()

func _surface_input(e:InputEvent)->void:
 if not ready_play or _modal() or input_paused:return
 if e is InputEventScreenTouch:
  var logical:Vector2=e.position+surface.position
  if e.pressed:
   if logical.x<400. and mov_id<0:mov_id=e.index;stick_origin=e.position
   elif look_id<0:look_id=e.index
  else:
   if e.index==mov_id:mov_id=-1;axis=Vector2.ZERO
   if e.index==look_id:look_id=-1
  accept_event()
 elif e is InputEventScreenDrag:
  if e.index==mov_id:axis=((e.position-stick_origin)/52.).limit_length()
  elif e.index==look_id:_look(e.relative)
  accept_event()
 elif e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION:
  if e.button_index==MOUSE_BUTTON_RIGHT:mouse_look=e.pressed;accept_event()
 elif e is InputEventMouseMotion and mouse_look:_look(e.relative);accept_event()

func _input(e:InputEvent)->void:
 if e is InputEventScreenTouch and not e.pressed:drill_held=false
 if not ready_play or _modal() or input_paused:return
 if e is InputEventKey and e.pressed and not e.echo:
  if e.physical_keycode==KEY_E:_context_action();get_viewport().set_input_as_handled()
  elif e.physical_keycode==KEY_SPACE:request_dig();get_viewport().set_input_as_handled()

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  axis=Vector2.ZERO;mov_id=-1;look_id=-1;mouse_look=false;drill_held=false;input_paused=true
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:input_paused=false

func _physics_process(dt:float)->void:
 if not ready_play or closing or input_paused:return
 active_frames+=1
 if is_instance_valid(drill_bit):
  drill_spin=move_toward(drill_spin,24. if striking and drill_taken else 0.,dt*90.)
  drill_bit.rotation.z=wrapf(drill_bit.rotation.z+drill_spin*dt,-PI,PI)
 var blocked:bool=_modal() or striking or ops.pouring
 var move:=Vector2.ZERO if blocked else axis
 if not blocked:
  move+=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
  move=move.limit_length()
 ops.step(dt,move)
 if ops.machine.engaged:
  joystick.axis=axis
  if active_frames%3==0:_refresh()
  return
 var b:=Basis(Vector3.UP,yaw)
 var velocity:Vector3=(b.x*move.x+b.z*move.y)*SPEED
 body.velocity.x=velocity.x;body.velocity.z=velocity.z
 if not body.is_on_floor():body.velocity.y-=9.81*dt
 elif body.velocity.y<0.:body.velocity.y=-.7
 var old:=body.position
 # Small physical step-over for a genuine sculpted rim: clearance is
 # swept upward, across, and down onto a walkable surface before lifting.
 # This never permits passing a solid wall or raising an unsupported body.
 var motion:=Vector3(velocity.x,0.,velocity.z)*dt
 if body.is_on_floor() and motion.length_squared()>.00001 and body.test_move(body.global_transform,motion):
  var rise:=Vector3.UP*.30
  if not body.test_move(body.global_transform,rise):
   var raised:=body.global_transform;raised.origin+=rise
   if not body.test_move(raised,motion):
    var ahead:=raised;ahead.origin+=motion
    var down_hit:=KinematicCollision3D.new()
    if body.test_move(ahead,Vector3.DOWN*.43,down_hit) and down_hit.get_normal().dot(Vector3.UP)>.60:
     body.global_position+=rise
     body.velocity.y=-.7
 body.move_and_slide()
 var walked:=Vector2(body.position.x-old.x,body.position.z-old.z).length()
 total_distance+=walked;step_distance+=walked
 if body.is_on_floor() and step_distance>.64:
  step_distance-=.64
  var bank:=STEPS_WOOD if _inside() else STEPS_DIRT
  step_sound.stream=bank[int(total_distance/.64)%bank.size()];step_sound.play()
 var lamp:SpotLight3D=cam.get_node("DeepWorkLight")
 lamp.light_energy=move_toward(lamp.light_energy,0.65*(1.-smoothstep(-6.8,-3.6,body.position.y)),dt*2.)
 if not striking and has_hand_tool() and not operations.carried_can:_carry_rest()
 joystick.axis=axis
 if body.position.y< Terrain.ORIGIN.y-1.0:
  # Defensive fallback only if a corrupted scene drops outside the finite
  # bedrock; never used for ordinary excavation or movement.
  body.position=START;body.velocity=Vector3.ZERO;_set_notice("Возврат к бытовке: граница участка.")
 if active_frames%3==0:_refresh()

func _inside()->bool:
 var p:=body.position
 return absf(p.x)<2.06 and p.z>.04 and p.z<4.08

func _ray(max_distance:=REACH,allow_terrain_seam:=false)->Dictionary:
 var from:=cam.global_position;var dir:=-cam.global_basis.z
 var q:=PhysicsRayQueryParameters3D.create(from,from+dir*max_distance,1)
 q.exclude=[body.get_rid()]
 var state:=space.get_world_3d().direct_space_state
 var hit:=state.intersect_ray(q)
 if not hit.is_empty() or not allow_terrain_seam:return hit
 # The exact ray can fall numerically between independently meshed chunks.
 # Require a real nearby hit on terrain; never extend reach or fake a contact.
 var x:=cam.global_basis.x*.001;var y:=cam.global_basis.y*.001
 for offset:Vector3 in [x+y,-x-y,x-y]:
  q.from=from+offset;q.to=q.from+dir*max_distance
  hit=state.intersect_ray(q)
  if not hit.is_empty() and terrain.is_ancestor_of(hit.collider):return hit
 return {}

func _looking_at(point:Vector3,radius:float,max_distance:=2.1)->bool:
 var delta:=point-cam.global_position
 if delta.length()>max_distance:return false
 var forward:Vector3=-cam.global_basis.z
 var along:=delta.dot(forward)
 if along<=0.:return false
 if (delta-forward*along).length()>radius:return false
 var ray:=_ray(max_distance)
 return ray.is_empty() or float(ray.position.distance_to(cam.global_position))>=along-radius-.17

func _kind()->String:
 if not is_instance_valid(ops):return ""
 var alternate:String=ops.aim_kind()
 if not alternate.is_empty():return alternate
 if _is_working() and not operations.carried_can:
  if not drill_taken and _looking_at(DRILL_RACK-Vector3.UP*.05,.32):return "drill"
  if not tool_taken and _looking_at(RACK+Vector3.UP*.15,.35):return "shovel"
 if _looking_at(CRT,.37,2.15):return "terminal"
 # Door handle may be open on opposite face; target jamb or actual leaf.
 var point:=door.to_global(Vector3(.82,1.,.04))
 if _looking_at(point,.42,2.0) or _looking_at(HINGE+Vector3(.48,1.,0),.36,1.65):return "door"
 return ""

func _refresh()->void:
 if not ready_play or _modal():return
 status.text="КОПАТЕЛЬ 2000   ·   "+ops.short_status()
 var veh:bool=ops.machine.engaged
 context.text=("Дизель %.1f / 12 л · %s"%[operations.tank,"двигатель запущен" if ops.machine.running else "двигатель заглушён"]) if veh else (
  ("Электробур в руках" if drill_taken else "Лопата в руках" if tool_taken else "Инструменты на стойке")+" · дизель %d кан. · Жучка %d%%"%[operations.stock.diesel,roundi(operations.stock.satiety)] if _is_working() else ("Вернитесь в бытовку и отметьтесь у терминала" if operations.checkout_pending() else "Карьер открыт для осмотра · начните смену у табельного терминала"))
 action_kind=_kind()
 action.visible=not striking and not ops.pouring and not action_kind.is_empty()
 var label:String=ops.caption(action_kind)
 match action_kind:
  "shovel":label="Взять лопату"
  "drill":label="Взять электробур"
  "terminal":label="Терминал"
  "door":label="Закрыть дверь" if door_open else "Открыть дверь"
 action.text=label
 last_ray=_ray(5.1 if veh else DRILL_REACH if drill_taken else REACH)
 var hittable:bool=not last_ray.is_empty() and terrain.is_ancestor_of(last_ray.collider)
 dig_button.visible=_is_working() and (veh or (has_hand_tool() and not operations.carried_can))
 dig_button.text="Ковш" if veh else "Бурить" if drill_taken else "Копать"
 dig_button.disabled=not hittable or (striking and not drill_held) or (not ops.machine.running or ops.machine.arm_busy or not ops.machine.target_valid(last_ray.position) if veh else not body.is_on_floor())
 if Time.get_ticks_msec()>notice_until:
  if operations.checkout_pending():hint.text="Время вышло. Сделайте чек-аут у терминала в бытовке."
  elif not _is_working():hint.text="Начните смену!  ·  Стик — ходьба, свайп — обзор"
  elif hittable and dig_button.visible:
   var cell:Vector3i=terrain.cell_at(last_ray.position-last_ray.normal*.23)
   hint.text=Terrain.NAMES[terrain.get_cell(cell)]+(" · Ковш" if veh else " · Бур" if drill_taken else " · Лопата")
  else:hint.text="WASD / левый стик · правый свайп — обзор"

func _context_action()->void:
 if not ready_play or striking or _modal() or ops.pouring:return
 var kind:=_kind()
 match kind:
  "shovel":
   if not _is_working():return
   _select_tool(false)
   _set_notice("Лопата взята.");action_hits+=1
  "drill":
   if not _is_working():return
   _select_tool(true)
   _set_notice("Электробур взят. Направьте на грунт, удерживайте «Бурить».");action_hits+=1
  "terminal":_open_terminal()
  "door":
   if is_instance_valid(door_tween) and door_tween.is_running():return
   if door_open and absf(body.position.z-HINGE.z)<.65 and absf(body.position.x)<.85:
    _set_notice("Отойдите от проёма.");return
   door_open=not door_open
   door_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
   door_tween.tween_property(door,"rotation:y",1.48 if door_open else 0.,.45)
  _:ops.interact(kind)
 _refresh()

func _finish_model(model:Node3D,authored:=false)->void:
 # Shared exact-resolution PBR sources; material factors remain authored.
 # One cached runtime material per name across hut, door, shovel and site.
 for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  for i in mesh.mesh.get_surface_count():
   var mat:=mesh.get_active_material(i) as StandardMaterial3D
   if not mat or (authored and mat.albedo_texture):continue
   var name:=mat.resource_name
   if shared_materials.has(name):
    mesh.set_surface_override_material(i,shared_materials[name]);continue
   var finish:=mat.duplicate() as StandardMaterial3D
   var textured:=true
   if name in ["Honey plywood and construction liner","Outdoor untreated hardwood","Oiled ash shaft"]:
    finish.albedo_texture=OAK_C;finish.normal_texture=OAK_N;finish.roughness_texture=OAK_R
    finish.normal_scale=.17 if name=="Oiled ash shaft" else .38
    finish.albedo_color=Color("#b28a5d") if name=="Oiled ash shaft" else Color.WHITE
   elif name=="Rear red stock brick":
    finish.albedo_texture=BRICK_C;finish.normal_texture=BRICK_N;finish.roughness_texture=BRICK_R
    finish.normal_scale=.55;finish.albedo_color=Color.WHITE
   elif name in ["Weathered utility concrete","Soot-stained plinth","Textured distant quarry loam"]:
    finish.albedo_texture=CONCRETE_C;finish.normal_texture=CONCRETE_N;finish.roughness_texture=CONCRETE_R
    finish.normal_scale=.55;finish.albedo_color=Color.WHITE
   else:
    textured=false
    if name in ["Safety ochre hard hat polymer","Aged CRT ABS ivory"]:
     finish.normal_enabled=true;finish.normal_texture=CONCRETE_N;finish.normal_scale=.16
    elif name in ["Worn construction ochre enamel","Worn petroleum blue equipment enamel","Toolbox vermillion paint","Roof fascia, worn paint"]:
     finish.normal_enabled=true;finish.normal_texture=CONCRETE_N;finish.normal_scale=.27
   if textured:
    finish.normal_enabled=true;finish.roughness=1.
    finish.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
   finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
   shared_materials[name]=finish;mesh.set_surface_override_material(i,finish)

func has_hand_tool()->bool:return tool_taken or drill_taken

func _select_tool(drill:bool)->void:
 drill_taken=drill;tool_taken=not drill
 rack.visible=not tool_taken;drill_rack.visible=not drill_taken
 carried.visible=tool_taken;drill_carry.visible=drill_taken
 carry_mount.visible=not operations.carried_can
 _carry_rest()

func _carry_rest()->void:
 if not is_instance_valid(carry_mount):return
 var sway:=sin(total_distance*8.)*.012
 if drill_taken:
  carry_mount.position=Vector3(.34,-.34+sway,-.36)
  carry_mount.rotation=Vector3(-.10,-.18,.08+sway*.5)
  return
 carry_mount.position=Vector3(.29,-.25+sway,-.66)
 carry_mount.rotation=Vector3(1.16,-.11,-.16+sway*.5)

func request_dig()->void:
 if not ready_play or striking or _modal() or ops.pouring:return
 if not _is_working():_set_notice("Работы остановлены. Сделайте чек-аут." if operations.checkout_pending() else "Начните смену!");return
 if ops.machine.engaged:
  var target:=_ray(5.1,true)
  if not target.is_empty() and terrain.is_ancestor_of(target.collider) and ops.machine.scoop(target,_machine_contact):return
  _set_notice("Грунт вне досягаемости ковша или копалка не готова.")
  return
 if drill_taken and not operations.carried_can and body.is_on_floor():
  _request_drill();return
 if operations.carried_can or not tool_taken or not body.is_on_floor():
  rejected_count+=1;_set_notice("Нужна лопата и твёрдая опора.");return
 var hit:=_ray(REACH,true)
 if hit.is_empty() or not terrain.is_ancestor_of(hit.collider):
  rejected_count+=1;_set_notice("Нет грунта в пределах лопаты.");return
 striking=true;strike_count+=1;axis=Vector2.ZERO;stroke_contact=hit.position
 var from:=carry_mount.transform
 # Blade tip follows actual impact target, with anticipation, bite,
 # lever/lift and return. No hands, no teleport, removal only at contact.
 var target_local:=cam.to_local(hit.position)
 var blade_direction:Vector3=(target_local-Vector3(.22,-.27,-.18)).normalized()
 var orientation:=Basis(Quaternion(Vector3.DOWN,blade_direction))
 var touch_pose:=Transform3D(orientation,target_local-orientation*BLADE_TIP)
 var wind_pose:=Transform3D(Basis.from_euler(Vector3(.50,-.22,-.46)),from.origin+Vector3(.08,.14,.12))
 var lifted:=touch_pose;lifted.origin+=Vector3(.05,.13,.21)
 lifted.basis=lifted.basis.rotated(Vector3.RIGHT,-.21)
 stroke=create_tween().set_trans(Tween.TRANS_SINE)
 stroke.set_ease(Tween.EASE_OUT);stroke.tween_property(carry_mount,"transform",wind_pose,.17)
 stroke.set_ease(Tween.EASE_IN);stroke.tween_property(carry_mount,"transform",touch_pose,.21)
 stroke.tween_callback(func():_contact(hit))
 stroke.set_ease(Tween.EASE_OUT);stroke.tween_property(carry_mount,"transform",lifted,.19)
 stroke.set_ease(Tween.EASE_IN_OUT);stroke.tween_property(carry_mount,"transform",from,.23)
 stroke.tween_callback(func():striking=false;_carry_rest();_refresh())
 _refresh()

# Separate handheld drilling motion, actual helix spins about its authored
# axle. Remove only material at the animated contact, not at an arbitrary ray.
func _request_drill()->void:
 var hit:=_ray(DRILL_REACH,true)
 if hit.is_empty() or not terrain.is_ancestor_of(hit.collider):
  _set_notice("Грунт вне досягаемости бура.");return
 if not is_instance_valid(drill_tip):return
 var forward:Vector3=-cam.global_basis.z
 if forward.dot(hit.normal)>-.10:
  _set_notice("Направьте бур в поверхность.");return
 striking=true;axis=Vector2.ZERO;strike_count+=1
 var rest:=carry_mount.transform
 var local:Vector3=cam.to_local(hit.position)
 var direction:=cam.global_basis.inverse()*forward
 var orient:=Basis.looking_at(direction,Vector3.UP)
 var tip_local:=Vector3(0.,0.,-.968)
 var at:=Transform3D(orient,local-orient*tip_local)
 # Gearbox moves forward, spins and feeds into real removed soil.
 var feed:=at;feed.origin+=direction*.27
 stroke=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 drill_motor.play(.24)
 stroke.tween_property(carry_mount,"transform",at,.20)
 stroke.tween_callback(func():_drill_contact(hit,forward))
 stroke.tween_property(carry_mount,"transform",feed,.38)
 stroke.tween_property(carry_mount,"transform",rest,.22)
 stroke.tween_callback(func():
  drill_motor.stop();drill_load.stop()
  striking=false;_carry_rest();_refresh()
  if drill_held and _is_working() and drill_taken and not _modal() and body.is_on_floor():request_dig.call_deferred())
 _refresh()

func _drill_contact(hit:Dictionary,direction:Vector3)->void:
 if not _is_working() or not drill_taken:return
 drill_contact_error=drill_tip.global_position.distance_to(hit.position)
 if drill_contact_error>.09:
  _set_notice("Бур не коснулся грунта.");return
 last_result=terrain.dig(hit.position,hit.normal,body.position,true,body.is_on_floor(),false,direction)
 if int(last_result.get("count",0))<=0:
  _set_notice(String(last_result.get("reason","Бур не берёт грунт.")));return
 drill_cycles+=1;drill_load.play(.07);ops.pop_ore(last_result)
 dust.global_position=hit.position+hit.normal*.035;dust.restart();dust.emitting=true
 _set_notice("Бур +%.3f м³ · руда +%.1f кг"%[last_result.volume,float(last_result.get("ore",0))*.1])
 _refresh_terminal_text()

func _contact(hit:Dictionary)->void:
 if not _is_working():return
 last_contact_error=carry_mount.to_global(BLADE_TIP).distance_to(hit.position)
 max_contact_error=maxf(max_contact_error,last_contact_error)
 last_result=terrain.dig(hit.position,hit.normal,body.position,tool_taken,body.is_on_floor())
 var count:int=int(last_result.get("count",0))
 if count==0:
  rejected_count+=1;_set_notice(last_result.get("reason","Лопата не берёт этот грунт"))
 else:
  impact_sound.global_position=hit.position
  var clips:=SOFT if last_result.material==1 else HARD
  impact_sound.stream=clips[strike_count%clips.size()];impact_sound.play()
  dust.global_position=hit.position+hit.normal*.035;dust.restart();dust.emitting=true
  ops.pop_ore(last_result)
  var extra:=" · руда %.1f кг"%(float(last_result.get("ore",0))*.1) if int(last_result.get("ore",0))>0 else ""
  _set_notice("+%.3f м³ · %s%s"%[last_result.volume,Terrain.NAMES[last_result.material],extra])
 _refresh_terminal_text()

func _machine_contact(hit:Dictionary)->void:
 if not _is_working() or not ops.machine.engaged:return
 var result:Dictionary=terrain.dig(hit.position,hit.normal,ops.machine.actor.global_position,true,ops.machine.actor.is_on_floor(),true)
 last_result=result
 if int(result.get("count",0))<=0:
  _set_notice(String(result.get("reason","Ковш не взял грунт.")));return
 strike_count+=1
 ops.pop_ore(result)
 impact_sound.global_position=hit.position;impact_sound.stream=HARD[strike_count%HARD.size()];impact_sound.play()
 dust.global_position=hit.position+hit.normal*.035;dust.restart();dust.emitting=true
 _set_notice("Ковш +%.3f м³ · руда +%.1f кг"%[result.volume,float(result.get("ore",0))*.1])
 _refresh_terminal_text()

func _set_notice(text:String)->void:
 hint.text=text;notice_until=Time.get_ticks_msec()+1800

func back()->void:
 if terminal_open:_close_terminal();return
 if is_instance_valid(ops) and ops.mode not in ["","receipt"]:
  ops.close_panel();return
 if closing:return
 if operations!=null and operations.checkout_pending():
  _set_notice("Сначала отметьтесь у табельного терминала.");return
 closing=true;axis=Vector2.ZERO;closed.emit.call_deferred()
