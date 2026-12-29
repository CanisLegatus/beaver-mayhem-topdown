extends RefCounted
## Deterministic watch-clock infestation. All routes, times and remaining stock
## are saved with the current shift; neither card redeals nor reopening UI reroll.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const VERSION:=1
const EVENT_CHANCE:=18
const LARGE_CHANCE:=10 # conditional: ~1.8% of all shifts
const MAX_CAST:=25
const STEP:=.125
const SERVICE_ENGAGE_DELAY:=8.
const SERVICE_DEFEAT_DELAY:=18.
const SERVICE_RETREAT_TIME:=16.
const SERVICE_CLEAR_TIME:=10.
const FLOOR:=.04
const ITEMS:=["food","tea","coffee","ammo"]
const PORTALS:=["front","left","right","rear"]
const MAX_TIME:=Watch.SHIFT_DURATION+300. # night plus maximum service lead
const FRONT_APPROACH:=Vector3(-1.97,FLOOR,-4.88)
const REAR_APPROACH:=Vector3(0.,FLOOR,-.45)
const WINDOW_LEFT:=Vector3(-.43,1.30,-4.43)
const WINDOW_RIGHT:=Vector3(.43,1.30,-4.43)
const INSIDE:=Vector3(1.13,FLOOR,-2.62)
const REAR_AISLE:=Vector3(.06,FLOOR,-1.47)

# Floor-level navigation anchored in the authored R11 booth. Each marked
# point/corridor was sampled against actual guard walk collision at 0.18m
# and 0.34m above floor, 0.125m radius. Furniture is never a straight-line
# shortcut to the next forage destination. Reusable coarse graph, no navmesh
# rebuilds, no per-render path planning.
const ROOM_POINTS:=[Vector3(-1.35,FLOOR,-3.66),Vector3(-1.35,FLOOR,-2.85),Vector3(-1.32,FLOOR,-1.62),
 Vector3(-.65,FLOOR,-2.66),Vector3(-.55,FLOOR,-1.62),Vector3(.25,FLOOR,-2.65),Vector3(.35,FLOOR,-1.62),
 Vector3(1.13,FLOOR,-3.05),Vector3(1.25,FLOOR,-1.62),Vector3(1.72,FLOOR,-3.52),Vector3(1.8,FLOOR,-4.0),
 Vector3(2.24,FLOOR,-1.76),Vector3(.65,FLOOR,-3.03),Vector3(0.,FLOOR,-1.47),Vector3(-1.65,FLOOR,-2.25),
 Vector3(-.85,FLOOR,-3.10),Vector3(2.2,FLOOR,-1.63),Vector3(-1.6,FLOOR,-1.35)]
const ROOM_EDGES:=[[1,3,14,15],[0,2,3,4,14,15,17],[1,3,4,13,14,17],[0,1,2,4,5,6,12,13,14,15],
 [1,2,3,5,6,13,14,15,17],[3,4,6,7,12,13,15],[3,4,5,8,12,13],[5,9,10,12],[6,11,13],
 [7,10,12],[7,9],[8,16],[3,5,6,7,9],[2,3,4,5,6,8],[0,1,2,3,4,15,17],[0,1,3,4,5,14],[11],[1,2,4,14]]
const FLOOR_GRID:=["#####..####..#####.......",".......###....####.......",".......###....####.......",".......####..#####.......",
 "..#....###.#######.....##",".##........###.........##",".##........###...........",".##......................",
 "###................####..","###.............#######..","###.............#######..","###.............#######..",
 "###................####..","###......................","###...................##.","###...................##.","#########################","#########################"]
static func floor_clear(p:Vector3)->bool:
 var ix:=roundi((p.x+2.4)/.2);var iz:=roundi((p.z+4.25)/.2)
 return ix>=0 and ix<25 and iz>=0 and iz<FLOOR_GRID.size() and FLOOR_GRID[iz][ix]=="."
static func floor_segment_clear(a:Vector3,b:Vector3)->bool:
 var n:=maxi(1,ceili(a.distance_to(b)/.06))
 for i in range(n+1):
  if not floor_clear(a.lerp(b,float(i)/float(n))):return false
 return true
static func _floor_path(start:Vector3,target:int,salt:int,dog:=false)->Array:
 var from:= -1;var best:=INF
 for i in ROOM_POINTS.size():
  var d:=start.distance_squared_to(ROOM_POINTS[i])
  if d<best and floor_segment_clear(start,ROOM_POINTS[i]):from=i;best=d
 if from<0:
  # Legacy saves can stop beside a furniture leg; retreat to nearest sampled
  # aisle rather than regenerating the shift or teleporting the animal.
  for i in ROOM_POINTS.size():
   var d:=start.distance_squared_to(ROOM_POINTS[i])
   if d<best:from=i;best=d
 var queue:Array=[from];var parent:Dictionary={from:-1}
 while not queue.is_empty() and not parent.has(target):
  var id:int=queue.pop_front();var neighbors:Array=ROOM_EDGES[id]
  # Deterministic rotated breadth-first traversal yields distinct equal-short
  # paths through the aisles, while retaining the collision-checked edges.
  for j in neighbors.size():
   var n:int=neighbors[(j+posmod(salt+id,neighbors.size()))%neighbors.size()]
   if dog and mini(id,n)==11 and maxi(id,n)==16:continue
   if parent.has(n):continue
   parent[n]=id;queue.append(n)
 if not parent.has(target):return []
 var route:Array=[];var k:=target
 while k>=0:route.push_front(ROOM_POINTS[k]);k=int(parent[k])
 if not route.is_empty() and start.distance_squared_to(route[0])<.0025:route.pop_front()
 return route

# Public dog choreography route uses the same authored aisles. Return at
# the dog's current floor height, with a final exact clear fight-center point.
static func dog_route(start:Vector3,target:Vector3)->Array:
 var from:=Vector3(start.x,FLOOR,start.z);var goal:=Vector3(target.x,FLOOR,target.z)
 var from_bed:=from.x>1.75 and from.z> -1.90
 var to_bed:=goal.x>1.75 and goal.z> -1.90
 var prefix:Array=[]
 var bed_edge:=Vector3(1.72,FLOOR,-1.55)
 if from_bed:prefix=[bed_edge,ROOM_POINTS[8]];from=ROOM_POINTS[8]
 var dest:= -1;var best:=INF
 if to_bed:dest=8
 else:
  for i in ROOM_POINTS.size():
   # The two deep food points are too narrow for the larger dog's shoulders.
   if i in [11,16]:continue
   var d:=goal.distance_squared_to(ROOM_POINTS[i])
   if d<best and floor_segment_clear(ROOM_POINTS[i],goal):dest=i;best=d
 if dest<0:return []
 var route:=prefix+_floor_path(from,dest,0,true)
 if to_bed:route.append(bed_edge)
 if route.is_empty() or route.back().distance_squared_to(goal)>.0025:route.append(goal)
 for i in route.size():route[i].y=start.y
 return route


