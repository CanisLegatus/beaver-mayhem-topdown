extends Control
signal closed
const Contest=preload("res://scripts/jobs/fashion/contest.gd")
const Model=preload("res://scripts/jobs/fashion/model.gd")
const Audience=preload("res://scripts/jobs/fashion/audience.gd")
const Stick=preload("res://scripts/jobs/guard_walk_stick.gd")
const Resolution=preload("res://scripts/systems/scene_resolution.gd")
const Atelier=preload("res://assets/jobs/fashion/atelier-nocturne.glb")
const CONTACTS=[Vector3(-3.04,1.15,2.4),Vector3(-3.04,1.05,4.55),Vector3(3.04,1.12,2.45),Vector3(3.04,1.12,4.65),Vector3(0,.96,6.65),Vector3(0,1.71,7.36)]
const LABELS=["Открыть шкаф","Выдвинуть комод","Выбрать обувь","Выбрать парик","Макияж","Посмотреть в зеркало"]
const RUN_START=Vector3(0,.23,-.76)
const RUN_END=Vector3(0,.23,-8.55)
var logic
var game
var misses_projectile=0
var screen:Control
var content:Control
var vp:SubViewport
var surface:TextureRect
var world:Node3D
var body:CharacterBody3D
var camera:Camera3D
var models:Array[Node3D]=[]
var wardrobe:Array[Node3D]=[]
var audience:Node3D
var shots:Array[Dictionary]=[]
var rival_launched:Array[int]=[]
var player_launched:Array[String]=[]
var notice:Label
var status:Label
var subtitle:Label
var action:Button
var exit_button:Button
var step_button:Button
var throw_button:Button
var advance_button:Button
var touch_buttons:Dictionary={}
var dodge_button:Button
var pose_buttons:Array[Button]=[]
var progress:Panel
var timing_marker:ColorRect
var timing_zone:ColorRect
var timing_heading:Label
var timing_feedback:Label
var feedback_until=0.0
const TIMING_SPAN=.5
const TRACK_W=294.
const TRACK_X=6.
var selection:Panel
var score:Panel
var joystick:Control
var yaw=2.82
var pitch=-.05
var pointer=-2
var look_id=-2
var axis=Vector2.ZERO
var origin=Vector2.ZERO
var mouse_look=false
var selected=-1
var inspecting=false
var orbit=.62
var zoom=2.45
var ready_play=false
var elapsed=0.0
var prev_state=""
var ctx=-1
var slick_time=0.0
var music:AudioStreamPlayer
var audio:AudioStreamPlayer
var audios:Dictionary={}
func _btn(t:String,r:Rect2,cb:Callable,host:Node=self)->Button:
 var b:=Button.new();host.add_child(b);b.text=t;b.position=r.position;b.size=r.size
 b.add_theme_font_size_override("font_size",19);b.pressed.connect(cb);return b
func _small_qte_button(b:Button)->void:
 b.add_theme_font_size_override("font_size",16)
 for state in ["normal","hover","pressed","focus"]:
  var style:=StyleBoxFlat.new();style.bg_color=Color("#121b26b0" if state!="pressed" else "#314a45d4")
  style.border_color=Color("#f5e5bb9c");style.set_border_width_all(1);style.set_corner_radius_all(7)
  b.add_theme_stylebox_override(state,style)
func _label(t:String,p:Vector2,s:=18,host:Node=self)->Label:
 var l:=Label.new();host.add_child(l);l.text=t;l.position=p;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_size_override("font_size",s);l.add_theme_color_override("font_color",Color("#fff0df"))
 l.add_theme_color_override("font_shadow_color",Color("#281a33"));l.add_theme_constant_override("shadow_offset_x",2);l.add_theme_constant_override("shadow_offset_y",2)
 return l
