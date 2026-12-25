extends Control
const MenuStyle=preload("res://scripts/systems/service_menu_style.gd")
const FullFrame=preload("res://scripts/systems/full_frame.gd")
signal finished(won:bool, exhausted:bool)

const Maze=preload("res://scripts/jigota/maze.gd")
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const FX=preload("res://scripts/jigota/rift.gdshader")
const MAX_THROWS:=3
const FULL_POWER_TIME:=1.4
const NO_CHARGE:=-5
const KEY_CHARGE:=-4
const CAPTURED_CHARGE:=-3
const BUTTON_CHARGE:=-2
const BACK_RECT:=Rect2(22,22,121,48)
const BACK_IDLE:=-2
const BACK_MOUSE:=-1
const POWER_BAR:=Rect2(689,407,244,13)
const ENTER_TIME:=0.97
const WIN_TIME:=3.0
const ROTOR_RAMP:=0.28
const ROTOR_BRAKE:=1.83
const ROTOR_STOP:=2.45
const ROTOR_RATE:=6.8
const AMBER:=Color("#ffe3a2")
enum {ENTER, CORRIDORS, LAKE, REWIND, WON, DONE}
var phase:=ENTER
var maze
var lake
var game
var seed_value:int
var origin_2d:=Vector2(470,270)
var age:=0.0
var all_time:=0.0
var remaining:=MAX_THROWS
var in_flight:=false
var charge_source:=NO_CHARGE
var charge_elapsed:=0.0
var last_throw_power:=0.0
var step_timer:=0.0
var prior_music_pause:=false
var sound:Dictionary={}
var layer:ColorRect
var mat:ShaderMaterial
var safe_ui:Control
var hud:Node2D
var throw_button:Button
var back_button:Button
var back_pointer:=BACK_IDLE
var back_armed:=false
var reduced_motion:=false
var miss_kick:=0.0

func setup(owner,seed:int,room_position:Vector2)->void:
 game=owner
 seed_value=seed
 origin_2d=room_position

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 prior_music_pause=game.sound.music_player.stream_paused
 game.sound.music_player.stream_paused=true
 reduced_motion="--reduce-motion" in OS.get_cmdline_user_args()
 maze=Maze.new()
 maze.reduced_motion=reduced_motion
 maze.setup(seed_value, game.jigota_previous_maze)
 maze.input_enabled=false
 maze.arena_reached.connect(_arrived)
 maze.back_at_house.connect(func():_finish(false))
 add_child(maze)
 game.jigota_previous_maze=maze.map_signature
 maze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 maze.hide()
 lake=load("res://scripts/jigota/lake.gd").new()
 maze.arena_root.add_child(lake)
 lake.attempt_resolved.connect(_resolved)
 var levels:Dictionary={"entry":-6.0,"step":-11.0,"throw":-4.5,"miss":-5.0,"rewind":-5.0,"success":-5.5,"win_impact":-.65,"miss_scream":-5.5,"pull_swell":-7.0}
 for key in levels:
  var stream:=AudioStreamPlayer.new()
  stream.bus=&"SFX"
  var path:="res://assets/jigota/audio/%s.wav"%key
  if ResourceLoader.exists(path):stream.stream=load(path)
  stream.volume_db=levels[key]
  add_child(stream);sound[key]=stream
 hud=Node2D.new();hud.z_index=8;add_child(hud);hud.draw.connect(_hud_draw)
 layer=ColorRect.new();layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
 mat=ShaderMaterial.new();mat.shader=FX;layer.material=mat
 layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 add_child(layer);layer.z_index=9
 throw_button=_button("Удерживать бросок",Rect2(689,444,244,60))
 throw_button.focus_mode=Control.FOCUS_NONE
 throw_button.gui_input.connect(_throw_button_input)
 back_button=_button("Вернуться",BACK_RECT)
 back_button.pressed.connect(cancel)
 throw_button.hide()
 back_button.hide()
 safe_ui=FullFrame.mount_ui(self,[throw_button,back_button])
 _play("entry")
 queue_redraw()

