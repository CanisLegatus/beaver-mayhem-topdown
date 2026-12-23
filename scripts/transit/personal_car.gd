extends CharacterBody2D
## One owned vehicle in the metropolis prototype. It is not a fleet asset,
## never registers with traffic and the collision mask is only static world.
const Bus=preload("res://scripts/transit/bus_service.gd")
const Route=preload("res://scripts/transit/bus_surface.gd")
const Controls=preload("res://scripts/transit/personal_car_hud.gd")
const PARK_LAYOUT=preload("res://scripts/home/residence_atlas.gd").ID
const BODY_WIDTH:=56.0
const BODY_LENGTH:=124.0
const CAR_FRAME:=Rect2(103,14,177,354)
const MAX_SPEED:=Bus.SPEED*Bus.EXPERIMENT_SPEED_FACTOR/(1.0-Route.RAMP)
const DASH_KMH:=3.6*5.7/BODY_LENGTH # Relative visual scale of the 5.7 m pickup.
const HP:=100.0
const ACCEL:=385.0
const SERVICE_BRAKE:=970.0
const COAST:=161.0
const MAX_REVERSE:=190.0
const SWITCH_DELAY:=.34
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
const STEER_LOW:=.58
const STEER_HIGH:=.075
const STEER_RATE:=2.8
const SIDE_GRIP:=7.5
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
 steering_angle=0.;lateral_speed=0.;last_speed=speed;last_heading=rotation;camera_lead=Vector2.ZERO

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
 game._cancel_hud_gestures();game.player.set_pedestrian_art_visible(true)
 game.controls.reset();game.camera.offset=Vector2.ZERO
 if is_instance_valid(engine):engine.stop()
 if is_instance_valid(hud):hud.clear_holds()
 game.update_hud()

func consume(event:InputEvent)->bool:
 if not is_instance_valid(hud) or game.mode!="playing":return false
 if event is InputEventKey:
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
 # Continuous axle steering and bounded lateral velocity. External speed
 # assignments (theft, patrol contacts, tests) explicitly rebase scalar speed.
 if not driving or wrecked:return
 if absf(speed-last_speed)>0.05 or absf(wrapf(rotation-last_heading,-PI,PI))>.02:
  lateral_speed=0.
 var ratio:=clampf(absf(speed)/MAX_SPEED,0.,1.)
 var dt_safe:=minf(dt,.04)
 var direction:=Vector2.RIGHT.rotated(rotation)
 var previous_velocity:=direction*speed+direction.orthogonal()*lateral_speed
 var was_braking:=brake_lamps
 brake_lamps=brake>0.
 if gas>0. and brake<=0.:
  reverse_delay=0.
  var rate:=SERVICE_BRAKE if speed<0 else ACCEL*lerpf(1.,.52,ratio)
  speed=move_toward(speed,MAX_SPEED,dt_safe*rate*gas)
 elif brake>0.:
  if speed>1.0:
   speed=move_toward(speed,0.,dt_safe*SERVICE_BRAKE*brake)
   if speed<=1.:
    speed=0.;reverse_delay=SWITCH_DELAY
  else:
   if not was_braking:reverse_delay=SWITCH_DELAY
   reverse_delay=maxf(0.,reverse_delay-dt_safe)
   if reverse_delay<=0. and gas<=0.:speed=move_toward(speed,-MAX_REVERSE,dt_safe*ACCEL*.65*brake)
 else:
  reverse_delay=0.
  speed=move_toward(speed,0.,dt_safe*COAST)
 var new_ratio:=clampf(absf(speed)/MAX_SPEED,0.,1.)
 var desired_steer:=steer*lerpf(STEER_LOW,STEER_HIGH,pow(new_ratio,.55))
 steering_angle=move_toward(steering_angle,desired_steer,STEER_RATE*dt_safe)
 var yaw_rate:=speed*tan(steering_angle)/maxf(1.,wheelbase)
 # The midpoint of a bicycle does not follow its longitudinal axis exactly.
 # A damped side component captures that arc and lets inertia persist.
 var next_angle:=rotation+yaw_rate*dt_safe
 var turn_delta:=wrapf(next_angle-rotation,-PI,PI)
 var mid_heading:=Vector2.RIGHT.rotated(rotation+turn_delta*.5)
 var target_side:=speed*tan(steering_angle)*.5
 lateral_speed=lerpf(lateral_speed,target_side,1.-exp(-SIDE_GRIP*dt_safe))
 if absf(speed)<.12:lateral_speed=move_toward(lateral_speed,0.,dt_safe*COAST*2.)
 var next_velocity:=mid_heading*speed+mid_heading.orthogonal()*lateral_speed
 if absf(turn_delta)>.0001:
  var turned:=Transform2D(next_angle,position)
  if not test_move(turned,Vector2.ZERO,null,safe_margin,true):rotation=next_angle
  else:
   lateral_speed=0.;next_velocity=Vector2.RIGHT.rotated(rotation)*speed
 velocity=next_velocity
 if velocity.length_squared()>.0144:
  var collision:=move_and_collide(velocity*dt_safe)
  if collision!=null:
   _impact(collision,velocity if velocity.length_squared()>=previous_velocity.length_squared() else previous_velocity)
  if not driving:return
 last_speed=speed;last_heading=rotation
 game.player.position=position;game.player.velocity=velocity;game.player.motion_velocity=velocity
 game.player.z_index=int(position.y/64.)+20
 var movement:=clampf(absf(speed)/MAX_SPEED,0.,1.)
 if is_instance_valid(engine):
  if not engine.playing and not game.sound.muted:engine.play()
  engine.pitch_scale=lerpf(.72,1.58,movement)+gas*.08
  engine.volume_db=lerpf(-24.,-12.,movement)
 var wanted:=velocity.limit_length(MAX_SPEED)*(.108)
 camera_lead=camera_lead.lerp(wanted.limit_length(MAX_CAMERA_LEAD),1.-exp(-3.2*dt_safe))
 var shake:=Vector2.ZERO
 if impact_power>.05:
  impact_power=move_toward(impact_power,0.,43.0*dt_safe)
  shake=impact_normal*impact_power*cos(impact_lock*42.)
 game.camera.offset=camera_lead+shake
 if was_braking!=brake_lamps:chassis.queue_redraw()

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
 var lamp:=Color("ff7460") if brake_lamps else Color("af3433")
 chassis.draw_line(Vector2(-18.,58.),Vector2(18.,58.),lamp,2.1,true)
 chassis.draw_line(Vector2(-19.,-56.),Vector2(19.,-56.),Color("dee9e3"),2.4,true)

func _shadow()->StyleBoxFlat:
 var s:=StyleBoxFlat.new();s.bg_color=Color(.012,.017,.024,.50);s.set_corner_radius_all(13);return s
