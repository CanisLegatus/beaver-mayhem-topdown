extends RefCounted
## A visual proxy for each unique living street officer; health, death, faction
## and escalation all belong to that same strategic actor, not a station clone.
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

func mount(g,s)->void:
 game=g;station=s;stop_id=str(s.current_stop.id);origin=s.gallery.origin;last_stop=stop_id
 trail=[world_sample(GATE),world_sample(s.pose)]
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
 var sprite:Sprite3D=station._beaver(place+Vector3.UP*.80,0,station.root_3d)
 var tex:Texture2D=actor.outfit_texture
 if tex==null and is_instance_valid(actor.visual):tex=actor.visual.texture
 if tex==null and not actor.frames.is_empty():tex=actor.frames[0]
 if tex!=null:sprite.texture=tex
 sprite.modulate=Color.WHITE;sprite.pixel_size=1.65/maxf(1.,sprite.texture.get_height());sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sprite.name="Patrol_"+str(actor.get_instance_id());sprite.set_meta("strategic_id",id)
 var muzzle:=Sprite3D.new();muzzle.texture=game.assets.get_texture("fx_muzzle")
 muzzle.pixel_size=.35/maxf(1.,muzzle.texture.get_width()) if muzzle.texture!=null else .002
 muzzle.billboard=BaseMaterial3D.BILLBOARD_ENABLED;muzzle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sprite.add_child(muzzle);muzzle.position=Vector3(0.,-.31,.14);muzzle.hide()
 rows[id]={"muzzle":muzzle,"flash":0.,"stride":0.,"actor":weakref(actor),"view":sprite,"p":place,"aboard":false,"service":"","ride":Vector3.ZERO,"return_wait":0.0,"walked":[place],"index":1,"cool":.85+rows.size()*.23,"wind":-1.,"target":Vector3.ZERO}
 return true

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
 if not is_instance_valid(actor) or actor.dead:return {}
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
 if game.player.dead or departed():return
 game.player.tick_room_player(dt,Vector2.ZERO,false,Callable())
 var moving:bool=station.moving
 var here:=str(station.current_stop.id)
 if moving and not was_moving:
  for id in rows.keys():
   if not rows[id].aboard:
    missed_departure+=1;_retire(str(id))
  game.doorway_pursuit.cancel(str(game.indoor_entrance.id))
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
 for id in rows.keys():
  var row:Dictionary=rows[id];var actor=row.actor.get_ref()
  if not is_instance_valid(actor) or actor.dead or actor.hp<=0 or not game._door_jurisdiction(actor):
   row.view.queue_free();rows.erase(id);continue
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
   elif not viewable:
    # Observe the actual most recent traversable breadcrumb, never backtrack
    # to an old entrance when the player rounds a corner.
    for i in range(trail.size()-1,-1,-1):
     var mark:Vector3=trail[i]
     if p.distance_to(mark)<.12:break
     if p.distance_to(mark)<2.5 and _clear_path(p,mark,row.aboard):
      seek=mark;break
  var next:=p.move_toward(seek,2.1*minf(dt,.10))
  var moved:float=p.distance_to(next)
  row.stride+=moved*7.8
  var frame:=0
  if moved>.0001:frame=1+int(row.stride/PI)%2
  if row.wind>=0.:frame=3
  if row.flash>0.:frame=4
  if actor.outfit_texture==null and actor.frames.size()==6:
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
     if target.distance_to(row.target)<.9 and Contact.apply(actor,game.player,int(Balance.ENEMIES[actor.kind].damage)):hits+=1
  elif viewable and row.cool<=0.:
   row.wind=maxf(.40,float(Balance.ENEMIES[actor.kind].windup));row.target=target
   row.view.modulate=Color(1.0,.73,.60)
 button.visible=not rows.is_empty() and authority==str(game.strategy.state.territories.get(game.strategy.state.key(Vector2i(game.indoor_entrance.approach/800)),{}).get("owner",""))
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

func _fire(_direction:Vector2):
 var ray:Vector3=-station.camera.global_transform.basis.z
 var eye:Vector3=station.camera.global_position
 var here:=world_sample(station.pose)
 var closest:=18.0;var chosen=null
 for row in rows.values():
  var actor=row.actor.get_ref()
  if not is_instance_valid(actor) or actor.dead:continue
  var centre:Vector3=row.view.global_position+Vector3.UP*.16
  var along:=ray.dot(centre-eye)
  if along<=0. or along>=closest or (eye+ray*along).distance_to(centre)>.62:continue
  if actor.faction!=_owner():continue
  var q:=Track.canonical(station.pose,station.track_side)
  if station.moving:
   if row.aboard and _cabin_path(Vector3(q.x,0.,q.y-Track.NEAR_Z),row.ride):closest=along;chosen=actor
  elif _clear_path(here,row.p,row.aboard):closest=along;chosen=actor
 if chosen!=null:Contact.apply(game.player,chosen,roundi(Balance.SHOT_DAMAGE.log*(1.+game.damage_level*.25)))
 return station
