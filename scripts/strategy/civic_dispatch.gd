extends RefCounted
## The station uses one of the province's existing fleet slots. Its crew is
## withdrawn from the militia until the actual car unloads (or is destroyed).
## No extra soldiers, vehicles, timers on distant people or duplicate owners.
static func stage(s)->void:
 if not s.civic_enabled:return
 for v in s.fleet.vehicles.values():
  if v.slot!=2 or v.role!="infantry" or v.status!="Parked":continue
  var site:Dictionary=s.civic_sites.get(v.home,{}).get("police",{})
  if not site.has("vehicle_access"):continue
  var access:PackedVector2Array=site.vehicle_access
  if access.size()<2:continue
  v["station"]=v.home
  v.position=access[0]
  # Park along the marked bay, not diagonally across the pedestrian
  # access whenever the connecting road happens to curve.
  v.heading=Vector2(site.normal).angle()+PI/2

static func release(s,v,crash:=false)->void:
 var exits=[]
 var t:Dictionary=s.territories[v.home]
 for r in v.get("officers",[]).duplicate():
  var point:Vector2=s.exit_position(v,exits.size(),exits)
  if not point.is_finite() and not crash:continue
  v.officers.erase(r);v.passengers.erase(r.id)
  if crash and absi(r.id.hash())%2:continue
  if crash:r.hp=maxi(1,r.hp-40)
  r.position=point if point.is_finite() else v.position
  exits.append(r.position)
  r["physical"]=false
  if t.owner!=v.faction:continue
  if s.civic_law.level(v.faction)>0:
   r["policing"]=true
   if v.get("motor_pursuit",false):r["motor_enforcement"]=true
  t.militia.append(r)
 t.garrison=t.militia.size()
 if not v.passengers.is_empty():v.wait=.4;return
 if s.has_meta("road_motor_units"):s.get_meta("road_motor_units").erase(v.id)
 v.erase("officers");v.erase("motor_pursuit");v.erase("motor_route_at")
 if not crash:
  if s.troops_disembarked.has_connections():s.troops_disembarked.emit(v.position)
  v.task=""
  s.fleet.return_home(v)

static func step(s)->void:
 var goal:Vector2=s.response_door if s.response_door.is_finite() else s.security.player_position
 var zone:String=s.key(Vector2i(goal/800))
 _update_motor_routes(s,goal,zone)
 if zone=="frontier":return
 var t:Dictionary=s.territories[zone]
 var level:int=s.civic_law.level(t.owner)
 var active:=0
 var patrol:Dictionary={}
 var nearest:=270.0
 var reserve:Array=[]
 var rail_detail:Dictionary=s.get_meta("metro_detail_ids",{})
 for r in t.militia:
  if rail_detail.has(r.id):continue
  if r.get("policing",false):
   if level==0:r.erase("policing");r.erase("motor_enforcement")
   else:active+=1
   continue
  if r.get("leader",false) or r.get("returning",false) or r.get("aboard",false) or r.has("boarding_vehicle") or r.hp<=0:continue
  if r.get("physical",false):
   var d:float=r.position.distance_to(goal)
   if d<nearest:patrol=r;nearest=d
  else:reserve.append(r)
 if level==0 or not s.assault_at(zone).is_empty():return
 var site:Dictionary=s.civic_sites.get(zone,{}).get("police",{})
 if not site.has("vehicle_access"):return
 for v in s.fleet.vehicles.values():
  if v.home==zone and v.has("officers"):active+=v.officers.size()
 if s.get_meta("road_motor_owner","")==t.owner:
  for v in s.fleet.vehicles.values():
   if v.has("officers") and v.faction==t.owner:return
  patrol={};active=0
 var plan:Dictionary=s.civic_law.response(t.owner,not patrol.is_empty(),reserve.size(),active)
 if plan.units<=0:return
 if plan.origin=="nearby_patrol":
  patrol["policing"]=true
  return
 var cars:Array=s.fleet.available(zone,"infantry")
 cars.sort_custom(func(a,b):return a.has("station") and not b.has("station"))
 var left:int=plan.units
 for v in cars:
  if left<=0:break
  var apron:PackedVector2Array=s.fleet.city_apron(v,t)
  var start:Vector2=(site.road_entry if v.has("station") else t.base.road_entry) if apron.is_empty() else apron[-1]
  var path:PackedVector2Array=s.logistics.route(start,goal,t.owner,zone,zone)
  if path.is_empty():continue
  # The nearest lane to a house can require a multi-province detour.
  # Prefer a reachable earlier curb with a short walk to the same door.
  if path.size()>18:
   for i in range(2,path.size()-12):
    if path[i].distance_to(goal)>490.:continue
    if not s.response_door.is_finite():break
    path=path.slice(0,i+1)
    break
  var crew=[]
  var ids=[]
  for i in range(mini(left,4)):
   var r=reserve.pop_back()
   t.militia.erase(r);s.battles.withdraw("patrol:"+zone,r.id,t.owner)
   r.position=site.approach
   crew.append(r);ids.append(r.id)
  left-=ids.size()
  s.fleet.assign(v,"police:"+zone,path,ids)
  v["officers"]=crew
  if s.get_meta("road_motor_owner","")==t.owner:
   v["motor_pursuit"]=true;s.get_meta("road_motor_units")[v.id]=true
  v.wait=1.0
  s.event("Полиция: экипаж из %d сотрудников выехал на вызов."%ids.size())
 t.garrison=t.militia.size()
 # No usable vehicle left (including when the player destroys the station
 # car itself): the station can still dispatch a squad on foot.
 for i in range(left):
  var r=reserve.pop_back()
  r.position=site.approach+Vector2(site.normal).orthogonal()*(i%3-1)*32.0
  r["policing"]=true

