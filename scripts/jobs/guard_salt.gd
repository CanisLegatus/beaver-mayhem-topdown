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
var restored_lens:=true
var mark:=Vector2(480,212)
var bead:=Vector2(480,212)
var seed_phase:=0.
const REACTIONS=[preload("res://assets/jobs/guard/salt_yelp.res"),preload("res://assets/jobs/guard/salt_cry_b.res"),preload("res://assets/jobs/guard/salt_cry_c.res")]
var last_take:=-1
var effect_age:=2.
var effect_hit:=false
var effect_surface:=false
var effect_actor:Node3D
var effect_point:=Vector3.ZERO
var floor_impact:=Vector3.ZERO
var smoke:GradientTexture2D
var spill:OmniLight3D
var report:AudioStreamPlayer
var voice:AudioStreamPlayer3D
func setup(owner_table):
 t=owner_table
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 clip_contents=true
 smoke=GradientTexture2D.new();smoke.width=64;smoke.height=64
 smoke.fill=GradientTexture2D.FILL_RADIAL;smoke.fill_from=Vector2(.5,.5);smoke.fill_to=Vector2(1.,.5)
 var fade:=Gradient.new();fade.offsets=PackedFloat32Array([0.,.26,.59,1.]);fade.colors=PackedColorArray([Color.WHITE,Color(1.,1.,1.,.84),Color(1.,1.,1.,.36),Color(1.,1.,1.,0.)]);smoke.gradient=fade
 spill=OmniLight3D.new();spill.light_color=Color("#ffcc83");spill.omni_range=3.0;spill.shadow_enabled=false;t.camera.add_child(spill);spill.position=Vector3(0,.01,-.8);spill.hide()
 position=t.table_hit.position;size=t.table_hit.size
 model=PROP.instantiate();t.camera.add_child(model);model.hide()
 animator=model.get_node("Performance");animator.play("rest")
 trimlight=OmniLight3D.new();trimlight.light_color=Color("#ffe6c3");trimlight.light_energy=1.15
 trimlight.omni_range=1.5;trimlight.light_cull_mask=16;t.camera.add_child(trimlight)
 trimlight.position=Vector3(-.26,.19,-.30)
 toggle=t._button("Ружьё",Rect2(253,488,189,48),switch_aim)
 fire=t._button("Выстрел",Rect2(756,488,186,48),shoot,true)
 report=AudioStreamPlayer.new();report.bus=&"SFX";add_child(report)
 voice=AudioStreamPlayer3D.new();voice.bus=&"SFX";voice.unit_size=3.;voice.max_distance=38.;t.space.add_child(voice)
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
 return not t.night.finished and not t.checkin_waiting() and not t._guard_asleep() and not t.view_in_motion and rounds_left()>0 and float(t.night.seconds)>=float(t.night.get("reload_until",0.0))

func rounds_left()->int:
 return int(t.supply_stock.get("ammo",20))

func switch_aim()->void:
 if aimed:leave();return
 if t.night.finished or t.checkin_waiting() or t.view_in_motion or t._guard_asleep():return
 if t.has_method("release_flashlight"):t.release_flashlight()
 aimed=true;lower_left=0.;age=0.;restored_lens=false
 animator.clear_queue();animator.play("raise",.07);animator.queue("settle")
 seed_phase=fposmod(float(t.night.seed)*.37+float(t.night.index)*.78,TAU)
 t._set_notice("Ружьё готово. Свайп — обзор.",t.PAPER)
 refresh()

func leave()->void:
 if not aimed:return
 reloading_visual=false;animator.speed_scale=1.0
 lower_left=maxf(.02,animator.get_animation("lower").length)
 animator.clear_queue();animator.play("lower",.08);animator.queue("rest")
 aimed=false

func refresh()->void:
 if not is_instance_valid(toggle):return
 var active:bool=not t.night.finished and not t.checkin_waiting()
 if not is_instance_valid(t.head_look):toggle.visible=active
 toggle.disabled=t.view_in_motion
 toggle.text="Убрать ружьё" if aimed else "Ружьё"
 toggle.tooltip_text=toggle.text
 if not is_instance_valid(t.head_look):fire.visible=aimed and active
 fire.disabled=not ready_round() or blend<.86
 fire.text="Выстрел · %d"%rounds_left() if ready_round() else "Пусто · 0" if rounds_left()==0 else "Перезарядка…"
 fire.tooltip_text=fire.text

func take_input(_event:InputEvent)->bool:
 # Movement and aiming share the same two-finger head/body controller.
 return false

