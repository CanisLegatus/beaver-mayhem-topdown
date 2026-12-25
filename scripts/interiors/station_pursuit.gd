extends RefCounted
const LogFlight=preload("res://scripts/combat/fps_log.gd")
const OctantArt=preload("res://scripts/visual/octant_art.gd")
const DirectionalActor=preload("res://scripts/interiors/station_actor_view.gd")
## A visual proxy for each unique living street officer; health, death, faction
## and escalation all belong to that same strategic actor, not a station clone.
const MetroResponse=preload("res://scripts/interiors/metro_response.gd")
const Balance=preload("res://scripts/balance.gd")
const Contact=preload("res://scripts/combat/contact.gd")
const GATE:=Vector2(0,-6.96)
const Track=preload("res://scripts/transit/metro_double_track.gd")
const Direct=preload("res://scripts/transit/metro_direct_link.gd")
const Hall=preload("res://scripts/transit/metro_interchange.gd")
const LOCAL_ROLES={"beaver":"beaver","redneck":"lumberjack","spacex":"engineer","outcast":"outcast"}
const LIMIT:=6
const TRAIL_MAX:=512
var game
var station
var stop_id:=""
var rows:Dictionary={}
var trail:Array[Vector3]=[]
var origin:=0.
var button:Button
var last_stop:=""
var was_moving:=false
var visited_other:=false
var missed_departure:=0
var returned_crew:=0
var shots:=0
var hits:=0
var bolts:Array[Dictionary]=[]
var last_motion_domain:=""
var civilian_hits:=0
var station_response=MetroResponse.new()
var classes=preload("res://scripts/interiors/metro_class_abilities.gd").new()

func mount(g,s)->void:
 game=g;station=s;stop_id=str(s.current_stop.id);origin=s.gallery.origin;last_stop=stop_id
 trail=[world_sample(GATE),world_sample(s.pose)]
 last_motion_domain="%s:%s"%[s.current_stop.id,int(s.moving)]
 button=Button.new();button.name="PursuitAction";button.text="Достать поленомёт"
 s.add_child(button);button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
 button.offset_left=-242.;button.offset_right=-12.;button.offset_top=70.;button.offset_bottom=118.
 button.hide();button.pressed.connect(_press)

func world_sample(p:Vector2)->Vector3:
 return Vector3(station.gallery.origin+p.x,Direct.elevation(p.y) if station.in_direct_link else station._rider_floor(p),p.y)

func local(p:Vector3)->Vector2:
 return Vector2(p.x-station.gallery.origin,p.z)

func departed()->bool:
 return not is_instance_valid(station)

func admit(actor)->bool:
 if not is_instance_valid(station) or departed() or visited_other or station.moving or rows.size()>=LIMIT:return false
 var id:=str(actor.strategic_id)
 if id.is_empty() or rows.has(id) or not game._door_jurisdiction(actor):return false
 var place:Vector3=trail[0]
 # No shortcut if the player's complete trail no longer reaches the entrance.
 if absf(place.x-origin-GATE.x)>.01 or absf(place.z-GATE.y)>.01:return false
 return _mount_row(actor,place,[])

func admit_detail(actor,place:Vector3,route:Array)->bool:
 if departed() or station.moving or rows.size()>=LIMIT or rows.has(str(actor.strategic_id)) or actor.faction!=_owner():return false
 return _mount_row(actor,place,route)

func report_hit(actor)->void:
 station_response.on_hit(self,actor)

