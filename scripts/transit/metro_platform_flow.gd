extends RefCounted
## The platform population consists of people, not a density rendering trick.
## A waiting person is one instance in a shared skin batch. The same record is
## moved between platform and carriage batches only at an open door threshold.
## Waiting records do no per-frame work. Only moving records get pose uploads.
const Track=preload("res://scripts/transit/metro_double_track.gd")
const Profile=preload("res://scripts/strategy/civilian_crowd_profile.gd")
const Vehicle=preload("res://scripts/transit/metro_vehicle.gd")
const Link=preload("res://scripts/transit/metro_interchange.gd")
const BASE:=16
const PEAK:=48
const CAP:=160 # 128 waiting, plus up to 32 travelling/turning over.
const LINK_CAP:=6 # at most six physical walkers in one interline passage in either direction
const CAB_CAP:=18
const TICK:=1./30.
const THRESHOLD:=27.12
const CITY:=Vector2(3.8,-9.6) # around the corner, behind the exit wall
const SMALL_DOORS:=[-5.,0.,5.]
const OctantArt=preload("res://scripts/visual/octant_art.gd")
const CrowdLayout=preload("res://scripts/transit/metro_crowd_layout.gd")
const ATLAS_SHADER=preload("res://scripts/transit/metro_people_atlas.gdshader")
const LOOKS:=CrowdLayout.LOOKS
const ASPECT:=[1.,1.,1.,1.,1.,1.,197./360.,173./360.,310./317.,308./360.]
var quad:QuadMesh
var residents:Array[Dictionary]=[]
var walkers:Array[Dictionary]=[]
var batches:Dictionary={}
var homes:Array[Node3D]=[]
var slots:=PackedVector2Array()
var seq:=0
var cycle:=[0,0]
var pulse:=0.
var accumulate:=0.
var spawned:=0
var entered:=0
var boarded:=0
var alighted:=0
var exited:=0
var transferred:=0
var wrong_train:=0
var closed_crossings:=0
var peak:=0
var doorway:=[0,0]
var gate_occupied:=false
# In-flight transfers survive a walk into the adjacent hall. Keys are hall IDs,
# values are journeys already out of sight, not extra station populations.
var hall_trips:Dictionary={}
var floor_stop:=""
# Only seed an unobserved far platform while the player is still in the
# straight, blind middle section of the paid U, never onto observable floor.
var pending_floor:=PackedInt32Array()
var pending_cursor:=0
var pending_owner:=""
const SEED_SLICE:=10

func setup(s,platform:Node3D,waiting:PackedVector2Array,base_points:PackedVector2Array)->void:
 homes=[platform,s.train if s.track_side==0 else s.gallery.other,s.train if s.track_side==1 else s.gallery.other]
 slots=base_points.duplicate();slots.append_array(waiting)
 floor_stop=str(s.current_stop.id)

func _new(s,side:int,slot:int,owner:String,origin_override:="",id_override:=-1)->Dictionary:
 if residents.size()>=CAP:return {}
 seq+=1
 var id:int=id_override if id_override>=0 else seq
 var origin:String=origin_override if not origin_override.is_empty() else Profile.origin(owner,id+3*side,str(s.current_stop.id))
 var r:={"id":id,"origin":origin,"look":Profile.art(origin,id/3+side),"h":1.29+.031*(id%7),"slot":slot,"side":side,"state":"wait","p":Vector2.ZERO,"path":PackedVector2Array(),"at":0,"delay":0.,"speed":1.65+.08*(id%5),"layer":-1,"ix":-1,"draw_key":"","hops":1,"aboard":false,"line":"","seat":-1,"run":"","walk":false,"octant":0,"gait":0.,"gait_pose":0,"age":0.,"other_hall":"","portal_sign":0,"ride_side":side}
 residents.append(r);peak=maxi(peak,residents.size())
 set_goal(s,r)
 return r

