extends RefCounted
## Adapt the actual actor's engineer cooldown/rotation and class charge
## rules to the station's local scene. Original Sculta meshes; no new
## simulations, persistent actors, or allocations beyond three local props.
const B=preload("res://scripts/balance.gd")
const ART={"turret":preload("res://assets/interior_combat/metro_engineer_pylon.res"),"electric":preload("res://assets/interior_combat/metro_engineer_electric.res"),"guard":preload("res://assets/interior_combat/metro_engineer_guard.res")}
const MAX_PROPS:=3
var props:Array[Dictionary]=[]
var deployments:Array[String]=[]
var rushes:=0
var dodges:=0

func clear()->void:
 for device:Dictionary in props:
  if is_instance_valid(device.sprite):device.sprite.queue_free()
 props.clear()

func _at(bridge,p:Vector3)->Vector3:
 var place:Vector2=bridge.local(p)
 return Vector3(p.x,bridge._floor_at(place,p.y),p.z)

func _new(bridge,actor,p:Vector3,kind:String)->void:
 var node:=MeshInstance3D.new()
 node.mesh=ART[kind];node.name="MetroDevice_"+kind
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 bridge.station.root_3d.add_child(node)
 var scoped:=str(actor.strategic_id)
 props.append({"tag":scoped,"actor":weakref(actor),"p":p,"kind":kind,"age":0.,"cool":1.1,"hp":48 if kind=="turret" else 24,"sprite":node})
 if deployments.size()<16:deployments.append(kind)
 node.position=p+Vector3.UP*(.012 if kind=="turret" else .92)

func deployable(id:String)->bool:
 for device:Dictionary in props:
  if device.tag==id:return true
 return false

func plan(bridge,row:Dictionary,actor,p:Vector3,goal:Vector3,seek:Vector3,dt:float,local_combat:bool,viewable:bool)->Vector3:
 row.class_locked=false
 row.dodge_clock=maxf(0.,row.dodge_clock-dt)
 row.charge_clock=maxf(0.,row.charge_clock-dt)
 if row.role=="engineer":actor.abilities.turret_clock=maxf(0.,actor.abilities.turret_clock-dt)
 if not local_combat or row.stagger>0.:
  row.class_stage="";return seek
 var d:=p.distance_to(goal)
 if row.class_stage!="":
  row.class_locked=true;row.class_time-=dt
  match row.class_stage:
   "deploy":
    if row.class_time<=0.:
     row.class_stage=""
     if viewable and props.size()<MAX_PROPS and not deployable(str(actor.strategic_id)):
      var kind:String=actor.abilities.engineer_device_kind() if actor.abilities.has_method("engineer_device_kind") else ["turret","electric","guard"][int(actor.abilities.drone_type)%3]
      _new(bridge,actor,p,kind);actor.abilities.drone_type+=1;actor.abilities.turret_clock=B.TURRET_COOLDOWN
     else:actor.abilities.turret_clock=1.
    return p
   "charge":
    if row.class_time<=0.:
     row.class_stage="rush";row.class_time=B.CHARGE_TIME
     rushes+=1
    return p
   "rush":
    var to:Vector3=row.class_goal
    if row.class_time<=0. or p.distance_to(to)<.12 or not bridge._clear_path(p,to):
     row.class_stage="recover";row.class_time=B.CHARGE_RECOVER
     return p
    return to
   "recover":
    if row.class_time<=0.:row.class_stage=""
    return p
   "sidestep":
    if row.class_time<=0.:row.class_stage=""
    return row.class_goal
 if row.role=="engineer" and viewable and row.wind<0. and d>2.4 and actor.abilities.turret_clock<=0. and not actor.abilities.deployed() and props.size()<MAX_PROPS and not deployable(str(actor.strategic_id)):
  row.class_stage="deploy";row.class_time=.62;row.class_locked=true
  return p
 if row.role=="lumberjack" and viewable and row.wind<0. and d>2.3 and d<6.4 and row.charge_clock<=0.:
  row.class_stage="charge";row.class_time=B.CHARGE_WINDUP;row.class_goal=goal
  row.charge_clock=B.CHARGE_COOLDOWN;row.class_locked=true
  return p
 if row.role in ["engineer","lumberjack"] and row.dodge_clock<=0. and row.wind<0. and d>2.0:
  for bolt:Dictionary in bridge.bolts:
   if bolt.source.get_ref()!=bridge.game.player or bolt.moving or bolt.chosen==null or bolt.chosen.get_ref()!=actor:continue
   var side:=Vector3(goal.z-p.z,0.,p.x-goal.x).normalized()*(1. if absi(str(actor.strategic_id).hash())%2==0 else -1.)
   for sign_ in [1.,-1.]:
    var to:=_at(bridge,p+side*sign_*.95)
    if not bridge._clear_path(p,to):continue
    row.class_stage="sidestep";row.class_goal=to;row.class_time=.22;row.class_locked=true;row.dodge_clock=4.
    dodges+=1;return to
   break
 return seek