func _mount_row(actor,place:Vector3,route:Array)->bool:
 var id:=str(actor.strategic_id)
 var sprite:Sprite3D=station._beaver(place+Vector3.UP*.80,0,station.root_3d)
 var role:String=LOCAL_ROLES.get(str(actor.faction),str(actor.kind))
 var tex:Texture2D=actor.outfit_texture
 if tex==null and is_instance_valid(actor.visual):tex=actor.visual.texture
 if tex==null and not actor.frames.is_empty():tex=actor.frames[0]
 if tex!=null:sprite.texture=tex
 sprite.modulate=Color.WHITE;sprite.pixel_size=1.65/maxf(1.,sprite.texture.get_height());sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 DirectionalActor.draw(sprite,role,Vector3.ZERO,Vector3.ZERO)
 sprite.set_meta("metro_role",role)
 sprite.name="Patrol_"+str(actor.get_instance_id());sprite.set_meta("strategic_id",id)
 var muzzle:=MeshInstance3D.new();muzzle.mesh=preload("res://assets/interior_combat/spark.res")
 muzzle.scale=Vector3.ONE*1.5;muzzle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sprite.add_child(muzzle);muzzle.position=Vector3(0.,-.31,.14);muzzle.hide()
 rows[id]={"muzzle":muzzle,"role":role,"class_stage":"","class_time":0.,"class_goal":Vector3.ZERO,"class_locked":false,"dodge_clock":2.7,"charge_clock":2.3,"stagger":0.,"flash":0.,"stride":0.,"actor":weakref(actor),"view":sprite,"heading":Vector3.ZERO,"p":place,"aboard":false,"service":"","ride":Vector3.ZERO,"return_wait":0.0,"walked":[place],"index":1,"cool":.85+rows.size()*.23,"wind":-1.,"target":Vector3.ZERO}
 if actor.has_meta("metro_detail"):rows[id]["metro_route"]=route
 return true

func sprite_world(row:Dictionary,relative:Vector3)->Vector3:
 return station.train.to_global(relative) if station.moving and row.aboard else relative

func take_return_paths()->Array:
 # Walk the *officer's* actual track backwards while the player is outside.
 # The original street actor cannot hit/be hit or be seen until the door.
 var result:Array=[]
 for row in rows.values():
  var back:=_return_record(row)
  if not back.is_empty():result.append(back)
 return result

func _return_record(row:Dictionary)->Dictionary:
 var actor=row.actor.get_ref()
 if row.has("metro_route") or not is_instance_valid(actor) or actor.dead:return {}
 var points:Array=row.walked.duplicate()
 if not row.aboard and not visited_other and points.back()!=row.p:points.append(row.p)
 if points.size()<2 and row.return_wait<=0.:return {}
 var back:Dictionary={"actor":weakref(actor),"path":points,"p":points.pop_back(),"wait":row.return_wait,"physics":actor.is_physics_processing(),"visible":actor.visible,"layer":actor.collision_layer,"mask":actor.collision_mask}
 actor.set_meta("inside_station_return",true);actor.hide();actor.velocity=Vector2.ZERO
 actor.set_physics_process(false);actor.collision_layer=0;actor.collision_mask=0
 return back

func _retire(id:String)->void:
 var row:Dictionary=rows[id]
 var back:=_return_record(row)
 if not back.is_empty():game.station_returns.append(back)
 station_response.release(game,id)
 row.view.queue_free();rows.erase(id)

static func step_returns(returns:Array,dt:float)->void:
 for i in range(returns.size()-1,-1,-1):
  var row:Dictionary=returns[i];var actor=row.actor.get_ref()
  if not is_instance_valid(actor) or actor.is_queued_for_deletion():returns.remove_at(i);continue
  if row.get("wait",0.)>0.:
   row.wait-=dt;continue
  var path:Array=row.path;var remaining:=2.1*minf(dt,.1)
  while remaining>0. and not path.is_empty():
   var pt:Vector3=path.back();var distance:float=row.p.distance_to(pt)
   if distance>remaining:row.p=row.p.move_toward(pt,remaining);remaining=0.
   else:row.p=pt;remaining-=distance;path.pop_back()
  if not path.is_empty():continue
  actor.remove_meta("inside_station_return");actor.visible=row.visible
  actor.collision_layer=row.layer;actor.collision_mask=row.mask;actor.set_physics_process(row.physics)
  returns.remove_at(i)

