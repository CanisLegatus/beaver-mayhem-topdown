extends SceneTree
## Watch + imported Yard/Cast: the exact handoff, adverse frame timing and old saves.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Yard=preload("res://scripts/jobs/guard_yard.gd")
var checks:=0
var failures:=0

func _initialize()->void:_proof.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL: ",what)

func _watch(schema:int)->Dictionary:
 var n:=Watch.create(42)
 if schema==1:n.erase("raids");n.schema=1
 else:n.raids=[[32,12,10,0,1,-60,30],[100,13,9,1,1,20,-40],[180,8,7,2,3,100,60],[260,10,8,3,2,-100,-80],[330,12,13,4,0,80,40],[420,16,7,5,4,-40,30]]
 return n

func _yard()->Node3D:
 var y:=Yard.new();root.add_child(y);y.setup(false)
 return y

func _to(n:Dictionary,at:float,y:Node3D=null)->Array:
 var dt:=at-float(n.seconds)
 var events:=Watch.tick(n,dt)
 if y:y.observe(n,dt)
 return events

func _bound_visible(y:Node3D)->bool:
 return y.cast.thief_skin.get_bone_pose_scale(y.cast.sack_joint).length()>1.0

func _load(n:Dictionary)->Dictionary:return bytes_to_var(var_to_bytes(n))
func _begin(n:Dictionary)->float:return Watch._arrival(n)+Watch.phase_seconds(n,"approach")

func _proof()->void:
 var y:=_yard()
 _check(y.cast.has_bound_sack(),"imported skeleton and bound sack")
 if failures>0:quit(1);return
 var max_grip:=0.
 for slot in 6:
  var n:=_watch(2)
  if slot>0:_to(n,float(n.raids[slot][0])-1.,y)
  _check(n.index==slot and n.lost==slot,"previous raids settle; only one ground sack lost per event")
  var start:=_begin(n)
  var bag:Node3D=y.bags[slot]
  var grip:=bag.get_node("PickupGrip") as Marker3D
  var meshes:=bag.find_children("*","MeshInstance3D",true,false)
  _check(meshes.size()==1 and int(meshes[0].mesh.get_surface_count())==1,"one mesh surface for visible ground sack")
  var ground_grip:=grip.global_position
  _to(n,start-.2,y)
  _check(n.stage=="approach" and bag.visible and not _bound_visible(y),"approaching does not own the sack")
  var before_events:=_to(n,start,y)
  var planted:Vector3=y.thief.position
  _check(n.stage=="carry" and Watch.active(n) and y.cast.player.current_animation=="pickup" and before_events.is_empty(),"pickup starts within old active interval without grab cue")
  _check(_to(n,start+.479,y).is_empty() and bag.visible and not _bound_visible(y),"precontact skin hidden; ground prop untouched")
  _check(y.thief.position.is_equal_approx(planted) and bag.position.is_equal_approx(y.sack_spots[slot]),"fixed root and ground prop until contact")
  n=_load(n)
  var expected_contact:Array=["grab"] if Watch.visitor_style(n)=="steady" else []
  _check(Watch.valid(n) and _to(n,start+Watch.CONTACT_S,y)==expected_contact,"audible middle style cues once, others remain quiet at physical contact")
  var gap:float=y.cast.hand_grip_world().distance_to(ground_grip)
  max_grip=maxf(max_grip,gap)
  _check(gap<.012,"true glove reaches the same physical rope")
  _check(not bag.visible and _bound_visible(y) and bag.global_position.distance_to(y.cast.held_sack_world_anchor())<.002,"single ownership switches at contact")
  n=_load(n)
  _check(Watch.valid(n) and _to(n,start+1.00,y).is_empty() and not bag.visible and _bound_visible(y) and y.thief.position.is_equal_approx(planted),"roundtrip after contact won't re-emit or move planted feet")
  var end_lift:=_to(n,start+Watch.PICKUP_S,y)
  _check(end_lift.is_empty() and not Watch.pickup_phase(n).is_lifting and y.cast.player.current_animation=="carry_walk" and y.thief.position.is_equal_approx(planted),"carry walk begins at same coordinates, no extra delay")
  _to(n,start+Watch.PICKUP_S+.28,y)
  _check(y.thief.position.distance_to(planted)>.08,"thief now moves with the sack")
  var finish:=start+Watch.phase_seconds(n,"carry")
  _check(_to(n,finish-.001,y).is_empty() and n.lost==slot,"still rescuable just before the original deadline")
  _check(_to(n,finish,y)==["loss"] and n.lost==slot+1 and not bag.visible and _bound_visible(y),"old deadline preserved; escapes with only one sack")
 # Each command on either side of contact, both save generations.
 for schema in [1,2]:
  for command:String in ["dogs","bang"]:
   for elapsed:float in [.15,.479,.48,.73,3.8]:
    var n:=_watch(schema)
    var start:=_begin(n)
    var live:=_yard()
    var bag:Node3D=live.bags[0]
    var events:=_to(n,start+elapsed,live)
    var owns:bool=n.seconds>=start+Watch.CONTACT_S
    _check(events.count("grab")==int(owns),"a hitch records exactly the crossed contact")
    n.outside=true
    if command=="bang":n.dogs=25.
    var origin:Vector3=bag.position
    _check(Watch.intercept(n,command),"interception legal on both sides of contact")
    _check(Watch.valid(_load(n)),"legacy and current interruptions roundtrip as-is")
    live.observe(n,0.)
    _check(bag.visible and not _bound_visible(live) and bag.position.distance_to(origin)<.002,"deterrent switches ownership in place, never drops an unlifted sack")
    _check(not live.recovery.is_empty() if owns else live.recovery.is_empty(),"physical fall exists only after contact")
    var resumed:=_yard()
    resumed.observe(_load(n),0.)
    var meta:Dictionary=resumed.recovery
    _check(resumed.bags[0].visible and not _bound_visible(resumed) and owns==not meta.is_empty(),"fresh load knows whether pickup had touched")
    if owns and elapsed<Watch.PICKUP_S:
     _check(resumed.bags[0].position.distance_to(origin)<.012,"fresh load reconstructs exact lift origin")
    _check(Watch.tick(n,Watch.phase_seconds(n,"flee")+.01).is_empty() and n.stage=="quiet" and n.lost==0,"interception doesn't cost a sack or replay grab")
    live.observe(n,0.)
    _check(bag.position.is_equal_approx(live.sack_spots[0]),"same ground prop returns to heap")
    live.free();resumed.free()
 for schema in [1,2]:
  var n:=_watch(schema)
  var audible_contacts:=0
  for i:int in Watch.visit_count(n):
   n.index=i;audible_contacts+=int(Watch.visitor_style(n)=="steady")
  n.index=0
  var events:=Watch.tick(n,Watch.DURATION)
  _check(n.finished and events.count("grab")==audible_contacts and events.count("loss")==Watch.visit_count(n) and events.count("morning")==1,"one large frame loses and cues only real sacks, once")
 print("Guard pickup ",checks," checks, ",failures," failures, max glove/rope ",max_grip*1000.," mm.")
 y.free()
 await process_frame
 quit(int(failures>0))
