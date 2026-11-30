extends RefCounted

const STEP=20.0

static func build(keys:Array,rects:Array)->AStarGrid2D:
 var first=Vector2i(9999,9999)
 var last=Vector2i.ZERO
 for key in keys:
  first=first.min(key*40)
  last=last.max(key*40+Vector2i(39,39))
 var result=AStarGrid2D.new()
 result.region=Rect2i(first,last-first+Vector2i.ONE)
 result.cell_size=Vector2.ONE*STEP
 result.offset=Vector2.ONE*STEP/2
 result.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
 result.update()
 result.fill_solid_region(result.region,true)
 for key in keys:result.fill_solid_region(Rect2i(key*40,Vector2i(40,40)),false)
 for rect in rects:block(result,rect)
 return result

static func block(target:AStarGrid2D,rect:Rect2):
 var r=rect.grow(18)
 var a=Vector2i((r.position-Vector2.ONE*STEP/2)/STEP)
 var b=Vector2i((r.end-Vector2.ONE*STEP/2)/STEP)
 for y in range(maxi(a.y,target.region.position.y),mini(b.y,target.region.end.y-1)+1):
  for x in range(maxi(a.x,target.region.position.x),mini(b.x,target.region.end.x-1)+1):
   var cell=Vector2i(x,y)
   if r.has_point(center(cell)):target.set_point_solid(cell,true)

static func center(cell:Vector2i)->Vector2:return Vector2(cell)*STEP+Vector2.ONE*STEP/2

static func search(grid:AStarGrid2D,source:Vector2i,destination:Vector2i,target:Vector2)->PackedVector2Array:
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
 return points
