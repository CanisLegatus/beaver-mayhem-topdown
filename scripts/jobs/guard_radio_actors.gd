extends Node3D
## Views of independent changes in the existing yard, not another yard or pickup simulation.
const Cast=preload("res://scripts/jobs/guard_chase_cast.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
var yard
var active_nodes:Dictionary={}
var pool:Dictionary={}
var dog_and_actor_id:=-1
var release_left:=0.0

func setup(parent:Node3D)->void:
 yard=parent
 yard.add_child(self)
 for id in 5:
  pool[id]=_create(id)
  pool[id].actor.hide()

func warm_bodies()->Array[Node3D]:
 var result:Array[Node3D]=[]
 for slot:Dictionary in pool.values():result.append(slot.actor)
 return result

func _create(id:int)->Dictionary:
 var style:=Cast.new()
 style.dog_route.assign(yard.cast.dog_route);style.booth_exit=yard.cast.booth_exit
 var thief:=style.make_thief(yard)
 thief.name="RaidVisitor_%d"%id
 return {"actor":thief,"cast":style,"has_contact":false,"held_at":Vector3.ZERO,"drop_age":0.0,"drop_from":Vector3.ZERO}

func body(id:int)->Node3D:
 return active_nodes.get(id,{}).get("actor") as Node3D

func target(n:Dictionary,camera:Camera3D,window_size:Vector2,reticle:Vector2)->Dictionary:
 var best:Dictionary={}
 var distance:=INF
 if not Radio.active(n):return best
 for row:Dictionary in n.radio.actors:
  if not Radio.armed(n,row):continue
  var node:=body(row.id)
  if not is_instance_valid(node) or not node.visible:continue
  var world:=node.global_position+Vector3.UP*.94
  if camera.is_position_behind(world):continue
  var display_size:=camera.get_viewport().get_visible_rect().size
  var projected:=camera.unproject_position(world)*window_size/display_size
  var score:=((reticle-projected)/Vector2(16,26)).length_squared()
  if score<distance:
   distance=score;best={"row":row,"actor":node,"screen":projected,"hit":score<=1.}
 return best

func sync(n:Dictionary,dt:float)->void:
 var r:Dictionary=n.get("radio",{})
 if r.is_empty() or not r.get("started",false):
  _clear();return
 var hot:=not bool(r.done)
 if r.dog_id>=0:dog_and_actor_id=r.dog_id
 for row:Dictionary in r.actors:
  var id:=int(row.id)
  if not active_nodes.has(id) and hot and row.watch.index==0:active_nodes[id]=pool[id]
  if not active_nodes.has(id):continue
  _present(row,active_nodes[id],dt,id==dog_and_actor_id)
 if not hot:
  release_left+=dt
  # The raid can end earlier than the physical return route. Keep driving
  # the same actor until process ownership is returned to the room rig.
  var working:Dictionary=active_nodes.get(dog_and_actor_id,{})
  if release_left>1.8 and (working.is_empty() or working.cast.dog_mode==0):_clear()
 else:release_left=0.

func _clear()->void:
 for slot:Dictionary in active_nodes.values():
  var node:Node3D=slot.actor
  if is_instance_valid(node):node.hide()
 active_nodes.clear();dog_and_actor_id=-1

func _present(row:Dictionary,vis:Dictionary,dt:float,leads_dog:bool)->void:
 var a:Dictionary=row.watch
 var stage:=String(a.stage) if a.index==0 else "quiet"
 var id:=int(row.bag)
 var thief:Node3D=vis.actor
 var style:Cast=vis.cast
 var active:=stage in ["approach","carry","flee","escaped"]
 thief.visible=active
 if not active:
  style.tick("quiet","",0.,dt,thief,yard,-1.,false,-1.,leads_dog)
  return
 var p:=clampf(float(a.progress),0.,1.)
 var pattern:Array=a.raids[0]
 var entry:Vector3=yard.visitor_entrance(pattern[3])
 var exit:Vector3=yard.visitor_exit(pattern[4])
 var facing:float=yard._sack_yaw(id)
 var grip:Vector3=yard.sack_spots[id]+Basis(Vector3.UP,facing)*style.ground_sack_grip_local()
 var sack:=grip-Basis(Vector3.UP,facing)*style.pickup_grasp_local()
 sack.y=yard.HEAP_FLOOR
 var align:float=yard.PICKUP_ALIGNMENT if id<3 else -yard.PICKUP_ALIGNMENT
 var approach_curve:=float(pattern[5])*.01
 var exit_curve:=float(pattern[6])*.01
 var phase:=Watch.pickup_phase(a) if stage=="carry" else {}
 var bone_phase:=p
 var carry:bool=phase.get("has_contact",false)
 var presented:=stage
 var place:=entry
 var route:Dictionary={}
 var outgoing:=stage!="approach"
 match stage:
  "approach":
   route=yard.visitor_route_sample(entry,sack,p,approach_curve,align)
   if Watch.visitor_style(a)=="rush" and p<.85:presented="jog"
  "carry":
   bone_phase=float(phase.carry_progress)
   route=yard.visitor_route_sample(exit,sack,1.-bone_phase,exit_curve,align)
   if phase.is_lifting:
    presented="pickup";bone_phase=float(phase.pickup_progress)
   if a.has("sprint_at"):presented="escaped"
  "flee":
   var old:=Watch.interrupted_phase(a)
   if old.get("leg")=="approach":
    route=yard.visitor_route_sample(entry,sack,float(old.approach_progress)*(1.-p),approach_curve,align)
   else:
    route=yard.visitor_route_sample(exit,sack,(1.-float(old.get("carry_progress",0.)))*(1.-p),exit_curve,align)
   if a.last in ["salt_miss","dogs_miss"]:presented="escaped"
  "escaped":
   place=yard.visitor_escape(exit,p)
 var climb:=float(route.get("climb",-1.))
 if not route.is_empty():place=route.position
 var delta:=place-thief.position
 thief.position=place
 if climb>=0.:
  var travel:=Vector3(float(route.side)*(1. if outgoing else -1.),0.,0.)
  thief.rotation.y=atan2(-travel.x,-travel.z)
 elif presented=="pickup":
  thief.rotation.y=facing
 elif Vector2(delta.x,delta.z).length_squared()>.0001:
  var yaw:=atan2(-delta.x,-delta.z)
  thief.rotation.y=lerp_angle(thief.rotation.y,yaw,clampf(dt*17.,0.,1.))
 var label:=String(a.last)
 if label=="dogs" and a.get("dog_slow",false):label="dogs_slow"
 style.tick(presented,label,bone_phase,dt,thief,yard,float(phase.get("pickup_elapsed",-1.)),carry,-1.,leads_dog)
 if climb>=0.:
  style.pose_fence_climb(climb if not outgoing else 1.-climb,(yard.CLIMB_WALL_X*float(route.side)-place.x)*float(route.side)*(1. if outgoing else -1.),yard.CLIMB_TOP-place.y,carry or stage=="flee" and a.last in ["salt_miss","dogs_miss"])
 elif stage=="flee" and a.last=="salt_hit":
  var age:=float(a.seconds)-float(a.started)
  if age<1.17:style.pose_salt_recovery(age)
 var bag:Node3D=yard.bags[id]
 if carry:
  vis.held_at=yard.to_local(style.held_sack_world_anchor())
  vis.has_contact=true;vis.drop_age=0.
  bag.hide()
 elif row.recorded or stage=="escaped" or (stage=="flee" and a.last in ["dogs_miss","salt_miss"]):
  bag.hide();vis.has_contact=false
 elif stage=="flee" and vis.has_contact:
  if vis.drop_age<=0.:vis.drop_from=vis.held_at
  vis.drop_age+=dt
  bag.position=Vector3(vis.drop_from).lerp(yard.sack_spots[id],smoothstep(0.,.75,float(vis.drop_age)))
  bag.show()
  if vis.drop_age>.75:vis.has_contact=false