func clear()->void:
 classes.clear()
 _clear_bolts()
 station_response.clear(game)
 for row in rows.values():
  if is_instance_valid(row.view):row.view.queue_free()
 rows.clear();trail.clear()
 if is_instance_valid(button):button.queue_free()
 station=null;game=null

func _floor_at(p:Vector2,feet:float)->float:
 if station.has_direct_link and p.y>=Direct.TOP and p.y<=Direct.BOTTOM and Direct.in_x(p.x) and absf(Direct.elevation(p.y)-feet)<.50:return Direct.elevation(p.y)
 return station._floor(p)

func _clear_path(a:Vector3,b:Vector3,onboard:=false)->bool:
 var dist:=a.distance_to(b)
 if dist>13.:return false
 var count:=maxi(1,ceili(dist/.24))
 for i in range(1,count+1):
  var world:=a.lerp(b,float(i)/count)
  var p:=local(world)
  var hall:int=station.services_plan.hall if station.services_plan.enabled else 0
  if station.services_plan.enabled:
   var shift:=floori((p.x+Hall.MID)/Hall.STEP)
   p.x-=float(shift)*Hall.STEP;hall+=shift
   if hall<0 or hall>=station.services_plan.halls.size():return false
  if not station.pursuit_walkable(p,onboard,hall,world.y) or absf(_floor_at(p,world.y)-world.y)>.50:return false
 return true

func _owner()->String:
 var stop:Dictionary=station.current_stop
 var pos:Vector2=stop.get("street_entrance",stop.position)
 var world=game.strategy.state
 var t:Dictionary=world.territories.get(world.key(Vector2i(pos/800)),{})
 return str(t.get("owner",""))

func _attach_to_car(row:Dictionary)->void:
 var p:=Track.canonical(local(row.p),station.track_side)
 row.ride=Vector3(p.x,row.p.y-Track.DECK_Y,p.y-Track.NEAR_Z)
 row.aboard=true;row.service=str(station.run_id)
 row.view.reparent(station.train,false)
 row.view.show()
 row.view.position=row.ride+Vector3.UP*.825

func _from_car(row:Dictionary)->Vector3:
 var q:=Vector2(row.ride.x,row.ride.z+Track.NEAR_Z)
 var where:=Track.surface(q,station.track_side)
 return Vector3(station.gallery.origin+where.x,Track.DECK_Y,where.y)