# Exterior floor sample measured against the actual guard trimesh colliders at
# two heights (0.18/0.34m), radius 0.125m. Used only on the rare escape event:
# plan once, then the ordinary fixed-step path integrator moves the animals.
const YARD_W:=51
const YARD_H:=61
const YARD_D:=.30
const YARD_X:=-7.50
const YARD_Z:=-18.30
const YARD_GRID:=[
 "##.##..#..##..#..##..#..##..#..##.###......##......",
 "#................#................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "###.............................................###",
 "#.##...........##.................##...........####",
 "###.............................................###",
 "#..######.######....................######.####...#",
 "#..######.######....................######.####...#",
 "#..######.######....................######.####...#",
 "#..######.######....................######.####...#",
 "#...#####......#.....................#............#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#....................#########....................#",
 "#....................#########....................#",
 "#....................#########....................#",
 "#....................#########....................#",
 "#..####..............#########....................#",
 "#..####..............#########....................#",
 "#..####...........................#...............#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "#.................................................#",
 "...................................................",
 "...........#...........................#...........",
 "...........#...........................#...........",
 "...........#...........................#...........",
 "...................................................",
 ".........###...........................###.........",
 "..........##...........................##..........",
 "..........##...........................##..........",
 "..........##...........................##..........",
 "..........##....###################....##..........",
 ".........###....#.....##..###.....#....###.........",
 ".........###....#.....##..###.....#....###.....#...",
 ".........###....#.....##.####.....#....###.....#...",
 ".........###....#.#.....###......##....###.....#...",
 ".........###....#.#......#........#....###.....#...",
 ".........##.....###...............#.....##.....#...",
 ".......#.###....###.........####..#....###.#...#...",
 ".........###....###.........####..#....###.....#...",
 ".........#.#....###...............#....#.#.....#...",
 ".........#......###.............#.#......#.....#...",
 "########.#......###.............#.#......#.....#...",
 "...#####.#......###################......#.....#...",
 "...#####.#...............................#.....#...",
 "...#####.#...............................#.....#..."]
# The north fence rail is at z=-18.70, y=1.84; side rail x=±8.04.
# Clear floor approaches and landings measured outside tree trunks and gate.
const SIDE_LANES:=[-17.70,-17.10,-16.50,-15.90,-15.30]
const NORTH_LANES:=[-5.70,-3.90,-1.20,.60,2.40,3.30]
# Offline reverse cardinal BFS for each fence approach (left 5, right 5,
# north 6). Per cell: 0 east, 1 south, 2 west, 3 north, 4 goal, 255 blocked.
# Compressed lookup fields prevent a 25-animal route-planning frame hitch.
# Generated exclusively from YARD_GRID above; decompress at most once/lane.
const YARD_ROUTE_FIELDS:=[
 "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"]
static var yard_fields:Dictionary={}
# Refined shortcut mask with the 12cm conservative margin precomputed.
# Full lookup is 201×241 bytes, compressed here to avoid repeated 5-cell tests.
const YARD_FINE_MASK:="eNrt3WFzgyAMgGH4/396t1vvdlbUBBIg8c2nerjAI9UC2q6Uv6jlP+pvNF67lZVj1FZIy2NDLpIFhpw2PtvNHY9lp/StvztsN8oeGY1csiJ5WOQYDSApIXU5wwqyQQABAgQIECBAgAABAgQIECBAgAABAgQIECBAgAABAgRICxKXU1qRBhKQUrJDdBZLfk+uch89eSyPrJUjNqTSI/tC0pzsOSCZPkcueLPsmjaoIefnct0kyjaoJWEgPUn2gLSuFUCAAAECBAgQIECAPELqXWNnzSqVE6vkEOXittc8vydvXkitijeP18JLR9rMkJgBBAgQIECA7AeR3nPZHaK4fQQECBAgQIAAAQIECJBBiFFVyyFWlQEBAgQIkDiQQRoQ65XG0bebD6S/IUBcBo3dLdlt9LseEjiAAAECBAgQIECAAAECBAgQIECAAAGyHFITRCZIfV/M7j6v6qLd/AECBAgQIECAAAk1JMoyaMwDSTOzX9EjHr9gu+hkt6sXCBCveneAOBya2BfLxZDNkwIBAgQIECDq/26g/pbPHEixDSAvg8gq84T4z9mnQbxniNkgj+fUU6PeDdHydoWoewpIOojgO8AhIAUIkAHI82+d3/9Mwi6QU1mXA4gjRDFeAjITIrqhCWQmRFjhLpASEKI/mSUTIEFyIKL1Jat5tXRe0wf57DbcI3fLLpoeaY/n5EfJcsnmarwiyf29DxAgqyHtk30dpPtkzwMxGqKYQVaPtYDsDNF8sntBXO9hDEyjN4Ecr4xzINVi0Kg4SHdIIIKlHHuIbK4iXKZNA5FVAgSIM8T4iS0gsSFPjQISCuL5cCaQPoh/AAECxAbyA6hfkpE="
static var yard_fine:PackedByteArray=[]


static func _yard_xy(p:Vector3)->Vector2i:
 return Vector2i(clampi(roundi((p.x-YARD_X)/YARD_D),0,YARD_W-1),clampi(roundi((p.z-YARD_Z)/YARD_D),0,YARD_H-1))
static func _yard_point(cell:Vector2i)->Vector3:
 return Vector3(YARD_X+cell.x*YARD_D,FLOOR,YARD_Z+cell.y*YARD_D)
static func _yard_clear(cell:Vector2i)->bool:
 return cell.x>=0 and cell.x<YARD_W and cell.y>=0 and cell.y<YARD_H and YARD_GRID[cell.y][cell.x]=="."
static func _yard_near(p:Vector3)->Vector2i:
 var cell:=_yard_xy(p)
 if _yard_clear(cell):return cell
 var best:=Vector2i(-1,-1);var distance:=INF
 for y in range(cell.y-4,cell.y+5):
  for x in range(cell.x-4,cell.x+5):
   var here:=Vector2i(x,y)
   if not _yard_clear(here):continue
   var d:=_yard_point(here).distance_squared_to(p)
   if d<distance:best=here;distance=d
 return best
static func yard_segment_clear(a:Vector3,b:Vector3)->bool:
 if yard_fine.is_empty():yard_fine=Marshalls.base64_to_raw(YARD_FINE_MASK).decompress(201*241,FileAccess.COMPRESSION_DEFLATE)
 if yard_fine.size()!=201*241:return false
 var steps:=maxi(1,ceili(a.distance_to(b)/.075))
 for i in range(steps+1):
  var p:=a.lerp(b,float(i)/float(steps))
  var x:=clampi(roundi((p.x-YARD_X)/.075),0,200);var z:=clampi(roundi((p.z-YARD_Z)/.075),0,240)
  if yard_fine[z*201+x]==0:return false
 return true

static func _yard_path(start:Vector3,goal:Vector3,field_id:int)->Array:
 if yard_segment_clear(start,goal):return [goal]
 var a:=_yard_near(start)
 if a.x<0:return []
 if not yard_fields.has(field_id):
  yard_fields[field_id]=Marshalls.base64_to_raw(YARD_ROUTE_FIELDS[field_id]).decompress(YARD_W*YARD_H,FileAccess.COMPRESSION_DEFLATE)
 var field:PackedByteArray=yard_fields[field_id]
 if field.size()!=YARD_W*YARD_H:return []
 var cell:=a;var raw:Array=[];var last_direction:= -1
 var axes:=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
 # Follow the prevalidated distance gradient, bounded to this small map.
 for _i in YARD_W*YARD_H:
  var direction:int=field[cell.y*YARD_W+cell.x]
  if direction!=last_direction:raw.append(_yard_point(cell));last_direction=direction
  if direction==4:break
  if direction>3:return []
  cell+=axes[direction]
  if not _yard_clear(cell):return []
 if raw.is_empty() or raw.back().distance_to(goal)>.05:return []
 var smoothed:Array=[];var here:=start;var i:=0
 if not yard_segment_clear(start,raw[0]):smoothed.append(raw[0]);here=raw[0];i=1
 while i<raw.size():
  var far:=i
  # Check furthest point first; typically only one or two tests when the
  # actor is among the open spaces near the bins.
  for j in range(raw.size()-1,i,-1):
   if yard_segment_clear(here,raw[j]):far=j;break
  if here.distance_squared_to(raw[far])>.001:smoothed.append(raw[far]);here=raw[far]
  i=far+1
 if here.distance_squared_to(goal)>.001:smoothed.append(goal)
 return smoothed