static func _ray_distance(origin:Vector3,direction:Vector3,node:Node3D,small:=false)->float:
 # Fictional gameplay body proxy, no real-world ballistic parameters.
 # The narrow hull follows the actual animated visitor, including crouching.
 var radii:=Vector3(.28,.25,.28) if small else Vector3(.34,.58,.34)
 var center:=node.global_position+Vector3.UP*(.20 if small else .94)
 var d:=direction/radii
 var rel:=(origin-center)/radii
 var bb:=rel.dot(d)
 var disc:=bb*bb-d.length_squared()*(rel.length_squared()-1.)
 if disc<0.:return INF
 var distance:=(-bb-sqrt(disc))/d.length_squared()
 return distance if distance>.08 else INF

func _cast_sight(origin:Vector3,direction:Vector3)->Dictionary:
 var trace:=PhysicsRayQueryParameters3D.create(origin,origin+direction*70.,1<<25)
 trace.hit_back_faces=true
 var except:Array[RID]=[]
 for _count in 4:
  trace.exclude=except
  var cover:Dictionary=t.space.get_world_3d().direct_space_state.intersect_ray(trace)
  if cover.is_empty():return cover
  var wall:Node=cover.collider.get_parent()
  # Colliders for translucent leaves of the already-open casement remain
  # useful to block walking, but the open view is not a solid plywood wall.
  if wall!=null and String(wall.name).begins_with("OpenGlassSash"):
   except.append(cover.rid)
   continue
  return cover
 return {}

func _possible_targets()->Array[Dictionary]:
 var actors:Array[Dictionary]=[]
 if Watch.active(t.night) and is_instance_valid(t.yard.thief) and t.yard.thief.is_visible_in_tree():
  actors.append({"actor":t.yard.thief})
 if Radio.active(t.night) and is_instance_valid(t.radio_cast):
  for row:Dictionary in t.night.radio.actors:
   if not Watch.active(row.watch):continue
   var actor:Node3D=t.radio_cast.body(row.id)
   if is_instance_valid(actor) and actor.is_visible_in_tree():actors.append({"actor":actor,"row":row})
 if is_instance_valid(t.raccoons):
  for i in t.raccoons.actors.size():
   var source:Dictionary=t.raccoons.state.actors[i];var node:Node3D=t.raccoons.actors[i].node
   if node.is_visible_in_tree() and source.phase not in ["gone","waiting"] and not source.get("permanent_retreat",false):
    actors.append({"actor":node,"raccoon":i})
 return actors

func _target_in_sight(origin:Vector3,direction:Vector3,distance:float)->Dictionary:
 var best:Dictionary={}
 for row:Dictionary in _possible_targets():
  var actor:Node3D=row.actor
  var reach:=_ray_distance(origin,direction,actor,row.has("raccoon"))
  if reach<distance:
   distance=reach
   best={"actor":actor,"distance":reach,"row":row.get("row",{})}
   if row.has("raccoon"):best.raccoon=row.raccoon
 return best

func wave_target()->Dictionary:
 if not is_instance_valid(t.radio_cast):return {}
 return t.radio_cast.target(t.night,t.camera,size,bead)

func target()->Vector2:
 var chosen:=wave_target()
 if not chosen.is_empty():return chosen.screen
 var actor:Node3D=t.yard.thief
 return t.camera.unproject_position(actor.global_position+Vector3.UP*.94)*size/Vector2(t.viewport.size)

func _warn_nearby_raiders(origin:Vector3,hit_actor:Node3D)->void:
 # Noise from the real report can startle the rest of the present cast.
 # This never registers a hit, consumes a bag or awards an interception:
 # actors already carrying sprint, approaching ones flee if startled.
 for row:Dictionary in _possible_targets():
  var actor:Node3D=row.actor
  if not row.has("raccoon") and actor!=hit_actor and origin.distance_squared_to(actor.global_position)<24.*24.:
   _settle_shot(row,false)