func begin(owner:Node,_host:Control,_job:="fashion")->void:
 game=owner;screen=self;content=self;size=Vector2(960,540);mouse_filter=Control.MOUSE_FILTER_IGNORE
 logic=Contest.new();logic.setup();logic.changed.connect(_sync);logic.applause.connect(_crowd)
 status=_label("МОДНЫЙ ПОКАЗ",Vector2(25,13),22)
 subtitle=_label("Готовим гримёрку…",Vector2(25,43),17)
 notice=_label("",Vector2(25,455),18)
 exit_button=_btn("К тестам",Rect2(816,10,128,45),back)
 action=_btn("Действие",Rect2(735,461,207,59),_interact)
 throw_button=_btn("Помидор",Rect2(721,451,223,66),_throw)
 advance_button=_btn("Пропустить выходы",Rect2(18,474,235,54),_skip_rivals);_small_qte_button(advance_button)
 step_button=_btn("ШАГ",Rect2(808,474,134,54),func():logic.beat());_small_qte_button(step_button)
 dodge_button=_btn("УКЛОН",Rect2(18,474,145,54),_dodge);_small_qte_button(dodge_button)
 for i in range(3):
  var b=_btn(["ЛЕВО","ЦЕНТР","ПРАВО"][i],Rect2(676+i*90,474,86,54),func():logic.beat(i))
  _small_qte_button(b);pose_buttons.append(b)
 progress=Panel.new();add_child(progress);progress.position=Vector2(327,478);progress.size=Vector2(306,50);progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
 # Only the small timing lane is solid; no panel behind the action.
 progress.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 timing_heading=_label("ШАГ",Vector2(7,0),16,progress)
 timing_feedback=_label("",Vector2(155,0),16,progress)
 var strip:=ColorRect.new();progress.add_child(strip);strip.position=Vector2(TRACK_X,25);strip.size=Vector2(TRACK_W,22);strip.color=Color("#26313de6");strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
 timing_zone=ColorRect.new();progress.add_child(timing_zone);timing_zone.position=Vector2(TRACK_X+TRACK_W*(.5-Contest.WINDOW/(2.*TIMING_SPAN)),25);timing_zone.size=Vector2(TRACK_W*Contest.WINDOW/TIMING_SPAN,22);timing_zone.color=Color("#36d591");timing_zone.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var center:=ColorRect.new();progress.add_child(center);center.position=Vector2(TRACK_X+TRACK_W*.5-1.,25);center.size=Vector2(2,22);center.color=Color("#ffffff");center.mouse_filter=Control.MOUSE_FILTER_IGNORE
 timing_marker=ColorRect.new();progress.add_child(timing_marker);timing_marker.position=Vector2(TRACK_X,22);timing_marker.size=Vector2(6,28);timing_marker.color=Color("#ffd05c");timing_marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
 joystick=Stick.new();add_child(joystick);joystick.position=Vector2(20,391);joystick.size=Vector2(120,120);joystick.mouse_filter=Control.MOUSE_FILTER_IGNORE
 for n in [action,throw_button,advance_button,step_button,dodge_button,progress,joystick]+pose_buttons:n.hide()
 music=AudioStreamPlayer.new();music.bus=&"Music";music.volume_db=-9.;add_child(music)
 audio=AudioStreamPlayer.new();audio.bus=&"SFX";audio.volume_db=-5.;add_child(audio)
 for k in ["applause","boo","splat"]:
  var p="res://assets/jobs/fashion/"+k+".ogg"
  if ResourceLoader.exists(p):audios[k]=load(p)
 _build.call_deferred()

