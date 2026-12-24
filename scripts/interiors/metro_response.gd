extends RefCounted
## Metro detail draws only on living, unoccupied members of the current
## station's actual garrison. Strategic records/HP remain authoritative.
const Track=preload("res://scripts/transit/metro_double_track.gd")
const DETAIL_KINDS=["beaver","lumberjack","engineer","outcast"]
const CHECK_INTERVAL:=.22
var stop_id:=""
var owner:=""
var dispatched:=0
var admitted:Dictionary={}
var clock:=0.

static func address(g,s)->Dictionary:
 var stop:Dictionary=s.current_stop
 if stop.is_empty() or not is_instance_valid(g.strategy):return {}
 var point:Vector2=stop.get("street_entrance",stop.position)
 var state=g.strategy.state
 var zone:String=state.key(Vector2i(point/800))
 if zone=="frontier":return {}
 var territory:Dictionary=state.territories.get(zone,{})
 if territory.is_empty():return {}
 return {"point":point,"zone":zone,"owner":str(territory.owner),"territory":territory}

func on_shot(bridge)->void:
 var g=bridge.game
 var spot:=address(g,bridge.station)
 if spot.is_empty():return
 var state=g.strategy.state
 if not state.civic_enabled:return
 var law=state.civic_law
 if law.metro_alert(spot.owner):return
 if law.encounter(spot.owner).kind!="combat":
  var incident:Dictionary=state.record_player_crime(spot.zone,"metro_discharge",true,true,spot.owner,"",spot.point)
  if incident.is_empty():return
 if law.flag_metro_alert(spot.owner):
  state.event("Метро: объявлен розыск, станции фракции приведены в готовность.")
  clock=0.

func on_hit(bridge,target)->void:
 var spot:=address(bridge.game,bridge.station)
 if spot.is_empty() or str(target.faction)!=spot.owner:return
 var state=bridge.game.strategy.state
 var key:="metro:%s:%s:%d"%[bridge.station.current_stop.id,str(target.strategic_id),floori(state.time/6.)]
 state.record_player_crime(spot.zone,"attack_police",true,true,spot.owner,key,spot.point)

func step(bridge,dt:float)->void:
 var station=bridge.station
 if station.moving:return
 clock-=dt
 if clock>0.:return
 clock=CHECK_INTERVAL
 var spot:=address(bridge.game,station)
 var here:=str(station.current_stop.id)
 var faction:=str(spot.get("owner",""))
 if here!=stop_id or faction!=owner:
  stop_id=here;owner=faction;dispatched=0
 var g=bridge.game
 var state=g.strategy.state
 if spot.is_empty() or not state.civic_law.metro_alert(owner):
  dispatched=0
  return
 # Keep the existing street pursuit priority and share its overall scene cap.
 var count:=mini(4,state.civic_law.level(owner)+1)
 if dispatched>=count or bridge.rows.size()+g.doorway_pursuit.pending_count()>=bridge.LIMIT:return
 var entry:=_entry(bridge)
 if entry.is_empty():return
 var reserved:Dictionary=state.get_meta("metro_detail_ids",{})
 for record:Dictionary in spot.territory.militia:
  var id:=str(record.get("id",""))
  if id.is_empty() or reserved.has(id) or bridge.rows.has(id) or is_instance_valid(g.strategy.soldiers.get(id)):continue
  if record.get("hp",0)<=0 or not DETAIL_KINDS.has(record.get("kind","")) or record.get("faction",owner)!=owner:continue
  if record.get("physical",false) or record.get("policing",false) or record.get("leader",false) or record.get("returning",false) or record.get("aboard",false) or record.has("boarding_vehicle") or record.get("frontier_pack",false):continue
  var original:Vector2=record.get("position",spot.territory.control)
  var actor=g.strategy._restore_soldier(record,original if original.is_finite() else spot.point)
  actor.faction=owner;actor.home_cell=spot.territory.cell;actor.patrol_origin=spot.territory.control
  actor.operation_id="patrol:"+spot.zone;actor.set_meta("policing",true);actor.set_meta("metro_detail",true)
  actor.hide();actor.set_physics_process(false);actor.collision_layer=0;actor.collision_mask=0
  record["physical"]=true;g.strategy.soldier_records[id]=record
  reserved[id]=true;state.set_meta("metro_detail_ids",reserved)
  admitted[id]={"record":record,"actor":weakref(actor)}
  if not bridge.admit_detail(actor,entry.point,entry.route):
   release(g,id);return
  dispatched+=1
  return

func _entry(bridge)->Dictionary:
 var station=bridge.station
 if not is_instance_valid(station.camera):return {}
 var target:Vector2=station.pose
 var options:Array[Vector2]=[]
 var route:Array[Vector2]=[]
 if target.y>=16.18 and not station.in_direct_link:
  # Select a lateral end on the player's actual platform. View-frustum
  # exclusion is strict, including from the carriage windows.
  var side:=Track.side_at(target)
  var q:=Track.canonical(target,side)
  var sign_x:float=-1. if q.x>=0. else 1.
  for z in [22.1,23.1,20.0]:
   options.append(Track.surface(Vector2(12.9*sign_x,z),side))
   options.append(Track.surface(Vector2(-12.9*sign_x,z),side))
  route=[Track.surface(Vector2(4.0,22.1),side),Track.surface(Vector2(0.,22.1),side)]
 else:
  options=[Vector2(.6,-6.95),Vector2(-.6,-6.95),Vector2(1.05,-6.9)]
  route=[Vector2(.62,1.3),Vector2(.62,4.),Vector2(.62,10.),Vector2(.62,16.35),Vector2(.62,20.05)]
 for p in options:
  var at:=_floor_point(station,p)
  var torso:=at+Vector3.UP*.825
  if p.distance_to(target)<5.2 or station.camera.is_position_in_frustum(torso) or station.camera.is_position_in_frustum(torso+Vector3.UP*.8) or station.camera.is_position_in_frustum(torso-Vector3.UP*.75):continue
  var hall:int=station.services_plan.hall if station.services_plan.enabled else 0
  if not station.pursuit_walkable(p,false,hall,at.y):continue
  var steps:Array[Vector3]=[]
  var last:=at
  for mark in route:
   var foot:=_floor_point(station,mark)
   if bridge._clear_path(last,foot):
    steps.append(foot);last=foot
  if not steps.is_empty():return {"point":at,"route":steps}
 return {}

func _floor_point(s,p:Vector2)->Vector3:
 return Vector3(s.gallery.origin+p.x,s._floor(p),p.y)

func release(g,id:String)->void:
 if not admitted.has(id):return
 var item:Dictionary=admitted[id];admitted.erase(id)
 var record:Dictionary=item.record
 var actor=item.actor.get_ref()
 record["physical"]=false
 if not is_instance_valid(g.strategy):
  if is_instance_valid(actor):actor.queue_free()
  return
 var state=g.strategy.state
 var reserved:Dictionary=state.get_meta("metro_detail_ids",{});reserved.erase(id)
 if reserved.is_empty():state.remove_meta("metro_detail_ids")
 if not is_instance_valid(actor):return
 if g.strategy.soldiers.get(id)==actor:
  record.hp=actor.hp;g.strategy.soldiers.erase(id);g.strategy.soldier_records.erase(id)
 g.level.active_enemies.erase(actor);g.combatants.erase(actor)
 if not actor.is_queued_for_deletion():actor.queue_free()

func clear(g)->void:
 for id in admitted.keys():release(g,str(id))
