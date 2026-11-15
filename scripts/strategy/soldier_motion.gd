extends RefCounted
const B=preload("res://scripts/balance.gd")
const W=preload("res://scripts/strategy/war_balance.gd")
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
 if pos.distance_to(goal)<12:return
 if r.get("walk_goal",Vector2.INF).distance_to(goal)>60 or r.get("walk_path",[]).is_empty():
  if not immediate and scheduler!=null and is_instance_valid(scheduler.get_ref()) and scheduler.get_ref().is_processing():
   waiting[r.id]={"record":r,"goal":goal,"dt":dt+waiting.get(r.id,{}).get("dt",0.0),"speed":speed,"faction":faction,"allow":allow_zone}
   return
  var route=Array(s.logistics.route(pos,goal,faction,allow_zone))
  if route.is_empty():return
  route.append(goal);r["walk_path"]=route;r["walk_index"]=0;r["walk_goal"]=goal
 var budget=minf(dt,r.get("motor_budget",dt))*speed;var path=r.walk_path
 while budget>0 and r.walk_index<path.size():
  var point=Vector2(path[r.walk_index]);var distance=pos.distance_to(point)
  var next=pos.move_toward(point,budget)
  pos=next;budget-=distance
  if pos.distance_to(point)<1:r.walk_index+=1
 r.position=pos
 if r.walk_index>=path.size():r.walk_path=[]

func pump(deadline):
 var plans=0
 for id in waiting.keys():
  if plans>=W.ABSTRACT_ROUTE_CAP or Time.get_ticks_usec()>=deadline:break
  var job=waiting[id];waiting.erase(id);var r=job.record
  if r.get("physical",false) or r.get("aboard",false) or r.get("hp",1)<=0 or not r.get("alive",true):continue
  go(r,job.goal,job.dt,job.speed,job.faction,job.allow,true);plans+=1
 max_plans=maxi(max_plans,plans)