func step(dt:float)->void:
 if game.player.dead or departed():
  _clear_bolts();classes.clear();return
 var domain:="%s:%s"%[station.current_stop.id,int(station.moving)]
 if domain!=last_motion_domain:
  _clear_bolts();station.feedback.clear_debris();last_motion_domain=domain
 _tick_bolts(dt)
 game.player.tick_room_player(dt,Vector2.ZERO,false,Callable())
 var moving:bool=station.moving
 var here:=str(station.current_stop.id)
 if moving and not was_moving:
  for id in rows.keys():
   if not rows[id].aboard:
    missed_departure+=1;_retire(str(id))
  if not game.indoor_entrance.is_empty():game.doorway_pursuit.cancel(str(game.indoor_entrance.id))
  game.strategy.state.response_door=Vector2.INF
  visited_other=true;trail.clear()
 if here!=last_stop:
  trail.clear();last_stop=here
 was_moving=moving
 var target:=world_sample(station.pose)
 if not moving:
  if trail.is_empty():trail.append(target)
  elif trail.back().distance_to(target)>.24 and trail.back().distance_to(target)<1.9:trail.append(target)
  if trail.size()>TRAIL_MAX:
   trail.pop_front()
   for row in rows.values():row.index=maxi(0,int(row.index)-1)
 var authority:=_owner()
 station_response.step(self,dt)
 classes.step(self,dt,moving,target)
 for id in rows.keys():
  var row:Dictionary=rows[id];var actor=row.actor.get_ref()
  var detail:bool=row.has("metro_route")
  if not is_instance_valid(actor) or actor.dead or actor.hp<=0 or (not detail and not game._door_jurisdiction(actor)):
   _retire(str(id));continue
  if detail and not game.strategy.state.civic_law.metro_alert(actor.faction):
   # Remove the contact immediately, but never make it vanish visibly.
   row.wind=-1.;row.muzzle.hide();row.view.modulate=Color.WHITE
   var eye:Vector3=row.view.global_position
   if not station.camera.is_position_in_frustum(eye):_retire(str(id))
   continue
  if moving and row.aboard:row.return_wait+=dt
  var lawful:bool=authority==actor.faction
  if row.aboard:
   if not station.boarding and not moving and row.service!=str(station.run_id):
    # The scheduler replaced an empty departing consist. Do not copy
    # a rider to a different train that merely uses the same scene host.
    _retire(str(id));continue
   if not moving:row.p=_from_car(row)
   if not lawful:
    row.wind=-1.;row.muzzle.hide();row.view.modulate=Color.WHITE
    # Stay on the same returning service, never follow onto a foreign platform.
    continue
  elif moving:continue
  var p:Vector3=row.p;var seek:=p
  if moving and row.aboard:
   p=row.ride
   var q:=Track.canonical(station.pose,station.track_side)
   target=Vector3(q.x,0.,q.y-Track.NEAR_Z)
  else:target=world_sample(station.pose)
  var d:=p.distance_to(target)
  var path_ok:=false
  if moving:
   path_ok=_cabin_path(p,target)
  else:path_ok=_clear_path(p,target,row.aboard)
  var viewable:bool=lawful and d<11. and path_ok
  if moving:
   if viewable and d>3.1:seek=target
  else:
   if viewable and (d>3.1 or station.boarding!=row.aboard):seek=target
   elif detail and not row.metro_route.is_empty():
    if p.distance_to(row.metro_route[0])<.18:row.metro_route.pop_front()
    if not row.metro_route.is_empty() and _clear_path(p,row.metro_route[0],row.aboard):seek=row.metro_route[0]
   elif not viewable:
    # Observe the actual most recent traversable breadcrumb, never backtrack
    # to an old entrance when the player rounds a corner.
    for i in range(trail.size()-1,-1,-1):
     var mark:Vector3=trail[i]
     if p.distance_to(mark)<.12:break
     if p.distance_to(mark)<2.5 and _clear_path(p,mark,row.aboard):
      seek=mark;break
  row.stagger=maxf(0.,row.stagger-dt)
  actor.shield_time=maxf(0.,actor.shield_time-dt)
  seek=classes.plan(self,row,actor,p,target,seek,dt,lawful and not moving and not row.aboard,viewable)
  var pace:=5.8 if row.class_stage=="rush" else 4.7 if row.class_stage=="sidestep" else 3.25 if detail else 2.1
  var next:=p.move_toward(seek,pace*minf(dt,.10)*(0.35 if row.stagger>0. else 1.))
  if row.class_stage=="rush" and _swept_body(p,next,target,.82) and _clear_path(next,target):
   if Contact.apply(actor,game.player,int(Balance.ENEMIES.lumberjack.melee)):
    hits+=1;station.feedback.confirm_damage(next+Vector3.UP)
   row.class_stage="recover";row.class_time=Balance.CHARGE_RECOVER
  var moved:float=p.distance_to(next)
  row.stride+=moved/OctantArt.stride_for(row.role,1.65)*TAU
  var frame:=0
  if moved>.0001:frame=1+int(row.stride/PI)%2
  if row.wind>=0.:frame=3
  if row.flash>0.:frame=4
  var heading:Vector3=next-p
  if row.wind>=0. or (viewable and moved<=.0001):heading=target-p
  if heading.length_squared()>.00001:row.heading=heading
  var actor_world:Vector3=sprite_world(row,next)
  var eye:Vector3=station.camera.global_position-actor_world
  var facing:Vector3=row.heading
  if moving and row.aboard:facing=station.train.global_basis*facing
  var directional:=DirectionalActor.draw(row.view,row.role,facing,eye,OctantArt.pose_at(row.role,row.stride/TAU,moved>.0001))
  if not directional and actor.outfit_texture==null and actor.frames.size()==6:
   row.view.texture=actor.frames[frame]
   row.view.pixel_size=1.65/maxf(1.,row.view.texture.get_height())
  row.flash=maxf(0.,row.flash-dt);row.muzzle.visible=row.flash>0.
  var lift:float=(absf(sin(row.stride))*.038 if moved>.0001 and not directional else 0.)-row.stagger*.24
  if moving:
   row.ride=next
   row.view.position=row.ride+Vector3.UP*(.825+lift)
  else:
   row.p=next
   var canonical:=Track.canonical(local(next),station.track_side)
   var same_hall:=absf(local(next).x)<27.
   if not row.aboard and station.train_open and station.door_slide>=.78 and canonical.y>=27.5 and canonical.y<=31.28 and same_hall and Track.side_at(local(next))==station.track_side:
    _attach_to_car(row)
   elif row.aboard and station.train_open and canonical.y<=Track.PLATFORM_END:
    row.aboard=false;row.view.reparent(station.root_3d,false)
   if row.aboard:
    row.ride=Vector3(canonical.x,next.y-Track.DECK_Y,canonical.y-Track.NEAR_Z)
    row.view.position=row.ride+Vector3.UP*(.825+lift)
   else:
    row.view.position=next+Vector3.UP*(.825+lift)
    var dx:=absf(local(next).x)
    row.view.visible=dx<30.5 or (dx<41.15 and next.z>=Hall.Z-Hall.R and next.z<Hall.MOUTH)
   if not visited_other and row.walked.back().distance_to(next)>.26:
    row.walked.append(next)
    if row.walked.size()>512:
     var simplified:Array=[]
     for j in range(0,row.walked.size(),2):simplified.append(row.walked[j])
     row.walked=simplified
  row.view.modulate=Color(1.0,.62,.48) if row.stagger>0. else Color(1.0,.85,.67) if row.wind>=0. else classes.style(row)
  row.cool-=dt
  if row.class_locked:continue
  if row.wind>=0.:
   row.wind-=dt
   if row.wind<=0.:
    row.wind=-1.;row.cool=maxf(.85,float(Balance.ENEMIES[actor.kind].cooldown))
    row.view.modulate=Color.WHITE
    if viewable:
     shots+=1;row.flash=.105;row.muzzle.show();game.sound.play_sfx("shot")
     var kind:String={"lumberjack":"axe","engineer":"blueprint"}.get(row.role,"log")
     var end:Vector3=row.target
     var hit_path:bool=_cabin_path(p,end) if moving else _clear_path(p,end,row.aboard)
     if not hit_path:end=_ray_limit(p,end,moving,row.aboard)
     _launch(actor,null,p,end,moving,row.aboard,kind,hit_path)
  elif viewable and row.cool<=0.:
   row.wind=maxf(.40,float(Balance.ENEMIES[actor.kind].windup));row.target=target
   row.view.modulate=Color(1.0,.73,.60)
 button.visible=not (game.has_method("uses_shared_hud") and game.uses_shared_hud()) and not rows.is_empty() and not authority.is_empty()
 button.text="Выстрел" if game.equipment.combat and game.equipment.uses_classic() else "Достать поленомёт"