func shoot()->void:
 if not aimed or blend<.86 or not ready_round():return
 var origin:Vector3=t.camera.global_position
 var pixel:=bead*Vector2(t.viewport.size)/size
 var direction:Vector3=t.camera.project_ray_normal(pixel)
 var cover:=_cast_sight(origin,direction)
 var wall_dist:float=70. if cover.is_empty() else origin.distance_to(cover.position)
 var chosen:=_target_in_sight(origin,direction,wall_dist)
 effect_actor=null;effect_hit=not chosen.is_empty();effect_surface=not cover.is_empty() and not effect_hit
 effect_point=cover.get("position",origin+direction*70.)
 if effect_hit:
  effect_actor=chosen.actor
  effect_point=origin+direction*float(chosen.distance)
  _settle_shot(chosen,true)
 _warn_nearby_raiders(origin,effect_actor)
 if is_instance_valid(t.raccoons):t.raccoons.frighten(origin)
 t.night.reload_until=float(t.night.seconds)+Watch.RELOAD_S
 if not t.supply_stock.is_empty():
  t.supply_stock.ammo-=1
  t.supply.sync()
 pulse=1.;effect_age=0.
 spill.show();spill.light_energy=3.4;queue_redraw()
 animator.clear_queue();animator.play("response",.04)
 var length_s:=animator.get_animation("response").length+animator.get_animation("lower").length+animator.get_animation("raise").length
 animator.speed_scale=maxf(1.,length_s/Watch.RELOAD_S);reloading_visual=true
 animator.queue("lower");animator.queue("raise");animator.queue("settle")
 if is_instance_valid(t.supply):t.supply.play_prop("reload")
 if is_instance_valid(t.sound) and t.sound._available():
  report.play()
  if effect_hit and is_instance_valid(effect_actor) and not chosen.has("raccoon"):
   var take:=posmod(int(t.night.seed)+int(t.night.index),REACTIONS.size())
   if take==last_take:take=(take+1)%REACTIONS.size()
   last_take=take;voice.stream=REACTIONS[take];voice.global_position=effect_actor.global_position+Vector3.UP*1.14;voice.play()
 if effect_hit:t._set_notice("Енот испугался попадания и покидает двор." if chosen.has("raccoon") else "Попадание. Мешок остался во дворе.",t.AQUA)
 t.yard.observe(t.night,0.)
 if is_instance_valid(t.radio_cast):t.radio_cast.sync(t.night,0.)
 refresh()
 if is_instance_valid(t.head_look):t.head_look.refresh()

func _settle_shot(chosen:Dictionary,hit:bool)->void:
 if chosen.has("raccoon"):
  if hit and is_instance_valid(t.raccoons):t.raccoons.hit_raccoon(int(chosen.raccoon))
  return
 var wave:Dictionary=chosen.get("row",{})
 if not wave.is_empty():Radio.free_shot(t.night,wave,hit)
 elif Watch.free_shot(t.night,hit):t.night["salt_used"]=t.night.index

func _process(dt):
 if t==null:return
 if reloading_visual and animator.current_animation=="settle":
  reloading_visual=false;animator.speed_scale=1.0
 if effect_age<1.15:
  if effect_age<=.38 and effect_age+dt>.38 and is_instance_valid(effect_actor):
   floor_impact=effect_actor.global_position;floor_impact.y=t.yard.global_position.y+.06
  effect_age+=dt;spill.light_energy=3.4*pow(maxf(0.,1.-effect_age/.11),2.);spill.visible=effect_age<.11;queue_redraw()
 if t.night.finished or t._guard_asleep():leave()
 if not is_visible_in_tree() or not t.is_visible_in_tree():
  report.stop();voice.stop();return
 if t.view_in_motion:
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
  var original:Transform3D=t.camera.transform
  var standing:bool=is_instance_valid(t.head_look) and is_instance_valid(t.head_look.walk) and t.head_look.walk.active
  var idle_fov:=65. if standing else 56.
  # Render after the free head/body controller, preserving its actual
  # position and yaw. Only the small radial sight sway changes with aim.
  var eye:=original
  eye.basis=eye.basis*Basis(Vector3.UP,-wobble.x*b)*Basis(Vector3.RIGHT,-wobble.y*b)
  t.camera.transform=eye;t.camera.fov=lerpf(idle_fov,44.,b)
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
 if aimed:refresh()

func puff(center:Vector2,radius:float,col:Color,phase:float)->void:
 var ring:=PackedVector2Array()
 for i in 12:
  var a:=TAU*i/12.
  ring.append(center+Vector2.from_angle(a)*radius*(.86+.14*sin(3.*a+phase)+.08*cos(5.*a-phase)))
 draw_colored_polygon(ring,col)

func veil(at:Vector2,r:Vector2,tint:Color)->void:
 draw_texture_rect(smoke,Rect2(at-r,r*2.),false,tint)

func _draw()->void:
 if not is_instance_valid(model) or effect_age>=1.15:return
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
 if (effect_hit or effect_surface) and not t.camera.is_position_behind(effect_point):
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
  if effect_hit and is_instance_valid(effect_actor) and u>.38:
   var landing:Vector2=t.camera.unproject_position(floor_impact)*size/Vector2(t.viewport.size)
   var v:=u-.38
   for i in 6:
    var side:=1. if i%2==0 else -1.
    veil(landing+Vector2(side*v*(20.+6.*i),-v*(9.+2*i)),Vector2(7.+18.*v,4.+10.*v),Color(.81,.75,.62,.34*maxf(0.,1.-v/.77)))