func _exit_tree()->void:
 if is_instance_valid(game) and is_instance_valid(game.sound) and is_instance_valid(game.sound.music_player):
  game.sound.music_player.stream_paused=prior_music_pause or game.sound.music_muted

func _button(text_:String,rect:Rect2)->Button:
 var b:=Button.new()
 b.text=text_;b.position=rect.position;b.size=rect.size
 MenuStyle.action(b,text_=="Удерживать бросок")
 b.z_index=10
 add_child(b)
 return b

func _play(key:String)->void:
 if is_instance_valid(game) and game.sound.muted:return
 if sound.has(key) and sound[key].stream!=null:sound[key].play()

func _has_audio(key:String)->bool:
 return sound.has(key) and sound[key].stream!=null

func _arrived()->void:
 if phase not in [CORRIDORS,ENTER]:return
 phase=LAKE;age=0.0
 throw_button.show()
 queue_redraw()

func _throw_button_input(event:InputEvent)->void:
 if event is InputEventScreenTouch:
  if event.pressed and not event.canceled:_start_charge(event.index)
  throw_button.accept_event()
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.device!=InputEvent.DEVICE_ID_EMULATION and event.pressed:_start_charge(BUTTON_CHARGE)
  throw_button.accept_event()

# Own the whole real gesture. Dragging out cancels even if the pointer
# comes back in before release; synthesized mouse must not act twice.
func _back_input(event:InputEvent)->bool:
 if not is_instance_valid(back_button) or not back_button.is_visible_in_tree() or phase not in [CORRIDORS,LAKE]:return false
 var pointer:int
 var down:=false
 var canceled:=false
 var motion:=false
 var pos:Vector2
 if event is InputEventScreenTouch:
  pointer=event.index;down=event.pressed;canceled=event.canceled;pos=event.position
 elif event is InputEventScreenDrag:
  pointer=event.index;motion=true;pos=event.position
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  pointer=BACK_MOUSE;down=event.pressed;pos=event.position
 elif event is InputEventMouseMotion and back_pointer==BACK_MOUSE:
  pointer=BACK_MOUSE;motion=true;pos=event.position
 else:return false
 var local:=back_button.get_global_transform_with_canvas().affine_inverse()*pos
 var inside:=Rect2(Vector2.ZERO,back_button.size).has_point(local)
 if pointer==BACK_MOUSE:
  if event.device==InputEvent.DEVICE_ID_EMULATION:return inside
  # The captured pointer belongs to first-person aim.
  if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and back_pointer!=BACK_MOUSE:return false
 if pointer==back_pointer:
  if motion:
   if not inside and back_armed:
    back_armed=false;back_button.set_pressed_no_signal(false)
  elif not down or canceled:
   var commit:=back_armed and inside and not canceled
   _clear_back()
   if commit:cancel()
  return true
 if down and not canceled and inside:
  if back_pointer==BACK_IDLE:
   back_pointer=pointer;back_armed=true;back_button.set_pressed_no_signal(true)
  return true
 return false

func _clear_back()->void:
 back_pointer=BACK_IDLE;back_armed=false
 if is_instance_valid(back_button):back_button.set_pressed_no_signal(false)

func _input(event:InputEvent)->void:
 if _back_input(event):
  get_viewport().set_input_as_handled()
  return
 if phase!=LAKE:return
 if event is InputEventScreenTouch and event.index==charge_source and (not event.pressed or event.canceled):
  if event.canceled:_clear_charge()
  else:_release_charge(event.index)
  get_viewport().set_input_as_handled()
 elif event is InputEventKey and (event.physical_keycode==KEY_SPACE or event.keycode==KEY_SPACE) and not event.echo:
  if event.pressed:_start_charge(KEY_CHARGE)
  else:_release_charge(KEY_CHARGE)
  get_viewport().set_input_as_handled()
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
  if event.pressed and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
   _start_charge(CAPTURED_CHARGE);get_viewport().set_input_as_handled()
  elif not event.pressed and charge_source in [CAPTURED_CHARGE,BUTTON_CHARGE]:
   _release_charge(charge_source);get_viewport().set_input_as_handled()

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  _clear_charge()
  _clear_back()