# A berth can operate trains and yet have NO passenger departures (foreign
# terminal unloads). Do not build an endless queue on that side. Compute
# the service table for the *incoming* stop when it is staged in the tunnel.
var lines_by_side:Array=[[],[]]
func cache_lines(s,stage_ahead:=true)->void:
 var next:String=str(s.next_stop.get("id","")) if stage_ahead and s.moving else ""
 for side in 2:
  var rows:Array=s.rail_clocks[side].entries
  if s.services_plan.enabled and not next.is_empty() and not s.line.is_empty():
   rows=s.services_plan.options(s.line,next,1 if side==0 else -1)
  var lines:Array[String]=[]
  for row in rows:
   if not row.get("alight_only",false) and not str(row.get("line","")).is_empty() and not str(row.line) in lines:lines.append(str(row.line))
  lines_by_side[side]=lines

func can_depart(side:int)->bool:return not lines_by_side[side].is_empty()

func set_goal(_s,r:Dictionary)->void:
 var lines:Array=lines_by_side[r.side]
 r.line="" if lines.is_empty() else lines[posmod(int(r.id),lines.size())]

func _batch(layer:int)->Dictionary:
 var key:=str(layer)
 if batches.has(key):return batches[key]
 if not quad:
  var mat:=ShaderMaterial.new();mat.shader=ATLAS_SHADER
  mat.set_shader_parameter("citizen_atlas",load("res://assets/character_octants/metro_crowd.webp"))
  mat.set_shader_parameter("atlas_grid",Vector2(CrowdLayout.GRID))
  quad=QuadMesh.new();quad.size=Vector2.ONE;quad.material=mat
 var m:=MultiMesh.new();m.transform_format=MultiMesh.TRANSFORM_3D
 m.use_custom_data=true;m.mesh=quad;m.instance_count=CAP;m.visible_instance_count=0
 # Manual bound prevents a 160-transform AABB scan per moving passenger.
 m.custom_aabb=AABB(Vector3(-96.,-9.,-13.),Vector3(192.,16.,78.))
 var n:=MultiMeshInstance3D.new();n.name="Passengers_"+str(layer);n.multimesh=m
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;homes[layer].add_child(n)
 var b:={"mesh":m,"node":n,"rows":[],"key":key,"layer":layer};batches[key]=b
 return b

func _undraw(r:Dictionary)->void:
 if r.ix<0:return
 var b:Dictionary=batches[r.draw_key]
 var a:Array=b.rows;var last:=a.size()-1;var ix:=int(r.ix)
 if ix!=last:
  a[ix]=a[last];a[ix].ix=ix;b.mesh.set_instance_transform(ix,a[ix].xform);b.mesh.set_instance_custom_data(ix,a[ix].uv)
 a.pop_back();b.mesh.visible_instance_count=a.size();r.ix=-1;r.layer=-1

func _draw(s,r:Dictionary,bob:=0.)->void:
 if r.state=="transfer" and _hall_key(s) not in [r.from_hall,r.other_hall]:
  _undraw(r);return
 var layer:int=1+int(r.ride_side) if r.aboard else 0
 if r.layer!=layer:
  _undraw(r)
  var to:=_batch(layer);r.ix=to.rows.size();r.draw_key=to.key;r.layer=layer;to.rows.append(r)
  var art:=LOOKS.find(r.look);r.art=maxi(0,art)
  r.uv=Color(float(CrowdLayout.OFFSETS[r.art])/CrowdLayout.NORMALIZER,0.,0.,0.);to.mesh.set_instance_custom_data(r.ix,r.uv)
  to.mesh.visible_instance_count=to.rows.size()
 var p:Vector2=r.p
 var v:Vector3
 if layer:
  var q:=Track.canonical(p,r.side);v=Vector3(q.x,0.,q.y-Track.NEAR_Z)
 else:
  # The rear paid corridor is downstairs even where it crosses the entrance's projection.
  v=Vector3(p.x,s._floor(p),p.y)
 var h:=float(r.h);v.y+=h*.5+bob
 var mm:MultiMesh=batches[r.draw_key].mesh
 var flash:=float(r.get("panic_hit",0.))
 var yaw:=posmod(int(r.get("octant",0))+(4 if layer and int(r.ride_side)==1 else 0),8)
 var pose:=clampi(int(r.get("gait_pose",0)),0,int(CrowdLayout.FRAME_COUNTS[r.art]))
 var start:=int(CrowdLayout.OFFSETS[r.art])+pose*5
 var uv:=Color(float(start)/CrowdLayout.NORMALIZER,float(yaw)/7.,clampf(flash/.28,0.,1.),0.)
 if uv!=r.uv:
  r.uv=uv;mm.set_instance_custom_data(r.ix,r.uv)
 r.xform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*h*192./174.),v);mm.set_instance_transform(r.ix,r.xform)