func _build()->void:
 vp=SubViewport.new();vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE;vp.msaa_3d=Viewport.MSAA_2X;add_child(vp)
 surface=TextureRect.new();surface.texture=vp.get_texture();surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;surface.size=Vector2(960,540);add_child(surface);move_child(surface,0)
 surface.gui_input.connect(_surface_input);Resolution.watch(surface,vp,false,Viewport.MSAA_2X)
 world=Node3D.new();vp.add_child(world)
 var e:=WorldEnvironment.new();e.environment=Environment.new();e.environment.background_mode=Environment.BG_COLOR;e.environment.background_color=Color("#15121a")
 e.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.environment.ambient_light_color=Color("#e6d9db");e.environment.ambient_light_energy=.38;world.add_child(e)
 var set:=Atelier.instantiate();world.add_child(set)
 _solid(Vector3(0,-.17,-2),Vector3(13,.3,20))
 _solid(Vector3(0,.069,-.143),Vector3(1.11,.06,.653),.333)
 _solid(Vector3(0,.105,-5.7),Vector3(2.4,.21,10.5))
 _solid(Vector3(-4.05,1.5,4),Vector3(.32,3.0,8))
 _solid(Vector3(4.05,1.5,4),Vector3(.32,3.0,8))
 _solid(Vector3(0,1.5,7.94),Vector3(8,3.0,.23))
 for x in [-2.27,2.27]:_solid(Vector3(x,1.5,.1),Vector3(3.4,3.,.24))
 for pos in CONTACTS.slice(0,4):_solid(Vector3(pos.x+signf(pos.x)*.34,1.,pos.z),Vector3(.85,2.,1.54))
 _solid(Vector3(0,.5,7.02),Vector3(2.67,1.0,.86))
 _solid(Vector3(-3.17,.352,6.56),Vector3(.88,.704,.68))
 _solid(Vector3(3.17,.352,6.72),Vector3(.88,.704,.68))
 _solid(Vector3(1.90,.23,6.99),Vector3(.61,.46,.54))
 _solid(Vector3(2.91,1.0,7.52),Vector3(1.34,2.0,.53))
 for i in range(4):
  var leaf:=set.find_child("Cabinet_leaf_%d"%i,true,false) as Node3D
  assert(leaf!=null,"missing articulated furniture surface %d"%i)
  var hinge:=Node3D.new();world.add_child(hinge);hinge.position=CONTACTS[i]+Vector3(0,-CONTACTS[i].y,.543)
  wardrobe.append(hinge);leaf.reparent(hinge,true)
 # Amber dressing practicals and independent stage pools. Keep broad fill
 # on seats and costumes; the fixtures are decorative mesh and own no lights.
 _point(Vector3(0,2.60,3.8),Color("#ffe9d0"),2.35,7.2)
 _point(Vector3(0,2.44,6.98),Color("#ffe2c0"),1.7,4.5)
 _point(Vector3(0,2.65,1.35),Color("#ffced3"),1.3,4.6)
 _point(Vector3(-3.75,2.1,-5.7),Color("#f9b9ac"),1.35,9.)
 _point(Vector3(3.75,2.2,-6.8),Color("#b9c9ee"),1.6,8.)
 _point(Vector3(0,3.12,-10.65),Color("#e3c2d5"),1.75,6.4)
 _spot(Vector3(-2.70,4.55,-4.55),Vector3(0,1.02,-1.47),Color("#fff0e2"),4.3,9.0,41.)
 _spot(Vector3(2.62,4.52,-6.0),Vector3(0,1.07,-5.20),Color("#e5d6ff"),3.65,9.2,38.)
 _spot(Vector3(.11,4.68,-9.6),Vector3(0,1.35,-8.55),Color("#ffc8e6"),3.85,9.4,39.)
 body=CharacterBody3D.new();body.floor_snap_length=.28;world.add_child(body);body.position=Vector3(0,.01,4.0)
 var sh:=CollisionShape3D.new();var cap:=CapsuleShape3D.new();cap.radius=.23;cap.height=1.53;sh.shape=cap;sh.position.y=.78;body.add_child(sh)
 camera=Camera3D.new();world.add_child(camera);camera.current=true;camera.near=.04;camera.fov=65.;camera.far=45.
 for i in 6:
  var a=Model.new();world.add_child(a);models.append(a);a.hide()
 audience=Audience.new();audience.name="RunwayAudience";world.add_child(audience)
 ready_play=true;_sync()
func _solid(p:Vector3,s:Vector3,angle:=0.0)->void:
 var b:=StaticBody3D.new();world.add_child(b);b.position=p;b.rotation.x=angle
 var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=s;c.shape=shape;b.add_child(c)
func _point(p:Vector3,c:Color,power:float,r:float)->void:
 var l:=OmniLight3D.new();world.add_child(l);l.position=p;l.light_energy=power;l.light_color=c;l.omni_range=r
