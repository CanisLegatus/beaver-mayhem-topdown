extends Control
# Fictional timing challenge; no external ballistics or simulation.
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const PROP=preload("res://assets/jobs/guard/salt_keeper.scn")
var t
var model:Node3D
var animator:AnimationPlayer
var reloading_visual:=false
var trimlight:OmniLight3D
var toggle:Button
var fire:Button
var aimed:=false
var lower_left:=0.
var blend:=0.
var age:=0.
var pulse:=0.
var look:=Vector2.ZERO
var last_touch:=Vector2.ZERO
var restored_lens:=true
var latch:=-2
var mark:=Vector2(480,212)
var bead:=Vector2(480,212)
var seed_phase:=0.
const REACTIONS=[preload("res://assets/jobs/guard/salt_yelp.res"),preload("res://assets/jobs/guard/salt_cry_b.res"),preload("res://assets/jobs/guard/salt_cry_c.res")]
var last_take:=-1
var effect_age:=2.
var effect_hit:=false
var effect_point:=Vector3.ZERO
var floor_impact:=Vector3.ZERO
var smoke:GradientTexture2D
var spill:OmniLight3D
var report:AudioStreamPlayer
var voice:AudioStreamPlayer
func setup(owner_table):
 t=owner_table
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 clip_contents=true
 smoke=GradientTexture2D.new();smoke.width=64;smoke.height=64
 smoke.fill=GradientTexture2D.FILL_RADIAL;smoke.fill_from=Vector2(.5,.5);smoke.fill_to=Vector2(1.,.5)
 var fade:=Gradient.new();fade.offsets=PackedFloat32Array([0.,.26,.59,1.]);fade.colors=PackedColorArray([Color.WHITE,Color(1.,1.,1.,.84),Color(1.,1.,1.,.36),Color(1.,1.,1.,0.)]);smoke.gradient=fade
 spill=OmniLight3D.new();spill.light_color=Color("#ffcc83");spill.omni_range=3.0;spill.shadow_enabled=false;t.camera.add_child(spill);spill.position=Vector3(0,.01,-.8);spill.hide()
 position=t.TABLE.position;size=t.TABLE.size
 model=PROP.instantiate();t.camera.add_child(model);model.hide()
 animator=model.get_node("Performance");animator.play("rest")
 trimlight=OmniLight3D.new();trimlight.light_color=Color("#ffe6c3");trimlight.light_energy=1.15
 trimlight.omni_range=1.5;trimlight.light_cull_mask=16;t.camera.add_child(trimlight)
 trimlight.position=Vector3(-.26,.19,-.30)
 toggle=t._button("Ружьё",Rect2(253,488,189,48),switch_aim)
 fire=t._button("Выстрел",Rect2(756,488,186,48),shoot)
 report=AudioStreamPlayer.new();voice=AudioStreamPlayer.new()
 for a in [report,voice]:a.bus=&"SFX";add_child(a)
 report.stream=load("res://assets/jobs/guard/salt_report.res");voice.stream=REACTIONS[0]
 report.volume_db=-6.;voice.volume_db=-7.
 refresh()
func carried()->bool:
 if Radio.active(t.night):
  for actor:Dictionary in t.night.radio.actors:
   if actor.watch.stage=="carry" and Watch.pickup_phase(actor.watch).get("has_contact",false):return true
  return false
 return t.night.stage=="carry" and bool(Watch.pickup_phase(t.night).get("has_contact",false))
func ready_round()->bool:
 if Radio.active(t.night):return t.night.outside and rounds_left()>0 and t.night.seconds>=float(t.night.get("reload_until",0.0)) and not wave_target().is_empty()
 return Watch.salt_ready(t.night) and rounds_left()>0
func rounds_left()->int:
 return int(t.supply_stock.get("ammo",20))
func switch_aim():
 if aimed:leave();return
 if not t.night.outside or t.night.finished or t.view_in_motion:return
 aimed=true;lower_left=0.;age=0.;look=Vector2.ZERO;restored_lens=false
 animator.clear_queue();animator.play("raise",.07);animator.queue("settle")
 seed_phase=fposmod(float(t.night.seed)*.37+float(t.night.index)*.78,TAU)
 t._set_notice("Свайп поворачивает взгляд. Цель появляется, когда вор взял мешок.",t.PAPER)
 refresh()
func leave():
 reloading_visual=false;animator.speed_scale=1.0
 if aimed:
  lower_left=maxf(.02,animator.get_animation("lower").length)
  animator.clear_queue();animator.play("lower",.08);animator.queue("rest")
 aimed=false;latch=-2
func refresh():
 var out:bool=t.night.outside and not t.night.finished
 toggle.visible=out
 toggle.disabled=t.view_in_motion
 toggle.text="Опустить" if aimed else "Ружьё"
 fire.visible=aimed and out
 fire.disabled=not ready_round() or blend<.86
 fire.text="Выстрел · %d"%rounds_left() if ready_round() else "Пусто · 0" if rounds_left()==0 else "Перезарядка…" if carried() and t.night.seconds<float(t.night.get("reload_until",0.)) else "Ждём мешок"