func panic(s,r:Dictionary,to:Vector2)->void:
 r["panic_resume"]={"state":r.state,"path":r.path,"at":r.at,"delay":r.delay,"point":r.p}
 r["panic_hit"]=.28
 _path(r,"panic",PackedVector2Array([to]))
 _draw(s,r)

func _remove(r:Dictionary)->void:
 _undraw(r);walkers.erase(r);residents.erase(r)

func _path(r:Dictionary,state:String,path:PackedVector2Array,delay:=0.)->void:
 r.state=state;r.path=path;r.at=0;r.delay=delay
 if not r.walk:walkers.append(r);r.walk=true

func _stop(r:Dictionary,state:String)->void:
 r.state=state;r.walk=false;r.path=PackedVector2Array();walkers.erase(r)
 r.gait_pose=0
 if int(r.ix)>=0 and batches.has(r.draw_key):
  r.uv.r=float(CrowdLayout.OFFSETS[r.art])/CrowdLayout.NORMALIZER
  r.uv.a=0.;batches[r.draw_key].mesh.set_instance_custom_data(r.ix,r.uv)

func _occluded_city(s)->bool:
 # CITY and its final segment lie behind solid masonry, to the side of
 # the narrow city entrance. The player cannot walk into this vestibule.
 # Also allow camera-frustum exclusion in the older concourse art.
 return s.pose.y>=-7.11 and absf(s.pose.x)<5.1 or s.pose.y>4.

func _entry_way(side:int)->PackedVector2Array:
 var p:=PackedVector2Array([Vector2(.44,-9.6),Vector2(.44,-6.8),Vector2(.68,1.3),Vector2(.68,4.),Vector2(.68,16.35),Vector2(.68,20.05)])
 if side==1:
  p.append_array(PackedVector2Array([Vector2(6.6,Track.LANDING),Vector2(Track.BRIDGE_X,Track.LANDING),Vector2(Track.BRIDGE_X,Track.MIRROR-Track.LANDING),Vector2(6.6,Track.MIRROR-Track.LANDING),Track.surface(Vector2(-5.4,22.0),1)]))
 return p

func _entry(s,r:Dictionary,from_transfer:=false)->void:
 var p:=PackedVector2Array()
 if from_transfer:
  # Resume AFTER the full U, at the exact landing coordinate previously
  # recorded in the unstreamed destination, never back inside the tunnel.
  p.append(Vector2(0.,20.05))
  if r.side==1:p.append_array(_entry_way(1).slice(6))
 else:r.p=CITY;p=_entry_way(r.side)
 p.append(Track.surface(slots[r.slot],r.side));_path(r,"enter",p);_draw(s,r)

func _wanted(time:float)->int:
 return 1+roundi(Profile.intensity(time)*(BASE-1))+roundi(PEAK*smoothstep(.43,1.,Profile.intensity(time)))

func seed_station(s,owner:String,first:bool,reserve_incoming:=0,lazy:=false)->void:
 pending_floor.clear();pending_cursor=0;pending_owner=owner
 # Called before the first frame or while the old hall is not visible.
 for r in residents.duplicate():
  if not r.aboard or homes[1+int(r.ride_side)]!=s.train or first:_remove(r)
 var before:=floor_stop
 floor_stop=str(s.next_stop.get("id",s.current_stop.id)) if s.moving else str(s.current_stop.id)
 if floor_stop!=before:hall_trips.clear()
 cache_lines(s)
 var time:float=s.clock_epoch+s.phase
 var reserve:=0
 if s.services_plan.enabled:reserve=mini(slots.size(),hall_trips.get(_hall_key(s),[]).size()+reserve_incoming)
 for side in 2:
  if not can_depart(side):continue
  for i in mini(_wanted(time),slots.size()-reserve):
   if lazy:pending_floor.append(side*slots.size()+i);continue
   _show_wait(s,owner,side,i)

