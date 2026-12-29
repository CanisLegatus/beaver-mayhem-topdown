extends RefCounted
# Runtime clearance is finer than the generation/room-validation raster.
const Grid=preload("res://scripts/world/local_grid.gd")
const PathWorker=preload("res://scripts/world/local_path_worker.gd")
const STEP=Grid.STEP
var local_jobs=preload("res://scripts/world/background_jobs.gd").new()
var local_running={}
var local_results={}
var local_lanes=[PathWorker.new()]
const ROUTE_CACHE_LIMIT=1536
const CHUNK_HISTORY_LIMIT=8
var buckets={}
var grid:AStarGrid2D
var revision=-1
var grid_jobs=preload("res://scripts/world/background_jobs.gd").new()
var queued_revision=-1
var spare_grid:AStarGrid2D
var spare_buckets={}
var chunk_changes={}
var static_parts={}
var work_revision=-1
var work_keys=[]
var work_buckets={}
var work_index=0
var geometry_index=0
var geometry_chunk
var geometry_rects=[]
var grid_rebuilds=0
var grid_patched_chunks=0
var route_cache={}
var cache_order=[]
var cache_head=0
var route_cache_hits=0
var query_frame=-1
var queries=0
var deferred_queries=0
var max_queries=0
func _init():
 if OS.get_processor_count()>=6:local_lanes.append(PathWorker.new())

func claim_query()->bool:
 var frame=Engine.get_process_frames()
 if frame!=query_frame:query_frame=frame;queries=0
 if queries>=preload("res://scripts/strategy/war_balance.gd").NAV_QUERY_CAP:deferred_queries+=1;return false
 queries+=1;max_queries=maxi(max_queries,queries);return true
func rebuild(level,immediate=false):
 if immediate or not level.is_processing():
  while revision!=level.nav_revision:pump(level,Time.get_ticks_usec()+1000000)
 # Normal play requests work; path callers use the last completed grid meanwhile.
func pump(level,deadline,threaded=false):
 if grid_jobs.ready(queued_revision):
  var prepared=grid_jobs.take(queued_revision)
  if queued_revision==level.nav_revision and revision!=queued_revision:
   publish(prepared,queued_revision)
  else:
   spare_grid=prepared.grid
   spare_buckets=prepared.buckets
 if revision==level.nav_revision:return
 if threaded and not grid_jobs.tasks.is_empty():return
 while Time.get_ticks_usec()<deadline:
  if work_revision!=level.nav_revision:
   work_revision=level.nav_revision
   work_keys=level.loaded.keys()
   work_buckets=Grid.blank_buckets(work_keys)
   work_index=0;geometry_chunk=null
   for key in static_parts.keys():
    if not level.loaded.has(key):static_parts.erase(key)
  if work_index<work_keys.size():
   var key=work_keys[work_index]
   if not is_instance_valid(geometry_chunk):
    geometry_chunk=level.loaded[key]
    var part=static_parts.get(key,{})
    var identity=[geometry_chunk.get_instance_id(),geometry_chunk.props.size(),geometry_chunk.buildings.size()]
    if part.get("id",[])==identity:
     for rect in part.rects:Grid.add_rect(work_buckets,rect)
     work_index+=1;geometry_chunk=null
     continue
    geometry_rects=[];geometry_index=0
   var props=geometry_chunk.props
   var buildings=geometry_chunk.buildings
   if geometry_index<props.size():
    var prop=props[geometry_index]
    if prop.type not in ["wheat","corn","flowers","roots","garden"]:geometry_rects.append(prop.rect)
    geometry_index+=1
   elif geometry_index-props.size()<buildings.size():
    var building=buildings[geometry_index-props.size()]
    for rect in building.walls:geometry_rects.append(Rect2(rect.position+building.position,rect.size))
    for item in building.furniture:geometry_rects.append(Rect2(item.rect.position+building.position,item.rect.size))
    geometry_index+=1
   else:
    var identity=[geometry_chunk.get_instance_id(),props.size(),buildings.size()]
    static_parts[key]={"id":identity,"rects":geometry_rects}
    for rect in geometry_rects:Grid.add_rect(work_buckets,rect)
    work_index+=1;geometry_chunk=null
   continue
  for field in level.game.fields.get_children():
   if field.kind=="turret" and not field.is_queued_for_deletion():Grid.add_rect(work_buckets,Rect2(field.position-Vector2(17,17),Vector2(34,34)))
  if is_instance_valid(level.game.strategy):
   for rect in level.game.strategy.navigation_rects():Grid.add_rect(work_buckets,rect)
  for body in level.get_children():
   if body.has_meta("nav_rect"):Grid.add_rect(work_buckets,body.get_meta("nav_rect"))
  var work=prepare_grid.bind(spare_grid,spare_buckets,work_buckets)
  # The worker may edit only the retired raster, never the active one.
  spare_grid=null;spare_buckets={}
  if threaded:
   queued_revision=work_revision
   grid_jobs.submit(queued_revision,work,true)
  else:publish(work.call(),work_revision)
  work_revision=-1;work_keys=[];work_buckets={};geometry_rects=[]
  return

