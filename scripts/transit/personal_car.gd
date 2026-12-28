extends CharacterBody2D
## One owned vehicle in the metropolis prototype. It is not a fleet asset,
## never registers with traffic and the collision mask is only static world.
const Lamps=preload("res://scripts/transit/street_lamps.gd")
const Controls=preload("res://scripts/transit/personal_car_hud.gd")
const PARK_LAYOUT=preload("res://scripts/home/residence_atlas.gd").ID
const BODY_WIDTH:=56.0
const BODY_LENGTH:=124.0
const CAR_FRAME:=Rect2(103,14,177,354)
# R7 brake/tire/camera normalization speed, deliberately fixed so changing
# a motor's terminal speed does not alter what the same corner feels like.
const HANDLING_REFERENCE_SPEED:=831.8181818182
# [tractive acceleration, rolling coefficient, aero coefficient]. Acceleration
# units are world units/s²; resistance uses v/1000 to keep coefficients legible.
# Ordered: owned pickup; ambient skins 0–4; service skins 5–7.
const POWER_PROFILES:=[
 Vector3(205.,36.,169.),
 Vector3(184.,32.,182.), Vector3(195.,35.,167.),
 Vector3(218.,31.,153.), Vector3(201.,34.,181.),
 Vector3(179.,43.,169.),
 Vector3(208.,40.,162.), Vector3(195.,41.,175.), Vector3(232.,30.,151.)
]
const DASH_KMH:=3.6*5.7/BODY_LENGTH # Relative visual scale of the 5.7 m pickup.
const HP:=100.0
const Motion=preload("res://scripts/transit/road_dynamics.gd")
const SERVICE_BRAKE:=208.0
const COAST:=25.0
const MAX_REVERSE:=110.0
const SWITCH_DELAY:=.55
const HIT_DEADZONE:=126.0
const HARD_HIT:=580.0
const HIT_COOLDOWN:=.38
const ENTER_DISTANCE:=104.0
const EXIT_SPEED:=38.0
const WRECK_DISTANCE:=1370.0
const UNSET:=Vector2(INF,INF)

var game
var hud:Control
var picture:Texture2D
var shape:CollisionShape2D
var engine:AudioStreamPlayer
var chassis:Node2D
var park_position:=UNSET
var park_yaw:=0.0
var address:=""
var driving:=false
var wrecked:=false
var hp:=HP
var speed:=0.0
var brake_lamps:=false
var _lamp_level:=-1
var impact_lock:=0.0
var impact_power:=0.0
var impact_normal:=Vector2.ZERO
var smoke_clock:=0.0
var reverse_delay:=0.0
var saved:Dictionary={}
var collision_count:=0
# One bounded arcade controller; no extra dynamic wheels or per-traffic tick.
var steering_angle:=0.
var lateral_speed:=0.
var wheelbase:=79.
var last_speed:=0.
var camera_lead:=Vector2.ZERO
var last_heading:=0.
var ride_dimensions:=Vector2(BODY_WIDTH,BODY_LENGTH)
var drive_effort:=0.
var _power_profile:=Vector3(205.,36.,169.)
var _terminal_speed:=1000.0
var power_slide:=0.
var contact_drift:=Vector2.ZERO
const MAX_CAMERA_LEAD:=90.
var _foot_layer:=2
var _boarding_ground:=UNSET

func setup(owner,snapshot:Variant={})->void:
 game=owner
 name="PersonalCar"
 motion_mode=MOTION_MODE_FLOATING
 collision_layer=0
 collision_mask=1
 safe_margin=.3
 shape=CollisionShape2D.new()
 shape.rotation=PI*.5;_configure_hull(Vector2(BODY_WIDTH,BODY_LENGTH));add_child(shape)
 chassis=Node2D.new();chassis.rotation=PI*.5;chassis.draw.connect(_paint);add_child(chassis)
 picture=game.assets.get_texture("cybertruck")
 if snapshot is Dictionary:saved=snapshot
 hud=Controls.new();game.view.add_child(hud);hud.setup(self)
 hide()
 if DisplayServer.get_name()!="headless":
  var loop=load("res://assets/audio/street/engine.ogg").duplicate()
  loop.loop=true
  engine=AudioStreamPlayer.new();engine.stream=loop;engine.bus="SFX";engine.volume_db=-20.;add_child(engine)