func _show_wait(s,owner:String,side:int,slot:int)->void:
 var r:=_new(s,side,slot,owner)
 if not r.is_empty():r.p=Track.surface(slots[slot],side);_draw(s,r)

func _seed_slice(s)->void:
 if pending_cursor>=pending_floor.size():return
 # Both ends of the U are hidden behind a solid right-angle return. This
 # zone is reached through actual player walking, not a frustum heuristic.
 if absf(absf(s.pose.x)-Link.MID)>4.4 or absf(s.pose.y-Link.Z)>Link.R:
  pending_floor.clear();pending_cursor=0;return
 for i in SEED_SLICE:
  if pending_cursor>=pending_floor.size():break
  var q:=pending_floor[pending_cursor];pending_cursor+=1
  _show_wait(s,pending_owner,q/slots.size(),q%slots.size())
 if pending_cursor>=pending_floor.size():pending_floor.clear();pending_cursor=0


func _hall_key(s)->String:return floor_stop+":"+s.services_plan.hall_id()

func handoff(s,sign_x:int,owner:String)->void:
 var shift:=Vector2(sign_x*Link.STEP,0.)
 var carried:Array[Dictionary]=[]
 for r in walkers:
  if r.state=="transfer":carried.append(r)
 # The old hall is replaced behind two bends. Drop its batch ONCE, not one
 # erase/swap/upload per old standing person. The same real active corridor
 # walkers are reattached within this same frame before rendering.
 for batch in batches.values():
  batch.mesh.visible_instance_count=0;batch.rows.clear()
 residents.clear();walkers.clear()
 for r in carried:r.ix=-1;r.layer=-1;r.draw_key="";walkers.append(r)
 seed_station(s,owner,true,carried.size(),true)
 for r in carried:
  residents.append(r);r.p-=shift
  for i in range(int(r.at),r.path.size()):r.path[i]-=shift
  # Do not reset cursor, animation or material when the active hall changes.
  _draw(s,r)
 _restore_landings(s,owner)

func _cache_transfer(r:Dictionary,land:Vector2)->bool:
 if not hall_trips.has(r.other_hall):hall_trips[r.other_hall]=[]
 var a:Array=hall_trips[r.other_hall]
 if a.size()>=32:return false
 a.append({"id":r.id,"origin":r.origin,"look":r.look,"sign":r.portal_sign,"p":land,"side":r.side})
 return true

func _vacancy(s,preferred:int)->Vector2i:
 for side:int in [preferred,1-preferred]:
  if not can_depart(side):continue
  var slot:=_free_slot(side,slots.size())
  if slot>=0:return Vector2i(side,slot)
 return Vector2i(-1,-1)

func _restore_landings(s,owner:String)->void:
 if not s.services_plan.enabled:return
 var a:Array=hall_trips.get(_hall_key(s),[])
 while not a.is_empty() and residents.size()<CAP:
  var trip:Dictionary=a.front()
  var place:=_vacancy(s,int(trip.side))
  if place.x<0:break
  a.pop_front()
  var r:=_new(s,place.x,place.y,owner,trip.origin,trip.id)
  r.look=trip.look;r.p=trip.p;_entry(s,r,true)

func _free_slot(side:int,target:int)->int:
 var taken:=PackedByteArray();taken.resize(target)
 for i in range(pending_cursor,pending_floor.size()):
  var queued:=pending_floor[i]
  var slot:=queued%slots.size()
  if queued/slots.size()==side and slot<target:taken[slot]=1
 for r in residents:
  if r.side==side and r.slot>=0 and r.slot<target and r.state in ["wait","enter"]:taken[r.slot]=1
 for i in target:
  if not taken[i]:return i
 return -1

func demand(s,owner:String)->void:
 # Density affects entries, never the visibility of an already waiting person.
 if s.moving:return
 _restore_landings(s,owner)
 var target:=_wanted(s.clock_epoch+s.phase)
 for side in 2:
  if not can_depart(side):continue
  var slot:=_free_slot(side,target)
  if slot<0 or residents.size()>=CAP:continue
  var count:=0
  for r in walkers:
   if r.state=="enter" and r.side==side:count+=1
  if count>=5:continue
  # Stagger the same portal's departures. No new passenger is created on
  # exposed floor even when the player swivels the camera between updates.
  var jam:=false
  for r in walkers:
   if r.p.distance_squared_to(CITY)<.84:jam=true;break
  if jam:continue
  if _occluded_city(s):
   var a:=_new(s,side,slot,owner);_entry(s,a);spawned+=1