func _press()->void:
 if game==null or rows.is_empty() or game.player.dead:return
 if not game.equipment.combat:game.change_kit("mode")
 if button.text!="Выстрел" or not game.equipment.uses_classic():
  game.change_kit("classic");button.text="Выстрел";return
 game.player.commit_player_fire(_fire)

func _cabin_path(a:Vector3,b:Vector3)->bool:
 var dist:=a.distance_to(b)
 if dist>18.:return false
 for i in range(1,maxi(2,ceili(dist/.20))+1):
  var q:=a.lerp(b,float(i)/maxi(2,ceili(dist/.20)))
  if not station.gallery.cabin_clear(Vector2(q.x,q.z+Track.NEAR_Z)):return false
 return true

func _clear_bolts()->void:
 for bolt in bolts:
  if is_instance_valid(bolt.fx):bolt.fx.hide()
 bolts.clear()

func _ray_limit(a:Vector3,b:Vector3,moving:bool,onboard:bool)->Vector3:
 var length:=a.distance_to(b)
 var n:=maxi(1,ceili(length/.20))
 var last:=a
 for i in range(1,n+1):
  var q:=a.lerp(b,float(i)/n)
  if not (_cabin_path(last,q) if moving else _clear_path(last,q,onboard)):break
  last=q
 return last