static func _panic_escape(a:Dictionary)->void:
 # Independently assign left, right and north openings. The lane lattice is
 # offset by actor ID, so a swarm does not converge into one file.
 var direction:=posmod(int(a.id),3)
 var lane:=int(a.id/3)
 var points:Array=[]
 var start:Vector3=a.pos
 if absf(start.x)>8.06 or start.z< -18.76:
  # Already outside on a completed/aborted crossing; continue outward.
  _path(a,[start+Vector3(signf(start.x)*1.25,0.,-.65)],"escape");return
 if direction==2:
  var x:float=NORTH_LANES[lane%NORTH_LANES.size()]
  var goal:=Vector3(x,FLOOR,-17.70)
  points=_yard_path(start,goal,10+lane%NORTH_LANES.size())
  if points.is_empty() and start.distance_to(goal)>.10:points.append(goal)
  points.append_array([Vector3(x,FLOOR,-18.04),Vector3(x,.45,-18.35),Vector3(x,1.10,-18.48),Vector3(x,1.90,-18.60),Vector3(x,1.92,-18.80),Vector3(x,1.10,-18.98),Vector3(x,.18,-19.19),Vector3(x,FLOOR,-19.72)])
 else:
  var side:= -1. if direction==0 else 1.
  var z:float=SIDE_LANES[lane%SIDE_LANES.size()]
  var goal:=Vector3(side*7.20,FLOOR,z)
  points=_yard_path(start,goal,direction*SIDE_LANES.size()+lane%SIDE_LANES.size())
  if points.is_empty() and start.distance_to(goal)>.10:points.append(goal)
  points.append_array([Vector3(side*7.42,.18,z),Vector3(side*7.60,.55,z),Vector3(side*7.77,1.20,z),Vector3(side*7.93,1.90,z),Vector3(side*8.15,1.91,z),Vector3(side*8.30,1.16,z),Vector3(side*8.48,.46,z),Vector3(side*8.75,FLOOR,z),Vector3(side*9.38,FLOOR,z-.32)])
 a.panic_lane=direction
 _path(a,points,"escape")

static func _panic_prepare(a:Dictionary,now:float)->void:
 a.panic=true
 if a.phase=="roof" or a.phase=="roof_exit":_roof_descend(a,true);return
 if a.phase=="sack":_sack_cancel(a,now,true);return
 if a.phase=="pressure":_pressure_cancel(a,now,true);return
 if a.phase in ["waiting","gone","escape","exit_room"]:return
 # If on a physical obstacle, use the already-traversed ascent in reverse
 # until grounded; if beyond a room portal, finish its inside descent.
 # Never teleport or take a straight line through a desk, wall or hopper.
 if a.phase=="enter_yard":
  var back:Array=[]
  for j in range(a.index-1,-1,-1):back.append(a.path[j])
  back.append(Vector3(a.side*8.73,FLOOR,float(a.lane)-.5))
  _path(a,back,"escape");return
 if a.phase=="enter_room":
  if a.inside:return
  var back:Array=[]
  for j in range(a.index-1,-1,-1):
   back.append(a.path[j])
   if a.path[j].y<=.20:break
  _path(a,back,"yard");a.next=now;return
 if not a.inside and a.pos.y>.20:
  var back:Array=[]
  for j in range(a.index-1,-1,-1):
   back.append(a.path[j])
   if a.path[j].y<=.20:break
  # An elevated start at the first waypoint must finish at a real floor
  # waypoint rather than invent a route through the hopper.
  if back.is_empty() or back.back().y>.20:
   back=[]
   for j in range(a.index,a.path.size()):
    back.append(a.path[j])
    if a.path[j].y<=.20:break
  if not back.is_empty():_path(a,back,"yard");a.next=now;return
 if a.inside:
  # The room's floor graph owns the actual exit; don't overwrite a perch.
  if a.pos.y>.20 and not a.path.is_empty():return
  _path(a,[],"inside");a.next=now
 else:_panic_escape(a)

static func seed_state(seed_value:int,forced_count:=0,forced_start:=-1.)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard-raccoons-v1",seed_value])
 var has_event:=rng.randi_range(0,99)<EVENT_CHANCE
 var mass:=rng.randi_range(0,99)<LARGE_CHANCE
 var count:=rng.randi_range(15,25) if mass else rng.randi_range(2,8)
 if forced_count>0:count=clampi(forced_count,2,MAX_CAST);has_event=true
 var start:=float(rng.randi_range(65,480))
 if forced_start>=0.:start=forced_start
 var rows:Array=[]
 if has_event:
  for i:int in count:
   var side:float=-1. if i%2==0 else 1.
   var lane:= -16.20+float((i >> 1)%7-3)*.40+rng.randf_range(-.12,.12)
   var p:=Vector3(side*8.50,FLOOR,lane-.9)
   rows.append({"id":i,"at":start+float(rng.randi_range(0,20))*.45,"pos":p,"yaw":0.,"phase":"waiting",
    "inside":false,"portal":"","cross":-1,"crossing_out":false,"path":[],"index":0,"serial":0,"next":0.,"wait_until":0.,
    "pace":rng.randf_range(.62,1.10),"side":side,"lane":lane,"entry_portal":"","loot_next":0.,"loot_serial":0})
 return {"schema":VERSION,"phase":"waiting" if has_event else "none","start":start,"last":0.0,
  "count":rows.size(),"actors":rows,"service_due":-1.,"service_at":-1.,"service_end":-1.,"service_started":false,"service_attempt":0,"service_failed":false,"service_failure_selected":false,"service_retreat_due":-1.,"service_defeats":0,"pressures":{},"destroyed_sacks":[],"service_door_attempted":false,"service_door_owned":false,"dog_until":0.,"dog_id":-1,"dog_serial":0,"dog_paid_serial":-1,
  "damage":{"food":0,"tea":0,"coffee":0,"ammo":0},"scared":0}