func _spot(p:Vector3,target:Vector3,c:Color,power:float,r:float,cone:float)->void:
 var l:=SpotLight3D.new();world.add_child(l);l.position=p;l.look_at(target,Vector3.UP)
 l.light_energy=power;l.light_color=c;l.spot_range=r;l.spot_angle=cone;l.spot_attenuation=1.2


func fit_full_frame(rect:Rect2)->void:
 if is_instance_valid(surface):
  surface.position=rect.position;surface.size=rect.size
# Raw touch is routed in HUD coordinates, independently of the expanded 3D surface.
# In particular a QTE accepts a second finger on press without relying on the
# platform's single-finger mouse emulation or waiting for the finger to release.
func _input(e:InputEvent)->void:
 if not ready_play:return
 if e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION:
  get_viewport().set_input_as_handled();return
 if not e is InputEventScreenTouch and not e is InputEventScreenDrag:return
 var inv:=get_global_transform_with_canvas().affine_inverse()
 var pos:Vector2=inv*e.position
 if e is InputEventScreenTouch:
  if e.pressed and not e.canceled:
   for b in find_children("*","Button",true,false):
    if not b.is_visible_in_tree() or b.disabled:continue
    if Rect2(Vector2.ZERO,b.size).has_point(b.get_global_transform_with_canvas().affine_inverse()*e.position):
     if b==step_button or b==dodge_button or b in pose_buttons:b.pressed.emit()
     else:touch_buttons[e.index]=weakref(b)
     get_viewport().set_input_as_handled();return
   if logic.state=="prep" and selected<0 and not inspecting:
    if pos.x<228 and pos.y>275 and pointer==-2:pointer=e.index;origin=pos
    elif look_id==-2:look_id=e.index
   elif inspecting and look_id==-2:look_id=e.index
  else:
   if touch_buttons.has(e.index):
    var b=touch_buttons[e.index].get_ref();touch_buttons.erase(e.index)
    if not e.canceled and is_instance_valid(b) and b.is_visible_in_tree() and Rect2(Vector2.ZERO,b.size).has_point(b.get_global_transform_with_canvas().affine_inverse()*e.position):b.pressed.emit()
   if pointer==e.index:pointer=-2;axis=Vector2.ZERO
   if look_id==e.index:look_id=-2
 elif e is InputEventScreenDrag:
  if logic.state=="prep" and e.index==pointer and selected<0:axis=((pos-origin)/55.).limit_length()
  elif logic.state=="prep" and e.index==look_id:
   var relative:Vector2=inv.basis_xform(e.relative)
   if inspecting:orbit-=relative.x*.012
   elif selected<0:_look(relative)
 if is_instance_valid(joystick):joystick.set("axis",axis)
 get_viewport().set_input_as_handled()
func _surface_input(e:InputEvent)->void:
 if not ready_play or logic.state!="prep":return
 if inspecting:
  if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):orbit-=e.relative.x*.012
  if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:_zoom(-.2 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .2)
  return
 if selected>=0:return
 if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:mouse_look=e.pressed
 elif e is InputEventMouseMotion and mouse_look:_look(e.relative)
func _look(d:Vector2)->void:
 yaw-=d.x*.005;pitch=clampf(pitch-d.y*.005,-1.12,1.12)
func _physics_process(dt:float)->void:
 if not ready_play:return
 if logic.state=="prep" and selected<0 and not inspecting:
  var t:Vector2=axis+Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
  t=t.limit_length()
  var d:=Basis(Vector3.UP,yaw)*Vector3(t.x,0,t.y)
  body.velocity.x=d.x*2.7;body.velocity.z=d.z*2.7
  body.velocity.y=-.3 if body.is_on_floor() else body.velocity.y-9.8*dt
  body.move_and_slide()
  if body.position.z<-.57 and absf(body.position.x)<.65:logic.enter()