func _world_point(p:Vector3,train_space:bool,height:float)->Vector3:
 var q:=p+Vector3.UP*height
 return station.train.to_global(q) if train_space else q

func _launch(source,chosen,a:Vector3,b:Vector3,moving:bool,onboard:bool,kind:String,eligible:bool,damage:=-1)->bool:
 # Presentation pool and damage flight share one clock; if it is full,
 # do not emit phantom damage. Six officers can occupy at most six shots.
 if bolts.size()>=12:return false
 var visual=station.feedback.obtain(kind)
 if not is_instance_valid(visual):return false
 var origin:=_world_point(a,moving,.88)
 if source==game.player:
  station.feedback.player_fired();origin=station.feedback.tip()
 # In a carriage, store both endpoints in actual local carriage coordinates.
 if moving and source==game.player:origin=station.train.to_local(origin)
 var start_fx:Vector3=origin if not moving or source==game.player else station.train.to_local(origin)
 var finish_fx:=b+Vector3.UP*1.12
 var span:=maxf(.09,a.distance_to(b)/(30. if source==game.player else 17.))
 station.feedback.set_friendly(visual,source==game.player)
 station.feedback.place(visual,station.train.to_global(start_fx) if moving else start_fx)
 bolts.append({"source":weakref(source),"chosen":weakref(chosen) if is_instance_valid(chosen) else null,"a":a,"b":b,"moving":moving,"onboard":onboard,"fx":visual,"from":start_fx,"to":finish_fx,"age":0.,"duration":minf(span,.85),"last":a,"eligible":eligible,"damage":damage,"owner":str(source.faction),"shots":last_motion_domain})

 return true