static func valid(v:Variant)->bool:
 if not v is Dictionary or v.get("schema")!=VERSION or v.get("phase") not in ["waiting","none","active","service","done"]:return false
 var actors=v.get("actors")
 if not actors is Array or actors.size()>MAX_CAST or int(v.get("count",-1))!=actors.size():return false
 for key:String in ["start","last","service_due","service_at","service_end","dog_until"]:
  var t=v.get(key)
  if not (t is float or t is int) or not is_finite(float(t)) or t>MAX_TIME or t< -1.:return false
 for i in actors.size():
  var a=actors[i]
  if not a is Dictionary or a.get("id")!=i:return false
  if a.get("phase") not in ["waiting","enter_yard","yard","enter_room","inside","exit_room","escape","hide","gone","pressure","roof","roof_exit","sack","sack_exit","pressure_exit"]:return false
  if not a.get("pos") is Vector3 or not a.pos.is_finite() or a.pos.length()>40.:return false
  if not a.get("path") is Array or a.path.size()>24:return false
  for p in a.path:
   if not p is Vector3 or not p.is_finite() or p.length()>40.:return false
  if not a.get("index") is int or a.index<0 or a.index>a.path.size():return false
  if not a.get("inside") is bool or a.get("portal") not in ["","front","left","right","rear"]:return false
  if not a.get("entry_portal") in ["","front","left","right","rear"]:return false
  for k:String in ["at","next","pace","lane","side","wait_until","loot_next","yaw"]:
   var n=a.get(k)
   if not (n is int or n is float) or not is_finite(float(n)):return false
  for k:String in ["serial","cross","loot_serial"]:
   if not a.get(k) is int:return false
  if not a.get("crossing_out") is bool:return false
  if a.has("panic") and not a.panic is bool:return false
  if a.has("panic_lane") and (not a.panic_lane is int or a.panic_lane<0 or a.panic_lane>2):return false
  if a.has("panic_at") and (not (a.panic_at is float or a.panic_at is int) or not is_finite(float(a.panic_at))):return false
 if v.has("service_failed") and not v.service_failed is bool:return false
 if v.has("service_attempt") and (not v.service_attempt is int or v.service_attempt<0):return false
 if v.has("pressures") and not v.pressures is Dictionary:return false
 if v.has("destroyed_sacks"):
  if not v.destroyed_sacks is Array or v.destroyed_sacks.size()>6:return false
  for index in v.destroyed_sacks:
   if not index is int or index<0 or index>5:return false
 if v.has("bill_count"):
  if not v.bill_count is int or v.bill_count<0 or v.bill_count>MAX_CAST:return false
  if v.bill_count>0:
   if v.get("bill_stage") not in ["pending","approach","wait","enter","collect","exit","return","returned"] or not v.get("bill_settled") is bool:return false
   for key in ["bill_started","bill_clock","bill_last","bill_crew_end"]:
    if v.has(key) and (not (v[key] is int or v[key] is float) or not is_finite(float(v[key])) or v[key]<0 or v[key]>MAX_TIME):return false
   for key in ["bill_path","bill_return"]:
    if v.has(key):
     if not v[key] is Array or v[key].size()>256:return false
     for point in v[key]:
      if not point is Vector3 or not point.is_finite() or point.length()>40.:return false
 var damage=v.get("damage")
 if not damage is Dictionary:return false
 for k in ITEMS:
  if not damage.get(k) is int or damage[k]<0 or damage[k]>1000:return false
 return v.get("dog_id") is int and v.dog_id>=-1 and v.dog_id<actors.size() and v.get("scared") is int

static func attach(n:Dictionary)->Dictionary:
 if not valid(n.get("raccoons")):
  n.raccoons=seed_state(int(n.seed))
  # Never backdate a new event into a legacy already-played watch.
  if float(n.get("seconds",0.))>0.:
   n.raccoons.phase="none";n.raccoons.actors=[];n.raccoons.count=0
   n.raccoons.last=float(n.seconds)
 return n.raccoons

static func call_service(v:Dictionary,seed_value:int,now:float)->int:
 if v.phase!="active" or v.service_due>=0.:return -1
 var rng:=RandomNumberGenerator.new();rng.seed=hash(["guard-control-v1",seed_value]) if int(v.get("service_attempt",0))==0 else hash(["guard-control-v1",seed_value,v.service_attempt])
 var delay:=rng.randi_range(180,300)
 v.service_due=now+float(delay)
 v.service_attempt=int(v.get("service_attempt",0))+1
 return delay

static func active(v:Dictionary)->bool:return v.get("phase") in ["active","service"]
static func dog_busy(v:Dictionary,now:float)->bool:return active(v) and int(v.get("dog_id",-1))>=0 and now<float(v.get("dog_until",0.))

static func _rng(seed_value:int,a:Dictionary)->RandomNumberGenerator:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["raccoon-route-v1",seed_value,a.id,a.serial])
 a.serial+=1
 return rng

static func _path(a:Dictionary,points:Array,phase:String,portal:="",cross:=-1,out:=false)->void:
 a.path=points;a.index=0;a.phase=phase;a.portal=portal;a.cross=cross;a.crossing_out=out

static func _entry_fence(a:Dictionary,out:=false)->Array:
 var x:float=a.side
 var z:float=a.lane
 var p:Array=[Vector3(x*8.47,FLOOR,z),Vector3(x*8.29,.49,z),Vector3(x*8.18,1.14,z),Vector3(x*8.04,1.83,z),
  Vector3(x*7.82,1.88,z),Vector3(x*7.60,1.05,z),Vector3(x*7.42,FLOOR,z)]
 if out:p.reverse()
 return p

static func _front_hub(a:Dictionary)->Vector3:
 return Vector3(float(a.side)*(1.78+float(a.id%4)*.36),FLOOR,-7.05+float(a.id%5-2)*.32)

static func _yard_wander(a:Dictionary,seed_value:int)->void:
 var r:=_rng(seed_value,a)
 var side:float=a.side
 var front:=_front_hub(a)
 var n:=r.randi_range(0,5)
 var x:=side*(2.2+r.randf_range(0.,1.4))
 var points:Array=[]
 # Some of the first arrivals linger behind the bins and sniff along the
 # fence rather than following the same central walk as the whole swarm.
 if a.pos.z< -14.5 and n>=4:
  points.append(Vector3(side*r.randf_range(2.2,6.65),FLOOR,r.randf_range(-17.,-15.15)))
  if n==5:points.append(Vector3(side*r.randf_range(1.7,5.8),FLOOR,r.randf_range(-17.,-15.15)))
  _path(a,points,"yard");return
 if a.pos.z>-4.7: # return around the cabin, never through an exterior wall.
  points.append(Vector3(side*3.42,FLOOR,-.18));points.append(Vector3(side*3.42,FLOOR,-4.88))
 if a.pos.z< -11.9:points.append(Vector3(side*1.72,FLOOR,-11.65))
 points.append(front)
 match n:
  0: # climb one of the true steel hopper lanes beside the sacks, investigate edge.
   # Measured GLB hopper faces z=-12.56 and rails y=1.24 (left)
   # / .82 (right), x=±2.8..6.7. Stay on actual rim, then descend.
   var top:=1.25 if side<0. else .84
   var x_hopper:=side*(4.1+float(a.id%4)*.26)
   points.append(Vector3(side*1.68,FLOOR,-11.65))
   points.append(Vector3(x_hopper,FLOOR,-12.20))
   points.append(Vector3(x_hopper,top*.48,-12.34))
   points.append(Vector3(x_hopper,top,-12.55))
   points.append(Vector3(x_hopper+side*.42,top,-12.55))
   points.append(Vector3(x_hopper+side*.42,top*.49,-12.34))
   points.append(Vector3(x_hopper+side*.42,FLOOR,-12.20))
   points.append(Vector3(side*1.68,FLOOR,-11.65))
  1:points.append(Vector3(x,FLOOR,-6.5-r.randf_range(0.,2.8)))
  2:points.append(Vector3(side*1.6,FLOOR,-13.6-r.randf_range(0.,1.1)))
  _:points.append(Vector3(side*3.36,FLOOR,-4.88));points.append(Vector3(side*3.36,FLOOR,-1.2))
 _path(a,points,"yard")

static func _portal_route(key:String,variant:=0)->Array:
 # The exterior threshold remains exact. Left/right routes descend from
 # opposite real desk edges; fronts/rears lead into different aisle nodes.
 match key:
  "front":return [FRONT_APPROACH,Vector3(-1.97,FLOOR,-4.56),Vector3(-1.97,FLOOR,-4.19),Vector3(-1.41,FLOOR,-3.82),ROOM_POINTS[0]]
  "left","right":
   var sign_x:= -1. if key=="left" else 1.
   var points:Array=[Vector3(sign_x*.43,FLOOR,-5.03),Vector3(sign_x*.43,.56,-4.69),Vector3(sign_x*.43,1.30,-4.56),Vector3(sign_x*.43,1.30,-4.30),Vector3(sign_x*.43,.82,-3.98)]
   var left_descent:=key=="left" if variant%3!=2 else key=="right"
   if left_descent:points.append_array([Vector3(-.83,.82,-3.78),Vector3(-1.13,.37,-3.68),ROOM_POINTS[0]])
   else:points.append_array([Vector3(.81,.82,-3.78),Vector3(1.13,.37,-3.52),ROOM_POINTS[7]])
   return points
  _:return [REAR_APPROACH,Vector3(0.,FLOOR,-.75),Vector3(0.,FLOOR,-1.13),REAR_AISLE,ROOM_POINTS[13]]