static func prepare_grid(raster:AStarGrid2D,previous:Dictionary,next:Dictionary)->Dictionary:
 var result=Grid.update_raster(raster,previous,next)
 result.buckets=next
 return result

func publish(prepared:Dictionary,next_revision:int):
 for key in Grid.changed_chunks(buckets,prepared.buckets):
  var entry=chunk_changes.get(key,{"dropped":-1,"events":[]})
  var whole=not buckets.has(key) or not prepared.buckets.has(key)
  var rects=[]
  if not whole:
   var before=buckets[key]
   var after=prepared.buckets[key]
   for rect in before:
    if not after.has(rect):rects.append(rect.grow(18))
   for rect in after:
    if not before.has(rect):rects.append(rect.grow(18))
  entry.events.append({"revision":next_revision,"whole":whole,"rects":rects})
  if entry.events.size()>CHUNK_HISTORY_LIMIT:entry.dropped=entry.events.pop_front().revision
  chunk_changes[key]=entry
 spare_grid=grid;spare_buckets=buckets
 grid=prepared.grid
 buckets=prepared.buckets
 revision=next_revision
 if prepared.rebuilt:grid_rebuilds+=1
 grid_patched_chunks+=prepared.patched

func segment_changed(a:Vector2,b:Vector2,since:int)->bool:
 if since>=revision:return false
 var first=Vector2i(((a.min(b)-Vector2.ONE*18)/Grid.CHUNK_SIZE).floor())
 var last=Vector2i(((a.max(b)+Vector2.ONE*18)/Grid.CHUNK_SIZE).floor())
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   var key=Vector2i(x,y)
   if not chunk_changes.has(key):continue
   var entry=chunk_changes[key]
   if since<entry.dropped:return true
   for event in entry.events:
    if event.revision<=since:continue
    if event.whole:
     if crosses_rect(a,b,Rect2(Vector2(key)*Grid.CHUNK_SIZE,Vector2.ONE*Grid.CHUNK_SIZE).grow(18)):return true
    else:
     for rect in event.rects:
      if crosses_rect(a,b,rect):return true
 return false

static func crosses_rect(a:Vector2,b:Vector2,rect:Rect2)->bool:
 # Slab intersection including the boundary/padding: avoid invalidating a
 # diagonal route just because unrelated geometry shares its bounding box.
 var delta=b-a
 var start=0.0
 var end=1.0
 for axis in range(2):
  if is_zero_approx(delta[axis]):
   if a[axis]<rect.position[axis] or a[axis]>rect.end[axis]:return false
   continue
  var enter=(rect.position[axis]-a[axis])/delta[axis]
  var leave=(rect.end[axis]-a[axis])/delta[axis]
  start=maxf(start,minf(enter,leave));end=minf(end,maxf(enter,leave))
  if start>end:return false
 return true

func route_changed(pos:Vector2,goal:Vector2,points:PackedVector2Array,index:int,since:int)->bool:
 if since>=revision:return false
 if index>=points.size():return segment_changed(pos,goal,since)
 if segment_changed(goal,goal,since):return true
 for i in range(index,points.size()):
  var next=points[i]
  if segment_changed(pos,next,since):return true
  pos=next
 return false

static func center(cell:Vector2i)->Vector2:return Grid.center(cell)