func _tick_bolts(dt:float)->void:
 var moving:bool=station.moving
 var q:=Track.canonical(station.pose,station.track_side)
 var target:=Vector3(q.x,0.,q.y-Track.NEAR_Z) if moving else world_sample(station.pose)
 for bolt in bolts.duplicate():
  var source=bolt.source.get_ref()
  if not is_instance_valid(source) or bolt.moving!=moving or bolt.shots!=last_motion_domain:
   if is_instance_valid(bolt.fx):bolt.fx.hide()
   bolts.erase(bolt);continue
  bolt.age+=dt
  var fraction:=clampf(bolt.age/bolt.duration,0.,1.)
  var p:Vector3=LogFlight.position_at(bolt.from,bolt.to,fraction)
  station.feedback.place(bolt.fx,station.train.to_global(p) if moving else p)
  var dir:Vector3=bolt.to-bolt.from
  if moving:dir=station.train.global_basis*dir
  station.feedback.orient(bolt.fx,dir,fraction)

  # Scan the interval actually travelled this frame, before removing the
  # object. The display and contact share age/duration and motion domain.
  var foot:Vector3=bolt.a.lerp(bolt.b,fraction)
  if bolt.has("normal"):foot=p-Vector3.UP*.95
  var last:Vector3=bolt.last
  bolt.last=foot
  var contact:=false
  if bolt.eligible and str(bolt.owner)==str(source.faction):
   if source==game.player:
    if not moving and not bolt.onboard:
     contact=classes.hit(self,last,foot,bolt.a,roundi(Balance.SHOT_DAMAGE.log*(1.+game.damage_level*.25)))
     if not contact:contact=_civilian_contact(last,foot,bolt.a)
    for row in rows.values():
     if contact:break
     var victim=row.actor.get_ref()
     if not is_instance_valid(victim) or victim.dead or victim.faction!=_owner() or (moving and not row.aboard):continue
     var now:Vector3=row.ride if moving else row.p
     if not _swept_body(last,foot,now,.59,.78):continue
     if not (_cabin_path(bolt.a,now) if moving else _clear_path(bolt.a,now,row.aboard)):continue
     if victim.shield_time>0.:
      victim.shield_time=0.;station.feedback.impact(_world_point(now,moving,1.08));contact=true;break
     if not Contact.apply(game.player,victim,roundi(Balance.SHOT_DAMAGE.log*(1.+game.damage_level*.25))):continue
     row.stagger=.24;row.wind=-1.;row.cool=maxf(row.cool,.36)
     station.feedback.confirm_hit(victim.dead)
     station.feedback.impact(_world_point(now,moving,1.08))
     contact=true;break
   elif not source.dead and source.faction==_owner() and game.strategy.state.civic_law.encounter(source.faction).kind=="combat" and _swept_body(last,foot,target,.73):
    if (_cabin_path(bolt.a,target) if moving else _clear_path(bolt.a,target,bolt.onboard)) and Contact.apply(source,game.player,int(Balance.ENEMIES[source.kind].damage) if bolt.damage<0 else int(bolt.damage)):
     hits+=1;station.feedback.confirm_damage(_world_point(bolt.a,moving,.88));contact=true
  if not contact and fraction<1.:continue
  bolt.fx.hide();bolts.erase(bolt)
  if source==game.player and bolt.has("normal"):
   var world_p:Vector3=station.train.to_global(p) if moving else p
   var normal:Vector3=station.train.global_basis*bolt.normal if moving else bolt.normal
   if not contact and normal.length_squared()>.01:station.feedback.impact(world_p)
   station.feedback.scatter_log(world_p+normal*.085,LogFlight.rebound(dir.normalized(),normal,contact),1 if normal.length_squared()>.01 and not contact else 0,_metro_surface)
  elif not contact and not bolt.eligible:station.feedback.impact(_world_point(bolt.b,moving,1.12))

func _civilian_contact(last:Vector3,foot:Vector3,origin:Vector3)->bool:
 var riders=station.gallery.riders
 var nearest:=INF;var selected:Dictionary={};var selected_layer:=false
 var place:=Vector3.ZERO
 for layer in [false,true]:
  var people:Array=riders.flow.residents if layer else riders.people
  for r:Dictionary in people:
   if r.state not in ["wait","enter","exit"] or r.get("aboard",r.get("on_train",false)) or r.has("panic_hit"):continue
   if layer and (r.ix<0 or r.layer!=0):continue
   if not layer and (not is_instance_valid(r.node) or not r.node.is_visible_in_tree()):continue
   var at:Vector3
   if layer:
    var p:Vector2=r.p
    at=Vector3(station.gallery.origin+p.x,station._floor(p),p.y)
   else:at=r.node.global_position
   if not _swept_body(last,foot,at,.40,.78):continue
   var distance:=origin.distance_squared_to(at)
   if distance<nearest:nearest=distance;selected=r;selected_layer=layer;place=at
 if selected.is_empty() or not _clear_path(origin,place):return false
 var pos:=local(place);var away:=(pos-local(origin)).normalized()
 var escape:=pos
 for angle in [0.,.50,-.50,1.0,-1.0,1.7,-1.7]:
  var test:=pos+away.rotated(angle)*1.6
  if _clear_path(place,Vector3(station.gallery.origin+test.x,station._floor(test),test.y)):
   escape=test;break
 if selected_layer:riders.flow.panic(station,selected,escape)
 else:riders.panic(station,selected,escape)
 civilian_hits+=1
 station.feedback.confirm_hit(false);station.feedback.impact(place+Vector3.UP*.94)
 var location:=MetroResponse.address(game,station)
 if not location.is_empty():
  game.strategy.state.record_player_crime(location.zone,"assault",true,true,location.owner,"metro-civilian:%s:%s:%s:%d"%[stop_id,int(selected_layer),str(selected.id),floori(game.strategy.state.time/6.)],location.point)
 return true