func take_input(e:InputEvent)->bool:
 if not aimed:return false
 var delta:=Vector2.ZERO
 if e is InputEventScreenTouch:
  if e.pressed and not e.canceled and latch==-2:latch=e.index;last_touch=e.position
  elif e.index==latch:latch=-2
 elif e is InputEventScreenDrag and e.index==latch:
  delta=e.position-last_touch;last_touch=e.position
 elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION:
  latch=-1 if e.pressed else -2;last_touch=e.position
 elif e is InputEventMouseMotion and latch==-1:
  delta=e.position-last_touch;last_touch=e.position
 look=(look+delta*Vector2(.00142,.00142)).clamp(Vector2(-.59,-.20),Vector2(.59,.23))
 t.table_hit.accept_event();return true
func wave_target()->Dictionary:
 if not is_instance_valid(t.radio_cast):return {}
 return t.radio_cast.target(t.night,t.camera,size,bead)

func target()->Vector2:
 var chosen:=wave_target()
 if not chosen.is_empty():return chosen.screen
 var actor:Node3D=t.yard.thief
 return t.camera.unproject_position(actor.global_position+Vector3.UP*.94)*size/Vector2(t.viewport.size)
func shoot():
 if not aimed or blend<.86 or not ready_round():return
 var victim:Node3D=t.yard.thief
 var chosen:=wave_target()
 var p:=target()
 var hit:bool=((bead-p)/Vector2(16,26)).length_squared()<=1.
 if not chosen.is_empty():
  victim=chosen.actor
  hit=chosen.hit
  if not Radio.shoot(t.night,chosen.row,hit):return
 elif not Watch.salt(t.night,hit):return
 if not t.supply_stock.is_empty():
  t.supply_stock.ammo-=1
  t.supply.sync()
 pulse=1.
 effect_hit=hit;effect_age=0.;effect_point=victim.global_position+Vector3.UP*.96
 spill.show();spill.light_energy=3.4;queue_redraw()
 animator.clear_queue();animator.play("response",.04)
 if not hit:
  var length_s:=animator.get_animation("response").length+animator.get_animation("lower").length+animator.get_animation("raise").length
  animator.speed_scale=maxf(1.,length_s/Watch.RELOAD_S);reloading_visual=true
  animator.queue("lower");animator.queue("raise")
  if is_instance_valid(t.supply):t.supply.play_prop("reload")
 animator.queue("settle")
 if is_instance_valid(t.sound) and t.sound._available():
  report.play()
  if hit:
   var take:=posmod(int(t.night.seed)+int(t.night.index),REACTIONS.size())
   if take==last_take:take=(take+1)%REACTIONS.size()
   last_take=take;voice.stream=REACTIONS[take];voice.play()
 t._set_notice("Есть! Мешок остался во дворе." if hit else "Мимо! Вор рванул к выходу — ещё есть время.",t.AQUA if hit else t.GOLD)
 t.yard.observe(t.night,0.)
 refresh()
func _process(dt):
 if t==null:return
 if reloading_visual and animator.current_animation=="settle":
  reloading_visual=false;animator.speed_scale=1.0
 if effect_age<1.15:
  if effect_age<=.38 and effect_age+dt>.38:floor_impact=t.yard.thief.global_position;floor_impact.y=t.yard.global_position.y+.06
  effect_age+=dt;spill.light_energy=3.4*pow(maxf(0.,1.-effect_age/.11),2.);spill.visible=effect_age<.11 and t.night.outside;queue_redraw()
 if not t.night.outside or t.night.finished:leave()
 if not is_visible_in_tree() or not t.is_visible_in_tree():
  report.stop();voice.stop();return
 if not t.night.outside or t.view_in_motion:
  model.hide();trimlight.hide();animator.active=false;blend=0.;lower_left=0.;restored_lens=true;return
 blend=move_toward(blend,1. if aimed else 0.,dt*2.35)
 age+=dt;pulse=maxf(0.,pulse-dt*3.)
 lower_left=maxf(0.,lower_left-dt)
 animator.active=true
 var holding:=aimed or blend>0. or lower_left>0.
 model.visible=holding;trimlight.visible=holding
 var b:=smoothstep(0.,1.,blend)
 var w:=age*1.52+seed_phase
 var wobble:=Vector2(.012*sin(w)+.004*sin(w*2.35),.009*sin(w*1.34+.4))
 if b>0. or not restored_lens:
  var eye:Transform3D=t.window_transform
  eye.origin+=eye.basis*Vector3(.008,.015,-.10)*b
  var turn:Vector2=(look+wobble)*b
  eye.basis=eye.basis*Basis(Vector3.UP,-turn.x)*Basis(Vector3.RIGHT,-turn.y)
  t.camera.transform=eye;t.camera.fov=lerpf(56.,44.,b)
  restored_lens=b<=0.
 # Center-fixed first-person composition. The player pulls the camera around
 # the window instead of moving a free HUD cursor across a stationary room.
 var held:=Basis.looking_at(Vector3(-.40,.12,-1.).normalized(),Vector3.UP)*Basis(Vector3.FORWARD,.30)
 var raised:=Basis(Vector3.RIGHT,.063)*Basis(Vector3.FORWARD,.013)
 model.basis=held.slerp(raised,b)*Basis(Vector3.FORWARD,-.061*sin(PI*b))
 var scalar:=.73
 var anchor:=Vector3(0.,.066,-.533)
 var co:=Vector3(0.,-.001,-.625)-raised*(scalar*anchor)
 var kick:=sin(pulse*PI*.58)*pulse
 model.position=Vector3(.25,-.155,-.49).lerp(co,b)+Vector3(-.018,-.012,0.)*sin(b*PI)+Vector3(0.,kick*.009,kick*.024)
 model.scale=Vector3.ONE*scalar
 var screen:Vector2=t.camera.unproject_position(model.to_global(anchor))
 bead=screen*size/Vector2(t.viewport.size)
 mark=bead