static func _cross_idx(key:String)->int:return 3 if key in ["left","right"] else 2

static func _room_approach(a:Dictionary,key:String)->void:
 var points:Array=[];var side:float=a.side
 if a.pos.z>-4.7:
  points.append(Vector3(side*3.42,FLOOR,-.18));points.append(Vector3(side*3.42,FLOOR,-4.88))
 points.append(_front_hub(a))
 if key=="rear":
  points.append(Vector3(3.35,FLOOR,-4.88));points.append(Vector3(3.35,FLOOR,-1.22));points.append(Vector3(2.85,FLOOR,-.18))
 var start:=points.size()
 var variant:=int(a.id+a.serial)%3
 var portal:=_portal_route(key,variant)
 points.append_array(portal)
 a.entry_portal=key;a.entry_variant=variant;a.forage=""
 _path(a,points,"enter_room",key,start+_cross_idx(key))

static func _interior_wander(a:Dictionary,seed_value:int)->void:
 var r:=_rng(seed_value,a)
 # Different physical supply areas plus several harmless inspection points.
 # No resource loss until that animal reaches its own target and pauses.
 var options:Array=[[11,"food"],[16,"food"],[9,"tea"],[10,"coffee"],[12,"ammo"],[15,"ammo"],
  [2,""],[14,""],[17,""],[4,""],[5,""],[6,""],[8,""]]
 var choice:Array=options[r.randi_range(0,options.size()-1)]
 if int(a.get("forage_node",-1))==int(choice[0]):choice=options[(options.find(choice)+1)%options.size()]
 var dest:int=choice[0]
 a.forage=choice[1];a.forage_node=dest
 var origin:Vector3=a.pos
 var route:Array=[]
 if origin.y>.20: # Possible older saved perched animal: step down first.
  origin=Vector3(origin.x,FLOOR,origin.z);route.append(origin)
 route.append_array(_floor_path(origin,dest,int(a.id+a.serial)))
 _path(a,route,"inside")

static func _exit_room(a:Dictionary,key:String)->void:
 var variant:=int(a.get("entry_variant",a.id%3))
 var portal:=_portal_route(key,variant)
 var dest:int=ROOM_POINTS.find(portal.back())
 var path:=_floor_path(a.pos,dest,int(a.id+a.serial)) if dest>=0 else []
 # The first reversed route point is the same floor anchor; no duplicate.
 portal.reverse()
 var base:=path.size()
 if not path.is_empty() and path.back()==portal.front():path.pop_back();base-=1
 path.append_array(portal)
 path.append(_front_hub(a) if key!="rear" else Vector3(3.35,FLOOR,-.18))
 var cross:int=base+portal.size()-_cross_idx(key)
 _path(a,path,"exit_room",key,cross,true)

static func _escape(a:Dictionary)->void:
 if a.get("panic",false):_panic_escape(a);return
 var side:float=a.side
 var points:Array=[]
 if a.pos.z>-4.7:
  points.append(Vector3(side*3.42,FLOOR,-.18));points.append(Vector3(side*3.42,FLOOR,-4.88))
 points.append(_front_hub(a));points.append(Vector3(side*1.70,FLOOR,-15.58))
 points.append_array(_entry_fence(a,true))
 points.append(Vector3(side*8.60,FLOOR,float(a.lane)-1.2))
 _path(a,points,"escape")

static func scare(v:Dictionary,origin:Vector3,radius:=24.0)->int:
 if not active(v):return 0
 var count:=0
 for a:Dictionary in v.actors:
  if a.phase in ["waiting","gone","escape","exit_room","hide"] or a.get("permanent_retreat",false):continue
  if origin.distance_squared_to(a.pos)>radius*radius:continue
  if a.phase in ["roof","roof_exit"]:_roof_descend(a,true)
  elif a.phase=="sack":_sack_cancel(a,float(v.last),true)
  elif a.phase=="pressure":_pressure_cancel(a,float(v.last),true)
  elif a.inside:
   # Finish the physical desk descent before hiding or turning for an exit.
   # Otherwise a scared animal can hang in the air above the table.
   if a.phase=="enter_room" and a.pos.y>.22:a.scare_pending=true
   else:_path(a,[],"hide");a.wait_until=v.last+8.
  elif a.phase=="enter_yard":
   var retreat:Array=[]
   for i in range(a.index-1,-1,-1):retreat.append(a.path[i])
   retreat.append(Vector3(a.side*8.6,FLOOR,float(a.lane)-1.2))
   _path(a,retreat,"escape")
  elif a.phase=="enter_room" or a.pos.y>.15:
   # Back down the actual route before departing; never fly directly
   # from a sill or hopper to the fence behind a solid wall.
   var retreat:Array=[]
   for i in range(a.index-1,-1,-1):retreat.append(a.path[i])
   retreat.append(_front_hub(a))
   retreat.append(Vector3(a.side*1.7,FLOOR,-15.58))
   retreat.append_array(_entry_fence(a,true))
   retreat.append(Vector3(a.side*8.6,FLOOR,float(a.lane)-1.2))
   _path(a,retreat,"escape")
  else:_escape(a)
  v.scared+=1;count+=1
 return count

static func hit(v:Dictionary,id:int)->bool:
 if not active(v) or id<0 or id>=v.actors.size():return false
 var a:Dictionary=v.actors[id]
 if a.phase in ["waiting","gone"] or a.get("permanent_retreat",false):return false
 a.permanent_retreat=true
 if int(v.dog_id)==id:v.dog_id=-1;v.dog_until=0.
 if a.phase not in ["escape","exit_room"]:
  if a.phase=="hide":a.wait_until=MAX_TIME
  else:_panic_prepare(a,float(v.last))
 return true

static func _finish_path(a:Dictionary,now:float)->void:
 var old:String=a.phase
 a.path=[];a.index=0;a.portal="";a.cross=-1
 match old:
  "enter_yard":a.phase="yard";a.next=now+.4+float(a.id%7)*.29
  "exit_room":a.phase="yard";a.next=now if a.get("panic",false) else now+.2
  "enter_room":
   if a.get("scare_pending",false):a.phase="hide";a.wait_until=now+8.;a.scare_pending=false
   else:a.phase="inside";a.next=now+.2;a.loot_next=now+4.+float(a.id%4)*.5
  "escape":a.phase="gone"
  "pressure","sack":a.next=now
  "roof":a.next=now+3.+float(a.id%4)
  "roof_exit":
   a.phase="yard";a.next=now
   if a.get("roof_flee",false):_escape(a)
  "pressure_exit":
   a.phase="yard";a.next=now
   if a.get("pressure_flee",false):_escape(a)
  "sack_exit":
   a.phase="yard";a.next=now
   if a.get("sack_flee",false):_escape(a)
  "yard","inside":a.next=now if a.get("panic",false) else now+.9+float(a.serial%5)*.54

# Shared deterministic segment speed. Prediction uses precisely the same
# piecewise integrator as the authoritative 8 Hz watch; no per-frame RNG.
static func segment_speed(a:Dictionary,from:Vector3,to:Vector3)->float:
 var panic:bool=a.get("panic",false)
 var pace:float=a.pace*((2.6+float(a.id%4)*.17) if panic else 1.9 if a.phase in ["escape","exit_room"] else 1.)
 if absf(to.y-from.y)>.20:pace*=.65 if panic else .72
 return pace