func style(row:Dictionary)->Color:
 match str(row.class_stage):
  "deploy":return Color(.52,.92,1.)
  "charge","rush":return Color(1.,.55,.29)
  "sidestep":return Color(.76,.88,1.)
 return Color.WHITE

func hit(bridge,last:Vector3,foot:Vector3,origin:Vector3,amount:int)->bool:
 for i in range(props.size()-1,-1,-1):
  var row:Dictionary=props[i]
  var at:Vector3=row.p;var sweep_height:=.29 if row.kind=="turret" else .30
  # Shot footsteps are transported at a common projectile flight height;
  # use world floor and cover for the contact envelope, not billboards.
  if not bridge._swept_body(last,foot,at,sweep_height) or not bridge._clear_path(origin,at):continue
  # The same projectile may not pass through the small device to a crowd.
  row.hp-=amount
  bridge.station.feedback.confirm_hit(row.hp<=0)
  bridge.station.feedback.impact(row.sprite.global_position)
  if row.hp<=0:row.sprite.queue_free();props.remove_at(i)
  return true
 return false

func step(bridge,dt:float,moving:bool,goal:Vector3)->void:
 if moving:
  clear();return
 var owner:String=bridge._owner()
 for i in range(props.size()-1,-1,-1):
  var row:Dictionary=props[i];var actor=row.actor.get_ref()
  row.age+=dt;row.cool-=dt
  var limit:=7. if row.kind=="turret" else 6.
  if not is_instance_valid(actor) or actor.dead or actor.faction!=owner or not bridge.rows.has(row.tag) or row.age>=limit or bridge.game.strategy.state.civic_law.encounter(owner).kind!="combat":
   row.sprite.queue_free();props.remove_at(i);continue
  var p:Vector3=row.p;var target:Vector3=bridge.rows[row.tag].p if row.kind=="guard" else goal
  var d:=p.distance_to(target)
  if row.kind!="turret" and d>.7:
   var to:=_at(bridge,p.move_toward(target,2.7*dt))
   if bridge._clear_path(p,to):row.p=to
  p=row.p
  row.sprite.position=p+Vector3.UP*(.012 if row.kind=="turret" else 1.03+sin(row.age*8.)*.11)
  if row.kind!="turret":
   var motion:=target-p
   if motion.length_squared()>.03:
    row.sprite.rotation.y=lerp_angle(row.sprite.rotation.y,atan2(motion.x,motion.z),minf(1.,dt*6.))
   row.sprite.rotation.x=sin(row.age*4.)*.15+.12
   row.sprite.rotation.z=cos(row.age*3.)*.075
  if row.kind=="guard" and d<.85 and row.age>.40:
   actor.shield_time=6.;row.sprite.queue_free();props.remove_at(i);continue
  if row.kind=="guard" or row.cool>0. or d>(6.2 if row.kind=="turret" else 2.) or not bridge._clear_path(p,goal):continue
  if bridge._launch(actor,null,p,goal,false,false,"blueprint",true,10 if row.kind=="turret" else 5):
   row.cool=2.7 if row.kind=="turret" else 1.5