func set_power_profile(index:int)->void:
 _power_profile=POWER_PROFILES[clampi(index+1,0,POWER_PROFILES.size()-1)]
 # Positive root of drive = a*v + b*v². Used for instrumentation only;
 # the integrator below actually approaches it via the force balance.
 var q:Vector3=_power_profile
 _terminal_speed=1000.*(sqrt(q.y*q.y+4.*q.z*q.x)-q.y)/(2.*q.z)

func top_speed()->float:return _terminal_speed

func _configure_hull(dim:Vector2)->void:
 # Eight-point hull from the visible top-view silhouette, with bumper corners
 # cut back. Shape local axis stays upright (chassis orientation is +PI/2).
 ride_dimensions=dim
 wheelbase=dim.y*.637
 var w:=dim.x*.5-2.
 var h:=dim.y*.5-2.
 var hull:=ConvexPolygonShape2D.new()
 hull.points=PackedVector2Array([Vector2(-w*.54,-h),Vector2(w*.54,-h),Vector2(w,-h*.64),Vector2(w,h*.72),Vector2(w*.64,h),Vector2(-w*.64,h),Vector2(-w,h*.72),Vector2(-w,-h*.64)])
 shape.shape=hull

func _reset_dynamics()->void:
 steering_angle=0.;lateral_speed=0.;drive_effort=0.;power_slide=0.;contact_drift=Vector2.ZERO;last_speed=speed;last_heading=rotation;camera_lead=Vector2.ZERO

func _exit_tree()->void:
 if is_instance_valid(hud):hud.queue_free()

func snapshot()->Dictionary:
 if not park_position.is_finite() or address.is_empty():return {}
 return {"address":address,"park":park_position,"park_yaw":park_yaw,"at":position,"yaw":rotation,"hp":hp,"wrecked":wrecked,"driving":driving,"exit_hint":_boarding_ground}

func eligible()->bool:
 return is_instance_valid(game.player) and not game.residence_id.is_empty() and not game.level.home_site.is_empty()

func can_board()->bool:
 if not eligible() or not visible or wrecked or driving or game.mode!="playing" or game.player.dead or game.inventory.reviving>0.:return false
 var p:Vector2=game.player.position
 return p.distance_squared_to(position)<ENTER_DISTANCE*ENTER_DISTANCE and game.line_clear(p,position,true)

func toggle()->void:
 if driving:
  leave()
 elif can_board():
  _mount()

func is_driving()->bool:return driving

func _mount()->void:
 if game.player.position.distance_squared_to(position)>25.*25.:_boarding_ground=game.player.position
 driving=true;speed=0.;_reset_dynamics();game.controls.reset();game.player.locomotion.stop_dodge()
 game.player.impacts.velocity=Vector2.ZERO;game.player.velocity=Vector2.ZERO;game.player.position=position
 # The driver is not a pedestrian for other vehicles' contact sweeps;
 # the standard actor hurtbox and combat reactions remain in place.
 _foot_layer=game.player.collision_layer
 game.player.collision_layer=_foot_layer & ~2
 chassis.queue_redraw()
 game._cancel_hud_gestures();game.player.set_pedestrian_art_visible(false)
 game.sound.play_sfx("door")
 if is_instance_valid(engine) and not game.sound.muted:engine.play()
 game.update_hud()

func leave()->void:
 if absf(speed)>EXIT_SPEED:
  hud.message("Сначала остановитесь")
  return
 var heading:=Vector2.RIGHT.rotated(rotation)
 var shoulder:=heading.orthogonal()
 # Parked in a tight bay? The same clear point we stepped in from is
 # preferable to inventing a wider sideways jump through foliage or walls.
 if _boarding_ground.is_finite() and _boarding_ground.distance_squared_to(position)<ENTER_DISTANCE*ENTER_DISTANCE and _clear_exit(_boarding_ground):
  _unmount(_boarding_ground);game.sound.play_sfx("door");return
 for offset:Vector2 in [shoulder*57.,-shoulder*57.,shoulder*73.,-shoulder*73.,-heading*85.,heading*85.,-heading*41.+shoulder*54.,-heading*41.-shoulder*54.,heading*41.+shoulder*54.,heading*41.-shoulder*54.]:
  var exit_at:=position+offset
  if not _clear_exit(exit_at):continue
  _unmount(exit_at)
  game.sound.play_sfx("door")
  return
 hud.message("Здесь выход перекрыт")