# Retarget distant crews in the fleet's existing asynchronous route budget.
# The district can change; case and patrol identity stay with the owner faction.
static func _update_motor_routes(s,goal:Vector2,zone:String)->void:
 var home_owner:String=s.territories.get(zone,{}).get("owner","")
 if not s.has_meta("road_motor_units"):
  # Rebuild once after load (the save owns fleet rows, never a parallel case database).
  var restored:Dictionary={}
  for row:Dictionary in s.fleet.vehicles.values():
   if row.get("motor_pursuit",false) and row.has("officers"):restored[row.id]=true
  s.set_meta("road_motor_units",restored)
 var active:Dictionary=s.get_meta("road_motor_units")
 if active.is_empty():return
 for id:String in active.keys():
  var v:Dictionary=s.fleet.vehicles.get(id,{})
  if not v.get("motor_pursuit",false) or not v.has("officers"):active.erase(id);continue
  if v.status not in ["Loading","Traveling"]:continue
  if home_owner!=v.faction or s.civic_law.level(v.faction)==0:
   if v.has("far_trip"):s.fleet.apply_trip_pose(v,s.fleet.peek_travel(v));v.erase("far_trip")
   s.fleet.stop_to_unload(v);continue
  if v.status!="Traveling" or s.get_meta("road_motor_owner","")!=v.faction or v.route.is_empty() or s.fleet.route_held(v):continue
  if Vector2(v.position).distance_squared_to(goal)<900.*900. or Vector2(v.route[-1]).distance_squared_to(goal)<450.*450.:continue
  if s.time-float(v.get("motor_route_at",-10.))<1.6:continue
  if v.has("far_trip"):s.fleet.apply_trip_pose(v,s.fleet.peek_travel(v));v.erase("far_trip")
  v.route[-1]=goal;v["motor_route_at"]=s.time;s.fleet.queue_reroute(v,Vector2.INF,"motor")