func _process(dt:float)->void:
 if not ready_play:return
 elapsed+=dt;logic.tick(dt)
 _projectiles(dt)
 match logic.state:
  "prep":
   if inspecting:
    var center:=models[0].position+Vector3.UP*.90
    _cam(center+Vector3(sin(orbit)*zoom,.44,cos(orbit)*zoom),center,49.)
   else:
    camera.global_transform=Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch),body.position+Vector3.UP*1.50);camera.fov=62.
    if selected<0:_context()
   subtitle.text="Тема: %s    ·    К подиуму через дверь · %02d с"%[Contest.THEMES[logic.round_no],ceili(Contest.PREP-logic.clock)]
  "rivals":
   var i=clampi(logic.rival,1,5);_runway_actor(i,logic.clock/Contest.RIVAL_TIME)
   var gallery:=1.0-smoothstep(.15,.37,logic.clock/Contest.RIVAL_TIME)
   var track:Vector3=models[i].position+Vector3(1.93,1.44,-2.14)
   track.z=maxf(-10.50,track.z)
   var target:Vector3=models[i].position+Vector3.UP*.94
   _cam(track.lerp(Vector3(3.75,2.30,-.69),gallery),target.lerp(Vector3(0,1.18,-4.00),gallery),lerpf(49.,64.,gallery))
   subtitle.text="%s · %d/5 · %d с · %s"%[Contest.NAMES[i],i,ceili(Contest.RIVAL_TIME-logic.clock),"Вы опоздали: дисквалификация" if logic.dq else "Затем ваш выход · Томаты %d"%logic.throws]
   if logic.clock>.83 and i not in rival_launched:
    rival_launched.append(i)
    for k in range(1,6):
     if k!=i and (i+k+logic.round_no)%4==0:_launch(k,i,.54)
  "walk":
   var pct=logic.clock/Contest.WALK_TIME;_runway_actor(0,pct)
   var m=models[0]
   var gallery:=1.0-smoothstep(.13,.33,pct)
   var target:Vector3=m.position+Vector3.UP*.93
   _cam(_walk_camera(m.position,pct),target.lerp(Vector3(0,1.16,-3.65),gallery),lerpf(48.,61.,gallery))
   subtitle.text="ШАГ ОТ БЕДРА   ·   Метка в зелёной зоне — жми!"
   _timing(logic.step_at);_incoming("walk1",2.05);_incoming("walk2",5.04)
  "pose":
   var m=models[0];m.position=RUN_END;m.show();m.pose(logic.clock,true)
   var a=logic.clock*.45+.29
   _cam(m.position+Vector3(sin(a)*2.8,1.25,cos(a)*2.8),m.position+Vector3.UP*.98,49.)
   subtitle.text="ПОЗА   ·   %s"%(["ЛЕВО","ЦЕНТР","ПРАВО"][logic.pose_keys[logic.pose_index]] if logic.pose_index<3 else "Готово")
   _timing(logic.pose_target());_incoming("pose",.50)
 var observed:=clampi(logic.rival,1,5) if logic.state=="rivals" else 0
 var sight:=models[observed].position+Vector3.UP*1.05 if models[observed].visible else RUN_END+Vector3.UP*1.05
 audience.animate(elapsed,dt,sight,logic.state!="prep")
 var dodge_available=logic.dodge_at>=0. and logic.state in ["walk","pose"]
 dodge_button.visible=dodge_available
 if dodge_available:
  var left:float=logic.dodge_at-logic.clock
  var open=absf(left)<=.23
  dodge_button.text="УКЛОН!" if open else "УКЛОН · %.1f"%maxf(0.,left)
  dodge_button.modulate=Color("#ffb04d") if open else Color("#e8d0b1")
 if notice.text!="" and elapsed>slick_time:notice.text=""
func _context()->void:
 var forward=-camera.basis.z
 var best=.73;ctx=-1
 for i in CONTACTS.size():
  var v:Vector3=CONTACTS[i]-camera.position
  if v.length()<2.45 and v.normalized().dot(forward)>best:
   best=v.normalized().dot(forward);ctx=i
 action.visible=ctx>=0 and selected<0
 if ctx>=0:action.text=LABELS[ctx]
func _context_action(k:int)->void:
 ctx=k;_interact()