func _doors(s)->Array:return Vehicle.DOOR_X if s.services_plan.enabled else SMALL_DOORS

func _door_q(s,r:Dictionary)->float:
 return float(_doors(s)[r.gate])

func _seat_p(s,side:int,seat:int)->Vector2:
 var gates:=_doors(s);var n:=gates.size();var gate:float=gates[seat%n]
 return Track.surface(Vector2(gate+(-.46 if seat<n else .46),29.25+float(seat/n)*.74),side)

func seed_car(s,side:int,owner:String)->void:
 # Never reseed a visible train on the currently simulated platform. A new
 # run beyond the station aperture inherits new riders while the old one is gone.
 for r in residents.duplicate():
  if r.aboard and r.ride_side==side:_remove(r)
 var cap:=roundi(Profile.intensity(s.clock_epoch+s.phase)*4.)
 var gates:=_doors(s)
 for i in cap:
  var r:=_new(s,side,-1,owner)
  if r.is_empty():return
  var seat:int=(i+cycle[side])%gates.size()
  r.aboard=true;r.ride_side=side;r.seat=seat;r.gate=seat%gates.size();r.hops=1+(int(i%3==2))
  r.state="ride";r.p=_seat_p(s,side,seat);_draw(s,r)

func switch_focus(s)->void:
 for side in 2:
  var n:Node3D=s.train if s.track_side==side else s.gallery.other
  if homes[side+1]==n:continue
  homes[side+1]=n
  for b in batches.values():
   if b.layer==side+1:b.node.reparent(n,false)

func arriving_track(s,old_side:int,new_side:int)->void:
 for r in residents:
  if not r.aboard or int(r.ride_side)!=old_side:continue
  r.p=Track.surface(Track.canonical(r.p,old_side),new_side)
  r.ride_side=new_side;r.side=new_side
  _draw(s,r)
 switch_focus(s)

func refresh_destinations(s)->void:
 cache_lines(s,false)
 for r in residents:
  if r.state in ["wait","enter"]:set_goal(s,r)

func _towards_door(s,r:Dictionary,gate:int)->PackedVector2Array:
 var x:float=_doors(s)[gate];var side:=int(r.side);var q:=Track.canonical(r.p,side)
 var route:=PackedVector2Array()
 # Stay in the clear transverse aisle rather than climbing across the side
 # of the overpass ramp. The ramp projects only onto |z-LANDING| < 1.03.
 var physical:=Track.surface(q,side)
 if physical.x>6.70 and q.y<24.48:
  route.append(Track.surface(Vector2(6.48*Track.sign_of(side),q.y),side))
 route.append(Track.surface(Vector2(clampf(q.x,-6.48,6.48),24.68),side))
 route.append(Track.surface(Vector2(x+.28,25.25),side))
 route.append(Track.surface(Vector2(x+.28,28.22),side))
 route.append(_seat_p(s,side,r.seat));return route