func puff(center:Vector2,radius:float,col:Color,phase:float)->void:
 var ring:=PackedVector2Array()
 for i in 12:
  var a:=TAU*i/12.
  ring.append(center+Vector2.from_angle(a)*radius*(.86+.14*sin(3.*a+phase)+.08*cos(5.*a-phase)))
 draw_colored_polygon(ring,col)

func veil(at:Vector2,r:Vector2,tint:Color)->void:
 draw_texture_rect(smoke,Rect2(at-r,r*2.),false,tint)

func _draw()->void:
 if not is_instance_valid(model) or not t.night.outside or effect_age>=1.15:return
 var u:=effect_age
 var tip:Vector2=t.camera.unproject_position(model.to_global(Vector3(0.,.08,-.64)))*size/Vector2(t.viewport.size)
 if u<.135:
  var k:=1.-u/.135
  var poly:=PackedVector2Array()
  for i in 22:
   var a:=TAU*i/22.+.13
   var r:float=(15.+26.*(.5+.5*cos(17.*a))) if i%2==0 else 7.
   poly.append(tip+Vector2(cos(a),sin(a)*.74)*r*(.58+.42*k))
  draw_colored_polygon(poly,Color(1.,.55,.19,.88*k));puff(tip,10.*k+2.,Color(1.,.91,.68,.94*k),1.)
 # Expanding wisps follow the viewmodel and lose opacity. No full-screen whiteout.
 if u<.66:
  for i in 6:
   var a:=float(i)*2.399
   var pos:=tip+Vector2(cos(a)*u*(24.+4*i),-u*(35.+5*i)+sin(a)*u*13.)
   veil(pos,Vector2(9.+u*(24.+4*i),7.+u*(19.+3*i)),Color(.87,.86,.81,.24*(1.-u/.66)))
 if effect_hit and not t.camera.is_position_behind(effect_point):
  var center:Vector2=t.camera.unproject_position(effect_point)*size/Vector2(t.viewport.size)
  # Sparse bright frozen grains, dark dust core, then soft backlit spreading cloud.
  if u<.62:
   var e:=u/.62
   for i in 9:
    var a:=2.399*i+.24
    var ray:=Vector2(cos(a),sin(a)*.72)
    var pos:=center+ray*(7.+34.*e*(.71+.29*sin(i*1.77)))+Vector2(-7.*e,-11.*e*e)
    veil(pos,Vector2(6.+13.*e,5.+10.*e),Color(.82,.79,.71,.42*(1.-e)))
   for i in 24:
    var a:=TAU*float(i)/24.+.24*sin(i)
    var d:=Vector2(cos(a),sin(a)*.85)*(.72+.28*cos(i*2.7))
    var pos:=center+d*(5.+u*128.)+Vector2.DOWN*u*u*87.
    draw_line(pos,pos+d*(3.1-1.6*e),Color(1.,.95,.81,.94*(1.-e*e)),1.8,true)
    if i%4==0:draw_circle(pos,1.8*(1.-e)+.5,Color(1.,.98,.91,.85*(1.-e)))
  if u>.38:
   var landing:Vector2=t.camera.unproject_position(floor_impact)*size/Vector2(t.viewport.size)
   var v:=u-.38
   for i in 6:
    var side:=1. if i%2==0 else -1.
    veil(landing+Vector2(side*v*(20.+6.*i),-v*(9.+2*i)),Vector2(7.+18.*v,4.+10.*v),Color(.81,.75,.62,.34*maxf(0.,1.-v/.77)))