func _interact()->void:
 if ctx<0 or logic.state!="prep":return
 selected=ctx;axis=Vector2.ZERO;action.hide()
 if ctx==5:
  inspecting=true
  models[0].position=Vector3(0,.01,3.55);models[0].rotation.y=-PI/2.;models[0].equip(logic.outfit);models[0].pose(0.);models[0].show()
  _selector("ЗЕРКАЛО  ·  Свайп вращает образ")
  _btn("−  Отдалить",Rect2(12,40,151,46),func():_zoom(.30),selection)
  _btn("+  Приблизить",Rect2(170,40,151,46),func():_zoom(-.30),selection)
 else:
  if ctx<4:
   var node=wardrobe[ctx]
   if ctx==1:create_tween().set_trans(Tween.TRANS_SINE).tween_property(node,"position:x",CONTACTS[ctx].x+.29,.37)
   else:create_tween().set_trans(Tween.TRANS_SINE).tween_property(node,"rotation:y",(-1.48 if ctx<2 else 1.48),.37)
  _selector(Contest.SLOTS[ctx]+"  ·  Выбери деталь")
  var slot=ctx
  for i in range(3):
   _btn("%s   •   %s"%[Contest.PIECES[slot][i],Contest.STYLES[i]],Rect2(12,39+i*49,320,44),func():logic.equip(slot,i);_close_selector(),selection)
func _selector(title:String)->void:
 if is_instance_valid(selection):selection.queue_free()
 selection=Panel.new();add_child(selection);joystick.hide();selection.position=Vector2(602,121);selection.size=Vector2(344,245)
 _label(title,Vector2(12,9),16,selection)
 _btn("Закрыть",Rect2(12,190,320,46),_close_selector,selection)
func _zoom(by:float)->void:zoom=clampf(zoom+by,1.88,2.85)
func _close_selector()->void:
 if is_instance_valid(selection):selection.queue_free();selection=null
 if selected>=0 and selected<4:
  if selected==1:create_tween().set_trans(Tween.TRANS_SINE).tween_property(wardrobe[selected],"position:x",CONTACTS[selected].x,.31)
  else:create_tween().set_trans(Tween.TRANS_SINE).tween_property(wardrobe[selected],"rotation:y",0.,.31)
 if inspecting:models[0].hide()
 inspecting=false;selected=-1;joystick.visible=logic.state=="prep"
func _cam(p:Vector3,aim:Vector3,fov:float)->void:
 camera.position=p;camera.look_at(aim,Vector3.UP);camera.fov=fov
func _runway_actor(i:int,pct:float)->void:
 var m=models[i]
 for j in models.size():
  if j!=i:models[j].hide()
 m.show();m.position=RUN_START.lerp(RUN_END,clampf(pct,0.,1.))
 var dodge_shape=0.
 if i==0 and logic.dodge_done:dodge_shape=.35*sin(PI*clampf((logic.clock-logic.dodge_at+.23)/.48,0.,1.))
 m.position.x+=dodge_shape;m.rotation.y=PI/2.
 m.style_walk(RUN_START.distance_to(m.position),pct*(Contest.WALK_TIME if i==0 else Contest.RIVAL_TIME),1.0,dodge_shape)
func _walk_camera(pos:Vector3,pct:float)->Vector3:
 # Both the camera and its look target remain on the runway side of
 # the dressing-room wall (z=.1), even at the first animation frame.
 var a=lerpf(-.55,.55,smoothstep(0.,1.,clampf(pct,0.,1.)))
 var gallery:=1.0-smoothstep(.13,.33,pct)
 var p:=pos+Vector3(sin(a)*3.05,1.43,-cos(a)*3.05)
 p.z=maxf(-10.58,p.z)
 return p.lerp(Vector3(-3.75,2.25,-.67),gallery)