func open_train(s,side:int,only_exit:bool)->void:
 cycle[side]+=1
 var clock=s.rail_clocks[side]
 var run:Dictionary=clock.current
 if run.is_empty():return
 var gates:=_doors(s);var n:=gates.size()
 var seats:=PackedByteArray();seats.resize(mini(CAB_CAP,2*n))
 var leavers:=PackedInt32Array();leavers.resize(n)
 for r in residents:
  if not r.aboard or r.ride_side!=side:continue
  if r.side!=side:r.p=Track.surface(Track.canonical(r.p,r.side),side);r.side=side
  if r.state!="ride" or (not only_exit and int(r.hops)>1):
   if r.seat>=0 and r.seat<seats.size():seats[r.seat]=1
   if r.state=="ride":r.hops-=1
   continue
  var gate:=int(r.seat)%n;var x:float=gates[gate];r.gate=gate
  var path:=PackedVector2Array([Track.surface(Vector2(x-.26,28.25),side),Track.surface(Vector2(x-.26,25.54),side),Track.surface(Vector2(x-.48,24.76),side)])
  _path(r,"alight",path,.30*leavers[gate]);leavers[gate]+=1
 if only_exit or float(clock.dwell_left)<6.:return
 # Oldest member at each gate gets the next seat. At most two lanes per
 # actual doorway and per train. No rider boards an alight-only service.
 var eligible:Array=residents.filter(func(r):return r.state=="wait" and r.side==side and (r.line=="" or r.line==str(run.get("line",""))))
 eligible.sort_custom(func(a,b):return a.age>b.age if not is_equal_approx(a.age,b.age) else a.id<b.id)
 var assigned:=PackedInt32Array();assigned.resize(n)
 for r in eligible:
  var best:=-1;var dist:=INF
  var q:=Track.canonical(r.p,side)
  for k in seats.size():
   var ix:=k%n
   if seats[k] or assigned[ix]>=2:continue
   var d:=absf(float(gates[ix])-q.x)+assigned[ix]*1.3
   # Finite dwell. Someone too far away waits for the next train, instead
   # of indefinitely keeping the doors open from across the concourse.
   if d<dist and d<=minf(8.5,(float(clock.dwell_left)-4.)*float(r.speed)-3.):best=k;dist=d
  if best<0:continue
  var gate:=best%n;r.seat=best;r.gate=gate;r.run=str(run.get("run_id",run.get("line","")))
  seats[best]=1;assigned[gate]+=1
  _path(r,"board",_towards_door(s,r,gate),1.25+.70*assigned[gate]+.45*leavers[gate])

func _after_alight(s,r:Dictionary)->void:
 var side:=int(r.side);var q:=Track.canonical(r.p,side)
 var path:=PackedVector2Array()
 # Cross the clear boarding aisle before turning towards the real bridge.
 path.append(Track.surface(Vector2(clampf(q.x,-6.45,6.45),24.78),side))
 if side==1:
  path.append_array(PackedVector2Array([Vector2(6.6,Track.MIRROR-Track.LANDING),Vector2(Track.BRIDGE_X,Track.MIRROR-Track.LANDING),Vector2(Track.BRIDGE_X,Track.LANDING),Vector2(6.6,Track.LANDING)]))
 path.append(Vector2(1.,20.1))
 var sign_x:=1 if int(r.id)%2 else -1
 if s.services_plan.enabled and int(r.id)%3==0:
  if s.services_plan.adjacent(sign_x).is_empty():sign_x=-sign_x
  if not s.services_plan.adjacent(sign_x).is_empty():
   var next_index:int=s.services_plan.hall+sign_x
   var other:String=str(s.services_plan.halls[next_index].id)
   var to:=floor_stop+":"+other
   var occupancy:=0
   for w in walkers:
    if w.state=="transfer" and (w.other_hall==to or w.from_hall==to):occupancy+=1
   if occupancy<LINK_CAP:
    r.from_hall=_hall_key(s);r.other_hall=to;r.to_index=next_index;r.portal_sign=sign_x
    # Offset opposite streams in a 2.26 m corridor. Turns use short
    # axis-aligned chords through the real open bends, not across a wall.
    var lane:float=.36*sign_x
    var u:=float(sign_x)*Link.X+lane
    var v:=float(sign_x)*(Link.STEP-Link.X)+lane
    var z:=Link.Z+lane
    path.append_array(PackedVector2Array([Vector2(u,20.05),Vector2(u,z),Vector2(v,z),Vector2(v,20.05)]))
    _path(r,"transfer",path);return
 path.append_array(PackedVector2Array([Vector2(-.64,16.2),Vector2(-.64,4.),Vector2(-.64,1.35),Vector2(-.42,-6.8),Vector2(-.42,-9.6),CITY]))
 _path(r,"exit",path)