static func render_position(a:Dictionary,last:float,now:float,open:Dictionary)->Vector3:
 var at:Vector3=a.pos
 var budget:=clampf(now-last,0.,STEP)
 var index:int=a.index
 var path:Array=a.path
 var size:=path.size()
 if budget<=.00001 or index>=size:return at
 var portal:String=a.portal
 var cross:int=a.cross
 while budget>.00001 and index<size:
  if portal!="" and index==cross and not open.get(portal,false):break
  var p:Vector3=path[index]
  var pace:=segment_speed(a,at,p)
  var distance:=at.distance_to(p)
  if distance>pace*budget:return at.move_toward(p,pace*budget)
  at=p;budget-=distance/maxf(.01,pace);index+=1
 return at

static func _walk(a:Dictionary,now:float,open:Dictionary)->void:
 if a.path.is_empty() or a.index>=a.path.size():return
 var budget:=STEP
 var heading:=Vector3.ZERO
 while budget>.00001 and a.index<a.path.size():
  var p:Vector3=a.path[a.index]
  if a.portal!="" and a.index==a.cross and not open.get(a.portal,false):
   # Return along the real traversed approach, never through a closed leaf.
   var back:Array=[]
   for i in range(a.index-1,-1,-1):back.append(a.path[i])
   _path(a,back,"inside" if a.inside else "yard")
   a.next=now+1.;break
  var old:Vector3=a.pos
  var pace:=segment_speed(a,old,p)
  var distance:=old.distance_to(p)
  a.pos=old.move_toward(p,pace*budget)
  var delta:Vector3=a.pos-old
  if Vector2(delta.x,delta.z).length()>.0001:heading=delta
  if distance<=pace*budget+.00001:
   budget-=distance/maxf(.01,pace)
   if a.portal!="" and a.index==a.cross:a.inside=not a.crossing_out
   a.index+=1
   if a.index>=a.path.size():_finish_path(a,now);break
  else:break
 if Vector2(heading.x,heading.z).length()>.0001:a.yaw=atan2(-heading.x,-heading.z)

static func _loot(a:Dictionary,stock:Dictionary,v:Dictionary,seed_value:int,now:float,cues:Array)->void:
 if (v.phase=="service" and not v.get("service_failed",false)) or a.phase!="inside" or not a.inside or a.loot_next>now or not a.path.is_empty():return
 var choices:Array=[]
 var wanted:String=str(a.get("forage","legacy"))
 if wanted=="":return
 for id in ITEMS:
  if int(stock.get(id,0))>0 and (wanted=="legacy" or id==wanted or (wanted in ["tea","coffee"] and id in ["tea","coffee"])):choices.append(id)
 if choices.is_empty():return
 var rng:=RandomNumberGenerator.new();rng.seed=hash(["raccoon-loot",seed_value,a.id,a.loot_serial])
 a.loot_serial+=1
 # Raccoons can tear packets and food. Ammunition is scattered, not eaten.
 var id:String=choices[rng.randi_range(0,choices.size()-1)]
 stock[id]-=1;v.damage[id]+=1;a.loot_next=now+rng.randf_range(6.,12.)
 cues.append({"kind":"loot","id":id,"pos":a.pos,"inside":true})

static func _open_keys(open:Dictionary)->Array:
 var list:Array=[]
 for key in PORTALS:
  if open.get(key,false):list.append(key)
 return list

static func _choose_escape_portal(a:Dictionary,openings:Array)->String:
 if not a.get("panic",false):return openings[0]
 var best:=INF;var choice:String=openings[0]
 for key:String in openings:
  var anchor:Vector3=_portal_route(key,int(a.get("entry_variant",a.id%3))).back()
  var d:float=a.pos.distance_to(anchor)+float(posmod(PORTALS.find(key)+int(a.id),4))*.10
  if d<best:best=d;choice=key
 return choice

static func service_will_fail(seed_value:int,attempt:int,count:int)->bool:
 return count>=15 and posmod(hash(["pest-defeat-v1",seed_value,attempt]),100)<15

static func _exterior_path(a:Dictionary,target:Vector3)->Array:
 var points:Array=[]
 if a.pos.z>-4.7 and target.z< -4.7:
  var side:float=a.side
  points.append(Vector3(side*3.42,FLOOR,-.18));points.append(Vector3(side*3.42,FLOOR,-4.88))
 if target.z>-4.7:
  var side:float=signf(target.x) if absf(target.x)>1. else a.side
  if a.pos.z< -4.7:points.append(_front_hub(a));points.append(Vector3(side*3.42,FLOOR,-4.88))
  points.append(Vector3(side*3.42,FLOOR,target.z))
 if a.pos.z< -11.9 and target.z> -11.9:points.push_front(Vector3(a.side*1.72,FLOOR,-11.65))
 if a.pos.z< -4.7 and target.z< -4.7 and target.z> -6.0:points.append(_front_hub(a))
 points.append(target)
 return points

static func _pressure_assign(a:Dictionary,v:Dictionary,open:Dictionary,seed_value:int,now:float)->bool:
 if int(v.count)<15 or int(a.id)%3!=0 or v.actors.filter(func(other):return other.phase not in ["gone","escape","waiting"]).size()<15 or now<30. or now<float(a.get("pressure_retry",0.)):return false
 var key:String=PORTALS[posmod(int(a.id)+int(a.serial),PORTALS.size())]
 if open.get(key,false):return false
 var anchor:Vector3=_portal_route(key)[0]
 var points:=_exterior_path(a,anchor)
 if key in ["left","right"]:points.append_array(_portal_route(key).slice(1,3))
 _path(a,points,"pressure")
 a.pressure_portal=key;a.pressure_retry=now+50.
 return true

static func _pressure_cancel(a:Dictionary,now:float,flee:bool)->void:
 var key:String=a.get("pressure_portal","")
 var points:Array=[]
 if key in ["left","right"] and a.pos.y>.15:
  var route:=_portal_route(key)
  if a.pos.y>.56:points.append(route[1])
  points.append(route[0])
 if not points.is_empty():
  if flee:
   a.panic=true
   a.pressure_flee=true;_path(a,points,"pressure_exit");a.next=now
  else:_path(a,points,"yard");a.next=now+.2
 else:
  _path(a,[],"yard");a.next=now+.2
  if flee:_escape(a)

static func _pressure_tick(a:Dictionary,v:Dictionary,open:Dictionary,seed_value:int,now:float,cues:Array)->void:
 var key:String=a.get("pressure_portal","")
 if key not in PORTALS:
  _pressure_cancel(a,now,false);return
 if open.get(key,false):
  var route:=_portal_route(key,int(a.id+a.serial)%3)
  a.entry_portal=key;a.entry_variant=int(a.id+a.serial)%3
  var start:int=3 if key in ["left","right"] else 1
  _path(a,route.slice(start),"enter_room",key,_cross_idx(key)-start)
  return
 if not v.has("pressures"):v.pressures={}
 var group:Dictionary=v.pressures.get(key,{})
 if group.is_empty() or now>=float(group.get("until",0.))+15.:
  var length:=float(10+posmod(hash(["raccoon-pressure",seed_value,key,int(now)]),21))
  group={"start":now,"until":now+length,"next":now,"done":false}
  v.pressures[key]=group
 if group.done:
  if now>float(group.until)+1.:_pressure_cancel(a,now,false)
  return
 if now>=group.until:
  group.done=true
  cues.append({"kind":"breach","portal":key,"actor":a.id,"pos":a.pos,"inside":false,"progress":1.})
 elif now>=group.next:
  group.next=now+.8+float(posmod(int(now*8.)+a.id,7))*.12
  cues.append({"kind":"pressure","portal":key,"actor":a.id,"pos":a.pos,"inside":false,"progress":clampf((now-group.start)/(group.until-group.start),0.,1.)})