func _clear_exit(at:Vector2)->bool:
 return not game.level.blocked(at,18.) and game.line_clear(position,at,true)

func exit_for_death()->void:
 if driving:_unmount(position)

func _unmount(at:Vector2)->void:
 driving=false;speed=0.;velocity=Vector2.ZERO;_reset_dynamics()
 game.player.position=at;game.player.velocity=Vector2.ZERO;game.player.motion_velocity=Vector2.ZERO
 game.player.z_index=int(at.y/64.)+20
 if not game.player.dead:game.player.collision_layer=_foot_layer
 chassis.queue_redraw()
 game._cancel_hud_gestures();game.player.set_pedestrian_art_visible(true)
 game.controls.reset();game.camera.offset=Vector2.ZERO
 if is_instance_valid(engine):engine.stop()
 if is_instance_valid(hud):hud.clear_holds()
 game.update_hud()

func consume(event:InputEvent)->bool:
 if not is_instance_valid(hud) or game.mode!="playing":return false
 if event is InputEventKey:
  if driving and event.pressed and not event.echo and event.keycode==KEY_M:
   hud.clear_holds();game.view.toggle_map();return true
  if event.pressed and not event.echo and event.keycode==KEY_E and (driving or can_board()):
   toggle();return true
  return driving and event.keycode not in [KEY_ESCAPE,KEY_F5,KEY_F9]
 if hud.consume(event):return true
 return driving and (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventMouseMotion)

func _physics_process(dt:float)->void:
 if not eligible() or game.mode!="playing" or game.player.dead:
  if is_instance_valid(engine) and engine.playing:engine.stop()
  return
 if address!=game.residence_id or not park_position.is_finite():
  if not _locate():return
 impact_lock=maxf(0.,impact_lock-dt)
 if driving:
  _drive(dt)
 elif wrecked:
  if _away_from_wreck():
   _replace()
  elif position.distance_squared_to(game.player.position)<680.*680.:
   smoke_clock-=dt
   if smoke_clock<=0.:
    smoke_clock=.18
    game.smoke(position+Vector2.RIGHT.rotated(rotation)*33.)
 if visible:z_index=int((position.y+12.)/64.)+20
 var lamp_now:=Lamps.level(Lamps.night_strength(game)) if driving and not wrecked else 0
 if lamp_now!=_lamp_level:
  _lamp_level=lamp_now;chassis.queue_redraw()

func _locate()->bool:
 var site:Dictionary=game.level.home_site
 if _valid_snapshot(saved,site) and Rect2(Vector2.ZERO,Vector2.ONE*game.level.model.world_size()).has_point(saved.at):
  address=game.residence_id;park_position=saved.park;park_yaw=saved.park_yaw
  position=saved.at;rotation=saved.yaw;hp=saved.hp;wrecked=saved.wrecked
  var reboard:bool=saved.driving and not wrecked and game.player.position.distance_squared_to(position)<64.
  var hint:Variant=saved.get("exit_hint",UNSET)
  _boarding_ground=hint if hint is Vector2 else UNSET
  saved={};show();chassis.queue_redraw()
  if reboard:_mount()
  return true
 # Continue from an older slot may begin far from the address, where its
 # physics ring is absent. Make no speculative placement on an unloaded lot.
 if not game.level.loaded.has(site.cell):return false
 var slot:=find_home_parking(game.level,site)
 if slot.is_empty():return false
 address=game.residence_id;park_position=slot.position;park_yaw=slot.yaw
 _replace()
 return true

static func _valid_snapshot(row:Dictionary,site:Dictionary)->bool:
 if row.get("address","")!=site.get("id","") or not row.get("park") is Vector2 or not row.get("at") is Vector2:return false
 if not row.park.is_finite() or not row.at.is_finite() or row.park.distance_squared_to(site.door)>420.*420.:return false
 if not (row.get("hp") is float or row.get("hp") is int) or not is_finite(float(row.hp)) or float(row.hp)<0. or float(row.hp)>HP:return false
 if not (row.get("yaw") is float or row.get("yaw") is int) or not is_finite(float(row.yaw)):return false
 if not (row.get("park_yaw") is float or row.get("park_yaw") is int) or not is_finite(float(row.park_yaw)):return false
 return row.get("wrecked") is bool and row.get("driving") is bool and row.wrecked==(row.hp<=0.)