static func approach(runtime,a,dt:float,speed:float)->bool:
 var g=runtime.game
 var s=runtime.state
 if g.driving_personal_car() or runtime.soldier_records.get(a.strategic_id,{}).get("motor_enforcement",false):
  if a.faction!=g.personal_car.jurisdiction(g.player.position):a.velocity=Vector2.ZERO;return true
  if g.driving_personal_car() and g.personal_car.eject(a):return true
 var contact:Dictionary=s.civic_law.encounter(a.faction)
 if contact.kind=="none":return false
 var p:Vector2=g.player.position
 var distance:float=a.position.distance_to(p)
 var seen:bool=distance<580.0 and g.line_clear(a.position,p)
 if contact.kind=="combat" and seen:return false
 a.combat_target=null;a.windup=0;a.state="Pursuit"
 if seen and distance<96.0 and g.mode=="playing":
  a.velocity=Vector2.ZERO
  _dialogue(g,a.faction,contact)
 else:a.velocity=a.navigation.direction(g,a.position,p,dt)*speed
 return true

# Surrender is not civilian admission. Custody uses a physical station
# controlled by the officer's faction, even where citizens are barred.
static func _take_into_custody(g,f:String)->bool:
 var s=g.strategy.state
 var origin:Vector2=g.player.position
 var candidates:Array[Dictionary]=[]
 for zone:String in s.civic_sites:
  var territory:Dictionary=s.territories.get(zone,{})
  if str(territory.get("owner",""))!=f or territory.get("status")=="Contested" or not s.assault_at(zone).is_empty():continue
  var site:Dictionary=s.civic_sites[zone].get("police",{})
  if site.is_empty() or g.building_portals.at(str(site.id)).is_empty():continue
  candidates.append(site)
 candidates.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
  var da:float=origin.distance_squared_to(a.approach)
  var db:float=origin.distance_squared_to(b.approach)
  return String(a.id)<String(b.id) if da==db else da<db)
 for site:Dictionary in candidates:
  g.level.stream_at(site.approach,true)
  var portal:Dictionary=g.building_portals.resolve(g.level,str(site.id))
  if portal.is_empty() or portal.kind!="police":continue
  g.player.position=portal.approach
  g.mode="playing"
  if not g._enter_resolved_building(portal):continue
  if g.separated.place_in_holding():
   var result:Dictionary=s.civic_law.resolve(f,"jail",g.money)
   if result.ok:
    g.camera.reset_smoothing();g.camera.force_update_scroll()
    var jobs:Variant=g.get("work_board")
    if jobs!=null and jobs.has_method("interrupt_shift"):jobs.interrupt_shift("Арест")
    return true
  g._close_separate()
 if not candidates.is_empty():
  g.player.position=origin
  g.level.stream_at(origin,true)
  g.camera.reset_smoothing();g.camera.force_update_scroll()
 return false

static func _dialogue(g,f:String,contact:Dictionary,message:="")->void:
 g.controls.reset();g.mode="dialogue"
 var ui=g.view
 ui.clear_panel();ui.title("ПОЛИЦИЯ · РОЗЫСК %d"%contact.level)
 ui.label(ui.panel,"Нарушение зафиксировано. Как поступите?",Vector2(70,128),22)
 ui.label(ui.panel,message,Vector2(70,166),18)
 var names={"fine":"Оплатить штраф · $%d"%contact.fine,"flee":"Вырваться","jail":"Сдаться"}
 var y=196
 for action in ["fine","flee","jail"]:
  var control:Dictionary={}
  var choose=func():
   var b:Button=control.get("button")
   if g.mode!="dialogue" or not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:return
   var s=g.strategy.state
   if action=="jail":
    if s.civic_law.encounter(f).kind!="dialogue":return
    if not _take_into_custody(g,f):
     _dialogue(g,f,s.civic_law.encounter(f),"Нет доступного участка. Штраф и розыск остались в силе.")
    return
   var result=s.civic_law.resolve(f,action,g.money)
   if not result.ok:return
   g.money-=result.cost
   if action=="flee":s.civic_law.encounter(f,true)
   g.resume()
  var b:Button=ui.button(ui.panel,names[action],Vector2(70,y),Vector2(520,60),choose)
  b.disabled=action=="fine" and g.money<contact.fine
  control.button=b
  y+=76