static func _roof_start(a:Dictionary)->void:
 var side:float=a.side
 var z:float=-3.45+float(a.id%4)*.68
 var points:=_exterior_path(a,Vector3(side*2.15,FLOOR,z))
 points.append_array([Vector3(side*1.98,.5,z),Vector3(side*1.98,1.3,z),Vector3(side*1.98,2.1,z),Vector3(side*1.83,2.34,z),Vector3(side*.85,2.80,z),Vector3(side*.10,3.16,z)])
 a.roof_z=z;a.roof_flee=false;a.roof_requested=false
 _path(a,points,"roof")

static func _roof_descend(a:Dictionary,flee:bool)->void:
 if a.phase=="roof_exit":
  a.roof_flee=a.get("roof_flee",false) or flee;return
 var side:float=a.side
 var z:float=a.get("roof_z",a.pos.z)
 var points:Array=[]
 if a.pos.y>2.65:points.append(Vector3(side*.85,2.80,z))
 if a.pos.y>2.25:points.append(Vector3(side*1.83,2.34,z))
 if a.pos.y>1.3:points.append(Vector3(side*1.98,1.3,z))
 if a.pos.y>.5:points.append(Vector3(side*1.98,.5,z))
 points.append(Vector3(side*2.15,FLOOR,z))
 a.roof_flee=flee
 _path(a,points,"roof_exit")

static func _defeat(v:Dictionary,now:float,cues:Array)->void:
 v.service_failed=true;v.service_retreat_due=now;v.service_end=now+SERVICE_RETREAT_TIME
 v.service_defeats=int(v.get("service_defeats",0))+1
 var rooftops:=0;var helmets:=0
 for a:Dictionary in v.actors:
  if a.phase in ["gone","waiting","escape"] or a.get("permanent_retreat",false):continue
  if helmets<5 and (int(a.id)+int(v.service_attempt))%3==0:
   a.trophy_pending=true;helmets+=1
  if rooftops<4 and not a.inside and int(a.id)%3==1:
   a.roof_requested=true;rooftops+=1
 cues.append({"kind":"service_defeat","pos":Vector3(5.,FLOOR,-16.),"inside":false})

static func _sack_available(v:Dictionary,sacks:Array,index:int)->Dictionary:
 if index in v.get("destroyed_sacks",[]):return {}
 for item:Dictionary in sacks:
  if int(item.get("index",-1))==index and item.get("intact",false):return item
 return {}

static func _sack_assign(a:Dictionary,v:Dictionary,sacks:Array,seed_value:int,now:float)->bool:
 if sacks.is_empty() or now<40. or now<float(v.get("sack_check_at",0.)):return false
 v.sack_check_at=now+40.+float(posmod(hash(["raccoon-sack-clock",seed_value,int(now)]),31))
 if posmod(hash(["raccoon-sack-v1",seed_value,int(now)]),100)>=4:return false
 for item:Dictionary in sacks:
  var id:int=item.get("index",-1)
  if id<0 or id>5 or _sack_available(v,sacks,id).is_empty():continue
  if v.actors.any(func(other):return other.phase=="sack" and other.get("sack_index",-1)==id):continue
  var target:Vector3=item.pos
  var anchor:=Vector3(target.x,FLOOR,target.z-.40)
  var points:=_exterior_path(a,anchor)
  points.append(target+Vector3(0.,.26,-.20));points.append(Vector3(target.x,.66,target.z))
  a.sack_index=id;a.sack_anchor=anchor;a.sack_start=-1.;a.sack_next=0.
  _path(a,points,"sack")
  return true
 return false

static func _sack_cancel(a:Dictionary,now:float,flee:bool)->void:
 var anchor:Vector3=a.get("sack_anchor",Vector3(a.pos.x,FLOOR,a.pos.z))
 var points:Array=[]
 if a.pos.y>.42:points.append(anchor+Vector3(0.,.28,.2))
 if a.pos.y>.15:points.append(anchor)
 a.sack_index=-1;a.sack_start=-1.;a.sack_flee=flee
 if points.is_empty():
  a.phase="yard";a.path=[];a.index=0;a.next=now
  if flee:_escape(a)
 else:_path(a,points,"sack_exit")

static func _sack_tick(a:Dictionary,v:Dictionary,sacks:Array,now:float,cues:Array)->void:
 var id:int=a.get("sack_index",-1)
 if _sack_available(v,sacks,id).is_empty():_sack_cancel(a,now,false);return
 if a.sack_start<0.:a.sack_start=now
 if now>=float(a.sack_start)+30.:
  if not v.has("destroyed_sacks"):v.destroyed_sacks=[]
  v.destroyed_sacks.append(id)
  cues.append({"kind":"sack_destroy","sack_index":id,"actor":a.id,"pos":a.pos,"inside":false})
  _sack_cancel(a,now,false)
 elif now>=a.sack_next:
  a.sack_next=now+2.6+float(a.id%3)*.4
  cues.append({"kind":"sack_rummage","sack_index":id,"actor":a.id,"pos":a.pos,"inside":false})

static func _tick_actor(a:Dictionary,v:Dictionary,stock:Dictionary,seed_value:int,now:float,open:Dictionary,cues:Array,sacks:Array)->void:
 if a.phase=="waiting":
  if now<a.at:return
  var points:=_entry_fence(a);points.append(Vector3(a.side*(1.55+float(a.id%5)*.51),FLOOR,-15.65-float(a.id%4)*.48))
  _path(a,points,"enter_yard")
  cues.append({"kind":"rattle","pos":a.pos,"inside":false})
 if a.phase=="gone":return
 if v.phase=="service" and v.get("service_started",false) and not v.get("service_failure_selected",false) and not a.get("panic",false):
  # At most six new routes per 8Hz simulation tick and a natural half-second
  # stagger as the animals react. Ordinary motion continues until start.
  if now>=float(a.get("panic_at",now)):_panic_prepare(a,now)
  elif not a.path.is_empty():_walk(a,now,open);return
  else:return
 if a.id==int(v.dog_id) and now<float(v.dog_until):return
 if a.phase=="sack" and _sack_available(v,sacks,int(a.get("sack_index",-1))).is_empty():_sack_cancel(a,now,false)
 if not a.path.is_empty():
  _walk(a,now,open)
  return
 if a.phase=="hide":
  var available:=_open_keys(open)
  if not available.is_empty():_exit_room(a,_choose_escape_portal(a,available));return
  # Closed room: scared animal does not materialize outside; stays quiet
  # until an opening or municipal crew. After eight seconds it resumes.
  if v.phase!="service" and not a.get("permanent_retreat",false) and now>=a.wait_until:a.phase="inside";a.next=now
  return
 if v.phase=="service" and v.get("service_started",true) and not v.get("service_failure_selected",false):
  if a.inside:
   # Crew can recover a trapped animal without inventing a wall exit.
   var choices:=_open_keys(open)
   if choices.is_empty():_path(a,[],"hide");a.wait_until=now+30.
   else:_exit_room(a,_choose_escape_portal(a,choices))
  else:_escape(a)
  return
 if a.get("permanent_retreat",false):
  if a.inside:
   var exits:=_open_keys(open)
   if exits.is_empty():_path(a,[],"hide");a.wait_until=MAX_TIME
   else:_exit_room(a,_choose_escape_portal(a,exits))
  else:_panic_escape(a)
  return
 if a.phase=="pressure":
  _pressure_tick(a,v,open,seed_value,now,cues);return
 if a.phase=="sack":
  _sack_tick(a,v,sacks,now,cues);return
 if a.phase=="roof":
  if now>=a.next and int(a.serial)%7==6:_roof_descend(a,false)
  elif now>=a.next:
   a.serial+=1
   var z:=clampf(float(a.roof_z)+(.23 if a.serial%2==0 else -.23),-4.45,-.85)
   _path(a,[Vector3(a.side*.10,3.16,z)],"roof")
  return
 if a.phase=="inside":
  _loot(a,stock,v,seed_value,now,cues)
  if now>=a.next:_interior_wander(a,seed_value)
 elif a.phase=="yard" and now>=a.next:
  if a.get("roof_requested",false):_roof_start(a);return
  if _sack_assign(a,v,sacks,seed_value,now):return
  if _pressure_assign(a,v,open,seed_value,now):return
  var r:=_rng(seed_value,a)
  var openings:=_open_keys(open)
  # Individual animals investigate doors at different times; avoid 25
  # synchronized animals forcing an identical trajectory.
  if not openings.is_empty() and r.randi_range(0,99)<52:
   _room_approach(a,openings[r.randi_range(0,openings.size()-1)])
  else:
   _yard_wander(a,seed_value)
   if r.randi_range(0,99)<45:cues.append({"kind":"rustle","pos":a.pos,"inside":false})