func _physics_process(dt:float)->void:
 if charge_source!=NO_CHARGE:
  if phase!=LAKE or not maze.can_throw():_clear_charge()
  else:charge_elapsed=minf(FULL_POWER_TIME,charge_elapsed+dt)

func power_fraction()->float:return clampf(charge_elapsed/FULL_POWER_TIME,0.0,1.0)

func _start_charge(source:int)->bool:
 if phase!=LAKE or in_flight or remaining<=0 or charge_source!=NO_CHARGE or not maze.can_throw():return false
 charge_source=source
 charge_elapsed=0.0
 throw_button.text="Отпусти для броска"
 return true

func _clear_charge()->void:
 charge_source=NO_CHARGE
 charge_elapsed=0.0
 if is_instance_valid(throw_button):throw_button.text="Удерживать бросок"

func _release_charge(source:int)->bool:
 if source!=charge_source or charge_source==NO_CHARGE:return false
 var power:=power_fraction()
 _clear_charge()
 if phase!=LAKE or in_flight or not maze.can_throw():return false
 var camera:Camera3D=maze.camera
 if not lake.throw(camera.global_position,-camera.global_basis.z,power):return false
 last_throw_power=power
 in_flight=true
 remaining-=1
 throw_button.disabled=true
 throw_button.text="Серп в полёте"
 _play("throw")
 return true

func _resolved(hit:bool)->void:
 if not in_flight or phase!=LAKE:return
 in_flight=false
 if hit:
  phase=WON;age=0.0
  maze.input_enabled=false
  _clear_back()
  throw_button.hide();back_button.hide()
  _play("win_impact" if _has_audio("win_impact") else "success")
  if OS.has_feature("mobile") and not game.sound.muted and not reduced_motion:Input.vibrate_handheld(480,0.80)
 elif remaining<=0:
  phase=REWIND;age=0.0
  maze.input_enabled=false
  _clear_back()
  throw_button.hide();back_button.hide()
  if _has_audio("miss_scream"):sound["miss_scream"].pitch_scale=.89
  _play("miss_scream" if _has_audio("miss_scream") else "miss")
  _play("pull_swell" if _has_audio("pull_swell") else "rewind")
  maze.begin_reverse()
 else:
  miss_kick=.38
  if _has_audio("miss_scream"):sound["miss_scream"].pitch_scale=1.0+float(2-remaining)*.08
  _play("miss_scream" if _has_audio("miss_scream") else "miss")
  throw_button.disabled=false
  throw_button.text="Удерживать бросок"

func cancel()->void:
 if phase in [WON,DONE,REWIND]:return
 _finish(false)

func _finish(won:bool)->void:
 if phase==DONE:return
 var exhausted:=phase==REWIND and remaining==0
 phase=DONE
 _clear_back()
 _clear_charge()
 maze.input_enabled=false
 finished.emit(won,exhausted)

# Continuous angular position and velocity: initial kick, fast run, taper.
static func rotor(t:float)->Vector2:
 var at:=clampf(t,0.0,ROTOR_STOP)
 if at<=ROTOR_RAMP:
  var rate:=lerpf(1.35,ROTOR_RATE,at/ROTOR_RAMP)
  return Vector2(TAU*at*(1.35+rate)*.5,rate)
 var turns:=ROTOR_RAMP*(1.35+ROTOR_RATE)*.5+ROTOR_RATE*maxf(0.0,minf(at,ROTOR_BRAKE)-ROTOR_RAMP)
 var braking:=maxf(0.0,at-ROTOR_BRAKE)
 var rate:=ROTOR_RATE*(1.0-braking/(ROTOR_STOP-ROTOR_BRAKE))
 return Vector2(TAU*(turns+braking*(ROTOR_RATE+rate)*.5),rate)