static func find_home_parking(level,site:Dictionary)->Dictionary:
 var door:Vector2=site.door
 var edge:Vector2=site.path
 if not edge.is_finite():return {}
 var access:=door.direction_to(edge)
 var parallel:=access.orthogonal()
 var roads:Array=level.model.country.nearby_segments(site.cell)
 for forward:float in [42.,72.,11.,-24.,100.,-58.]:
  for distance:float in [104.,133.,160.,189.,222.,254.]:
   for side:float in [1.,-1.]:
    var centre:=door+access*forward+parallel*(side*distance)
    var facing:=access
    if forward<16.:facing=parallel*side
    var intact:=true
    for axle:float in [-42.,0.,42.]:
     var contact:=centre+facing*axle
     # Radius covers the whole swept capsule (plus a generous pull-out
     # margin), including the walk from the real door to its road.
     if level.blocked(contact,32.) or Geometry2D.get_closest_point_to_segment(contact,door,edge).distance_squared_to(contact)<58.*58.:
      intact=false;break
     for road:Dictionary in roads:
      var curb:=Geometry2D.get_closest_point_to_segment(contact,road.a,road.b)
      var separation:float=float(road.width)*.5+34.
      if curb.distance_squared_to(contact)<separation*separation:
       intact=false;break
     if not intact:break
    if not intact:continue
    for near:Vector2 in [centre+facing*75.,centre-facing*75.]:
     if level.blocked(near,28.):intact=false
    if intact and not level.blocked(centre,18.):return {"position":centre,"yaw":facing.angle()}
 return {}

func _replace()->void:
 position=park_position;rotation=park_yaw;speed=0.;velocity=Vector2.ZERO;hp=HP;wrecked=false
 impact_lock=0.;impact_power=0.;brake_lamps=false;reverse_delay=0.;_boarding_ground=UNSET;_reset_dynamics()
 show();chassis.queue_redraw()

func _away_from_wreck()->bool:
 var origin:Vector2=game.player.position
 if position.distance_squared_to(origin)<WRECK_DISTANCE*WRECK_DISTANCE:return false
 return not game.visible_actor(position)

func _drive(dt:float)->void:
 var control:Vector3=hud.axes()
 advance(control.x,control.y,control.z,dt)

