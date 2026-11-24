extends RefCounted
# Runtime clearance is finer than the generation/room-validation raster.
const STEP=20.0
var grid:AStarGrid2D
var revision=-1
var work_grid:AStarGrid2D
var work_revision=-1
var work_keys=[]
var work_rects=[]
var work_index=0
var work_phase=0
var geometry_index=0
var geometry_chunk
var geometry_buildings=[]
var query_frame=-1
var queries=0
var deferred_queries=0
var max_queries=0
func claim_query()->bool:
 var frame=Engine.get_process_frames()
 if frame!=query_frame:query_frame=frame;queries=0
 if queries>=preload("res://scripts/strategy/war_balance.gd").NAV_QUERY_CAP:deferred_queries+=1;return false
 queries+=1;max_queries=maxi(max_queries,queries);return true
func rebuild(level,immediate=false):
 if immediate or not level.is_processing():
  while revision!=level.nav_revision:pump(level,Time.get_ticks_usec()+1000000)
 # Normal play requests work; path callers use the last completed grid meanwhile.
func pump(level,deadline):
 if revision==level.nav_revision:return
 while Time.get_ticks_usec()<deadline:
  if work_revision!=level.nav_revision:
   work_revision=level.nav_revision;work_keys=level.loaded.keys();work_rects=[];work_index=0;work_phase=0;geometry_chunk=null
   if work_keys.is_empty():grid=null;revision=work_revision;return
   var first=Vector2i(9999,9999);var last=Vector2i.ZERO
   for key in work_keys:first=first.min(key*40);last=last.max(key*40+Vector2i(39,39))
   work_grid=AStarGrid2D.new();work_grid.region=Rect2i(first,last-first+Vector2i.ONE);work_grid.cell_size=Vector2.ONE*STEP;work_grid.offset=Vector2.ONE*STEP/2
   work_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;work_grid.update();work_grid.fill_solid_region(work_grid.region,true)
  if work_phase==0:
   if work_index<work_keys.size():
    if not is_instance_valid(geometry_chunk):
     var key=work_keys[work_index]
     geometry_chunk=level.loaded[key]
     geometry_index=0
     geometry_buildings=geometry_chunk.buildings
     work_grid.fill_solid_region(Rect2i(key*40,Vector2i(40,40)),false)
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
     work_index+=1
     geometry_chunk=null
    continue
   for field in level.game.fields.get_children():
    if field.kind=="turret" and not field.is_queued_for_deletion():work_rects.append(Rect2(field.position-Vector2(17,17),Vector2(34,34)))
   if is_instance_valid(level.game.strategy):work_rects.append_array(level.game.strategy.navigation_rects())
   for body in level.get_children():
    if body.has_meta("nav_rect"):work_rects.append(body.get_meta("nav_rect"))
   work_phase=1;work_index=0
  if work_index<work_rects.size():block(work_rects[work_index],work_grid);work_index+=1;continue
  grid=work_grid;revision=work_revision;work_grid=null;work_keys=[];work_rects=[];geometry_buildings=[];return
func block(rect:Rect2,target_grid=null):
 var target=grid if target_grid==null else target_grid
 var r=rect.grow(18)
 var a=Vector2i((r.position-Vector2.ONE*STEP/2)/STEP);var b=Vector2i((r.end-Vector2.ONE*STEP/2)/STEP)
 for y in range(maxi(a.y,target.region.position.y),mini(b.y,target.region.end.y-1)+1):
  for x in range(maxi(a.x,target.region.position.x),mini(b.x,target.region.end.x-1)+1):
   var cell=Vector2i(x,y)
   if target.is_in_boundsv(cell) and r.has_point(center(cell)):target.set_point_solid(cell,true)
func center(cell:Vector2i)->Vector2:return Vector2(cell)*STEP+Vector2.ONE*STEP/2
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
 if level.is_processing() and not claimed and not claim_query():return PackedVector2Array()
 rebuild(level)
 if grid==null:return PackedVector2Array()
 var original=cell_at(pos);var source=free_cell(original)
 if source!=original:
  var best=INF
  for y in range(-5,6):
   for x in range(-5,6):
    var cell=original+Vector2i(x,y)
    if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):continue
    var distance=pos.distance_squared_to(center(cell))
    if distance<best and clear_body(level,pos,center(cell)):source=cell;best=distance
  if best==INF:return PackedVector2Array()
 var destination=free_cell(cell_at(target).clamp(grid.region.position,grid.region.end-Vector2i.ONE))
 if source.x==-999 or destination.x==-999:return PackedVector2Array()
 var points=grid.get_point_path(source,destination)
 if points.is_empty():
  var best=INF;var examined=0
  for offset in [Vector2i(2,0),Vector2i(-2,0),Vector2i(0,2),Vector2i(0,-2),Vector2i(3,3),Vector2i(-3,-3)]:
   var alternate=destination+offset
   if not grid.is_in_boundsv(alternate) or grid.is_point_solid(alternate):continue
   examined+=1
   var option=grid.get_point_path(source,alternate)
   if not option.is_empty():
    var score=option.size()+center(alternate).distance_to(target)/STEP
    if score<best:points=option;best=score
   if examined>=3:break
 if points.is_empty():points=grid.get_point_path(source,destination,true)
 if not points.is_empty() and pos.distance_to(points[0])<8:points.remove_at(0)
 return points
func direction(level,pos:Vector2,target:Vector2)->Vector2:
 var points=path(level,pos,target)
 if points.is_empty():return Vector2.ZERO
 if points.size()>1 and clear_body(level,pos,points[1]):return (points[1]-pos).normalized()
 return (points[0]-pos).normalized()
func clear_body(level,a:Vector2,b:Vector2)->bool:
 if is_instance_valid(level.game.strategy) and not level.game.strategy.vehicle_clear(a,b):return false
 var side=(b-a).normalized().orthogonal()*17
 return level.game.line_clear(a,b) and level.game.line_clear(a+side,b+side) and level.game.line_clear(a-side,b-side)
