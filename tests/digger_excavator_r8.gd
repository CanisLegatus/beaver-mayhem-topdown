extends SceneTree
# Real CharacterBody3D, imported machine pivots and terrain physics; no fake
# movement or density writes. Ground and contacts derive from actual meshes.
const T=preload("res://scripts/jobs/mining/voxel_quarry.gd")
const M=preload("res://scripts/jobs/mining/excavator.gd")
const S=preload("res://scripts/jobs/mining/shift.gd")
const Asset=preload("res://assets/jobs/mining/digger-excavator.glb")
class WorkHost extends Node3D:
 var operations:=S.new()
 var notices:Array[String]=[]
 func _set_notice(v:String):notices.append(v)
var total:=0
var bad:=0
func check(ok:bool,msg:String)->void:
 total+=1
 if not ok:bad+=1;printerr("FAIL QUARRY R8 ",msg)
func _initialize()->void:_test.call_deferred()
func tick(machine,axis:Vector2,frames:int)->void:
 for i in frames:
  await physics_frame;machine.update_motion(1./60.,axis)
func grounding(host:Node3D,at:Vector3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(Vector3(at.x,6.,at.z),Vector3(at.x,-6.,at.z),1)
 return host.get_world_3d().direct_space_state.intersect_ray(q)
func _test()->void:
 var host:=WorkHost.new();root.add_child(host);host.operations.setup(2000);host.operations.begin()
 var t:=T.new();host.add_child(t);t.setup(2000)
 await physics_frame;await physics_frame
 # The old pit was over 6m below the apron. All lease variants must now
 # remain at/above the road elevation, but exhibit different relief.
 var old_min:=INF;var new_min:=INF;var max_delta:=0.
 for seed_id:int in [2000,2001,2002,2003,2004,2005]:
  t.seed_value=seed_id;t.landscape=posmod(seed_id,3)
  for z in range(-29,-3,2):
   for x in range(-14,15,2):
    new_min=minf(new_min,t._height(x,z));old_min=minf(old_min,t._legacy_height(x,z))
    max_delta=maxf(max_delta,absf(t._height(x,z)-14.))
 t.seed_value=2000;t.landscape=2
 check(new_min>=13.80 and old_min<1. and max_delta>5.,"undug lease terrain, seeded flat/hills/mound")
 var machine:=M.new();host.add_child(machine)
 check(machine.configure(host,Asset),"real imported track/body/boom/stick/bucket")
 machine.engaged=true;machine.running=true
 await tick(machine,Vector2.ZERO,60)
 var start:Vector3=machine.actor.global_position
 var fuel_before:=host.operations.tank
 var height_max:=start.y
 for i in 1500: # 25 simulated seconds
  await physics_frame;machine.update_motion(1./60.,Vector2(0.,-1.))
  height_max=maxf(height_max,machine.actor.global_position.y)
 await tick(machine,Vector2.ZERO,30)
 var end:Vector3=machine.actor.global_position
 var moved:float=start.z-end.z
 var fuel:=fuel_before-host.operations.tank
 print("R8 TRACK ROUTE start=",start," end=",end," distance=",moved," diesel=",fuel," peak=",height_max," grounded=",machine.actor.is_on_floor())
 check(moved>24. and fuel<.32 and height_max>1. and machine.actor.is_on_floor(),"tracks travel near-to-far on natural terrain with economical fuel")
 # Use a fresh flat lease for repeatable near, side and long reach checks.
 host.queue_free();await process_frame
 host=WorkHost.new();root.add_child(host);host.operations.setup(2001);host.operations.begin()
 t=T.new();host.add_child(t);t.setup(2001)
 machine=M.new();host.add_child(machine);machine.configure(host,Asset);machine.engaged=true;machine.running=true
 await tick(machine,Vector2.ZERO,60)
 var origin:Vector3=machine.actor.global_position
 var count:=0
 for offset:Vector3 in [Vector3(0.,0.,-.80),Vector3(1.45,0.,-.10),Vector3(-1.65,0.,-.20),Vector3(0.,0.,-2.55)]:
  var h:=grounding(host,origin+offset)
  check(not h.is_empty() and t.is_ancestor_of(h.collider),"actual terrain target "+str(offset))
  if h.is_empty():continue
  var old:=t.removed_total
  var started:bool=machine.scoop(h,func(hit:Dictionary):
   t.dig(hit.position,hit.normal,machine.actor.global_position,true,machine.actor.is_on_floor(),true))
  check(started,"bounded real articulated reach "+str(offset)+" error "+str(machine.cut_contact_error))
  if started:
   for i in 115:
    await physics_frame;machine.update_motion(1./60.,Vector2.ZERO)
   var moved_cells:=t.removed_total-old
   print("R8 BUCKET offset=",offset," cells=",moved_cells," contact_error=",machine.cut_contact_error)
   check(moved_cells>0 and machine.cut_contact_error<=.23,"animated real bucket contact removes terrain")
   count+=int(moved_cells>0)
 check(count>=3,"near, side and extended working arc")
 check(not machine.target_valid(origin),"never excavate directly through tracks")
 # Two downward cuts at a true exposed surface, with real collision
 # refreshed after each; retain a bounded cylindrical shaft and material ledger.
 var pos:=Vector3(2.2,0.,-7.4)
 var before_h:Dictionary=grounding(host,pos)
 var vertical_hit:=before_h
 var mined:=0
 for i in 2:
  var r:Dictionary=t.dig(vertical_hit.position,vertical_hit.normal,Vector3(2.2,0.,-6.2),true,true,false,Vector3.DOWN)
  mined+=int(r.count)
  await physics_frame;await process_frame
  vertical_hit=grounding(host,pos)
  if vertical_hit.is_empty():break
 print("R8 VERTICAL SHAFT cells=",mined," first=",before_h.get("position")," last=",vertical_hit.get("position"))
 check(not vertical_hit.is_empty() and mined>0 and before_h.position.y-vertical_hit.position.y>.38,"two real vertical drilling passes deepen a shaft")
 check(t.removed_total<T.SHIFT_CELLS,"finite accounting retained")
 # A former steep quarry is explicit QA-only terrain. Check descent into
 # a real recess independently of the new default untouched lease.
 host.queue_free();await process_frame
 host=WorkHost.new();root.add_child(host);host.operations.setup(2002);host.operations.begin()
 t=T.new();host.add_child(t);t.setup(2002,true)
 machine=M.new();host.add_child(machine);machine.configure(host,Asset);machine.engaged=true;machine.running=true
 await tick(machine,Vector2.ZERO,60)
 await tick(machine,Vector2(0.,-1.),900)
 await tick(machine,Vector2.ZERO,30)
 print("R8 STEEP DESCENT ",machine.actor.global_position," grounded=",machine.actor.is_on_floor())
 check(machine.actor.global_position.z<-13. and machine.actor.global_position.y< -2. and machine.actor.is_on_floor(),"tracked vehicle actually descends into a recess")
 # Horizontal drill cylinders intersect the real wall, including opposed
 # approach directions, and advance in the intended axis.
 for side:int in [-1,1]:
  var from:=Vector3(0.,-1.3,-12.)
  var dir:=Vector3(side,0,0)
  var h:=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+dir*9.0,1))
  check(not h.is_empty() and t.is_ancestor_of(h.collider),"physical horizontal bore surface")
  if h.is_empty():continue
  var r:Dictionary=t.dig(h.position,h.normal,from-Vector3.UP*1.52,true,true,false,dir)
  check(r.count>0 and r.count<=T.DRILL_CELLS and r.work<=T.DRILL_WORK,"drill horizontal direction and bounded bore")
  await physics_frame
 host.queue_free();await process_frame;await process_frame
 print("DIGGER_EXCAVATOR_R8 ",total-bad,"/",total)
 quit(int(bad>0))