static func _swept_body(a:Vector3,b:Vector3,feet:Vector3,radius:float,height:=.48)->bool:
 # Clip the swept segment to the vertical extent first. This also handles
 # shots directed almost straight down, not just horizontal trajectories.
 var lo:=0.;var hi:=1.;var dy:=b.y-a.y
 if absf(dy)<.00001:
  if absf(a.y-feet.y)>height:return false
 else:
  var y0:=(feet.y-height-a.y)/dy;var y1:=(feet.y+height-a.y)/dy
  lo=maxf(0.,minf(y0,y1));hi=minf(1.,maxf(y0,y1))
  if lo>hi:return false
 var x:=Vector2(a.x,a.z);var delta:=Vector2(b.x-a.x,b.z-a.z);var target:=Vector2(feet.x,feet.z)
 var t:=clampf((target-x).dot(delta)/maxf(delta.length_squared(),.000001),lo,hi)
 return target.distance_squared_to(x+delta*t)<radius*radius

func _fire(_direction:Vector2):
 var cam:Camera3D=station.camera
 var ray:=LogFlight.sight(cam)
 var eye:=cam.global_position
 var moving:bool=station.moving
 var here:=world_sample(station.pose)
 var q:=Track.canonical(station.pose,station.track_side)
 var a:=Vector3(q.x,0.,q.y-Track.NEAR_Z) if moving else here
 var solid:=LogFlight.trace(cam.get_world_3d().direct_space_state,eye,ray,12.,_metro_surface)
 var end:Vector3=solid.end
 var normal:Vector3=solid.normal
 if moving:
  end=station.train.to_local(end)
  normal=station.train.global_basis.inverse()*normal
 if not _launch(game.player,null,a,end,moving,station.boarding,"log",true):return null
 var shot:Dictionary=bolts.back()
 shot.to=end;shot.duration=LogFlight.duration(shot.from,end);shot.normal=normal
 shot.last=Vector3(shot.from)-Vector3.UP*.95
 station_response.on_shot(self)
 return station

func _metro_surface(prev:Vector3,point:Vector3)->Vector3:
 # Gallery uses its authored walkability/elevation map rather than physics
 # bodies for traversable platform geometry. Test this in the same XYZ ray.
 var moving:bool=station.moving
 var cabin:bool=station.boarding or moving
 var p:Vector3=station.train.to_local(point) if moving else point
 var old:Vector3=station.train.to_local(prev) if moving else prev
 var is_clear:bool
 var floor_y:float
 if moving:
  floor_y=0.;is_clear=station.gallery.cabin_clear(Vector2(p.x,p.z+Track.NEAR_Z))
 else:
  var xy:=local(p);floor_y=_floor_at(xy,world_sample(station.pose).y)
  var feet:=Vector3(p.x,floor_y,p.z)
  is_clear=_clear_path(feet,feet,cabin)
 if p.y<floor_y+.02:return Vector3.UP
 if (moving or cabin) and p.y>floor_y+2.55:return Vector3.DOWN
 if not is_clear:
  var normal:=Vector3(old.x-p.x,0.,old.z-p.z).normalized()
  return station.train.global_basis*normal if moving else normal
 return Vector3.ZERO
