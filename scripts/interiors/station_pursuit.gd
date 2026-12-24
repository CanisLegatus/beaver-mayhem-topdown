extends RefCounted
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
var station_response=MetroResponse.new()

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
 var tex:Texture2D=actor.outfit_texture
 if tex==null and is_instance_valid(actor.visual):tex=actor.visual.texture
 if tex==null and not actor.frames.is_empty():tex=actor.frames[0]
 if tex!=null:sprite.texture=tex
 sprite.modulate=Color.WHITE;sprite.pixel_size=1.65/maxf(1.,sprite.texture.get_height());sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sprite.name="Patrol_"+str(actor.get_instance_id());sprite.set_meta("strategic_id",id)
 var muzzle:=MeshInstance3D.new();muzzle.mesh=preload("res://assets/interior_combat/spark.res")
 muzzle.scale=Vector3.ONE*1.5;muzzle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sprite.add_child(muzzle);muzzle.position=Vector3(0.,-.31,.14);muzzle.hide()
 rows[id]={"muzzle":muzzle,"flash":0.,"stride":0.,"actor":weakref(actor),"view":sprite,"heading":Vector3.ZERO,"p":place,"aboard":false,"service":"","ride":Vector3.ZERO,"return_wait":0.0,"walked":[place],"index":1,"cool":.85+rows.size()*.23,"wind":-1.,"target":Vector3.ZERO}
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
  _clear_bolts();return
 var domain:="%s:%s"%[station.current_stop.id,int(station.moving)]
 if domain!=last_motion_domain:
  _clear_bolts();last_motion_domain=domain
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
  var next:=p.move_toward(seek,(3.25 if detail else 2.1)*minf(dt,.10))
  var moved:float=p.distance_to(next)
  row.stride+=moved*7.8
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
  var directional:=DirectionalActor.draw(row.view,str(actor.kind),facing,eye)
  if not directional and actor.outfit_texture==null and actor.frames.size()==6:
   row.view.texture=actor.frames[frame]
   row.view.pixel_size=1.65/maxf(1.,row.view.texture.get_height())
  row.flash=maxf(0.,row.flash-dt);row.muzzle.visible=row.flash>0.
  var lift:=absf(sin(row.stride))*.038 if moved>.0001 else 0.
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
  row.cool-=dt
  if row.wind>=0.:
   row.wind-=dt
   if row.wind<=0.:
    row.wind=-1.;row.cool=maxf(.85,float(Balance.ENEMIES[actor.kind].cooldown))
    row.view.modulate=Color.WHITE
    if viewable:
     shots+=1;row.flash=.105;row.muzzle.show();game.sound.play_sfx("shot")
     var kind:String={"lumberjack":"axe","engineer":"blueprint"}.get(actor.kind,"log")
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

func _launch(source,chosen,a:Vector3,b:Vector3,moving:bool,onboard:bool,kind:String,eligible:bool)->bool:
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
 var span:=maxf(.08,a.distance_to(b)/23.)
 station.feedback.place(visual,station.train.to_global(start_fx) if moving else start_fx)
 bolts.append({"source":weakref(source),"chosen":weakref(chosen) if is_instance_valid(chosen) else null,"a":a,"b":b,"moving":moving,"onboard":onboard,"fx":visual,"from":start_fx,"to":finish_fx,"age":0.,"duration":minf(span,.65),"eligible":eligible,"owner":str(source.faction),"shots":last_motion_domain})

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
  var p:Vector3=bolt.from.lerp(bolt.to,fraction)
  station.feedback.place(bolt.fx,station.train.to_global(p) if moving else p)
  var dir:Vector3=bolt.to-bolt.from
  if moving:dir=station.train.global_basis*dir
  station.feedback.orient(bolt.fx,dir,fraction)

  if fraction<1.:continue
  bolt.fx.hide();bolts.erase(bolt)
  var path_ok:=bool(bolt.eligible) and (_cabin_path(bolt.a,bolt.b) if moving else _clear_path(bolt.a,bolt.b,bolt.onboard))
  if source==game.player:
   var victim=bolt.chosen.get_ref() if bolt.chosen!=null else null
   if path_ok and is_instance_valid(victim) and not victim.dead and victim.faction==_owner() and rows.has(str(victim.strategic_id)):
    var row:Dictionary=rows[str(victim.strategic_id)]
    var now:Vector3=row.ride if moving else row.p
    if now.distance_to(bolt.b)<.90 and Contact.apply(game.player,victim,roundi(Balance.SHOT_DAMAGE.log*(1.+game.damage_level*.25))):
     station.feedback.impact(_world_point(bolt.b,moving,1.12))
  elif path_ok and not source.dead and source.faction==_owner() and game.strategy.state.civic_law.encounter(source.faction).kind=="combat" and target.distance_to(bolt.b)<.9:
   if Contact.apply(source,game.player,int(Balance.ENEMIES[source.kind].damage)):
    hits+=1;station.feedback.confirm_damage()
  elif not path_ok:station.feedback.impact(_world_point(bolt.b,moving,1.12))

func _fire(_direction:Vector2):
 var ray:Vector3=-station.camera.global_transform.basis.z
 var eye:Vector3=station.camera.global_position
 var here:=world_sample(station.pose)
 var closest:=18.0;var chosen=null
 var q:=Track.canonical(station.pose,station.track_side)
 var moving:bool=station.moving
 var a:=Vector3(q.x,0.,q.y-Track.NEAR_Z) if moving else here
 var end:=a
 for row in rows.values():
  var actor=row.actor.get_ref()
  if not is_instance_valid(actor) or actor.dead:continue
  var centre:Vector3=row.view.global_position+Vector3.UP*.16
  var along:=ray.dot(centre-eye)
  if along<=0. or along>=closest or (eye+ray*along).distance_to(centre)>.62:continue
  if actor.faction!=_owner():continue
  if moving:
   if row.aboard and _cabin_path(a,row.ride):closest=along;chosen=actor;end=row.ride
  elif _clear_path(here,row.p,row.aboard):closest=along;chosen=actor;end=row.p
 if chosen==null:
  var dir:Vector3=station.train.global_basis.inverse()*ray if moving else ray
  dir.y=0.;dir=dir.normalized()
  end=_ray_limit(a,a+dir*12.,moving,station.boarding)
 if not _launch(game.player,chosen,a,end,moving,station.boarding,"log",chosen!=null):return null
 station_response.on_shot(self)
 return station
