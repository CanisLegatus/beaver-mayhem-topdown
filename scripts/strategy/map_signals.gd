extends RefCounted
# Read-only map projections. Operations and fleet retain all simulation authority.
const W=preload("res://scripts/strategy/war_balance.gd")

static func battle_info(s,t,player_position:Vector2)->Dictionary:
 var active=t.status=="Contested" or t.capture>0
 var deadline=INF
 var timer_label=""
 if t.capture>0:deadline=maxf(0,s.capture_duration-t.capture);timer_label="Штаб"
 var attackers=[]
 for o in s.operations.values():
  if o.target!=t.id or o.status!="Assaulting" or o.get("purpose","assault")=="reinforce":continue
  active=true
  if not o.physical and o.remaining<deadline:deadline=maxf(0,o.remaining);timer_label="Осада"
  var origin=Vector2(o.position)
  if s.territories.has(o.get("source","")):origin=s.territories[o.source].control
  # The last external road waypoint describes the approach, even after unloading.
  for point in o.get("route",[]):
   if t.bounds.has_point(Vector2(point)):break
   origin=Vector2(point)
  attackers.append({"faction":o.faction,"origin":origin})
 for b in s.battles.battles.values():
  if b.zone!=t.id or b.status!="Active":continue
  active=true
  for faction in b.sides:
   if faction==t.owner:continue
   var known=false
   for attacker in attackers:
    if attacker.faction==faction:known=true;break
   if not known:attackers.append({"faction":faction,"origin":player_position if faction=="player" else Vector2(t.get("attack_position",t.control))})
 if t.has("attack_started") and not t.get("reserves_sent",false):
  var mobilize=maxf(0,t.get("reserve_retry_at",t.attack_started+W.RESERVE_DELAY)-s.time)
  if mobilize<deadline:deadline=mobilize;timer_label="Резерв"
 if not active:return {}
 if attackers.is_empty():
  attackers.append({"faction":t.claimant if t.claimant!="" else "player","origin":player_position if t.capture>0 else Vector2(t.get("attack_position",player_position))})
 for attacker in attackers:
  var direction=Vector2(attacker.origin)-t.bounds.get_center()
  # An attack at the exact center has no geographic bearing; use a neutral layout.
  attacker["side"]=direction.normalized() if direction.length_squared()>1 else Vector2.LEFT
 return {"zone":t.id,"defender":t.owner,"attackers":attackers,"deadline":deadline,"timer_label":timer_label}

static func local_battle(s,id)->Dictionary:
 var assault=s.assault_at(id)
 if not assault.is_empty():return s.battles.battles.get(assault.id,{})
 var b=s.battles.battles.get("patrol:"+id,{})
 return b if b.get("status","")=="Active" else {}

static func operation_phase(s,o)->String:
 var phases=[]
 for id in o.get("vehicle_ids",[]):
  var v=s.fleet.vehicles.get(id,{})
  if v.is_empty() or v.task!=o.id or v.passengers.is_empty():continue
  var phase={"Loading":"посадка","Traveling":"в пути","Unloading":"высадка","Returning":"возвращение","Disabled":"маршрут заблокирован"}.get(v.status,"")
  if phase!="" and phase not in phases:phases.append(phase)
 for r in o.soldiers:
  if r.get("stranded",false):phases.append("пешком");break
 return ", ".join(phases) if not phases.is_empty() else "движение к цели"

static func capture_details(runtime,t,full=false)->String:
 var s=runtime.state;var lines=PackedStringArray()
 var assault=s.assault_at(t.id)
 if runtime.held==t.id:
  var c=runtime.capture_conditions(t.id)
  var blockers=PackedStringArray()
  if not c.in_position:
   if c.requires_admin:blockers.append("выйдите из администрации" if c.inside_admin else "держитесь перед входом в администрацию")
   else:blockers.append("подойдите ко входу штаба (%d м)"%ceili(c.distance))
  if c.defenders>0:blockers.append("защитники: %d"%c.defenders)
  if c.leaders>0:blockers.append("лидеры у штаба: %d"%c.leaders)
  if not c.assault.is_empty():blockers.append("дождитесь исхода осады")
  if blockers.is_empty():lines.append(("У входа в администрацию · осталось %d с" if c.requires_admin else "Удержание штаба · осталось %d с")%ceili(s.capture_duration-t.capture))
  else:lines.append("Захват остановлен · "+", ".join(blockers))
 if not assault.is_empty():
  var defenders=assault.defenders.size()+s.leaders.defending(assault).size()
  var status="бой на местности" if assault.physical else "до расчёта вне экрана %d с"%ceili(maxf(0,assault.remaining))
  lines.append("Осада · %s · защитники %d"%[status,defenders])
 if t.has("attack_started") and not t.get("reserves_sent",false):
  var remaining=maxf(0,t.get("reserve_retry_at",t.attack_started+W.RESERVE_DELAY)-s.time)
  var label="Мобилизация резервов" if s.time-t.attack_started<W.RESERVE_DELAY else "Поиск свободного резерва"
  lines.append("%s · %d с"%[label,ceili(remaining)])
 elif t.has("attack_started") and assault.is_empty():lines.append("Оборона провинции · резерв вызван")
 if full:
  for o in s.operations.values():
   if o.target!=t.id or o.status!="Traveling":continue
   var mission="Подкрепление" if o.get("purpose","")=="reinforce" else "Наступающая армия"
   lines.append("%s %s · %d · %s"%[mission,o.faction,o.soldiers.size(),operation_phase(s,o)])
 if lines.is_empty() and t.status=="Recovering":lines.append("Провинция восстанавливается после боя")
 return "
".join(lines)

static func reinforcement_routes(s)->Array:
 var result=[]
 for operation in s.operations.values():
  if operation.get("purpose","")!="reinforce" or operation.status!="Traveling":continue
  if not s.territories.has(operation.source) or not s.territories.has(operation.target):continue
  for id in operation.get("vehicle_ids",[]):
   var vehicle=s.fleet.vehicles.get(id,{})
   if vehicle.is_empty() or vehicle.status!="Traveling" or vehicle.get("hp",0)<=0 or vehicle.get("task","")!=operation.id or vehicle.passengers.is_empty():continue
   var projected=s.fleet.peek_travel(vehicle)
   var index=int(projected.index);var route=vehicle.route
   if index<0 or index>=route.size():continue
   var points=PackedVector2Array()
   for point in route:
    if Vector2(point).is_finite() and (points.is_empty() or points[-1].distance_squared_to(Vector2(point))>.01):points.append(Vector2(point))
   var remaining=PackedVector2Array([Vector2(projected.position)])
   for i in range(index,route.size()):
    var point=Vector2(route[i])
    if point.is_finite() and remaining[-1].distance_squared_to(point)>.01:remaining.append(point)
   if points.size()<2 or remaining.size()<2:continue
   result.append({"vehicle":id,"source":operation.source,"target":operation.target,"faction":operation.faction,"points":points,"remaining":remaining,"source_position":s.territories[operation.source].control})
 return result