func advance(gas:float,brake:float,steer:float,dt:float)->void:
 if not driving or wrecked or not is_finite(dt) or dt<=0.:return
 gas=clampf(gas,0.,1.);brake=clampf(brake,0.,1.);steer=clampf(steer,-1.,1.)
 var dt_safe:=minf(dt,.10)
 if absf(speed-last_speed)>.05 or absf(wrapf(rotation-last_heading,-PI,PI))>.02:
  lateral_speed=0.;contact_drift=Vector2.ZERO;drive_effort=0.;power_slide=0.
 var was_rear_signal:=rear_brake_signal()
 var was_braking:=brake_lamps
 brake_lamps=brake>0.
 # Integrate control/trajectory at <=1/120 s; collision is swept once per
 # physics frame. Unlike the prior .04 cap, a 20 Hz frame does not lose time.
 var n:=clampi(ceili(dt_safe*120.-.0000001),1,12)
 var h:=dt_safe/n
 var heading:=rotation
 var step:=Vector2.ZERO
 var before:=Vector2.from_angle(rotation)*speed+contact_drift
 for i in n:
  var v0:=speed
  var slide_target:=smoothstep(100.,230.,absf(v0))*absf(steer) if gas>.5 and brake>.5 and v0>0. else 0.
  power_slide=move_toward(power_slide,slide_target,h*(5. if slide_target>power_slide else 3.8))
  var ratio:=clampf(absf(v0)/HANDLING_REFERENCE_SPEED,0.,1.)
  drive_effort=move_toward(drive_effort,gas if brake<=0. else 0.,h*(6. if gas>=drive_effort else 10.))
  if brake>0.:
   if v0>0.:
    # Gas + brake deliberately unloads the rear axle, not reverse gear.
    # Strong automatic service brake retains the ordinary slow-speed stop.
    var stopping:=lerpf(SERVICE_BRAKE,850.,pow(clampf(v0/HANDLING_REFERENCE_SPEED,0.,1.),.67))
    if gas>.5:stopping=lerpf(175.,245.,ratio)
    speed=move_toward(v0,0.,stopping*brake*h)
    if speed==0.:reverse_delay=SWITCH_DELAY
   else:
    if i==0 and not was_braking and v0==0.:reverse_delay=SWITCH_DELAY
    if reverse_delay>0.:reverse_delay=maxf(0.,reverse_delay-h)
    elif gas<=0.:speed=move_toward(v0,-MAX_REVERSE,h*145.*.65*brake)
  elif gas>0.:
   reverse_delay=0.
   if v0<0.:speed=move_toward(v0,0.,h*SERVICE_BRAKE*gas)
   else:
    var scaled:=v0*.001
    var resisting:=_power_profile.y*scaled+_power_profile.z*scaled*scaled
    speed=maxf(0.,v0+h*(_power_profile.x*drive_effort-resisting))
  else:
   reverse_delay=0.
   speed=move_toward(v0,0.,h*(COAST+18.*ratio*ratio))
  # Curved running costs momentum. It is not a straight-line speed cap;
  # sustained full-lock cornering naturally winds down to a tighter arc.
  if brake<=0.:
   var scrub:=65.*smoothstep(180.,560.,absf(v0))*absf(steer)*absf(steer)
   speed=move_toward(speed,0.,scrub*h)
  var v:=(v0+speed)*.5
  var lock_limit:=Motion.steer_limit(v,wheelbase,power_slide)
  var desired:=steer*lock_limit
  # The grip budget also applies while the speed is changing, not just
  # at the target. An old parking lock must never carry into fast motion.
  var w0:=clampf(steering_angle,-lock_limit,lock_limit)
  var rate:=Motion.steer_rate(v,w0,desired)
  steering_angle=move_toward(w0,desired,rate*h)
  var curvature:=tan((w0+steering_angle)*.5)/maxf(1.,wheelbase)
  var dy:=v*curvature*h
  # Only the small high-speed tire compliance is lagged. Geometric motion
  # of the midpoint is exact even when reversing or turning at parking speed.
  var high_speed:=smoothstep(140.,370.,absf(v))
  var load:=clampf(curvature*v*v/Motion.arcade_grip(v),-1.,1.)
  # At everyday speeds preserve planted rear-axle response. Near the upper
  # speed range, body yaw can lead the travel vector: a finite outward
  # slip that naturally decays on neutral steering or countersteer.
  var tire_side:=v*load*lerpf(.035,-.185,high_speed)*smoothstep(.15,.80,ratio)-v*steer*power_slide*.25
  lateral_speed=lerpf(lateral_speed,tire_side,1.-exp(-lerpf(8.,5.8,high_speed)*h))
  step+=Motion.center_step(heading,dy,v*h,wheelbase*.5)+Vector2.from_angle(heading+dy*.5).orthogonal()*lateral_speed*h
  step+=contact_drift*((1.-exp(-5.*h))/5.)
  contact_drift*=exp(-5.*h)
  heading+=dy
 velocity=step/dt_safe
 if step.length_squared()>.0000001:
  var collision:=move_and_collide(step)
  if collision!=null:
   _impact(collision,velocity if velocity.length_squared()>=before.length_squared() else before)
   if not driving:return
  # Check the swept hull at the destination, not a spin around its old
  # centre. The actual slide/impact remains handled by CharacterBody2D.
  if absf(heading-rotation)>.000001 and not test_move(Transform2D(heading,position),Vector2.ZERO,null,safe_margin,true):
   rotation=heading
 last_speed=speed;last_heading=rotation
 game.player.position=position;game.player.velocity=velocity;game.player.motion_velocity=velocity
 game.player.z_index=int(position.y/64.)+20
 var movement:=clampf(absf(speed)/top_speed(),0.,1.)
 if is_instance_valid(engine):
  if not engine.playing and not game.sound.muted:engine.play()
  engine.pitch_scale=lerpf(.72,1.58,movement)+gas*.08
  engine.volume_db=lerpf(-24.,-12.,movement)
 var wanted:=velocity.limit_length(HANDLING_REFERENCE_SPEED)*(.108)
 camera_lead=camera_lead.lerp(wanted.limit_length(MAX_CAMERA_LEAD),1.-exp(-3.2*dt_safe))
 var shake:=Vector2.ZERO
 if impact_power>.05:
  impact_power=move_toward(impact_power,0.,43.0*dt_safe)
  shake=impact_normal*impact_power*cos(impact_lock*42.)
 game.camera.offset=camera_lead+shake
 if was_rear_signal!=rear_brake_signal():chassis.queue_redraw()