func cell_at(pos:Vector2)->Vector2i:return Vector2i(pos/STEP)
func free_cell(cell:Vector2i)->Vector2i:
 if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):return cell
 # Earlier rings contained no free cell, so their interiors cannot win.
 # Keep the same y/x tie order and the same first-viable radius.
 for radius in range(1,6):
  var best:=Vector2i(-999,-999)
  var distance:=2147483647
  for y in range(-radius,radius+1):
   for x in range(-radius,radius+1,1 if absi(y)==radius else radius*2):
    var d:=x*x+y*y
    if d>=distance:continue
    var p:=cell+Vector2i(x,y)
    if grid.is_in_boundsv(p) and not grid.is_point_solid(p):distance=d;best=p
  if best.x!=-999:return best
 return Vector2i(-999,-999)
func path(level,pos:Vector2,target:Vector2,claimed=false)->PackedVector2Array:
 var timings=level.game.perf_timings
 var started=Time.get_ticks_usec() if timings else 0
 var result=find_path(level,pos,target,claimed)
 if timings:timings.record("local_path",started)
 return result

func find_path(level,pos:Vector2,target:Vector2,claimed=false)->PackedVector2Array:
 if level.is_processing() and not claimed and not claim_query():return PackedVector2Array()
 rebuild(level)
 if grid==null:return PackedVector2Array()
 var source=source_cell(level,pos)
 var destination=free_cell(cell_at(target).clamp(grid.region.position,grid.region.end-Vector2i.ONE))
 if source.x==-999 or destination.x==-999:return PackedVector2Array()
 return trim_path(Grid.search(grid,source,destination,target),pos)

func source_cell(level,pos:Vector2)->Vector2i:
 var original:=cell_at(pos)
 # Unlike the destination, an obstructed source must choose among all 121
 # candidates according to actual body clearance, not free_cell's first
 # ring. Don't do the discarded nearest-cell search first.
 if grid.is_in_boundsv(original) and not grid.is_point_solid(original):return original
 var source:=Vector2i(-999,-999)
 var best:=INF
 for y in range(-5,6):
  for x in range(-5,6):
   var cell:=original+Vector2i(x,y)
   if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):continue
   var center_at:=Grid.center(cell)
   var distance:=pos.distance_squared_to(center_at)
   if distance<best and clear_body(level,pos,center_at):source=cell;best=distance
 return source

func trim_path(points:PackedVector2Array,pos:Vector2)->PackedVector2Array:
 if not points.is_empty() and pos.distance_to(points[0])<8:points.remove_at(0)
 return points

func cache_key(source:Vector2i,goal:Vector2i)->Vector4i:
 return Vector4i(source.x,source.y,goal.x,goal.y)

func cache_route(points:PackedVector2Array,destination:Vector2i,version:int):
 # Partial and fallback routes depend on the precise request. Only share a
 # complete path on the same raster cells, not a detour to an alternate goal.
 if points.size()<2 or cell_at(points[-1])!=destination:return
 var stride=maxi(1,ceili(float(points.size())/24.0))
 for i in range(0,points.size()-1,stride):
  var key=cache_key(cell_at(points[i]),destination)
  if not route_cache.has(key):cache_order.append(key)
  elif route_cache[key].revision>version:continue
  route_cache[key]={"points":points,"start":i,"revision":version}
 while route_cache.size()>ROUTE_CACHE_LIMIT:
  route_cache.erase(cache_order[cache_head]);cache_head+=1
 if cache_head>=ROUTE_CACHE_LIMIT:
  cache_order=cache_order.slice(cache_head);cache_head=0

func cached_route(level,pos:Vector2,target:Vector2,source:Vector2i,dest:Vector2i)->PackedVector2Array:
 var key=cache_key(source,dest)
 var entry=route_cache.get(key,{})
 if entry.is_empty():return PackedVector2Array()
 var points:PackedVector2Array=entry.points
 if route_changed(pos,target,points,entry.start,entry.revision):return PackedVector2Array()
 entry.revision=revision
 var suffix=trim_path(points.slice(entry.start),pos)
 # The requesting actor may be on the other side of a wall from the old
 # origin even when both positions quantize to the same cell.
 if suffix.is_empty() or not clear_body(level,pos,suffix[0]):return PackedVector2Array()
 route_cache_hits+=1
 return suffix

