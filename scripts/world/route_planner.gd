extends RefCounted
# Runtime clearance is finer than the generation/room-validation raster.
const STEP=20.0
var grid:AStarGrid2D
var revision=-1
func rebuild(level):
 if revision==level.nav_revision:return
 revision=level.nav_revision
 grid=AStarGrid2D.new()
 var first=Vector2i(9999,9999);var last=Vector2i.ZERO
 for key in level.loaded:first=first.min(key*40);last=last.max(key*40+Vector2i(39,39))
 if level.loaded.is_empty():return
 grid.region=Rect2i(first,last-first+Vector2i.ONE);grid.cell_size=Vector2.ONE*STEP;grid.offset=Vector2.ONE*STEP/2
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;grid.update();grid.fill_solid_region(grid.region,true)
 for key in level.loaded:
  var chunk=level.loaded[key]
  grid.fill_solid_region(Rect2i(key*40,Vector2i(40,40)),false)
  for prop in chunk.props:
   if prop.type not in ["wheat","corn","flowers","roots","garden"]:block(prop.rect)
  for building in chunk.buildings:
   for rect in building.walls:block(Rect2(rect.position+building.position,rect.size))
   for furniture in building.furniture:block(Rect2(furniture.rect.position+building.position,furniture.rect.size))
 for field in level.game.fields.get_children():
  if field.kind=="turret" and not field.is_queued_for_deletion():block(Rect2(field.position-Vector2(17,17),Vector2(34,34)))
 if is_instance_valid(level.game.strategy):
  for rect in level.game.strategy.navigation_rects():block(rect)
 for body in level.get_children():
  if body.has_meta("nav_rect"):block(body.get_meta("nav_rect"))
func block(rect:Rect2):
 var r=rect.grow(18)
 var a=Vector2i((r.position-Vector2.ONE*STEP/2)/STEP);var b=Vector2i((r.end-Vector2.ONE*STEP/2)/STEP)
 for y in range(a.y,b.y+1):
  for x in range(a.x,b.x+1):
   var cell=Vector2i(x,y)
   if grid.is_in_boundsv(cell) and r.has_point(center(cell)):grid.set_point_solid(cell,true)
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
func path(level,pos:Vector2,target:Vector2)->PackedVector2Array:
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
 var points=grid.get_point_path(source,destination,true)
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