func _impact(hit:KinematicCollision2D,before:Vector2)->void:
 var normal:=hit.get_normal()
 var strength:=maxf(0.,-before.dot(normal))
 if strength<3.:return
 # Preserve the longitudinal part of a glancing contact, while an impact
 # directly against the bumper still removes almost all forward momentum.
 var along:=before.slide(normal)
 var heading:=Vector2.RIGHT.rotated(rotation)
 var retained:=clampf(absf(along.dot(heading))/maxf(1.,absf(speed)),.10,.88)
 speed*=retained
 lateral_speed=clampf(along.dot(heading.orthogonal())*.42,-85.,85.)
 velocity=Vector2.ZERO
 if impact_lock>0. or strength<=HIT_DEADZONE:return
 collision_count+=1
 impact_lock=HIT_COOLDOWN
 impact_normal=normal
 var severity:=clampf((strength-HIT_DEADZONE)/(HARD_HIT-HIT_DEADZONE),0.,1.)
 hp=maxf(0.,hp-maxf(2.,lerpf(3.,57.,pow(severity,1.22))))
 impact_power=lerpf(5.,22.,severity)
 game.sound.play_sfx("home_impact" if severity>=.26 else "collision",hit.get_position())
 game.impact(hit.get_position())
 game.burst(hit.get_position(),Color("ffbb68"),roundi(5.+severity*17.))
 if hp<=0.:
  _destroy()
 else:chassis.queue_redraw()

func _destroy()->void:
 if wrecked:return
 wrecked=true;hp=0.;brake_lamps=false
 var blast:=position
 _unmount(blast)
 chassis.queue_redraw()
 game.explode(blast);game.sound.play_sfx("explosion",blast)
 game.burst(blast,Color("ff6745"),34)
 for i in 4:game.smoke(blast+Vector2(12.,0.).rotated(float(i)*PI*.5))
 game.set_meta("death_source","vehicle")
 # The same death and revival flow as every other lethal hit. The high
 # amount only avoids ordinary invulnerability frames between impacts.
 game.player.damage(100000)
 game.remove_meta("death_source")

func _paint()->void:
 var body:=Rect2(-BODY_WIDTH*.5,-BODY_LENGTH*.5,BODY_WIDTH,BODY_LENGTH)
 chassis.draw_style_box(_shadow(),Rect2(body.position+Vector2(-1.,1.),body.size+Vector2(10.,10.)))
 if picture:
  var metal:=Color("49443b") if wrecked else Color.WHITE.lerp(Color("f4b994"),(1.-hp/HP)*.47)
  chassis.draw_texture_rect_region(picture,body,CAR_FRAME,metal,false,true)
 if wrecked:
  chassis.draw_polyline(PackedVector2Array([Vector2(-13,-49),Vector2(-4,-29),Vector2(11,-35),Vector2(8,-16),Vector2(16,-9)]),Color("352a24"),4.,true)
  chassis.draw_circle(Vector2(8,-25),13.,Color(.78,.28,.066,.22),true,-1.,true)
  return
 if driving:_paint_active_lamps()

func rear_brake_signal()->bool:
 # The shared brake/reverse button is not a brake signal while reversing.
 return brake_lamps and speed>=-1.

func _paint_active_lamps()->void:
 if driving and not wrecked:
  Lamps.draw_lenses(chassis,ride_dimensions.x,ride_dimensions.y,Lamps.night_strength(game),rear_brake_signal())

func _shadow()->StyleBoxFlat:
 var s:=StyleBoxFlat.new();s.bg_color=Color(.012,.017,.024,.50);s.set_corner_radius_all(13);return s
