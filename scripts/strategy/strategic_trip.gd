extends RefCounted
# Inactive trips store a deadline; pose is a read-only projection used at the
# streaming boundary or on the strategic map, never a simulation of each leg.
static func start(s, route:Array, index:int, position:Vector2, speed:float)->Dictionary:
 var base=clampi(index,0,route.size())
 var marks=PackedFloat64Array()
 var length=0.0
 var previous=position
 var last_zone=""
 var zones=[]
 var bounds=Rect2(position,Vector2.ZERO)
 for i in range(base,route.size()):
  var point=Vector2(route[i])
  length+=previous.distance_to(point)
  marks.append(length)
  bounds=bounds.expand(point)
  # Capture all crossed cells once. Some road links skip short waypoints.
  var steps=maxi(1,ceili(previous.distance_to(point)/400.0))
  for j in range(steps+1):
   var at=previous.lerp(point,float(j)/steps)
   var zone=s.key(Vector2i(at/800))
   if zone!=last_zone:zones.append([marks.size()-1,zone]);last_zone=zone
  previous=point
 return {"at":s.time,"due":s.time+length/maxf(1.0,speed),"origin":position,"speed":speed,"base":base,"marks":marks,"zones":zones,"bounds":bounds}

static func pose(trip:Dictionary, route:Array, time:float)->Dictionary:
 var marks=trip.marks
 if marks.is_empty():return {"position":trip.origin,"index":route.size(),"direction":Vector2.ZERO}
 var distance=clampf((time-float(trip.at))*float(trip.speed),0.0,float(marks[-1]))
 var lo=0
 var hi=marks.size()
 while lo<hi:
  var mid=(lo+hi)>>1
  if marks[mid]<=distance:lo=mid+1
  else:hi=mid
 var i=mini(lo,marks.size()-1)
 var index=int(trip.base)+i
 var previous=Vector2(trip.origin) if i==0 else Vector2(route[index-1])
 var next=Vector2(route[index])
 return {"position":previous.move_toward(next,distance-(0.0 if i==0 else float(marks[i-1]))),"index":route.size() if time>=float(trip.due) else index,"direction":(next-previous).normalized()}

static func near(trip:Dictionary, center:Vector2, radius:float)->bool:
 return not center.is_finite() or Rect2(trip.bounds).grow(radius+1.0).has_point(center)

static func permitted(s, trip:Dictionary, faction:String, allowed:String, leaving:String, index:int)->bool:
 for info in trip.zones:
  var zone=info[1]
  if info[0]+trip.base<index or zone==allowed or zone==leaving:continue
  if not s.access(faction,s.territories[zone].owner):return false
 return true

# Generic single-entity/party journey for plot leaders, troops on foot and old
# saves without a vehicle ID. Negative means the road closed, zero means local
# physical/waypoint movement remains authoritative, positive means ETA handled.
static func advance_record(s,r,route_index_key:String,speed:float,faction:String,allowed:String="")->int:
 if r.route.is_empty() or r.get("physical",false):return 0
 if not r.has("far_trip"):
  if s.simulates_position(r.position):return 0
  r["far_trip"]=start(s,r.route,int(r[route_index_key]),r.position,speed)
 var t=r.far_trip
 var revision=s.fleet.rules_version
 if t.get("rules",-1)!=revision or t.get("allowed","?")!=allowed:
  var reading=pose(t,r.route,s.time)
  var origin=s.key(Vector2i(Vector2(reading.position)/800))
  if not permitted(s,t,faction,allowed,origin,mini(reading.index,r.route.size()-1)):
   var destination:Vector2=r.route[-1]
   set_pose(r,route_index_key,reading)
   var path=s.logistics.route(r.position,destination,faction,allowed,origin)
   r.route=Array(path);r[route_index_key]=0
   if r.route.is_empty():return -1
   r["far_trip"]=start(s,r.route,0,r.position,speed);t=r.far_trip
  t["rules"]=revision;t["allowed"]=allowed
 if s.time>=t.due:
  set_pose(r,route_index_key,pose(t,r.route,s.time))
 elif near(t,s.local_simulation_center,s.local_simulation_radius):
  var reading=pose(t,r.route,s.time)
  if s.simulates_position(reading.position):set_pose(r,route_index_key,reading)
 return 1

static func set_pose(r,index_key:String,reading:Dictionary):
 r.position=reading.position;r[index_key]=reading.index;r.erase("far_trip")

static func materialize_record(s,r,index_key:String):
 if r.has("far_trip"):set_pose(r,index_key,pose(r.far_trip,r.route,s.time))
