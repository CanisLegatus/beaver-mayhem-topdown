extends RefCounted
# Runtime clearance is finer than the generation/room-validation raster.
const Grid=preload("res://scripts/world/local_grid.gd")
const PathWorker=preload("res://scripts/world/local_path_worker.gd")
const STEP=Grid.STEP
var local_jobs=preload("res://scripts/world/background_jobs.gd").new()
var local_running={}
var local_results={}
var local_lanes=[PathWorker.new()]
var grid_keys=[]
var grid_rects=[]
var grid:AStarGrid2D
var revision=-1
var grid_jobs=preload("res://scripts/world/background_jobs.gd").new()
var queued_revision=-1
var work_revision=-1
var work_keys=[]
var work_rects=[]
var work_index=0
var geometry_index=0
var geometry_chunk
var geometry_buildings=[]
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
   grid=prepared.grid
   grid_keys=prepared.keys
   grid_rects=prepared.rects
   revision=queued_revision
 if revision==level.nav_revision:return
 if threaded and not grid_jobs.tasks.is_empty():return
 while Time.get_ticks_usec()<deadline:
  if work_revision!=level.nav_revision:
   work_revision=level.nav_revision
   work_keys=level.loaded.keys()
   work_rects=[];work_index=0;geometry_chunk=null
   if work_keys.is_empty():
    grid=null;revision=work_revision
    return
  if work_index<work_keys.size():
   if not is_instance_valid(geometry_chunk):
    geometry_chunk=level.loaded[work_keys[work_index]]
    geometry_index=0
    geometry_buildings=geometry_chunk.buildings
   var props=geometry_chunk.props
   if geometry_index<props.size():
    var prop=props[geometry_index]
    if prop.type not in ["wheat","corn","flowers","roots","garden"]:work_rects.append(prop.rect)
    geometry_index+=1
   elif geometry_index-props.size()<geometry_buildings.size():
    var building=geometry_buildings[geometry_index-props.size()]
    for rect in building.walls:work_rects.append(Rect2(rect.position+building.position,rect.size))
    for item in building.furniture:work_rects.append(Rect2(item.rect.position+building.position,item.rect.size))
    geometry_index+=1
   else:
    work_index+=1;geometry_chunk=null
   continue
  for field in level.game.fields.get_children():
   if field.kind=="turret" and not field.is_queued_for_deletion():work_rects.append(Rect2(field.position-Vector2(17,17),Vector2(34,34)))
  if is_instance_valid(level.game.strategy):work_rects.append_array(level.game.strategy.navigation_rects())
  for body in level.get_children():
   if body.has_meta("nav_rect"):work_rects.append(body.get_meta("nav_rect"))
  if threaded:
   queued_revision=work_revision
   grid_jobs.submit(queued_revision,prepare_grid.bind(work_keys,work_rects),true)
  else:
   grid=Grid.build(work_keys,work_rects)
   grid_keys=work_keys
   grid_rects=work_rects
   revision=work_revision
  work_revision=-1;work_keys=[];work_rects=[];geometry_buildings=[]
  return

static func prepare_grid(keys:Array,rects:Array)->Dictionary:
 return {"grid":Grid.build(keys,rects),"keys":keys,"rects":rects}

static func center(cell:Vector2i)->Vector2:return Grid.center(cell)

func cell_at(pos:Vector2)->Vector2i:return Vector2i(pos/STEP)
func free_cell(cell:Vector2i)->Vector2i:
 if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):return cell
 for radius in range(1,6):
  var best=Vector2i(-999,-999);var distance=INF
  for y in range(-radius,radius+1):
   for x in range(-radius,radius+1):
    var p=cell+Vector2i(x,y)
    if grid.is_in_boundsv(p) and not grid.is_point_solid(p) and Vector2(p-cell).length_squared()<distance:distance=Vector2(p-cell).length_squared();best=p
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
 var original=cell_at(pos);var source=free_cell(original)
 if source!=original:
  var best=INF
  for y in range(-5,6):
   for x in range(-5,6):
    var cell=original+Vector2i(x,y)
    if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):continue
    var distance=pos.distance_squared_to(Grid.center(cell))
    if distance<best and clear_body(level,pos,Grid.center(cell)):source=cell;best=distance
  if best==INF:return Vector2i(-999,-999)
 return source

func trim_path(points:PackedVector2Array,pos:Vector2)->PackedVector2Array:
 if not points.is_empty() and pos.distance_to(points[0])<8:points.remove_at(0)
 return points

func pump_paths(level):
 for slot in local_jobs.tasks.keys():
  if not local_jobs.ready(slot):continue
  var result=local_jobs.take(slot)
  var job=local_running[slot]
  local_running.erase(slot)
  if job.revision==level.nav_revision:local_results[job.key]={"job":job,"paths":result}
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
 var slot=available_slot(key)
 if slot<0 or (not claimed and not claim_query()):return null
 var source=source_cell(level,pos)
 if source.x==-999:return targets.map(func(_target):return PackedVector2Array())
 var destinations=[]
 for target in targets:
  destinations.append(free_cell(cell_at(target).clamp(grid.region.position,grid.region.end-Vector2i.ONE)))
 var work=local_lanes[slot].run.bind(revision,grid_keys,grid_rects,source,destinations,targets)
 submit_paths(slot,level,key,pos,targets,work)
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

func direction(level,pos:Vector2,target:Vector2)->Vector2:
 var points=path(level,pos,target)
 if points.is_empty():return Vector2.ZERO
 if points.size()>1 and clear_body(level,pos,points[1]):return (points[1]-pos).normalized()
 return (points[0]-pos).normalized()
func clear_body(level,a:Vector2,b:Vector2)->bool:
 if is_instance_valid(level.game.strategy) and not level.game.strategy.vehicle_clear(a,b):return false
 var side=(b-a).normalized().orthogonal()*17
 return level.game.line_clear(a,b) and level.game.line_clear(a+side,b+side) and level.game.line_clear(a-side,b-side)
