extends RefCounted
# Rare static-obstacle detours. Moving bodies never enter this grid.
const STEP=40.0
var points=PackedVector2Array()
var index=0
var goal=Vector2.INF
var retry=0.0
var plans=0
var stalled=0.0
var last_failure=""
var raw_points=PackedVector2Array()
var extra_rects=[]
# Owned by this car's navigation; only the main physics thread mutates
# these. The background solve below never uses a live collision query.
var _clear_query:PhysicsShapeQueryParameters2D
var _turn_query:PhysicsShapeQueryParameters2D
var _clear_rid:=RID()
var _turn_rid:=RID()
func _body_query(car,size:Vector2,turn:bool)->PhysicsShapeQueryParameters2D:
 var query:PhysicsShapeQueryParameters2D=_turn_query if turn else _clear_query
 var rid:RID=car.get_rid()
 var fresh:=query==null
 if fresh:
  query=PhysicsShapeQueryParameters2D.new()
  query.shape=RectangleShape2D.new()
  query.collision_mask=1
  if turn:_turn_query=query
  else:_clear_query=query
 var shape:RectangleShape2D=query.shape
 if shape.size!=size:shape.size=size
 if fresh or rid!=(_turn_rid if turn else _clear_rid):
  query.exclude=[rid]
  if turn:_turn_rid=rid
  else:_clear_rid=rid
 return query

func direction(car,target:Vector2,dt:float)->Vector2:
 retry-=dt
 if target.distance_to(goal)>10:points.clear();extra_rects.clear();index=0;goal=target;retry=0
 while index<points.size() and car.position.distance_to(points[index])<12:index+=1
 if index<points.size():return (points[index]-car.position).normalized()
 if clear(car,car.position,target):return (target-car.position).normalized()
 if retry<=0:
  var level=car.runtime.game.level
  if level.is_processing() and car.runtime.is_processing():
   var path=level.planner.request_vehicle_path(level,"vehicle:"+car.vehicle_id,car.position,target,prepare_plan.bind(car,target))
   if path!=null:
    retry=.7
    accept_path(car,target,path)
  else:
   retry=.7
   plan(car,target)
 if index<points.size():return (points[index]-car.position).normalized()
 return Vector2.ZERO
func observe_progress(from:Vector2,to:Vector2,dt:float):
 if from.distance_to(to)>.3:stalled=0;return
 stalled+=dt
 if stalled<1.1 or points.is_empty():return
 points.clear();index=0;retry=0;stalled=0

func clear(car,from:Vector2,to:Vector2)->bool:
 var spec=car.runtime.state.fleet.model(car.runtime.state.fleet.vehicles[car.vehicle_id])
 var query:=_body_query(car,spec.size+Vector2.ONE*2,false)
 query.transform=Transform2D((to-from).angle()+PI/2,from)
 query.motion=to-from
 var space=car.get_world_2d().direct_space_state
 var overlap=space.intersect_shape(query,1)
 if not overlap.is_empty():remember(overlap[0].collider);return false
 var fractions=space.cast_motion(query)
 if fractions[0]<.999:
  query.motion=Vector2.ZERO;query.transform.origin=from.lerp(to,minf(1,fractions[1]+5/maxf(1,from.distance_to(to))))
  var hits=space.intersect_shape(query,4)
  for hit in hits:remember(hit.collider)
  return false
 return true
func orientation_clear(car,heading:float)->bool:
 var size:Vector2=car.runtime.state.fleet.model(car.runtime.state.fleet.vehicles[car.vehicle_id]).size
 var query:=_body_query(car,size,true)
 query.transform=Transform2D(heading,car.position)
 return car.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty()
func plan(car,target):
 var level=car.runtime.game.level
 if not level.planner.claim_query():return
 var result=prepare_plan(car,target).call()
 accept_path(car,target,result[0])

func prepare_plan(car,target:Vector2)->Callable:
 var level=car.runtime.game.level
 plans+=1
 last_failure=""
 var spec=car.runtime.state.fleet.model(car.runtime.state.fleet.vehicles[car.vehicle_id])
 var rects=extra_rects.duplicate()
 for chunk in level.loaded.values():
  for prop in chunk.props:
   if prop.type not in ["wheat","corn","flowers","roots","garden"]:rects.append(prop.rect)
  for building in chunk.buildings:
   for wall in building.walls:rects.append(Rect2(wall.position+building.position,wall.size))
   for item in building.furniture:rects.append(Rect2(item.rect.position+building.position,item.rect.size))
 for body in level.get_children():
  if body.has_meta("nav_rect"):rects.append(body.get_meta("nav_rect"))
 for base in car.runtime.bases.values():rects.append_array(base.navigation_rects())
 for structure in car.runtime.structures.values():rects.append_array(structure.navigation_rects())
 return solve.bind(level.loaded.keys(),rects,spec.size.x*.5+3,car.position,target)

static func solve(keys:Array,rects:Array,padding:float,position:Vector2,target:Vector2)->Array:
 if keys.is_empty():return [PackedVector2Array()]
 var grid=AStarGrid2D.new()
 var first=Vector2i(9999,9999)
 var last=Vector2i.ZERO
 for key in keys:
  first=first.min(key*20)
  last=last.max(key*20+Vector2i(19,19))
 grid.region=Rect2i(first,last-first+Vector2i.ONE);grid.cell_size=Vector2.ONE*STEP;grid.offset=Vector2.ONE*20
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;grid.update();grid.fill_solid_region(grid.region,true)
 for key in keys:grid.fill_solid_region(Rect2i(key*20,Vector2i(20,20)),false)
 for rect in rects:
  var expanded=rect.grow(padding)
  var a=Vector2i(((expanded.position-Vector2.ONE*20)/STEP).ceil());var b=Vector2i(((expanded.end-Vector2.ONE*20)/STEP).floor())
  # Both edges are included in this coarser vehicle clearance raster.
  # Native rectangle fill writes the exact same integer point range.
  var lo:=a.max(first)
  var hi:=b.min(last)
  if lo.x<=hi.x and lo.y<=hi.y:grid.fill_solid_region(Rect2i(lo,hi-lo+Vector2i.ONE),true)
 var start=Vector2i(position/STEP)
 var end=Vector2i(target/STEP)
 if not grid.is_in_boundsv(start) or not grid.is_in_boundsv(end):return [PackedVector2Array()]
 # Main-thread shape casts validate the endpoints and smoothed route.
 grid.set_point_solid(start,false);grid.set_point_solid(end,false)
 return [grid.get_point_path(start,end)]

func accept_path(car,target:Vector2,path:PackedVector2Array):
 raw_points=path
 if path.is_empty():last_failure="no static route";return
 path[0]=car.position;path[path.size()-1]=target
 var smooth=PackedVector2Array();var origin=car.position;var cursor=1
 while cursor<path.size():
  var furthest=cursor
  for i in range(cursor,path.size()):
   if not clear(car,origin,path[i]):break
   furthest=i
  if not clear(car,origin,path[furthest]):last_failure="blocked segment %d from %s to %s"%[cursor,origin,path[furthest]];return
  smooth.append(path[furthest]);origin=path[furthest];cursor=furthest+1
 points=smooth;index=0

func remember(body):
 for child in body.get_children():
  if not child is CollisionShape2D or child.disabled:continue
  var box=child.shape.get_rect();var transform=child.global_transform
  var rect=Rect2(transform*box.position,Vector2.ZERO)
  for corner in [Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]:rect=rect.expand(transform*corner)
  if rect not in extra_rects:extra_rects.append(rect)