func _process(dt:float)->void:
 age+=dt;all_time+=dt
 var fx:float=0.0
 var tunnel:float=0.0
 var blackout:float=0.0
 var gold:float=0.0
 var spin_blur:float=0.0
 var center:=Vector2(.5,.5)
 if phase==ENTER:
  var t:=clampf(age/ENTER_TIME,0.0,1.0)
  var local:Vector2=get_global_transform_with_canvas()*origin_2d
  center=local/get_viewport_rect().size
  tunnel=pow(clampf(t/.68,0.0,1.0),2.6)*.90 if t<.69 else 0.08*(1.0-t)
  blackout=smoothstep(.43,.64,t)*(1.0-smoothstep(.72,.99,t))
  fx=sin(t*PI)*.92
  if t>.65 and not maze.visible:maze.show()
  if t>=1.0:
   phase=CORRIDORS;age=0.0
   maze.input_enabled=true;back_button.show()
 elif phase==CORRIDORS:
  if Vector2(maze.avatar.velocity.x,maze.avatar.velocity.z).length()>.3:
   step_timer-=dt
   if step_timer<=0.0:
    _play("step");step_timer=.37
 elif phase==LAKE:
  miss_kick=maxf(0.0,miss_kick-dt)
  if miss_kick>0.0 and not reduced_motion:
   var kick:=miss_kick/.38
   maze.camera.h_offset=sin(kick*17.0)*kick*.07
   fx=.27*kick
  else:maze.camera.h_offset=0.0
 elif phase==REWIND:
  var pull:=clampf(age/maxf(maze._reverse_duration,.001),0.0,1.0)
  fx=lerpf(.33,.90,pull*pull)
  tunnel=lerpf(.026,.26,pull*pull)
  blackout=smoothstep(.70,1.0,pull)*.50
  if _has_audio("pull_swell"):sound["pull_swell"].pitch_scale=lerpf(.82,1.23,pull)
 elif phase==WON:
  var shock:=exp(-age*2.9)
  var rotation_state:=rotor(age)
  var rate:=rotation_state.y/ROTOR_RATE
  fx=clampf(.31+.46*shock+.19*rate,0.0,1.0)
  tunnel=.13*shock+.09*rate
  gold=clampf(.29*shock+smoothstep(.18,1.35,age)*.53,0.0,1.0)
  blackout=smoothstep(2.38,WIN_TIME,age)*.96
  if not reduced_motion:
   maze.camera.rotation.z=rotation_state.x
   spin_blur=rate*.88
   maze.camera.h_offset=sin(age*34.0)*shock*.34
   maze.camera.v_offset=cos(age*39.0)*shock*.25
   maze.camera.fov=77.0+14.0*shock+9.0*rate
   hud.z_index=10
  if age>=WIN_TIME:_finish(true);return
 if reduced_motion:
  fx*=.27
  tunnel*=.18
 layer.visible=fx>0.001 or blackout>0.001 or gold>0.001
 if layer.visible:
  mat.set_shader_parameter("focus_uv",center)
  mat.set_shader_parameter("surge",fx)
  mat.set_shader_parameter("tunnel",tunnel)
  mat.set_shader_parameter("darken",blackout)
  mat.set_shader_parameter("gold",gold)
  mat.set_shader_parameter("spin_blur",spin_blur)
 queue_redraw()
 hud.queue_redraw()