func _timing(target:float)->void:
 var delta:float=logic.clock-target
 var available=logic.pose_index<3 if logic.state=="pose" else logic.step_at<Contest.WALK_TIME-.12
 var on=available and absf(delta)<=Contest.WINDOW
 timing_marker.visible=available
 timing_marker.position.x=TRACK_X+TRACK_W*clampf(.5+delta/(2.*TIMING_SPAN),0.,1.)-3.5
 timing_zone.color=Color("#79f0b4") if on else Color("#36b77c")
 timing_heading.text=("ПОЗА · "+["ЛЕВО","ЦЕНТР","ПРАВО"][logic.pose_keys[logic.pose_index]]) if logic.state=="pose" and available else ("ШАГ" if logic.state=="walk" and available else "ГОТОВО")
 if elapsed>feedback_until:
  timing_feedback.text="СЕЙЧАС!" if on else ("" if available else "Готово")
  timing_feedback.modulate=Color("#81f0b8") if on else Color("#f0e2d4")
 step_button.text="ШАГ!" if on else "ШАГ"
 step_button.modulate=Color("#79f0b4") if on else Color("#f0e2d4")
 for i in pose_buttons.size():
  var correct=available and logic.state=="pose" and i==logic.pose_keys[logic.pose_index]
  pose_buttons[i].modulate=Color("#79f0b4") if correct and on else (Color("#f0e2d4") if correct else Color("#a6a6b0"))
func _incoming(tag:String,at:float)->void:
 if logic.clock<at or tag in player_launched:return
 if logic.arm_dodge(.67):
  player_launched.append(tag);_launch(2+logic.round_no%3,0,.67)
func _skip_rivals()->void:
 if logic.state!="rivals":return
 for shot in shots:shot.node.queue_free()
 shots.clear()
 logic.finish_rivals()
func _throw()->void:
 if logic.spend():_launch(0,logic.rival,.50)
func _dodge()->void:
 if logic.dodge():_message("Увернулись!",1.05)
func _launch(source:int,target:int,flight:float)->void:
 var tomato:=MeshInstance3D.new();var s:=SphereMesh.new();s.radius=.073;s.height=.136;s.radial_segments=12;s.rings=6
 var m:=StandardMaterial3D.new();m.albedo_color=Color("#e34539");m.roughness=.69;tomato.mesh=s;tomato.material_override=m
 world.add_child(tomato)
 var p:=models[target].position+Vector3.UP*1.12
 if target==0 and logic.state=="walk":p.z-=flight*RUN_START.distance_to(RUN_END)/Contest.WALK_TIME
 var from:=Vector3(2.12 if source%2==0 else -2.1,1.42,p.z+1.18)
 if source==0:
  from=camera.position
  # The throw aims slightly ahead of the visible walker's centre, with a
  # generous but not perfect lead near the centre mark.
  var speed=RUN_START.distance_to(RUN_END)/Contest.RIVAL_TIME
  var lead=clampf(.96-absf(logic.clock-1.11)*.87,.13,.98)
  p.z-=flight*speed*lead
  p.z=maxf(p.z,RUN_END.z)
 elif target!=0:
  p.z=maxf(RUN_END.z,p.z-flight*RUN_START.distance_to(RUN_END)/Contest.RIVAL_TIME)

 shots.append({"node":tomato,"from":from,"aim":p,"target":target,"time":0.,"flight":flight})
func _projectiles(dt:float)->void:
 for i in range(shots.size()-1,-1,-1):
  var s:Dictionary=shots[i];s.time+=dt
  var x=clampf(s.time/s.flight,0.,1.)
  s.node.position=s.from.lerp(s.aim,x)+Vector3.UP*(.83*4.*x*(1.-x));s.node.rotate_x(dt*6.2)
  if x>=1.:
   var wrestler:Node3D=models[s.target]
   var chest_point=wrestler.position+Vector3.UP*1.12
   # Only a spatial contact with the moved target qualifies. A dodge
   # remains its own action lane even while the next beat is available.
   var contact=wrestler.visible and chest_point.distance_to(s.node.position)<.36
   var hit=not logic.state in ["results","done","prep"] and contact and logic.land(s.target)
   if not hit:
    misses_projectile+=1
    if s.target==0:logic.dodge_at=-1.;logic.dodge_done=false
   if hit:
    models[s.target].stain(logic.hits[s.target]);_play("splat");audience.react(&"stain",elapsed)
    if s.target==0:_message("Пятно на костюме · штраф от каждого судьи",1.3)
   s.node.queue_free();shots.remove_at(i)