func pump_paths(level):
 for slot in local_jobs.tasks.keys():
  if not local_jobs.ready(slot):continue
  var result=local_jobs.take(slot)
  var job=local_running[slot]
  local_running.erase(slot)
  if job.revision==level.nav_revision:local_results[job.key]={"job":job,"paths":result}
  # A complete pedestrian result may still be useful after a different
  # street changes. A future lookup checks its corridor against the then
  # current published topology. Do not publish a stale private response.
  if job.has("destination"):cache_route(result[0],job.destination,job.revision)
 for key in local_results.keys():
  var job=local_results[key].job
  if job.revision!=level.nav_revision or Engine.get_physics_frames()-job.frame>90:local_results.erase(key)

func request_paths(level,key:String,pos:Vector2,targets:Array,claimed=false):
 if not level.is_processing():
  return targets.map(func(target):return find_path(level,pos,target,true))
 var answer=take_paths(level,key,pos,targets)
 if answer!=null:
  var paths=[]
  for points in answer:paths.append(trim_path(points,pos))
  return paths
 if grid==null or revision!=level.nav_revision:return null
 var share=key.begins_with("agent:") and targets.size()==1
 var slot=available_slot(key)
 if slot<0 and not share:return null
 if share:
  for job in local_running.values():
   if job.key==key:return null
  var cell=cell_at(pos)
  if slot<0 and (not grid.is_in_boundsv(cell) or grid.is_point_solid(cell)):return null
 var source=source_cell(level,pos)
 if source.x==-999:return targets.map(func(_target):return PackedVector2Array())
 var destinations=[]
 for target in targets:
  destinations.append(free_cell(cell_at(target).clamp(grid.region.position,grid.region.end-Vector2i.ONE)))
 if share:
  var cached=cached_route(level,pos,targets[0],source,destinations[0])
  if not cached.is_empty():return [cached]
  var pair=cache_key(source,destinations[0])
  for job in local_running.values():
   if job.get("pair") == pair and job.revision==revision:return null
 if slot<0 or (not claimed and not claim_query()):return null
 var work=local_lanes[slot].run.bind(revision,buckets,source,destinations,targets)
 submit_paths(slot,level,key,pos,targets,work)
 if share:
  local_running[slot]["destination"]=destinations[0]
  local_running[slot]["pair"]=cache_key(source,destinations[0])
 return null

func request_vehicle_path(level,key:String,pos:Vector2,target:Vector2,prepare:Callable):
 var targets=[target]
 var answer=take_paths(level,key,pos,targets)
 if answer!=null:return answer[0]
 var slot=available_slot(key)
 if slot>=0 and claim_query():
  submit_paths(slot,level,key,pos,targets,prepare.call())
 return null

func take_paths(level,key:String,pos:Vector2,targets:Array):
 if not local_results.has(key):return null
 var result=local_results[key]
 local_results.erase(key)
 return result.paths if matches_request(result.job,level,pos,targets) else null

func available_slot(key:String)->int:
 if local_running.size()>=local_lanes.size():return -1
 for job in local_running.values():
  if job.key==key:return -1
 for slot in range(local_lanes.size()):
  if not local_running.has(slot):return slot
 return -1

func submit_paths(slot:int,level,key:String,pos:Vector2,targets:Array,work:Callable):
 local_running[slot]={"key":key,"revision":level.nav_revision,"pos":pos,"targets":targets,"frame":Engine.get_physics_frames()}
 local_jobs.submit(slot,work,true)

func matches_request(job:Dictionary,level,pos:Vector2,targets:Array)->bool:
 if job.revision!=level.nav_revision or job.pos.distance_squared_to(pos)>48.0*48.0 or job.targets.size()!=targets.size():return false
 for i in range(targets.size()):
  if job.targets[i].distance_squared_to(targets[i])>48.0*48.0:return false
 return true

func stop():
 grid_jobs.drain()
 local_jobs.drain()
 local_running.clear()
 local_results.clear()
 route_cache.clear();cache_order.clear();cache_head=0

func direction(level,pos:Vector2,target:Vector2)->Vector2:
 var points=path(level,pos,target)
 if points.is_empty():return Vector2.ZERO
 if points.size()>1 and clear_body(level,pos,points[1]):return (points[1]-pos).normalized()
 return (points[0]-pos).normalized()
func clear_body(level,a:Vector2,b:Vector2)->bool:
 if is_instance_valid(level.game.strategy) and not level.game.strategy.vehicle_clear(a,b):return false
 var side=(b-a).normalized().orthogonal()*17
 return level.game.line_clear(a,b) and level.game.line_clear(a+side,b+side) and level.game.line_clear(a-side,b-side)
