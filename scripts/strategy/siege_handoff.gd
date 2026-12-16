extends RefCounted
## The rendered side and the marching side share one roster. Only walk records
## not yet in a streamed chunk, and only while the siege itself is local.
const W=preload("res://scripts/strategy/war_balance.gd")
var owner_ref:WeakRef
var road_step:=-INF

func setup(runtime)->void:owner_ref=weakref(runtime)

func depart(o:Dictionary,r:Dictionary)->void:
 var rt=owner_ref.get_ref()
 var s=rt.state
 var site:Dictionary=s.civic_sites[o.target].police
 var level=rt.game.level
 var goal:Vector2=s.territories[o.target].control
 var portal:Dictionary=rt.game.building_portals.resolve(level,site.id,goal)
 if portal.is_empty():return
 r.position=portal.approach
 r.erase("precinct_exit")

func clear_spawn(p:Vector2)->bool:
 var rt=owner_ref.get_ref()
 if rt.game.level.blocked(p,18.) or rt.game.player.position.distance_squared_to(p)<36.*36.:return false
 for a in rt.soldiers.values():
  if is_instance_valid(a) and not a.dead and not a.is_queued_for_deletion() and a.position.distance_squared_to(p)<36.*36.:return false
 return true

func entry(o:Dictionary,r:Dictionary,p:Vector2)->Vector2:
 if r.has("precinct_exit"):return Vector2.INF
 var rt=owner_ref.get_ref()
 # A later unload will have a new origin. Never reuse the route to this
 # entry point after a period of genuine local movement.
 r.erase("walk_path")
 r.erase("motor_budget")
 if clear_spawn(p):return p
 var site:Dictionary=rt.state.civic_sites[o.target].police
 if p.distance_to(site.door)<80.:
  # The previous officer or an attacker may still occupy this side of
  # the apron. Try the other real exit rather than waiting on that body.
  var alternative:Dictionary=rt.game.building_portals.resolve(rt.game.level,site.id,2.*site.door-p)
  if not alternative.is_empty() and clear_spawn(alternative.approach):return alternative.approach
  return Vector2.INF
 # The first streamed point of a column may already be taken. Stay on
 # an adjacent walkable piece of the same road, not an arbitrary free lot.
 for direction:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
  var q:=p+direction*40.
  if not rt.game.level.loaded.has(Vector2i(q/800)):continue
  if clear_spawn(q) and rt.game.level.planner.clear_body(rt.game.level,p,q):return q
 return Vector2.INF

func advance(o:Dictionary,dt:float)->void:
 if not o.has("civic_wave_size"):return
 var rt=owner_ref.get_ref()
 var s=rt.state
 var t:Dictionary=s.territories[o.target]
 var goal:Vector2=t.get("attack_position",t.control)
 var level=rt.game.level
 for r:Dictionary in o.defenders+o.soldiers:
  if r.get("physical",false) or r.get("aboard",false) or r.hp<=0:continue
  if r.get("precinct_exit",false):depart(o,r)
  if r.has("precinct_exit") or level.loaded.has(Vector2i(r.position/800)):continue
  if s.simulates_position(r.position):
   # An incident can briefly move past the streaming seam. Do not send
   # the entire unseen roster to a last contact outside streamed space.
   var destination=goal if level.loaded.has(Vector2i(goal/800)) else t.control
   s.motion.go(r,destination,dt,W.UNIT_MOTION[r.kind].sprint,r.faction,o.target)
  elif s.simulates_position(t.control) and s.simulates_province(o.target):
   approach(s,o,r,t,dt)

func approach(s,o:Dictionary,r:Dictionary,t:Dictionary,dt:float)->void:
 # Only enrolled, unseen records outside the local radius of a LOCAL order.
 # The station shares one real road; a fighter leaving the ring must instead
 # resume from its own last position. No AI, teleports, damage or extra nodes.
 if r.get("walk_path",[]).is_empty():
  if r.get("route_retry_at",0.)>s.time:return
  var recruit:bool=r.faction==t.owner and not r.has("motion")
  var road:Array=o.get("precinct_march",[]) if recruit else []
  if road.is_empty():
   # At most one new road query per strategic step, shared across sieges.
   if road_step==s.time:return
   road_step=s.time
   road=Array(s.logistics.route(r.position,t.control,r.faction,t.id,s.key(Vector2i(r.position/800))))
   if road.is_empty():
    r["route_retry_at"]=s.time+5.
    return
   if recruit:o["precinct_march"]=road
  s.motion.install_route(r,t.control,road.duplicate())
  r.erase("motor_budget")
  r.erase("route_retry_at")
 s.motion.walk(r,dt,W.UNIT_MOTION[r.kind].sprint,r.position)