func _play(k:String)->void:
 if audios.has(k):audio.stream=audios[k];audio.play()
func _crowd(hit:bool)->void:
 _play("applause" if hit else "boo")
 if is_instance_valid(audience):audience.react(&"applause" if hit else &"jeer",elapsed)
 if logic.state in ["walk","pose"]:
  timing_feedback.text="В ТАКТ +%d"%(3 if logic.state=="pose" else 1) if hit else "МИМО"
  timing_feedback.modulate=Color("#81f0b8") if hit else Color("#ff926d")
  feedback_until=elapsed+.31
func _message(t:String,d:float)->void:
 notice.text=t;slick_time=elapsed+d
func _sync()->void:
 if not ready_play:return
 var state=logic.state
 if state!=prev_state:
  if prev_state=="prep" and (inspecting or selected>=0):_close_selector()
  touch_buttons.clear();pointer=-2;look_id=-2;axis=Vector2.ZERO;mouse_look=false
  if state=="prep":
   body.velocity=Vector3.ZERO
   body.position=Vector3(0,.01,4);yaw=2.82;pitch=-.05;ctx=-1
   rival_launched.clear();player_launched.clear()
   for i in 6:
    models[i].hide();models[i].equip(logic.looks[i]);models[i].stain(0)
  if state=="rivals":
   var track=["itsallthesame","goth-rave","edgy-game-music"][logic.round_no%3]
   var stream=load("res://assets/jobs/fashion/"+track+".ogg") as AudioStreamOggVorbis
   if stream:
    stream.loop=true;music.stream=stream;music.play()
   for i in 6:models[i].equip(logic.looks[i])
  if state in ["results","done"]:
   if is_instance_valid(audience):audience.react(&"verdict",elapsed)
   music.stop();_results()
 prev_state=state
 status.text="МОДНЫЙ ПОКАЗ  ·  %d/5"%[logic.round_no+1]
 if state in ["results","done"]:subtitle.text="ДИСКВАЛИФИКАЦИЯ · не успели выйти на подиум" if logic.dq else "Оценки жюри"
 joystick.visible=state=="prep" and selected<0;joystick.set("axis",axis);joystick.queue_redraw()
 action.visible=state=="prep" and ctx>=0 and selected<0
 throw_button.visible=state=="rivals" and not logic.dq
 advance_button.visible=state=="rivals"
 advance_button.text="Показать оценки" if logic.dq else "Мой выход"
 step_button.visible=state=="walk";progress.visible=state in ["walk","pose"]
 for b in pose_buttons:b.visible=state=="pose"
func _results()->void:
 if is_instance_valid(score):score.queue_free()
 score=Panel.new();add_child(score);score.position=Vector2(163,78);score.size=Vector2(634,364)
 _label("ЖЮРИ   ·   "+("ИТОГ ПОКАЗА" if logic.state=="done" else "РАУНД %d"%[logic.round_no+1]),Vector2(22,14),22,score)
 _label("Участник                Рита      Марсель      Лика          Раунд        Всего",Vector2(22,54),17,score)
 var rows:Array=logic.result.rows.duplicate();rows.sort_custom(func(a,b):return a.total>b.total)
 for i in rows.size():
  var r=rows[i];var no=(r.id==0 and logic.dq)
  _label("%s%s"%[Contest.NAMES[r.id],"  ·  DQ" if no else ""],Vector2(22,87+i*28),18,score)
  for n in 3:_label(str(r.judges[n]),Vector2(204+87*n,87+i*28),18,score)
  _label(str(r.points),Vector2(482,87+i*28),18,score);_label(str(r.total),Vector2(560,87+i*28),18,score)
 var personal=logic.result.rows[0].parts[0]
 _label("Образ %d + сочетание %d + смелость %d · техника %+d · пятна %+d"%personal,Vector2(22,260),15,score)
 if logic.state=="done":_btn("К тестам",Rect2(22,298,588,47),back,score)
 else:_btn("Далее",Rect2(22,298,588,47),func():score.queue_free();score=null;logic.next_round(),score)
func back()->void:
 if inspecting or selected>=0:_close_selector();return
 closed.emit.call_deferred()