func _finish(s,r:Dictionary)->void:
 match str(r.state):
  "enter":entered+=1;_stop(r,"wait")
  "board":
   r.hops=1+int(int(r.id)%3==2);boarded+=1;_stop(r,"ride")
  "alight":alighted+=1;_after_alight(s,r)
  "panic":
   if float(r.get("panic_hit",0.))>0.:
    _draw(s,r);return
   var old:Dictionary=r.panic_resume
   r.erase("panic_hit");r.erase("panic_resume")
   if old.state=="wait":_stop(r,"wait")
   else:
    var resumed:=PackedVector2Array([old.point])
    resumed.append_array(PackedVector2Array(old.path).slice(int(old.at)))
    _path(r,old.state,resumed,float(old.delay))
   _draw(s,r)
  "exit":
   if _occluded_city(s):exited+=1;_remove(r)
  "transfer":
   # This point is past BOTH elbows, already out onto the recipient deck.
   # The whole 60m hall-to-hall journey was walked even without an observer.
   if _hall_key(s)==r.other_hall:
    var place:=_vacancy(s,int(r.side))
    if place.x<0:return
    r.side=place.x;r.slot=place.y;set_goal(s,r);transferred+=1;_entry(s,r,true)
   else:
    var land:Vector2=Vector2(r.p)-Vector2(float(int(r.to_index)-int(s.services_plan.hall))*Link.STEP,0.)
    if _cache_transfer(r,land):transferred+=1;_remove(r)

func _tick(s,dt:float)->void:
 doorway[0]=0;doorway[1]=0;gate_occupied=false
 # Reverse traversal allows completion to remove its own row in O(1) from
 # the presentation batch and without affecting later actors in this tick.
 for i in range(walkers.size()-1,-1,-1):
  var r:Dictionary=walkers[i]
  if r.state=="panic":r.panic_hit=maxf(0.,r.panic_hit-dt)
  if r.delay>0.:r.delay-=dt;continue
  if r.at>=r.path.size():_finish(s,r);continue
  var target:Vector2=r.path[r.at];var old:Vector2=r.p
  var p:=old.move_toward(target,r.speed*dt*(2.15 if r.state=="panic" else 1.55 if old.y>4. and old.y<16.1 and absf(old.x)<1.5 else 1.))
  if r.state in ["board","alight"]:
   var side:=int(r.side);var before:=Track.canonical(old,side);var q:=Track.canonical(p,side)
   var clock=s.rail_clocks[side]
   var door_open:bool=s.train_open if side==s.track_side else clock.stage==1
   var slide:float=s.door_slide if side==s.track_side else clock.slide
   if q.y>=26.03 and q.y<=27.63:
    doorway[side]+=1
    if not door_open or slide<.78:continue
   if r.state=="board" and not r.aboard and (not door_open or slide<.70) and before.y<26.03:
    r.seat=-1;_path(r,"enter",PackedVector2Array([Track.surface(slots[r.slot],side)]));continue
   if (r.state=="board" and not r.aboard and q.y>=THRESHOLD) or (r.state=="alight" and r.aboard and q.y<THRESHOLD):
    if not door_open or slide<.78:closed_crossings+=1;continue
    if r.state=="board" and (clock.current.get("alight_only",false) or (r.line!="" and r.line!=str(clock.current.get("line","")))):wrong_train+=1;continue
    r.aboard=not r.aboard;r.ride_side=side
  if absf(p.x)<1.1 and absf(p.y-2.33)<1.:gate_occupied=true
  var delta_pos:=p-old
  if delta_pos.length_squared()>.000001:
   r.octant=posmod(roundi(atan2(delta_pos.x,delta_pos.y)/(TAU/8.)),8)
   r.gait=fposmod(float(r.gait)+delta_pos.length()/OctantArt.stride_for(str(r.look),float(r.h)),1.)
   var art:=maxi(0,LOOKS.find(r.look))
   r.gait_pose=OctantArt.pose_index(int(CrowdLayout.FRAME_COUNTS[art]),float(r.gait),true,str(r.look))
  else:r.gait_pose=0
  r.p=p;_draw(s,r)
  if p==target:
   r.at+=1
   if r.at>=r.path.size():_finish(s,r)

func step(s,dt:float,owner:String)->void:
 _seed_slice(s)
 accumulate+=dt
 if accumulate>=TICK:
  var delta:=minf(.10,accumulate);accumulate=0.;_tick(s,delta)
 pulse-=dt
 if pulse<=0.:
  pulse=1.
  for r in residents:
   if r.state=="wait":r.age+=1.
  demand(s,owner)