func _caption(text_:String,at:Vector2,px:int,color:Color=AMBER)->void:
 hud.draw_string_outline(FONT,at,text_,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("#100c12"))
 hud.draw_string(FONT,at,text_,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw()->void:
 if phase==ENTER:
  if age>.34 and age<.87:
   var pulse:=sin(clampf((age-.34)/.53,0.0,1.0)*PI)
   draw_rect(Rect2(Vector2.ZERO,size),Color(.12,.06,.22,pulse*.23))
   var p:=origin_2d.lerp(size*.5,pulse*.7)
   for i in range(8):
    draw_arc(p,20+i*14+age*90,0,TAU,32,Color(.74,.67,1.0,pulse*.1),2,true)
  return

func _hud_draw()->void:
 if phase==ENTER:return
 hud.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
 if phase in [CORRIDORS,LAKE]:
  var p:=size*.5
  hud.draw_circle(p,1.4,Color(.89,.88,.71,.83))
  if phase==LAKE:
   hud.draw_line(p-Vector2(9,0),p-Vector2(4,0),Color(AMBER,.61),1.2)
   hud.draw_line(p+Vector2(4,0),p+Vector2(9,0),Color(AMBER,.61),1.2)
   if is_instance_valid(safe_ui):hud.draw_set_transform(safe_ui.position,0.,safe_ui.scale)
   _caption("ДЖИГОТНАЯ  /  КОЛОКОЛ",Vector2(166,49),18)
   _caption("Попытки: %d / %d"%[remaining,MAX_THROWS],Vector2(740,50),20)
   if not in_flight:
    _caption("Целься выше и рассчитывай силу",Vector2(27,472),15)
    _caption("Удерживай кнопку или пробел, затем отпусти",Vector2(27,499),15,Color("#e3e7e1"))
   var power:=last_throw_power if in_flight else power_fraction()
   var ink:=Color("#f4d897").lerp(Color("#ff944f"),power)
   hud.draw_rect(POWER_BAR.grow(3.0),Color("#12131b"))
   hud.draw_rect(POWER_BAR,Color("#272d36"))
   if power>0.0:hud.draw_rect(Rect2(POWER_BAR.position,Vector2(POWER_BAR.size.x*power,POWER_BAR.size.y)),ink)
   for n in [0.25,0.5,0.75]:hud.draw_line(POWER_BAR.position+Vector2(POWER_BAR.size.x*n,0),POWER_BAR.position+Vector2(POWER_BAR.size.x*n,POWER_BAR.size.y),Color("#12131baa"),1.0)
   _caption("СИЛА  %d%%"%roundi(power*100.0),POWER_BAR.position-Vector2(0,10),16,ink)
  else:
   if is_instance_valid(safe_ui):hud.draw_set_transform(safe_ui.position,0.,safe_ui.scale)
   _caption("ДЖИГОТНАЯ  /  ЛАБИРИНТ",Vector2(166,49),18)
   var charge_left:=ceili(game.jigota_charge.fraction()*100.)
   _caption("Заряд: %d%%  ·  Победа восстановит 100%%"%charge_left,Vector2(166,72),15)
   _caption("WASD или левый палец — идти  ·  мышь или правый палец — смотреть",Vector2(26,508),14)
 elif phase==REWIND:
  if is_instance_valid(safe_ui):hud.draw_set_transform(safe_ui.position,0.,safe_ui.scale)
  _caption("ТЕМНОТА ТЯНЕТ НАЗАД",Vector2(307,478),23,Color("#e0c3c4"))
 elif phase==WON:
  var v:=clampf(1.0-age/2.0,0.0,1.0)
  for i in range(4):
   var ring_age:=maxf(0.0,age-float(i)*.14)
   if ring_age>0.0:hud.draw_arc(size*.5,35.0+ring_age*210.0+i*9.0,0,TAU,80,Color(1.0,.73,.27,v*.39 if not reduced_motion else v*.12),3.0,true)
  if is_instance_valid(safe_ui):hud.draw_set_transform(safe_ui.position,0.,safe_ui.scale)
  _caption("ДЖИГОТНОСТЬ ВОССТАНОВЛЕНА",Vector2(238,478),25)