static func tick(v:Dictionary,n:Dictionary,stock:Dictionary,open:Dictionary,sacks:Array=[])->Array:
 var cues:Array=[]
 var now:=float(n.seconds)
 if v.phase in ["none","done"] or n.finished:return cues
 if now<v.last:return cues
 if v.phase=="waiting" and now>=v.start:
  v.phase="active";cues.append({"kind":"begin","pos":Vector3(0.,FLOOR,-15.),"inside":false})
 if v.phase=="waiting":v.last=now;return cues
 if v.phase=="active" and v.get("service_failed",false) and now>=float(v.service_end)+SERVICE_CLEAR_TIME:
  v.service_due=-1.;v.service_at=-1.;v.service_end=-1.;v.service_started=false;v.service_failed=false;v.service_failure_selected=false;v.service_retreat_due=-1.
  v.service_door_attempted=false;v.service_door_owned=false
 if v.service_due>=0. and v.phase=="active" and not v.get("service_failed",false) and now>=v.service_due:
  v.phase="service";v.service_at=float(v.service_due);v.service_end=float(v.service_due)+SERVICE_ENGAGE_DELAY+55.;v.service_started=false
  for actor:Dictionary in v.actors:
   if actor.phase=="waiting":actor.phase="gone"
  if int(v.get("service_attempt",0))==0:v.service_attempt=1
  v.service_failure_selected=service_will_fail(int(n.seed),int(v.service_attempt),v.actors.filter(func(a):return a.phase not in ["gone","waiting","escape","exit_room"] and not a.get("permanent_retreat",false)).size())
  v.service_failed=false;v.service_retreat_due=-1.
  cues.append({"kind":"service","pos":Vector3(5.,FLOOR,-20.56),"inside":false})
 var simulated:int=0
 while float(v.last)+STEP<=now+.000001 and simulated<240:
  v.last+=STEP;simulated+=1
  if v.phase=="service" and not v.get("service_started",true) and v.last>=float(v.service_at)+SERVICE_ENGAGE_DELAY:
   # Crew has physically reached the yard. Only now initiate the retreat;
   # complete any sill/hopper descent already under way.
   v.service_started=true
   v.dog_id=-1;v.dog_until=0.
   var voices:=0
   for actor:Dictionary in v.actors:
    if actor.phase in ["waiting","gone"]:continue
    actor.pest_target=actor.phase not in ["escape","exit_room"] and not actor.get("permanent_retreat",false)
    actor.panic_at=float(v.last)+float(int(actor.id/6))*STEP
    if voices<3:
     cues.append({"kind":"agitated","pos":actor.pos,"inside":actor.inside});voices+=1
  if v.phase=="service" and v.get("service_failure_selected",false) and not v.get("service_failed",false) and v.last>=float(v.service_at)+SERVICE_DEFEAT_DELAY:_defeat(v,float(v.last),cues)
  if v.phase=="service" and v.get("service_failed",false) and v.last>=v.service_end:
   v.phase="active"
   for actor:Dictionary in v.actors:
    if actor.get("trophy_pending",false):
     actor.trophy_helmet=actor.phase!="gone";actor.trophy_pending=false
  if v.phase=="service" and v.last>=v.service_end:
   # Never erase a visible actor as a substitute for collection. A trapped
   # animal remains until a genuine opening exists and the exit is walked.
   v.service_end=v.last+15.
   if v.actors.any(func(a):return a.inside and a.phase!="gone") and _open_keys(open).is_empty():
    cues.append({"kind":"service_wait","pos":Vector3.ZERO,"inside":true})
  for a:Dictionary in v.actors:_tick_actor(a,v,stock,int(n.seed),float(v.last),open,cues,sacks)
  for key in v.get("pressures",{}).keys():
   if open.get(key,false) or (not v.pressures[key].done and not v.actors.any(func(a):return a.phase=="pressure" and a.get("pressure_portal","")==key and a.path.is_empty())):v.pressures.erase(key)
  if v.actors.all(func(a):return a.phase=="gone"):
   if v.phase=="service" and v.get("service_started",false) and not v.get("service_failed",false) and not v.get("service_failure_selected",false):
    v.bill_count=v.actors.filter(func(actor):return actor.get("pest_target",false)).size()
    if v.bill_count>0:
     v.bill_started=float(v.last);v.bill_settled=false;v.bill_stage="pending";v.bill_clock=0.
   v.phase="done";v.dog_id=-1;v.dog_until=0.
   cues.append({"kind":"clear","pos":Vector3.ZERO,"inside":true});return cues
 return cues

static func dog_contact(v:Dictionary,now:float,dog_pos:Vector3,can_start:bool)->int:
 if not active(v):return -1
 if v.phase=="service" and v.get("service_started",false):
  v.dog_id=-1;v.dog_until=0.;return -1
 var target:=int(v.dog_id)
 if target>=0:
  if target>=v.actors.size() or v.actors[target].phase in ["gone","escape","exit_room","hide"] or now>=v.dog_until:
   if target<v.actors.size() and v.actors[target].inside:
    var a:Dictionary=v.actors[target]
    _path(a,[],"hide");a.wait_until=now+11.
   elif target<v.actors.size() and v.actors[target].phase!="gone":_escape(v.actors[target])
   v.dog_id=-1;v.dog_until=0.
  else:return target
 if not can_start:return -1
 var dist:=INF
 for a:Dictionary in v.actors:
  if not a.inside or a.get("permanent_retreat",false) or a.phase not in ["inside","enter_room"]:continue
  # Dog is grounded: never start a fight through the tabletop or a wall.
  if a.pos.y>.22 or absf(a.pos.x)>1.5 or a.pos.z< -3.30 or a.pos.z> -1.35 or not floor_clear(a.pos):continue
  var d:float=dog_pos.distance_squared_to(a.pos)
  if d<dist:target=int(a.id);dist=d
 if dist<3.6*3.6:
  v.dog_id=target;v.dog_until=now+8.+float(target%4);v.dog_serial=int(v.get("dog_serial",0))+1
  var held:Dictionary=v.actors[target]
  _path(held,[],"inside");held.next=v.dog_until+.2;held.forage=""
  return target
 return -1
