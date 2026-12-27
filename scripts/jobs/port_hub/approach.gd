extends Node3D
## Physical city-side walk and threshold to mount the Harbor hub. Standalone
## preview camera placements do not edit the campaign world's map coordinates.
signal entry_requested
const Horizon=preload("res://scripts/jobs/port_hub/horizon_fill.gd")
const Crafts=preload("res://scripts/jobs/port_hub/moored_craft.gd")
const DockWater=preload("res://scripts/jobs/port_hub/shore_water.gd")
const MaterialFit=preload("res://scripts/jobs/port_hub/skin.gd")
const Yard=preload("res://assets/jobs/port_hub/harbor-yard.glb")
const Exterior=preload("res://assets/jobs/port_hub/terminal-exterior.glb")
const Leaf=preload("res://assets/jobs/port_hub/terminal-door.glb")
var character:CharacterBody3D
var view:Camera3D
var entry:Node3D
var mate:Node3D
var entering:=false
var capture_only:=false
var speed:=3.6
var yaw:=0.
var pitch:=0.
var axis_touch:=Vector2.ZERO
var touch_move:=-1
var touch_look:=-1
var touch_start:=Vector2.ZERO
var enter_button:Button
var point:=Vector3(0,1.43,12.85)
func _ready()->void:
 var art:=Exterior.instantiate() as Node3D;add_child(art);MaterialFit.wrap(art,false,true)
 var harbor_yard:=Yard.instantiate() as Node3D;add_child(harbor_yard);MaterialFit.wrap(harbor_yard,false,true);Crafts.mount(harbor_yard)
 _shape(Vector3(0,-.17,20.),Vector3(48.9,.34,34.))
 _shape(Vector3(0,1.35,12.7),Vector3(35.,.22,6.6))
 for i in range(9):_shape(Vector3(0,.08*i,19.5-i*.43),Vector3(12.6,.20+.16*i,.46))
 for x in [-8.4,8.4]:_shape(Vector3(x,1.14,16.3),Vector3(1.09,1.5,7.23))
 _shape(Vector3(0,7.5,10.88),Vector3(40.,15.0,.22))
 entry=Node3D.new();mate=Node3D.new()
 for n in [entry,mate]:
  add_child(n);n.add_child(Leaf.instantiate());n.scale=Vector3(1.08,1.46,1.)
 entry.position=Vector3(-.92,1.45,11.67);mate.position=Vector3(.92,1.45,11.67);mate.rotation.y=PI
 var dusk:=WorldEnvironment.new();dusk.environment=Environment.new()
 dusk.environment.background_mode=Environment.BG_COLOR;dusk.environment.background_color=Color("#587482")
 dusk.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 dusk.environment.ambient_light_color=Color("#acc0c6");dusk.environment.ambient_light_energy=.46
 add_child(dusk)
 var sun:=DirectionalLight3D.new();add_child(sun);sun.rotation_degrees=Vector3(-39,-42,0);sun.light_color=Color("#ffcc92");sun.light_energy=.78
 sun.shadow_enabled=true;sun.directional_shadow_max_distance=70.
 for x in [-8.4,8.4]:
  for z in [13.2,19.5]:
   var l:=OmniLight3D.new();add_child(l);l.position=Vector3(x,4.76,z);l.light_color=Color("#ffc586");l.light_energy=2.1;l.omni_range=10.
 var p:="res://scripts/atmosphere/renderer.gd"
 if ResourceLoader.exists(p):
  var sky:Node3D=load(p).new();add_child(sky);sky.setup(false)
  sky.update_reference(.97,12.);sky.apply_atmosphere(.10,0.,.67,12.);sky.refresh_clouds_now()
  var continuation:=Horizon.new();add_child(continuation);continuation.build()
  sun.look_at_from_position(sky.solar_vector,Vector3.ZERO,Vector3.UP)
 var water:=DockWater.new();add_child(water);water.position.y=-.96;water.setup(-sun.global_basis.z,Color("#8da7aa"))
 character=CharacterBody3D.new();add_child(character);character.position=Vector3(0,.03,25.5)
 character.floor_snap_length=.25
 var k:=CollisionShape3D.new();var cap:=CapsuleShape3D.new();cap.radius=.24;cap.height=1.55;k.shape=cap;k.position.y=.79;character.add_child(k)
 view=Camera3D.new();add_child(view);view.current=true;view.near=.04;view.far=240.;view.fov=67.
 var hud:=CanvasLayer.new();add_child(hud)
 enter_button=Button.new();hud.add_child(enter_button);enter_button.text="Войти в порт"
 enter_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT);enter_button.offset_left=-200.;enter_button.offset_right=-24.;enter_button.offset_top=-75.;enter_button.offset_bottom=-23.
 enter_button.pressed.connect(open_entry);enter_button.hide()
 var title:=Label3D.new();add_child(title);title.text="СЕВЕРНАЯ ГАВАНЬ";title.font_size=42;title.outline_size=5;title.pixel_size=.007;title.position=Vector3(0,5.63,12.28)
func _shape(p:Vector3,s:Vector3)->void:
 var b:=StaticBody3D.new();add_child(b);b.position=p
 var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=s;c.shape=sh;b.add_child(c)
func _physics_process(dt:float)->void:
 if capture_only:return
 view.position=character.position+Vector3.UP*1.6;view.rotation=Vector3(pitch,yaw,0)
 if entering:return
 enter_button.visible=character.position.distance_to(point)<=2.10
 var axis:=(axis_touch+Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))).limit_length()
 var move:=Basis(Vector3.UP,yaw)*Vector3(axis.x,0,axis.y)
 character.velocity.x=move.x*speed;character.velocity.z=move.z*speed
 character.velocity.y=-.3 if character.is_on_floor() else character.velocity.y-9.81*dt
 # Walk the modeled approach steps with Godot collision/short step-up,
 # never teleport across the stair or the entry threshold.
 if character.is_on_floor() and axis.length()>.10:
  var planar:=Vector3(move.x,0,move.z)*speed*dt
  if character.test_move(character.global_transform,planar):
   var lifted:=character.global_transform.translated(Vector3.UP*.19)
   if not character.test_move(character.global_transform,Vector3.UP*.19) and not character.test_move(lifted,planar):
    character.global_position+=Vector3.UP*.19
 character.move_and_slide()
func _unhandled_input(e:InputEvent)->void:
 if capture_only or entering:return
 if e is InputEventScreenTouch:
  if e.pressed and not e.canceled:
   var screen:=get_viewport().get_visible_rect().size
   if e.position.x<screen.x*.30 and e.position.y>screen.y*.51 and touch_move<0:touch_move=e.index;touch_start=e.position
   elif touch_look<0:touch_look=e.index
  else:
   if touch_move==e.index:touch_move=-1;axis_touch=Vector2.ZERO
   if touch_look==e.index:touch_look=-1
 elif e is InputEventScreenDrag:
  if e.index==touch_move:axis_touch=((e.position-touch_start)/55.).limit_length()
  elif e.index==touch_look:yaw-=e.relative.x*.0046;pitch=clampf(pitch-e.relative.y*.0046,-1.05,1.05)
 elif e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
  yaw-=e.relative.x*.0046;pitch=clampf(pitch-e.relative.y*.0046,-1.05,1.05)
 if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_E:
  open_entry()
func open_entry()->bool:
 if entering or character.position.distance_to(point)>2.10:return false
 entering=true;enter_button.hide()
 var t:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.tween_property(entry,"rotation:y",1.33,.68);t.parallel().tween_property(mate,"rotation:y",PI-1.33,.68)
 t.tween_callback(func():entry_requested.emit())
 return true
