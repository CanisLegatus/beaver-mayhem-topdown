extends RefCounted
const B=preload("res://scripts/balance.gd")
const W=preload("res://scripts/strategy/war_balance.gd")
const RoadSearch=preload("res://scripts/strategy/road_search.gd")
var route_tasks=preload("res://scripts/world/background_jobs.gd").new()
var route_requests={}
var route_workers=clampi((OS.get_processor_count()-2)/2,1,W.ARMY_ROUTE_WORKERS)
var scheduler
var waiting={}
var max_plans=0
var state_ref
func setup(s):state_ref=weakref(s);waiting.clear()
func capture(a)->Dictionary:
 var d={"movement":a.motion_velocity,"impulse":a.impacts.velocity,"aim":a.aim,"body":a.body_direction,"state":a.state,"last_seen":a.last_seen,"alerted":a.alerted,"attack_distance":a.attack_distance,"observed_velocity":a.observed_velocity}
 for key in ["cooldown","windup","attack_direction","charge_clock","charge_phase","charge_time","charge_direction","slow_time","shield_time","confused_time","age","flash","recoil","hit_grace","melee_attack"]:d[key]=a.get(key)
 d["channel"]=a.abilities.channel;d["pending"]=a.abilities.pending
 d["tactics"]={}
 for key in ["evade_clock","reflect_clock","reflect_window","dash","dash_direction"]:d.tactics[key]=a.tactics.get(key)
 d["navigation"]={"points":a.navigation.points.duplicate(),"index":a.navigation.index,"target":a.navigation.target}
 return d
func restore(a,d):
 if d.is_empty():return
 a.motion_velocity=d.get("movement",Vector2.ZERO);a.impacts.velocity=d.get("impulse",Vector2.ZERO);a.aim=d.get("aim",Vector2.DOWN);a.body_direction=d.get("body",a.aim);a.state=d.get("state","Patrol");a.last_seen=d.get("last_seen",a.position);a.alerted=d.get("alerted",false);a.attack_distance=d.get("attack_distance",0.0);a.observed_velocity=d.get("observed_velocity",Vector2.ZERO)
 for key in ["cooldown","windup","attack_direction","charge_clock","charge_phase","charge_time","charge_direction","slow_time","shield_time","confused_time","age","flash","recoil","hit_grace","melee_attack"]:
  if d.has(key):a.set(key,d[key])
 a.abilities.channel=d.get("channel",0.0);a.abilities.pending=d.get("pending","")
 for key in d.get("tactics",{}):a.tactics.set(key,d.tactics[key])
 var nav=d.get("navigation",{});a.navigation.points=PackedVector2Array(nav.get("points",[]));a.navigation.index=nav.get("index",0);a.navigation.target=nav.get("target",Vector2.INF);a.navigation.revision=-1
func age(r,dt):
 var d=r.get("motion",{})
 for key in ["cooldown","charge_clock","slow_time","shield_time","confused_time","flash","recoil","hit_grace","channel"]:
  if d.has(key):d[key]=maxf(0,d[key]-dt)
 if d.has("age"):d.age+=dt
 for key in r.get("cooldowns",{}):r.cooldowns[key]=maxf(0,r.cooldowns[key]-dt)
 var impulse=d.get("impulse",Vector2.ZERO)
 if impulse.length()>0:
  var duration=minf(dt,impulse.length()/W.IMPACT_DECELERATION)
  var after=impulse.move_toward(Vector2.ZERO,W.IMPACT_DECELERATION*duration)
  r.position+=(impulse+after)*.5*duration;d.impulse=after
 var tactics=d.get("tactics",{})
 for key in ["evade_clock","reflect_clock","reflect_window"]:
  if tactics.has(key):tactics[key]=maxf(0,tactics[key]-dt)
 var budget=dt
 if tactics.get("dash",0)>0:
  var step=minf(budget,tactics.dash);r.position+=tactics.get("dash_direction",Vector2.ZERO)*W.UNIT_MOTION[r.kind].dodge*step
  tactics.dash-=step;budget-=step
 while budget>0 and d.get("charge_phase",0)>0:
  var step=minf(budget,d.get("charge_time",0.0))
  if d.charge_phase==2:r.position+=d.get("charge_direction",Vector2.ZERO)*B.CHARGE_SPEED*step
  d.charge_time-=step;budget-=step
  if d.charge_time<=0:
   if d.charge_phase==1:d.charge_phase=2;d.charge_time=B.CHARGE_TIME
   elif d.charge_phase==2:d.charge_phase=3;d.charge_time=B.CHARGE_RECOVER
   else:d.charge_phase=0;d.charge_clock=B.CHARGE_COOLDOWN;d.state="Patrol"
 if d.get("windup",0)>0:
  var step=minf(budget,d.windup);d.windup-=step;budget-=step
 r["motor_budget"]=budget
func go(r,goal:Vector2,dt:float,speed:float,faction:String,allow_zone="",immediate=false):
 var s=state_ref.get_ref();var pos=r.get("position",goal)
 if not s.simulates_position(pos) or pos.distance_to(goal)<12:return
 if r.get("walk_goal",Vector2.INF).distance_to(goal)>60 or r.get("walk_path",[]).is_empty():
  if not immediate and scheduler!=null and is_instance_valid(scheduler.get_ref()) and scheduler.get_ref().is_processing():
   waiting[r.id]={"record":r,"goal":goal,"dt":dt+waiting.get(r.id,{}).get("dt",0.0),"speed":speed,"faction":faction,"allow":allow_zone}
   return
  var route=Array(s.logistics.route(pos,goal,faction,allow_zone))
  if route.is_empty():return
  install_route(r,goal,route)
 walk(r,dt,speed,pos)

func install_route(r,goal:Vector2,route:Array):
 route.append(goal)
 r["walk_path"]=route;r["walk_index"]=0;r["walk_goal"]=goal

func walk(r,dt:float,speed:float,pos:Vector2):
 var budget=minf(dt,r.get("motor_budget",dt))*speed;var path=r.walk_path
 while budget>0 and r.walk_index<path.size():
  var point=Vector2(path[r.walk_index]);var distance=pos.distance_to(point)
  var next=pos.move_toward(point,budget)
  pos=next;budget-=distance
  if pos.distance_to(point)<1:r.walk_index+=1
 r.position=pos
 if r.walk_index>=path.size():r.walk_path=[]

func can_walk(r)->bool:
 var s=state_ref.get_ref() if state_ref!=null else null
 return not r.get("physical",false) and not r.get("aboard",false) and r.get("hp",1)>0 and r.get("alive",true) and (s==null or s.simulates_position(r.get("position",Vector2.INF)))

func pump(deadline,threaded=false):
 var plans=0
 if threaded:
  pump_workers(deadline)
  return
 for id in waiting.keys():
  if plans>=W.ABSTRACT_ROUTE_CAP or Time.get_ticks_usec()>=deadline:break
  var job=waiting[id];waiting.erase(id)
  if not can_walk(job.record):continue
  go(job.record,job.goal,job.dt,job.speed,job.faction,job.allow,true);plans+=1
 max_plans=maxi(max_plans,plans)

func pump_workers(deadline:int):
 if waiting.is_empty() and route_requests.is_empty():return
 var s=state_ref.get_ref()
 for id in route_requests.keys():
  if Time.get_ticks_usec()>=deadline:break
  if not route_tasks.ready(id):continue
  var route=route_tasks.take(id)
  var request=route_requests[id]
  route_requests.erase(id)
  var job=waiting.get(id,{})
  if job.is_empty():continue
  var r=job.record
  if not can_walk(r):
   waiting.erase(id)
   continue
  if not is_same(r,request.record) or r.position!=request.query.from or job.goal!=request.query.to or job.faction!=request.faction or job.allow!=request.allow:continue
  if not is_same(request.roads,s.logistics.roads) or request.query.allowed!=s.logistics.allowed_zones(job.faction,job.allow):continue
  waiting.erase(id)
  if not route.is_empty():
   install_route(r,job.goal,Array(route))
   walk(r,job.dt,job.speed,r.position)
 var plans=0
 for id in waiting.keys():
  if route_tasks.tasks.size()>=route_workers or Time.get_ticks_usec()>=deadline:break
  if route_requests.has(id):continue
  var job=waiting[id]
  var r=job.record
  if not can_walk(r) or r.position.distance_to(job.goal)<12:
   waiting.erase(id)
   continue
  var query=s.logistics.request(r.position,job.goal,job.faction,job.allow)
  route_requests[id]={"query":query,"roads":s.logistics.roads,"record":r,"faction":job.faction,"allow":job.allow}
  route_tasks.submit(id,RoadSearch.route.bind(s.logistics.roads,query),true)
  plans+=1
 max_plans=maxi(max_plans,plans)

func stop_routes():
 route_tasks.drain()
 route_requests.clear()
 waiting.clear()
